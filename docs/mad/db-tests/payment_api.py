"""Optional offline wire test. Only the identification result is scripted."""
import os
import subprocess
import time
from pathlib import Path

import httpx
from api.services.supabase_kiosk import SupabaseKioskClient
from api.tests.test_real_kiosk_payment import (
    PIN, confirm_identity, identify, open_session, real_kiosk, submit_pin,
)


class LocalRPC:
    """Adapt the Supabase gateway prefix to a private PostgREST socket."""
    def __init__(self, client):
        self.client = client

    def post(self, url, *, json, **kwargs):
        return self.client.post("/rpc/" + url.rsplit("/", 1)[1], json=json)


def test_charge_and_inactive_kiosk(real_kiosk):
    work = Path(os.environ["PGHOST"])
    socket = work / "postgrest.sock"
    config = work / "postgrest.conf"
    config.write_text(
        f'db-uri = "postgresql://rest_qa@/wire?host={work}&port=5544"\n'
        'db-anon-role = "service_role"\n'
        f'server-unix-socket = "{socket}"\n'
        'server-unix-socket-mode = "600"\n'
    )
    server = subprocess.Popen(["postgrest", str(config)])
    try:
        with httpx.Client(transport=httpx.HTTPTransport(uds=str(socket)),
                          base_url="http://localhost") as local:
            for _ in range(100):
                if server.poll() is not None:
                    raise RuntimeError("PostgREST failed to start")
                if socket.exists() and local.get("/").status_code == 200:
                    break
                time.sleep(0.05)
            else:
                raise RuntimeError("PostgREST was not ready")
            env = real_kiosk
            env["client"].app.state.supabase_kiosk = SupabaseKioskClient(
                supabase_url="https://example.test", backend_secret="fixture", client=LocalRPC(local)
            )
            for active, expected in [(False, 409), (True, 200)]:
                subprocess.run(["psql", "-Xq", "-v", "ON_ERROR_STOP=1", "wire", "-c",
                                f"update kiosks set is_active={active}"], check=True)
                session = open_session(env, "12.50")
                assert identify(env, session).status_code == 200
                assert confirm_identity(env, session, True).status_code == 200
                response = submit_pin(env, session, PIN)
                assert response.status_code == expected, response.text
                receipt = response.json()
                if not active:
                    assert receipt["error"] == "kiosk_unavailable"
                else:
                    assert receipt["amount"] == "12.50"
                    assert receipt["balance_after"] == "7.50"
                    assert submit_pin(env, session, PIN).json() == receipt
    finally:
        server.terminate()
        server.wait(timeout=10)
