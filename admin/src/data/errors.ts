export const denied = "This account is not an admin.";
export const offline = "No connection. Check your network and try again.";
export const expired = "Your session has expired. Sign in again.";

export class AdminError extends Error {}
export const errorText = (reason: unknown, fallback: string) =>
  reason instanceof AdminError ? reason.message : fallback;
