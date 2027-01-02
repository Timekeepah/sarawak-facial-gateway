import type { KioskInput } from "./data/types";

export function validate(input: KioskInput) {
  for (const value of [input.name, input.merchant]) {
    if (!value.trim() || value.length > 80)
      return "Enter a kiosk name and merchant of up to 80 characters each.";
  }
  if (input.location.length > 160) return "Enter a location of up to 160 characters.";
  if (!Number.isFinite(input.latitude) || Math.abs(input.latitude) > 90)
    return "Latitude must be between −90 and 90.";
  if (!Number.isFinite(input.longitude) || Math.abs(input.longitude) > 180)
    return "Longitude must be between −180 and 180.";
}
