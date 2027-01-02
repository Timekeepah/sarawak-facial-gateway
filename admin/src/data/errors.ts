export const denied = "This account is not an admin.";
export const offline = "No connection. Check your network and try again.";
export const expired = "Your session has expired. Sign in again.";

export class AdminError extends Error {}
export const errorText = (reason: unknown, fallback: string) =>
  reason instanceof AdminError ? reason.message : fallback;

const messages = new Map([
  ["invalid_state", "Choose Active or Suspended."],
  ["profile_not_found", "This account could not be found. Refresh the user list."],
  ["profile_not_active", "Only active accounts can be suspended. Refresh the user list."],
  ["profile_not_reactivatable", "This account can’t be reactivated. Check that it is suspended and enrolment is complete."],
  ["invalid_kiosk_id", "The kiosk ID is invalid. Refresh the kiosk list."],
  ["invalid_kiosk_text", "Check the kiosk name, merchant and location."],
  ["coordinates_incomplete", "Enter both latitude and longitude."],
  ["coordinates_out_of_range", "Enter latitude from −90 to 90 and longitude from −180 to 180."],
  ["coordinates_required_for_active", "Add latitude and longitude before switching on this kiosk."],
  ["Invalid login credentials", "Check your staff login and password."],
]);

export const requestError = (code: string) =>
  new AdminError(messages.get(code) ?? "Request failed. Please try again.");
