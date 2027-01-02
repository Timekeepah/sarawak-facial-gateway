"""Run with Python Playwright and Chromium. No payment service or camera required.

CHROMIUM_PATH=/usr/bin/chromium python -B -m unittest discover platform/sfg/kiosk-tests
"""
import os
import secrets
import threading
import unittest
from email.parser import BytesParser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from playwright.sync_api import expect, sync_playwright

MATCH = dict(capture_status="CAPTURE_READY", liveness_status="PAD_LIVE",
             match_status="MATCH_CONFIRMED", identity_confirmation_status="IDENTITY_CONFIRMATION_REQUIRED",
             citizen_display_name="Test customer", masked_ic="Masked", amount="5.00")


class StaticFiles(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


class PaymentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        directory = Path(__file__).resolve().parents[1] / "kiosk"
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), partial(StaticFiles, directory=directory))
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.addClassCleanup(cls.server.server_close)
        cls.addClassCleanup(cls.server.shutdown)
        cls.engine = sync_playwright().start()
        cls.addClassCleanup(cls.engine.stop)
        cls.browser = cls.engine.chromium.launch(executable_path=os.getenv("CHROMIUM_PATH"),
            args=["--use-fake-device-for-media-stream", "--use-fake-ui-for-media-stream"])
        cls.addClassCleanup(cls.browser.close)

    def setUp(self):
        self.frames, self.calls, self.replies = [], [], []
        self.page = page = self.browser.new_page(viewport={"width": 1024, "height": 768})
        self.addCleanup(page.close)
        page.set_default_timeout(3000)
        page.route("http://localhost:8000/**", self.respond)
        page.goto(f"http://127.0.0.1:{self.server.server_port}/index.html")
        page.fill("#kiosk-key", secrets.token_hex())
        page.click("#setup-form button")
        self.start()

    def respond(self, route):
        request = route.request
        endpoint = request.url.split("/pay/")[-1]
        self.calls.append(endpoint)
        if endpoint == "identify":
            content_type = request.headers["content-type"]
            data = BytesParser().parsebytes(f"Content-Type: {content_type}\r\n\r\n".encode() + request.post_data_buffer)
            self.frames.append({part.get_param("name", header="content-disposition"): part.get_payload(decode=True)
                                for part in data.get_payload()})
            status, body = self.replies.pop(0)
            route.fulfill(status=status, json=body)
        elif endpoint == "session":
            number = self.calls.count("session")
            route.fulfill(json={"session_id": f"session-{number}", "nonce": f"nonce-{number}"})
        elif endpoint == "identity/confirm":
            route.fulfill(json={"identity_confirmation_status": "IDENTITY_CONFIRMED"})
        elif endpoint == "confirm":
            route.fulfill(json={"reference": "test-receipt", "amount": "5.00"})
        elif endpoint == "cancel":
            route.fulfill(status=204)
        else:
            route.abort()

    def start(self):
        self.page.fill("#amount", "5")
        self.page.click("#amount-form button")
        self.page.wait_for_function("document.querySelector('#camera')?.videoWidth > 0")

    def capture(self, body, status=200):
        self.replies.append((status, body))
        with self.page.expect_response("**/pay/identify"):
            self.page.click("#capture")

    def private_scan(self):
        self.assertFalse(self.page.evaluate("sessionStorage.getItem('sfg_identification')"))
        self.assertNotIn("Test customer", self.page.locator("body").inner_text())
        self.assertEqual(self.page.locator("#pin").count(), 0)
        self.assertNotIn("identity/confirm", self.calls)
        self.assertNotIn("confirm", self.calls)

    def finish(self, count):
        self.capture(MATCH)
        self.page.wait_for_url("**/confirm.html")
        self.assertEqual(len(self.frames), count)
        for frame in self.frames:
            self.assertEqual(frame["session_id"], b"session-1")
            self.assertEqual(frame["nonce"], b"nonce-1")
            self.assertTrue(frame["frame"].startswith(b"\xff\xd8"))
        self.assertEqual(self.page.inner_text("#identity"), "Test customer")
        self.assertTrue(self.page.is_hidden("#pin"))
        self.page.click("#confirm-yes")
        self.page.fill("#pin", str(secrets.randbelow(900000) + 100000))
        self.page.click("#confirm-form button")
        self.page.wait_for_url("**/receipt.html")
        self.assertEqual(self.calls, ["session"] + ["identify"] * count + ["identity/confirm", "confirm"])

    def test_restored_scan_returns_to_amount(self):
        # Simulate a back/forward cache round trip even when Chromium disables it.
        self.page.evaluate("""() => {
            dispatchEvent(new PageTransitionEvent('pagehide', {persisted: true}));
            dispatchEvent(new PageTransitionEvent('pageshow', {persisted: true}));
        }""")
        self.page.wait_for_url("**/amount.html")
        self.assertFalse(self.page.evaluate("sessionStorage.getItem('sfg_payment_session')"))
        self.private_scan()
        self.start()
        self.assertEqual(self.calls.count("session"), 2)

    def test_turn(self):
        self.capture({"required_pose": "right"})
        expect(self.page.locator("main")).to_contain_text("to the right", timeout=1200)
        self.assertIn("→", self.page.inner_text("main"))
        self.private_scan()
        self.finish(2)

    def test_wrong_turn(self):
        self.capture({"required_pose": "left"})
        self.capture({"error": "pose_mismatch"}, 422)
        expect(self.page.locator("#error")).to_contain_text("left", timeout=1200)
        self.assertIn("←", self.page.inner_text("main"))
        self.private_scan()
        self.finish(3)

    def test_different_person(self):
        self.capture({"required_pose": "left"})
        self.capture({"error": "identity_not_confirmed"}, 403)
        self.page.wait_for_url("**/amount.html")
        self.assertFalse(self.page.evaluate("sessionStorage.getItem('sfg_payment_session')"))
        self.assertIn("start", self.page.inner_text("#error").lower())
        self.private_scan()
        self.start()
        self.capture({"required_pose": "right"})
        self.assertEqual(self.frames[-1]["session_id"], b"session-2")

    def test_no_face(self):
        self.capture({"required_pose": "right"})
        self.capture({"capture_status": "NO_FACE"})
        expect(self.page.locator("#error")).to_contain_text("No face", timeout=1200)
        self.assertIn("to the right", self.page.inner_text("main"))
        self.private_scan()
        self.finish(3)

    def test_single_frame_service(self):
        # A previous payment can leave a cached identity after Back navigation.
        self.page.evaluate("identity => sessionStorage.setItem('sfg_identification', JSON.stringify(identity))", MATCH)
        self.page.goto(self.page.url.replace("scan.html", "amount.html"))
        self.calls.clear()
        self.start()
        self.private_scan()
        self.finish(1)

    def test_face_forward_retry(self):
        self.capture({"error": "pose_mismatch"}, 422)
        expect(self.page.locator("#error")).to_contain_text("forward", timeout=1200)
        self.private_scan()
        self.finish(2)

    def test_cancel_turn(self):
        self.capture({"required_pose": "right"})
        self.page.click("#cancel")
        self.page.wait_for_url("**/amount.html")
        self.assertEqual(self.calls, ["session", "identify", "cancel"])
        self.assertFalse(self.page.evaluate("sessionStorage.getItem('sfg_payment_session')"))
        self.private_scan()

    def test_liveness_rejected(self):
        self.capture({"error": "liveness_rejected"}, 403)
        self.page.wait_for_url("**/amount.html")
        self.private_scan()
        self.assertFalse(self.page.evaluate("sessionStorage.getItem('sfg_payment_session')"))
