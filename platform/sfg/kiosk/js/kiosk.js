const API_BASE_URL = "http://localhost:8000";
const KIOSK_ID = "SFG-KIOSK-001";
const page = document.body.dataset.page;

const showError = (message) => {
  const target = document.getElementById("error");
  if (!target) return;
  target.textContent = message;
  target.hidden = false;
};

const kioskKey = () => sessionStorage.getItem("sfg_kiosk_key") || "";
const payment = () => JSON.parse(sessionStorage.getItem("sfg_payment_session") || "null");
const setPayment = (value) => sessionStorage.setItem("sfg_payment_session", JSON.stringify(value));
const clearPayment = () => {
  sessionStorage.removeItem("sfg_payment_session");
  sessionStorage.removeItem("sfg_identification");
  sessionStorage.removeItem("sfg_receipt");
};

async function api(path, options = {}) {
  const headers = new Headers(options.headers || {});
  headers.set("X-Kiosk-Key", kioskKey());
  if (options.body && !(options.body instanceof FormData)) headers.set("Content-Type", "application/json");
  const response = await fetch(`${API_BASE_URL}${path}`, { ...options, headers });
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    const error = new Error(body.message || "The kiosk service could not complete the request.");
    error.code = body.error;
    throw error;
  }
  return response.status === 204 ? null : response.json();
}

function requireSetup() {
  if (!kioskKey()) {
    window.location.replace("index.html");
    return false;
  }
  return true;
}

if (page === "setup") {
  clearPayment();
  document.getElementById("setup-form").addEventListener("submit", (event) => {
    event.preventDefault();
    const value = document.getElementById("kiosk-key").value;
    if (!value) return showError("Load the local development kiosk key first.");
    sessionStorage.setItem("sfg_kiosk_key", value);
    document.getElementById("kiosk-key").value = "";
    window.location.assign("amount.html");
  });
}

if (page === "amount" && requireSetup()) {
  clearPayment();
  if (location.hash === "#restart") {
    showError("We couldn’t verify your face. Please start a new payment.");
    history.replaceState(null, "", location.pathname);
  }
  document.getElementById("amount-form").addEventListener("submit", async (event) => {
    event.preventDefault();
    const amount = Number(document.getElementById("amount").value);
    if (!Number.isFinite(amount) || amount <= 0) return showError("Enter an amount greater than zero.");
    try {
      const result = await api("/pay/session", { method: "POST", body: JSON.stringify({ kiosk_id: KIOSK_ID, amount }) });
      setPayment(result);
      window.location.assign("scan.html");
    } catch (error) { showError(error.message); }
  });
}

if (page === "scan" && requireSetup()) {
  const current = payment();
  if (current) startScan(current);
  else location.replace("amount.html");
}

function startScan(current) {
  sessionStorage.removeItem("sfg_identification");
  const video = document.getElementById("camera");
  const captureButton = document.getElementById("capture");
  let stream;
  let ended = false;

  function stopCamera() {
    ended = true;
    captureButton.disabled = true;
    stream?.getTracks().forEach((track) => track.stop());
    video.srcObject = null;
  }

  function restart() {
    stopCamera();
    clearPayment();
    location.replace("amount.html#restart");
  }

  function promptTurn(pose) {
    document.getElementById("arrow").textContent = pose === "left" ? "←" : "→";
    document.getElementById("direction").textContent = "Turn " + pose;
    document.getElementById("instruction").textContent =
      `Turn your head slightly to the ${pose}, then hold still.`;
    captureButton.textContent = "Capture head turn";
  }

  if (current.required_pose) promptTurn(current.required_pose);
  navigator.mediaDevices?.getUserMedia({ video: { facingMode: "user" }, audio: false }).then((active) => {
    if (ended) return active.getTracks().forEach((track) => track.stop());
    stream = active;
    video.srcObject = active;
  }).catch(() => showError("Camera permission is required. Check browser settings and try again."));

  captureButton.addEventListener("click", async () => {
    if (!stream || !video.videoWidth) return showError("Wait for the camera preview before capturing.");
    captureButton.disabled = true;
    document.getElementById("error").hidden = true;
    const canvas = document.createElement("canvas");
    const scale = Math.min(1, 960 / Math.max(video.videoWidth, video.videoHeight));
    canvas.width = Math.max(1, Math.round(video.videoWidth * scale));
    canvas.height = Math.max(1, Math.round(video.videoHeight * scale));
    canvas.getContext("2d").drawImage(video, 0, 0, canvas.width, canvas.height);
    const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/jpeg", 0.86));
    canvas.width = 1; canvas.height = 1;
    if (ended) return;
    if (!blob) { captureButton.disabled = false; return showError("The camera frame could not be prepared."); }
    const form = new FormData();
    form.set("session_id", current.session_id); form.set("nonce", current.nonce); form.set("frame", blob, "capture.jpg");
    try {
      const result = await api("/pay/identify", { method: "POST", body: form });
      if (ended) return;
      // A challenge contains no capture or identity fields. Capture another
      // frame on the next tap without changing the session or nonce.
      if ("required_pose" in result) {
        const pose = result.required_pose;
        if (pose !== "left" && pose !== "right") return restart();
        current.required_pose = pose;
        setPayment(current);
        promptTurn(pose);
        return;
      }
      if (result.capture_status !== "CAPTURE_READY") {
        return showError(result.capture_status === "NO_FACE"
          ? "No face was detected. Keep one face inside the oval and try again."
          : "Keep just one face inside the oval and try again.");
      }
      if (result.liveness_status !== "PAD_LIVE" || result.match_status !== "MATCH_CONFIRMED" ||
          result.identity_confirmation_status !== "IDENTITY_CONFIRMATION_REQUIRED") return restart();

      stopCamera();
      sessionStorage.setItem("sfg_identification", JSON.stringify({ ...result, session_id: current.session_id }));
      location.replace("confirm.html");
    } catch (error) {
      if (ended) return;
      if (error.code === "pose_mismatch") {
        return showError(current.required_pose
          ? `Turn slightly to your ${current.required_pose} and try again.`
          : "Face forward and try again.");
      }
      if (["identity_not_confirmed", "liveness_rejected", "identify_limit_reached",
           "session_expired", "session_not_found"].includes(error.code)) return restart();
      stopCamera();
      showError(error.message);
    } finally {
      if (!ended) captureButton.disabled = false;
    }
  });
  const cancel = async () => {
    stopCamera();
    try { await api("/pay/cancel", { method: "POST", body: JSON.stringify({ session_id: current.session_id }) }); } catch { /* best-effort reset */ }
    clearPayment(); window.location.assign("amount.html");
  };
  document.getElementById("cancel").addEventListener("click", cancel);
  window.addEventListener("pagehide", stopCamera, { once: true });
  window.addEventListener("pageshow", (event) => {
    if (!event.persisted) return;
    clearPayment();
    location.replace("amount.html");
  });
}

if (page === "confirm" && requireSetup()) {
  const current = payment();
  const identity = JSON.parse(sessionStorage.getItem("sfg_identification") || "null");
  if (current && identity?.session_id === current.session_id &&
      identity.identity_confirmation_status === "IDENTITY_CONFIRMATION_REQUIRED") {
    showConfirmation(current, identity);
  } else {
    location.replace("amount.html");
  }
}

function showConfirmation(current, identity) {
  // Back navigation must not reveal a previous customer's details or PIN.
  window.addEventListener("pagehide", () => {
    document.body.hidden = true;
    document.getElementById("pin").value = "";
    sessionStorage.removeItem("sfg_identification");
  }, { once: true });
  window.addEventListener("pageshow", (event) => {
    if (event.persisted) location.replace("amount.html");
  });
  document.body.hidden = false;
  document.getElementById("identity").textContent = identity?.citizen_display_name || "Matched customer";
  document.getElementById("masked-ic").textContent = identity?.masked_ic || "Masked identity";
  document.getElementById("confirm-amount").value = `MYR ${identity?.amount || "0.00"}`;
  const prompt = document.getElementById("identity-prompt");
  const form = document.getElementById("confirm-form");
  const yesButton = document.getElementById("confirm-yes");
  const noButton = document.getElementById("confirm-no");
  const confirmProposedIdentity = async (confirmed) => {
    yesButton.disabled = true; noButton.disabled = true;
    try {
      const result = await api("/pay/identity/confirm", {
        method: "POST",
        body: JSON.stringify({ session_id: current.session_id, nonce: current.nonce, confirmed }),
      });
      if (confirmed && result.identity_confirmation_status === "IDENTITY_CONFIRMED") {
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
  document.getElementById("reference").textContent = receipt?.reference || "—";
  document.getElementById("receipt-amount").textContent = `MYR ${receipt?.amount || "0.00"}`;
  document.getElementById("merchant").textContent = receipt?.merchant_name || "—";
  document.getElementById("completed").textContent = receipt?.verification_completed_at ? new Date(receipt.verification_completed_at).toLocaleString("en-MY", { dateStyle: "medium", timeStyle: "short" }) : "—";
  document.getElementById("balance").textContent = `MYR ${receipt?.balance_after || "0.00"}`;
  sessionStorage.removeItem("sfg_receipt");
}
