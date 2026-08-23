export interface FaceCaptureResult {
  capture_status: string;
  liveness_status?: string;
  template_status?: string;
}

export function faceCapturePassed(result: FaceCaptureResult): boolean {
  return result.capture_status === "CAPTURE_READY"
    && result.liveness_status === "PAD_LIVE"
    && result.template_status === "TEMPLATE_ACTIVE";
}

export function normalizeIcForConfirmation(value: string): string {
  const normalized = value.replace(/\D/g, "");
  if (normalized.length !== 12) throw new Error("Enter a valid 12-digit IC number.");
  return normalized;
}

export function validateSixDigitPin(pin: string, confirmation: string): string {
  if (!/^\d{6}$/.test(pin)) throw new Error("Enter a six-digit PIN.");
  if (pin !== confirmation) throw new Error("The PIN confirmation does not match.");
  return pin;
}
