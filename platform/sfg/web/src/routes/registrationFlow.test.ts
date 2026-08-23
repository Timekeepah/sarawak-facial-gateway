import { describe, expect, it } from "vitest";
import { faceCapturePassed, normalizeIcForConfirmation, validateSixDigitPin } from "./registrationFlow";

describe("proposal-aligned registration flow", () => {
  it("advances only for a live frozen-core capture with an active template", () => {
    expect(faceCapturePassed({ capture_status: "CAPTURE_READY", liveness_status: "PAD_LIVE", template_status: "TEMPLATE_ACTIVE" })).toBe(true);
    expect(faceCapturePassed({ capture_status: "CAPTURE_READY", liveness_status: "PAD_UNCERTAIN" })).toBe(false);
    expect(faceCapturePassed({ capture_status: "MULTIPLE_FACES" })).toBe(false);
  });

  it("keeps IC assistance separate from the opaque citizen id", () => {
    expect(normalizeIcForConfirmation("900101-01-1234")).toBe("900101011234");
    expect(() => normalizeIcForConfirmation("citizen-uuid")).toThrow("Enter a valid 12-digit IC number.");
  });

  it("accepts exactly six PIN digits", () => {
    expect(validateSixDigitPin("826419", "826419")).toBe("826419");
    expect(() => validateSixDigitPin("12345", "12345")).toThrow("Enter a six-digit PIN.");
    expect(() => validateSixDigitPin("826419", "826418")).toThrow("The PIN confirmation does not match.");
  });
});
