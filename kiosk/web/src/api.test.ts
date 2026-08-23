import { describe, expect, it } from "vitest";
import { configuredKioskId } from "./api";

describe("kiosk registry binding", () => {
  it("uses an explicit canonical kiosk_id without inventing a default identity", () => {
    expect(configuredKioskId("https://sfg.example/kiosk?kiosk_id=registered-id")).toBe("registered-id");
  });

  it("fails closed while the real shared-registry identity is unresolved", () => {
    expect(() => configuredKioskId("https://sfg.example/kiosk")).toThrow("shared kiosk registry");
  });
});
