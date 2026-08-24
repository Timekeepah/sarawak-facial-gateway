import { FormEvent, useEffect, useReducer, useRef, useState } from "react";
import { configuredKioskId, kioskApi } from "./api";
import { attachStream, captureFrame, isStreamLive, openCamera, stopCamera } from "./camera";
import { captureMessage, initialState, kioskReducer, safeCaptureError } from "./kioskMachine";
import "./styles.css";

export default function App() {
  const [state, dispatch] = useReducer(kioskReducer, initialState);
  const [helpOpen, setHelpOpen] = useState(false);
  const [pin, setPin] = useState("");
  const videoRef = useRef<HTMLVideoElement>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const cameraRequestRef = useRef(0);
  const headingRef = useRef<HTMLHeadingElement>(null);
  const dialogRef = useRef<HTMLDivElement>(null);
  const helpTriggerRef = useRef<HTMLButtonElement>(null);

  useEffect(() => { headingRef.current?.focus(); }, [state.screen, helpOpen]);
  useEffect(() => () => {
    cameraRequestRef.current += 1;
    stopCamera(streamRef.current, videoRef.current);
  }, []);

  useEffect(() => {
    if (!helpOpen) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") {
        setHelpOpen(false);
        window.setTimeout(() => helpTriggerRef.current?.focus());
        return;
      }
      if (event.key !== "Tab" || !dialogRef.current) return;
      const controls = [...dialogRef.current.querySelectorAll<HTMLElement>("button, [href], input, select, textarea, [tabindex]:not([tabindex='-1'])")];
      if (!controls.length) return;
      const first = controls[0];
      const last = controls[controls.length - 1];
      if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last.focus(); }
      else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first.focus(); }
    };
    document.addEventListener("keydown", onKeyDown);
    return () => document.removeEventListener("keydown", onKeyDown);
  }, [helpOpen]);

  useEffect(() => {
    if (!state.timeoutSeconds || !state.sessionId) return;
    const warning = window.setTimeout(() => dispatch({ type: "WARN" }), Math.max(1, state.timeoutSeconds * 0.8) * 1000);
    const expiry = window.setTimeout(() => {
      cameraRequestRef.current += 1;
      stopCamera(streamRef.current, videoRef.current);
      void kioskApi.cancel(state.sessionId!).catch(() => undefined);
      setPin("");
      dispatch({ type: "TIMEOUT" });
    }, state.timeoutSeconds * 1000);
    return () => { window.clearTimeout(warning); window.clearTimeout(expiry); };
  }, [state.sessionId, state.timeoutSeconds]);

  useEffect(() => {
    if (state.screen !== "success") return;
    const reset = window.setTimeout(() => dispatch({ type: "RESET" }), 15_000);
    return () => window.clearTimeout(reset);
  }, [state.screen]);

  // The video element unmounts on the processing screen, so every return to a camera
  // screen must re-bind the live stream before the next capture can read its frames.
  useEffect(() => {
    if (state.screen !== "camera" && state.screen !== "retry") return;
    const video = videoRef.current;
    if (!video) return;
    let active = true;
    if (isStreamLive(streamRef.current)) {
      if (video.srcObject !== streamRef.current) {
        void attachStream(video, streamRef.current!).catch(() => {
          if (active) dispatch({ type: "RETRY", message: "The camera stopped. Cancel and start again, or ask for assistance." });
        });
      }
      return () => { active = false; };
    }
    const cameraRequest = ++cameraRequestRef.current;
    void openCamera(video).then((opened) => {
      if (!active || cameraRequest !== cameraRequestRef.current) { stopCamera(opened, video); return; }
      streamRef.current = opened;
    }).catch(() => {
      if (!active || cameraRequest !== cameraRequestRef.current) return;
      dispatch({ type: "RETRY", message: "Camera permission is required. Check browser settings or ask for assistance." });
    });
    return () => { active = false; };
  }, [state.screen]);

  async function start() {
    try {
      const session = await kioskApi.start(configuredKioskId());
      dispatch({ type: "SESSION_STARTED", sessionId: session.session_id, correlationId: session.correlation_id, timeoutSeconds: session.SESSION_TIMEOUT_SECONDS, kioskName: session.kiosk_name });
    } catch (error) {
      dispatch({ type: "DENIED", message: error instanceof Error ? error.message : "The kiosk is unavailable." });
    }
  }

  async function capture() {
    if (!state.sessionId || !videoRef.current) return;
    dispatch({ type: "PROCESS" });
    try {
      const frame = await captureFrame(videoRef.current);
      const result = await kioskApi.capture(state.sessionId, frame);
      if (result.match_status === "MATCH_CONFIRMED") {
        cameraRequestRef.current += 1;
        stopCamera(streamRef.current, videoRef.current);
        streamRef.current = null;
        dispatch({ type: "MATCH_CONFIRMED" });
      } else dispatch({ type: "RETRY", message: captureMessage(result) });
    } catch (error) {
      dispatch({ type: "RETRY", message: safeCaptureError(error) });
    }
  }

  async function submitPin(event: FormEvent) {
    event.preventDefault();
    if (!state.sessionId || !pin) return;
    const submittedPin = pin;
    setPin("");
    try {
      const result = await kioskApi.pin(state.sessionId, submittedPin);
      if (result.authorization_status === "AUTHORIZATION_GRANTED" && result.service_access_status === "SERVICE_ACCESS_GRANTED") {
        dispatch({ type: "GRANTED", kioskName: result.kiosk_name || state.kioskName || "SFG Kiosk", completedAt: result.verification_completed_at || "" });
      } else if (result.pin_status === "PIN_REJECTED") {
        dispatch({ type: "PIN_REJECTED", message: "That PIN was not accepted. Please try again." });
      } else {
        await kioskApi.cancel(state.sessionId).catch(() => undefined);
        dispatch({ type: "DENIED", message: "Access was not granted. Please ask for assistance." });
      }
    } catch (error) {
      await kioskApi.cancel(state.sessionId).catch(() => undefined);
      dispatch({ type: "DENIED", message: error instanceof Error ? error.message : "Access was not granted." });
    }
  }

  async function reset() {
    cameraRequestRef.current += 1;
    stopCamera(streamRef.current, videoRef.current);
    streamRef.current = null;
    setPin("");
    if (state.sessionId) await kioskApi.cancel(state.sessionId).catch(() => undefined);
    dispatch({ type: "RESET" });
  }

  return (
    <main className="kiosk-shell">
      <header className="brand"><span aria-hidden="true">◉</span> Sarawak Facial Gateway</header>
      {state.warning && <div className="timeout-warning" role="status">This session will time out soon.</div>}
      <section className="screen" aria-live="polite">
        {state.screen === "welcome" && <>
          <p className="eyebrow">Accessible public service verification</p>
          <h1 ref={headingRef} tabIndex={-1}>Welcome</h1>
          <p>Verify with a live face check and your personal PIN. Your face alone never grants access.</p>
          <button className="primary" onClick={start}>Start verification</button>
        </>}
        {(state.screen === "camera" || state.screen === "retry") && <>
          <h1 ref={headingRef} tabIndex={-1}>Position your face</h1>
          <p>{state.message || "Keep one face inside the guide, look toward the camera, then capture."}</p>
          <div className="camera-frame"><video ref={videoRef} autoPlay playsInline muted aria-label="Live camera preview" /><div className="face-guide" aria-hidden="true" /></div>
          <button className="primary" onClick={capture}>Capture</button>
        </>}
        {state.screen === "processing" && <>
          <h1 ref={headingRef} tabIndex={-1}>Checking your capture</h1><p>Please wait. Do not close this page.</p><div className="spinner" aria-hidden="true" />
        </>}
        {state.screen === "pin" && <form onSubmit={submitPin}>
          <h1 ref={headingRef} tabIndex={-1}>Enter your PIN</h1>
          <p>A correct PIN is required after the face match.</p>
          {state.message && <p className="error" role="alert">{state.message}</p>}
          <label htmlFor="pin">Personal PIN</label>
          <input id="pin" type="password" inputMode="numeric" autoComplete="off" value={pin} onChange={(event) => setPin(event.target.value)} maxLength={128} required autoFocus />
          <button className="primary" type="submit">Continue</button>
        </form>}
        {state.screen === "denied" && <>
          <h1 ref={headingRef} tabIndex={-1}>Access not granted</h1><p>{state.message}</p><button className="primary" onClick={reset}>Return to start</button>
        </>}
        {state.screen === "success" && <>
          <div className="success-icon" aria-hidden="true">✓</div><h1 ref={headingRef} tabIndex={-1}>Access granted</h1>
          <p>Your simulated public-service access is ready.</p><p>{state.kioskName}</p>
          {state.completedAt && <time dateTime={state.completedAt}>{new Date(state.completedAt).toLocaleString("en-MY")}</time>}
          <button className="primary" onClick={reset}>Finish</button>
        </>}
        {state.screen === "timeout" && <>
          <h1 ref={headingRef} tabIndex={-1}>Session timed out</h1><p>Your information has been cleared.</p><button className="primary" onClick={reset}>Start again</button>
        </>}
        {state.screen !== "welcome" && state.screen !== "success" && state.screen !== "timeout" && <button className="secondary" onClick={reset}>Cancel</button>}
        <button ref={helpTriggerRef} className="help" onClick={() => setHelpOpen(true)}>Help</button>
      </section>
      <footer>Need another option? Ask a counter officer for assisted service.</footer>
      {helpOpen && <div className="dialog-backdrop" role="presentation"><div ref={dialogRef} className="dialog" role="dialog" aria-modal="true" aria-labelledby="help-title">
        <h2 id="help-title" ref={headingRef} tabIndex={-1}>Help</h2>
        <p>Use the kiosk one person at a time. Keep your face visible and enter your own PIN only when asked.</p>
        <p>You may stop and request assisted service at any time.</p>
        <button className="primary" onClick={() => { setHelpOpen(false); window.setTimeout(() => helpTriggerRef.current?.focus()); }} autoFocus>Close help</button>
      </div></div>}
    </main>
  );
}
