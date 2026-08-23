import { supabase, supabasePublishableKey } from "./supabase";
import type { FaceCaptureResult } from "../routes/registrationFlow";

interface OCRCandidates {
  full_name: string | null;
  ic: string | null;
  requires_confirmation: true;
}

async function request<T>(path: string, init: RequestInit = {}): Promise<T> {
  const { data } = await supabase.auth.getSession();
  const token = data.session?.access_token;
  if (!token || !supabasePublishableKey) throw new Error("Your session has expired. Sign in again.");
  const headers = new Headers(init.headers);
  headers.set("Authorization", `Bearer ${token}`);
  headers.set("apikey", supabasePublishableKey);
  if (init.body && !(init.body instanceof Blob)) headers.set("Content-Type", "application/json");
  const response = await fetch(path, { ...init, headers, cache: "no-store" });
  if (!response.ok) {
    const body = await response.json().catch(() => ({})) as { message?: string };
    throw new Error(body.message || "Registration could not complete this step.");
  }
  return response.status === 204 ? undefined as T : response.json() as Promise<T>;
}

export const registrationApi = {
  confirmDetails(fullName: string, ic: string) {
    return request<void>("/api/registration/details", { method: "POST", body: JSON.stringify({ full_name: fullName, ic }) });
  },
  consent() {
    return request<{ consent_status: string; enrolment_status: string }>("/api/registration/consent", { method: "POST" });
  },
  scanIc(image: Blob) {
    return request<OCRCandidates>("/api/registration/ocr/ic", { method: "POST", headers: { "Content-Type": image.type }, body: image });
  },
  captureFace(image: Blob) {
    return request<FaceCaptureResult>("/api/registration/face", { method: "POST", headers: { "Content-Type": "image/jpeg" }, body: image });
  },
  setPin(pin: string) {
    return request<{ pin_status: string; enrolment_status: string }>("/api/registration/pin", { method: "POST", body: JSON.stringify({ pin }) });
  },
};
