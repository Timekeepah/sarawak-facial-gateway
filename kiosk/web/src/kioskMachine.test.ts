import { describe, expect, it } from "vitest";
import { captureMessage, initialState, kioskReducer } from "./kioskMachine";

describe("kiosk state machine", () => {
  it("never grants access from a face match", () => {
    const camera = kioskReducer(initialState, { type: "SESSION_STARTED", sessionId: "s", correlationId: "c", timeoutSeconds: 90, kioskName: "Kiosk" });
    const pin = kioskReducer(camera, { type: "MATCH_CONFIRMED" });
    expect(pin.screen).toBe("pin");
  });

  it("clears session identifiers on denial and reset", () => {
    const camera = kioskReducer(initialState, { type: "SESSION_STARTED", sessionId: "s", correlationId: "c", timeoutSeconds: 90, kioskName: "Kiosk" });
    const denied = kioskReducer(camera, { type: "DENIED", message: "Denied" });
    expect(denied.sessionId).toBeUndefined();
    expect(kioskReducer(denied, { type: "RESET" })).toEqual(initialState);
  });

  it("maps ambiguous matching to generic safe copy", () => {
    expect(captureMessage({ capture_status: "CAPTURE_READY", liveness_status: "PAD_LIVE", match_status: "AMBIGUOUS_MATCH" }))
      .toBe("We could not verify you. Try once more or ask for assistance.");
  });
});
