import { useEffect, useRef, useState, type FormEvent } from "react";
import { services } from "../services";
import { registrationApi } from "../services/registration";
import { faceCapturePassed, normalizeIcForConfirmation, validateSixDigitPin } from "./registrationFlow";

const stepLabels = ["Account", "Consent & IC", "Live face", "PIN", "Complete"];

function stopStream(stream: MediaStream | null, video: HTMLVideoElement | null): void {
  stream?.getTracks().forEach((track) => track.stop());
  if (video) video.srcObject = null;
}

async function captureVideoFrame(video: HTMLVideoElement): Promise<Blob> {
  if (!video.videoWidth || !video.videoHeight) throw new Error("The camera is not ready yet.");
  const canvas = document.createElement("canvas");
  canvas.width = video.videoWidth;
  canvas.height = video.videoHeight;
  const context = canvas.getContext("2d", { alpha: false });
  if (!context) throw new Error("The camera frame could not be captured.");
  context.drawImage(video, 0, 0);
  const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, "image/jpeg", 0.86));
  context.clearRect(0, 0, canvas.width, canvas.height);
  canvas.width = 1;
  canvas.height = 1;
  if (!blob) throw new Error("The camera frame could not be captured.");
  return blob;
}

export function Register() {
  const [step, setStep] = useState(1);
  const [details, setDetails] = useState({ full_name: "", email: "", ic: "", password: "", password_confirm: "" });
  const [pin, setPin] = useState("");
  const [pinConfirm, setPinConfirm] = useState("");
  const [ocrNote, setOcrNote] = useState("Optional: scan an IC image, then confirm or correct the suggested fields.");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const videoRef = useRef<HTMLVideoElement>(null);
  const streamRef = useRef<MediaStream | null>(null);

  const execute = async (action: () => Promise<void>) => {
    setBusy(true); setError("");
    try { await action(); }
    catch (reason) { setError(reason instanceof Error ? reason.message : "Unable to continue."); }
    finally { setBusy(false); }
  };

  useEffect(() => {
    if (step !== 3) return;
    let active = true;
    if (!navigator.mediaDevices?.getUserMedia) {
      setError("This browser cannot open a camera. Please ask for assisted service.");
      return;
    }
    void navigator.mediaDevices.getUserMedia({
      video: { facingMode: "user", width: { ideal: 1280 }, height: { ideal: 720 } }, audio: false,
    }).then(async (stream) => {
      if (!active || !videoRef.current) { stopStream(stream, null); return; }
      streamRef.current = stream;
      videoRef.current.srcObject = stream;
      await videoRef.current.play();
    }).catch(() => { if (active) setError("Camera permission is required. Check browser settings or ask for assisted service."); });
    return () => { active = false; stopStream(streamRef.current, videoRef.current); streamRef.current = null; };
  }, [step]);

  useEffect(() => () => stopStream(streamRef.current, videoRef.current), []);

  const account = (event: FormEvent) => {
    event.preventDefault();
    void execute(async () => {
      normalizeIcForConfirmation(details.ic);
      if (details.password !== details.password_confirm) throw new Error("The password confirmation does not match.");
      await services.auth.register(details);
      setStep(2);
    });
  };

  const scanIc = (file: File | undefined) => {
    if (!file) return;
    void execute(async () => {
      if (!["image/jpeg", "image/png"].includes(file.type)) throw new Error("Use a JPEG or PNG identity-document image.");
      const result = await registrationApi.scanIc(file);
      setDetails((current) => ({ ...current, full_name: result.full_name || current.full_name, ic: result.ic || current.ic }));
      setOcrNote("PaddleOCR suggestions are ready. Check every field and correct anything wrong before continuing.");
    });
  };

  const confirmConsent = () => void execute(async () => {
    const ic = normalizeIcForConfirmation(details.ic);
    await registrationApi.confirmDetails(details.full_name, ic);
    await registrationApi.consent();
    setStep(3);
  });

  const captureFace = () => void execute(async () => {
    if (!videoRef.current) throw new Error("The camera is not ready.");
    const frame = await captureVideoFrame(videoRef.current);
    const result = await registrationApi.captureFace(frame);
    if (!faceCapturePassed(result)) {
      throw new Error(result.capture_status === "MULTIPLE_FACES"
        ? "Only one person may be in the camera view."
        : "The live face check did not pass. Reposition and try again.");
    }
    stopStream(streamRef.current, videoRef.current);
    streamRef.current = null;
    setStep(4);
  });

  const submitPin = (event: FormEvent) => {
    event.preventDefault();
    void execute(async () => {
      const approved = validateSixDigitPin(pin, pinConfirm);
      await registrationApi.setPin(approved);
      setPin(""); setPinConfirm(""); setStep(5);
    });
  };

  return <main className="auth-page register-page">
    <aside className="auth-brand-panel registration-panel">
      <div className="brand light"><span className="brand-mark white">SFG</span><span>Sarawak Facial Gateway</span></div>
      <div><p className="eyebrow light-text">Assisted enrolment</p><h2>Register once. Verify safely at the kiosk.</h2><ol className="step-list">{stepLabels.map((label, index) => <li key={label} className={step === index + 1 ? "active" : step > index + 1 ? "done" : ""}><span>{index + 1}</span>{label}</li>)}</ol></div>
      <p className="panel-note">Hackathon prototype—not a government production service. Raw face and document images are not retained.</p>
    </aside>
    <section className="auth-form-panel register-form-panel"><div className="auth-form register-form">
      <a className="back-link" href="/">← SFG home</a><p className="eyebrow">Step {step} of 5</p>
      <div className="simulation-banner">Prototype disclosure: enrolment uses real YuNet, Silent Face PAD, SFace and optional PaddleOCR assistance. It does not authenticate a government identity document.</div>
      {step === 1 && <form onSubmit={account}><h1>Create your account</h1><p className="form-intro">An authorised counter officer can help. Your IC details assist enrolment; your account uses an opaque citizen UUID internally.</p><div className="form-grid"><label className="span-2">Full legal name<input value={details.full_name} onChange={(e) => setDetails({ ...details, full_name: e.target.value })} required /></label><label>Email<input type="email" autoComplete="email" value={details.email} onChange={(e) => setDetails({ ...details, email: e.target.value })} required /></label><label>IC number<input inputMode="numeric" placeholder="000000-00-0000" value={details.ic} onChange={(e) => setDetails({ ...details, ic: e.target.value })} required /></label><label>Password<input type="password" autoComplete="new-password" value={details.password} onChange={(e) => setDetails({ ...details, password: e.target.value })} required /></label><label>Confirm password<input type="password" autoComplete="new-password" value={details.password_confirm} onChange={(e) => setDetails({ ...details, password_confirm: e.target.value })} required /></label></div><button className="button primary full" disabled={busy}>Create account</button></form>}
      {step === 2 && <section><h1>Consent and IC assistance</h1><p className="form-intro">A document scan is optional. PaddleOCR only suggests text; you or the assisting officer must confirm or correct it.</p><label>Optional IC image<input type="file" accept="image/jpeg,image/png" onChange={(event) => scanIc(event.target.files?.[0])} disabled={busy} /></label><div className="notice-card" role="status"><strong>Human confirmation required</strong><p>{ocrNote}</p></div><div className="form-grid"><label className="span-2">Confirmed full name<input value={details.full_name} onChange={(e) => setDetails({ ...details, full_name: e.target.value })} required /></label><label className="span-2">Confirmed IC number<input value={details.ic} onChange={(e) => setDetails({ ...details, ic: e.target.value })} required /></label></div><div className="notice-card"><strong>Biometric consent</strong><p>A deliberate live camera frame will create an encrypted mathematical face template. No raw face photo is stored. You may stop and request assisted service.</p></div><button className="button primary full" onClick={confirmConsent} disabled={busy}>Confirm details and consent</button></section>}
      {step === 3 && <section><h1>Live face enrolment</h1><p className="form-intro">Keep exactly one face inside the guide, look at the camera, then capture. Face liveness must pass.</p><div className="capture-panel live-capture"><video ref={videoRef} playsInline muted aria-label="Live registration camera preview" /><div className="face-guide camera-overlay" aria-hidden="true" /></div><button className="button primary full" onClick={captureFace} disabled={busy}>Capture live face</button><button className="button secondary full" onClick={() => setError("Please ask a counter officer for assisted service.")}>I need assistance</button></section>}
      {step === 4 && <form onSubmit={submitPin}><h1>Create your PIN</h1><p className="form-intro">This six-digit PIN is mandatory after a kiosk face match. Face alone never grants access.</p><label>Six-digit PIN<input className="pin-field" inputMode="numeric" type="password" autoComplete="new-password" maxLength={6} value={pin} onChange={(e) => setPin(e.target.value.replace(/\D/g, ""))} required /></label><label>Confirm PIN<input className="pin-field" inputMode="numeric" type="password" autoComplete="new-password" maxLength={6} value={pinConfirm} onChange={(e) => setPinConfirm(e.target.value.replace(/\D/g, ""))} required /></label><button className="button primary full" disabled={busy}>Finish enrolment</button></form>}
      {step === 5 && <section><h1>Registration complete</h1><div className="review-list"><div><span>Name</span><strong>{details.full_name}</strong></div><div><span>IC number</span><strong>******-**-{details.ic.replace(/\D/g, "").slice(-4)}</strong></div><div><span>Face template</span><strong>Encrypted and active</strong></div><div><span>PIN</span><strong>Created</strong></div></div><p className="form-intro">You can now verify against the same enrolled SFG population at the kiosk.</p><a className="button primary full" href="/kiosk?kiosk_id=SFG-KIOSK-001">Proceed to kiosk</a></section>}
      {error && <div className="form-error" role="alert">{error}</div>}
    </div></section>
  </main>;
}
