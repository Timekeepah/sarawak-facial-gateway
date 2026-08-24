export function configuredKioskId(url = window.location.href): string {
  const kioskId = new URL(url).searchParams.get("kiosk_id")?.trim();
  if (!kioskId) throw new Error("This kiosk has not been linked to the shared kiosk registry.");
  return kioskId;
}

export type StartedSession = {
  session_id: string;
  correlation_id: string;
  kiosk_id: string;
  kiosk_name: string;
  SESSION_TIMEOUT_SECONDS: number;
};

export type CaptureResult = {
  session_id: string;
  correlation_id: string;
  capture_status: string;
  liveness_status?: string;
  match_status?: string;
};

export type DecisionResult = {
  pin_status: string;
  authorization_status: string;
  service_access_status: string;
  kiosk_name?: string;
  verification_completed_at?: string;
  audit_event_id?: string;
};

async function request<T>(path: string, init: RequestInit): Promise<T> {
  const response = await fetch(path, { ...init, cache: "no-store" });
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    const error = new Error(body.message || "The kiosk could not complete this step.") as Error & { code?: string };
    error.code = body.error;
    throw error;
  }
  return response.status === 204 ? (undefined as T) : response.json();
}

export const kioskApi = {
  start: (kioskId: string) => request<StartedSession>("/api/kiosk/sessions", {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ kiosk_id: kioskId })
  }),
  capture: (sessionId: string, frame: Blob) => request<CaptureResult>(`/api/kiosk/sessions/${encodeURIComponent(sessionId)}/capture`, {
    method: "POST", headers: { "Content-Type": "image/jpeg" }, body: frame
  }),
  pin: (sessionId: string, pin: string) => request<DecisionResult>(`/api/kiosk/sessions/${encodeURIComponent(sessionId)}/pin`, {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ pin })
  }),
  cancel: (sessionId: string) => request<void>(`/api/kiosk/sessions/${encodeURIComponent(sessionId)}/cancel`, { method: "POST" })
};
