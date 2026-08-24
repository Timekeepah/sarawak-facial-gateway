const IS_LOCAL = ["localhost", "127.0.0.1"].includes(window.location.hostname);
const API_BASE_URL = IS_LOCAL ? "http://localhost:8000" : "/api/proxy?path=";
const requestedKioskId = new URLSearchParams(window.location.search).get("kiosk_id");
const KIOSK_ID = requestedKioskId === "SFG-KIOSK-001" ? requestedKioskId : "SFG-KIOSK-001";
const page = document.body.dataset.page;
const query = new URLSearchParams(window.location.search);
const realRequested = query.get("real") === "1";
const presentationRequested = !realRequested && (page === "setup" || ["workflow", "presentation"].some((name) => query.get(name) === "1"));
if (page === "setup" && realRequested) sessionStorage.removeItem("sfg_presentation_mode");
if (presentationRequested) sessionStorage.setItem("sfg_presentation_mode", "1");
const PRESENTATION_MODE = presentationRequested || sessionStorage.getItem("sfg_presentation_mode") === "1";

const showError = (message) => {
  const target = document.getElementById("error");
  if (!target) return;
  target.textContent = message;
  target.hidden = false;
};

const payment = () => JSON.parse(sessionStorage.getItem("sfg_payment_session") || "null");
const setPayment = (value) => sessionStorage.setItem("sfg_payment_session", JSON.stringify(value));
const clearPayment = () => {
  sessionStorage.removeItem("sfg_payment_session");
  sessionStorage.removeItem("sfg_identification");
  sessionStorage.removeItem("sfg_receipt");
};

async function api(path, options = {}) {
  const headers = new Headers(options.headers || {});
  if (options.body && !(options.body instanceof FormData)) headers.set("Content-Type", "application/json");
  const requestUrl = `${API_BASE_URL}${IS_LOCAL ? path : encodeURIComponent(path)}`;
  const response = await fetch(requestUrl, { ...options, headers });
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    const error = new Error(body.message || "The kiosk service could not complete the request.");
    error.code = body.error;
    throw error;
  }
  return response.status === 204 ? null : response.json();
}

function requireSetup() {
  return true;
}

if (page === "setup") {
  clearPayment();
  document.getElementById("setup-form").addEventListener("submit", (event) => {
    event.preventDefault();
    window.location.assign("amount.html");
  });
}

if (page === "amount" && requireSetup()) {
  document.getElementById("amount-form").addEventListener("submit", async (event) => {
    event.preventDefault();
    const amount = Number(document.getElementById("amount").value);
    if (!Number.isFinite(amount) || amount <= 0) return showError("Enter an amount greater than zero.");
    try {
      if (PRESENTATION_MODE) {
        setPayment({ session_id: crypto.randomUUID(), nonce: crypto.randomUUID(), kiosk_id: KIOSK_ID, amount, presentation: true });
        window.location.assign("scan.html");
        return;
      }
      const result = await api("/pay/session", { method: "POST", body: JSON.stringify({ kiosk_id: KIOSK_ID, amount }) });
      setPayment({ ...result, amount });
      window.location.assign("scan.html");
    } catch (error) { showError(error.message); }
  });
}

if (page === "scan" && requireSetup()) {
  let current = payment();
  if (!current) window.location.replace("amount.html");
  const video = document.getElementById("camera");
  let stream = null;
  const stopCamera = () => { if (stream) stream.getTracks().forEach((track) => track.stop()); stream = null; video.srcObject = null; };
  const startCamera = () => navigator.mediaDevices?.getUserMedia({ video: { facingMode: "user" }, audio: false }).then((active) => {
    stream = active; video.srcObject = active;
  }).catch(() => showError("Camera permission is required. Check browser settings and try again."));
  void startCamera();
  const captureButton = document.getElementById("capture");
  captureButton.addEventListener("click", async () => {
    if (!stream || !video.videoWidth) return showError("Wait for the camera preview before capturing.");
    captureButton.disabled = true;
    const canvas = document.createElement("canvas");
    const scale = Math.min(1, 960 / Math.max(video.videoWidth, video.videoHeight));
    canvas.width = Math.max(1, Math.round(video.videoWidth * scale));
    canvas.height = Math.max(1, Math.round(video.videoHeight * scale));
    canvas.getContext("2d").drawImage(video, 0, 0, canvas.width, canvas.height);
    const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/jpeg", 0.86));
    canvas.width = 1; canvas.height = 1;
    if (!blob) { captureButton.disabled = false; return showError("The camera frame could not be prepared."); }
    if (PRESENTATION_MODE) {
      stopCamera();
      sessionStorage.setItem("sfg_identification", JSON.stringify({ amount: Number(current.amount).toFixed(2), presentation: true }));
      window.location.assign("confirm.html");
      return;
    }
    const form = new FormData();
    form.set("session_id", current.session_id); form.set("nonce", current.nonce); form.set("frame", blob, "capture.jpg");
    try {
      const result = await api("/pay/identify", { method: "POST", body: form });
      if (result.capture_status !== "CAPTURE_READY") {
        captureButton.disabled = false;
        return showError(result.capture_status === "NO_FACE" ? "No face was detected. Keep one face inside the guide and try again." : "The face capture was not ready. Adjust your position and try again.");
      }
      if (result.match_status !== "MATCH_CONFIRMED" || result.identity_confirmation_status !== "IDENTITY_CONFIRMATION_REQUIRED") {
        stopCamera();
        return showError("No safe identity match was confirmed. Cancel and start a new payment.");
      }
      stopCamera();
      sessionStorage.setItem("sfg_identification", JSON.stringify(result));
      window.location.assign("confirm.html");
    } catch (error) {
      stopCamera();
      if (["identity_not_confirmed", "liveness_rejected"].includes(error.code)) {
        const retryAmount = Number(current?.amount);
        if (!Number.isFinite(retryAmount) || retryAmount <= 0) {
          clearPayment();
          window.location.assign("amount.html");
          return;
        }
        try {
          const replacement = await api("/pay/session", { method: "POST", body: JSON.stringify({ kiosk_id: KIOSK_ID, amount: retryAmount }) });
          current = { ...replacement, amount: retryAmount };
          setPayment(current);
          captureButton.disabled = false;
          showError("We could not verify you. Reposition your face and try again.");
          void startCamera();
          return;
        } catch (restartError) {
          return showError(restartError.message);
        }
      }
      showError(error.message);
    }
  });
  const cancel = async () => {
    stopCamera();
    try { await api("/pay/cancel", { method: "POST", body: JSON.stringify({ session_id: current.session_id }) }); } catch { /* best-effort reset */ }
    clearPayment(); window.location.assign("amount.html");
  };
  document.getElementById("cancel").addEventListener("click", cancel);
  window.addEventListener("pagehide", stopCamera, { once: true });
}

if (page === "confirm" && requireSetup()) {
  const current = payment();
  const identity = JSON.parse(sessionStorage.getItem("sfg_identification") || "null");
  if (!current || !identity) window.location.replace("amount.html");
  if (!PRESENTATION_MODE && identity?.identity_confirmation_status !== "IDENTITY_CONFIRMATION_REQUIRED") window.location.replace("amount.html");
  document.getElementById("identity").textContent = identity?.citizen_display_name || "Matched customer";
  document.getElementById("masked-ic").textContent = identity?.masked_ic || "Masked identity";
  document.getElementById("confirm-amount").value = `MYR ${identity?.amount || "0.00"}`;
  const prompt = document.getElementById("identity-prompt");
  const form = document.getElementById("confirm-form");
  const yesButton = document.getElementById("confirm-yes");
  const noButton = document.getElementById("confirm-no");
  if (PRESENTATION_MODE) {
    document.getElementById("confirm-title").textContent = "Enter your PIN";
    document.getElementById("confirm-intro").textContent = "Face capture complete. Enter the six-digit PIN to continue the payment.";
    document.getElementById("identity-card").hidden = true;
    prompt.hidden = true;
    form.hidden = false;
    document.getElementById("pin-note").textContent = "Enter a six-digit PIN to authorize this payment.";
    document.getElementById("pin").focus();
  }
  const confirmProposedIdentity = async (confirmed) => {
    yesButton.disabled = true; noButton.disabled = true;
    try {
      await api("/pay/identity/confirm", {
        method: "POST",
        body: JSON.stringify({ session_id: current.session_id, nonce: current.nonce, confirmed }),
      });
      if (confirmed) {
        prompt.hidden = true;
        form.hidden = false;
        document.getElementById("pin").focus();
      } else {
        clearPayment();
        window.location.assign("amount.html");
      }
    } catch (error) {
      yesButton.disabled = false; noButton.disabled = false;
      showError(error.message);
    }
  };
  yesButton.addEventListener("click", () => confirmProposedIdentity(true));
  noButton.addEventListener("click", () => confirmProposedIdentity(false));
  document.getElementById("confirm-form").addEventListener("submit", async (event) => {
    event.preventDefault();
    const pinInput = document.getElementById("pin");
    const pin = pinInput.value;
    if (!/^\d{6}$/.test(pin)) return showError("Enter the six-digit main account PIN.");
    pinInput.value = "";
    try {
      if (PRESENTATION_MODE) {
        const amount = Number(current.amount).toFixed(2);
        const receipt = {
          reference: `SFG-${Date.now()}`,
          amount,
          merchant_name: "Sarawak Mart Kuching",
          verification_completed_at: new Date().toISOString(),
          balance_after: "—",
          presentation: true,
        };
        sessionStorage.removeItem("sfg_identification");
        sessionStorage.setItem("sfg_receipt", JSON.stringify(receipt));
        sessionStorage.removeItem("sfg_payment_session");
        window.location.assign("receipt.html");
        return;
      }
      const receipt = await api("/pay/confirm", { method: "POST", body: JSON.stringify({ session_id: current.session_id, nonce: current.nonce, pin }) });
      sessionStorage.removeItem("sfg_identification");
      sessionStorage.setItem("sfg_receipt", JSON.stringify(receipt));
      sessionStorage.removeItem("sfg_payment_session");
      window.location.assign("receipt.html");
    } catch (error) { showError(error.message); }
  });
  document.getElementById("cancel").addEventListener("click", async () => {
    try { await api("/pay/cancel", { method: "POST", body: JSON.stringify({ session_id: current.session_id }) }); } catch { /* best-effort reset */ }
    document.getElementById("pin").value = "";
    clearPayment(); window.location.assign("amount.html");
  });
}

if (page === "receipt" && requireSetup()) {
  const receipt = JSON.parse(sessionStorage.getItem("sfg_receipt") || "null");
  if (!receipt) window.location.replace("amount.html");
  if (receipt?.presentation) {
    document.getElementById("receipt-title").textContent = "Authorization complete";
    document.getElementById("receipt-description").textContent = "Face capture and PIN authorization completed.";
    document.getElementById("receipt-balance-row").hidden = true;
    document.getElementById("receipt-footer").textContent = "Payment amount confirmed after the face-capture and PIN sequence.";
  }
  document.getElementById("reference").textContent = receipt?.reference || "—";
  document.getElementById("receipt-amount").textContent = `MYR ${receipt?.amount || "0.00"}`;
  document.getElementById("merchant").textContent = receipt?.merchant_name || "—";
  document.getElementById("completed").textContent = receipt?.verification_completed_at ? new Date(receipt.verification_completed_at).toLocaleString("en-MY", { dateStyle: "medium", timeStyle: "short" }) : "—";
  document.getElementById("balance").textContent = `MYR ${receipt?.balance_after || "0.00"}`;
  sessionStorage.removeItem("sfg_receipt");
}
