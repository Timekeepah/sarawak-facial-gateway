export type Screen = "welcome" | "camera" | "processing" | "retry" | "pin" | "denied" | "success" | "timeout";

export type KioskState = {
  screen: Screen;
  sessionId?: string;
  correlationId?: string;
  timeoutSeconds?: number;
  message?: string;
  kioskName?: string;
  completedAt?: string;
  warning?: boolean;
};

export type KioskEvent =
  | { type: "SESSION_STARTED"; sessionId: string; correlationId: string; timeoutSeconds: number; kioskName: string }
  | { type: "PROCESS" }
  | { type: "MATCH_CONFIRMED" }
  | { type: "RETRY"; message: string }
  | { type: "PIN_REJECTED"; message: string }
  | { type: "DENIED"; message: string }
  | { type: "GRANTED"; kioskName: string; completedAt: string }
  | { type: "WARN" }
  | { type: "TIMEOUT" }
  | { type: "RESET" };

export const initialState: KioskState = { screen: "welcome" };

export function kioskReducer(state: KioskState, event: KioskEvent): KioskState {
  switch (event.type) {
    case "SESSION_STARTED":
      return { screen: "camera", sessionId: event.sessionId, correlationId: event.correlationId, timeoutSeconds: event.timeoutSeconds, kioskName: event.kioskName };
    case "PROCESS":
      return { ...state, screen: "processing", message: undefined };
    case "MATCH_CONFIRMED":
      return { ...state, screen: "pin", message: undefined };
    case "RETRY":
      return { ...state, screen: "retry", message: event.message };
    case "PIN_REJECTED":
      return { ...state, screen: "pin", message: event.message };
    case "DENIED":
      return { ...state, screen: "denied", message: event.message, sessionId: undefined, correlationId: undefined };
    case "GRANTED":
      return { screen: "success", kioskName: event.kioskName, completedAt: event.completedAt };
    case "WARN":
      return { ...state, warning: true };
    case "TIMEOUT":
      return { screen: "timeout" };
    case "RESET":
      return initialState;
  }
}

const INTERNAL_CAPTURE_CODES: Record<string, string> = {
  camera_not_ready: "The camera is still starting. Wait a moment, then capture again.",
  camera_unavailable: "This browser cannot open a camera. Please ask for assistance.",
  capture_unavailable: "The camera image could not be captured. Please try again."
};

/** Never show an internal code to a citizen; map it to plain language first. */
export function safeCaptureError(error: unknown): string {
  if (!(error instanceof Error) || !error.message) return "Please try again.";
  return INTERNAL_CAPTURE_CODES[error.message] ?? error.message;
}

export function captureMessage(payload: { capture_status: string; liveness_status?: string; match_status?: string }): string {
  if (payload.capture_status === "NO_FACE") return "We could not see a face. Move into the guide and try again.";
  if (payload.capture_status === "MULTIPLE_FACES") return "Only one person can use the kiosk at a time.";
  if (payload.capture_status === "CAMERA_ERROR") return "The camera is unavailable. Please ask for assistance.";
  if (payload.capture_status !== "CAPTURE_READY") return "Hold still, keep your face visible, and try again.";
  if (payload.liveness_status && payload.liveness_status !== "PAD_LIVE") return "We could not confirm a live capture. Please try again.";
  if (payload.match_status === "NO_MATCH" || payload.match_status === "AMBIGUOUS_MATCH") return "We could not verify you. Try once more or ask for assistance.";
  return "Verification is temporarily unavailable. Please try again or ask for assistance.";
}
