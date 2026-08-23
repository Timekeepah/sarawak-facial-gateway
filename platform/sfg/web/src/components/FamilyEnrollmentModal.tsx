import { type FormEvent, useEffect, useState } from "react";
import type { EnrollmentSessionDto } from "../contracts/dto";
import type { FamilyMember } from "../models/domain";
import { services } from "../services";

const REQUIRED_POSES = [
  { id: "front", label: "Front" },
  { id: "right", label: "Turn right" },
  { id: "left", label: "Turn left" },
] as const;

interface FamilyEnrollmentModalProps {
  member: FamilyMember;
  onClose: () => void;
  onComplete: () => Promise<void>;
}

export function FamilyEnrollmentModal({ member, onClose, onComplete }: FamilyEnrollmentModalProps) {
  const [consent, setConsent] = useState(false);
  const [session, setSession] = useState<EnrollmentSessionDto | null>(null);
  const [positions, setPositions] = useState<string[]>([]);
  const [completed, setCompleted] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  useEffect(() => {
    const previousOverflow = document.body.style.overflow;
    const closeOnEscape = (event: KeyboardEvent) => {
      if (event.key === "Escape" && !busy) onClose();
    };
    document.body.style.overflow = "hidden";
    window.addEventListener("keydown", closeOnEscape);
    return () => {
      document.body.style.overflow = previousOverflow;
      window.removeEventListener("keydown", closeOnEscape);
    };
  }, [busy, onClose]);

  const start = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!consent) return;
    setBusy(true);
    setError("");
    try {
      setSession(await services.family.startEnrollment(member.id));
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : "Unable to start face enrolment.");
    } finally {
      setBusy(false);
    }
  };

  const capture = async (pose: string) => {
    if (!session) return;
    setBusy(true);
    setError("");
    try {
      const result = await services.family.capturePosition(member.id, session, pose);
      if (result.capture_status !== "CAPTURE_READY" || result.liveness_status !== "PAD_LIVE") {
        throw new Error("The development capture did not pass. Try again.");
      }
      setPositions(result.positions_complete);
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : "Unable to capture this position.");
    } finally {
      setBusy(false);
    }
  };

  const finish = async () => {
    if (!session || positions.length < REQUIRED_POSES.length) return;
    setBusy(true);
    setError("");
    try {
      await services.family.completeEnrollment(member.id, session.session_id);
      await onComplete();
      setCompleted(true);
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : "Unable to complete face enrolment.");
    } finally {
      setBusy(false);
    }
  };

  return <div className="modal-backdrop" onMouseDown={(event) => { if (event.target === event.currentTarget && !busy) onClose(); }}>
    <section className="modal-card family-enrolment-modal" role="dialog" aria-modal="true" aria-labelledby="family-enrolment-title">
      <div className="topup-modal-header">
        <div>
          <p className="eyebrow">Family Member enrolment</p>
          <h2 id="family-enrolment-title">{completed ? "Face enrolment complete" : `Capture ${member.fullName}'s face`}</h2>
        </div>
        <button className="modal-close" type="button" onClick={onClose} disabled={busy} aria-label="Close face enrolment">×</button>
      </div>

      {completed ? <div className="enrolment-complete" role="status">
        <span aria-hidden="true">✓</span>
        <h3>{member.fullName} is ready</h3>
        <p>The Family Member profile is active and can now receive wallet transfers.</p>
        <button className="button primary full" type="button" onClick={onClose}>Done</button>
      </div> : !session ? <form className="enrolment-consent" onSubmit={start}>
        <div className="enrolment-step"><span>Step 2 of 2</span><strong>Face capture</strong></div>
        <p>Face enrolment is required before this Family Member can receive transfers.</p>
        <div className="notice-card">
          <strong>Development biometric simulation</strong>
          <p>This prototype records the three completed positions and enrolment status. It does not save a real face image.</p>
        </div>
        <label className="check-row">
          <input type="checkbox" checked={consent} onChange={(event) => setConsent(event.target.checked)} />
          I confirm this Family Member, or their guardian where required, has agreed to face enrolment for this prototype.
        </label>
        {error && <div className="form-error" role="alert">{error}</div>}
        <button className="button primary full" disabled={!consent || busy}>{busy ? "Starting…" : "Start face capture"}</button>
      </form> : <div className="family-capture-flow">
        <div className="enrolment-step"><span>Step 2 of 2</span><strong>{positions.length} of {REQUIRED_POSES.length} positions captured</strong></div>
        <div className="capture-panel family-capture-panel">
          <div className="face-guide" aria-hidden="true" />
          <p>Keep the face inside the guide</p>
          <small>Development simulation—no camera image is stored</small>
        </div>
        <div className="capture-actions" aria-label="Required face positions">
          {REQUIRED_POSES.map((pose) => {
            const captured = positions.includes(pose.id);
            return <button
              className={`button ${captured ? "complete" : "secondary"}`}
              type="button"
              key={pose.id}
              onClick={() => void capture(pose.id)}
              disabled={busy}
            >{captured ? `✓ ${pose.label}` : `Capture ${pose.label.toLowerCase()}`}</button>;
          })}
        </div>
        {error && <div className="form-error" role="alert">{error}</div>}
        <button className="button primary full" type="button" onClick={() => void finish()} disabled={busy || positions.length < REQUIRED_POSES.length}>
          {busy ? "Processing…" : "Complete face enrolment"}
        </button>
      </div>}
    </section>
  </div>;
}
