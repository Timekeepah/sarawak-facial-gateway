import { describe, expect, it } from "vitest";
import { dateKey, money } from "../format";
import { createDemo } from "./demo";

function setup() {
  const values = new Map<string, string>();
  const storage: Storage = {
    clear: () => values.clear(),
    getItem: (key) => values.get(key) ?? null,
    setItem: (key, value) => values.set(key, value),
    removeItem: (key) => values.delete(key),
    key: (i) => [...values.keys()][i] ?? null,
    get length() {
      return values.size;
    },
  };
  return createDemo(() => storage);
}

const input = { name: " Demo site ", merchant: "Market", location: "", latitude: 0, longitude: 0 };

describe("Demo adapter", () => {
  it("guards reads and writes across sign in and sign out", async () => {
    const api = setup();
    expect(await api.session()).toBe(false);
    await expect(api.saveKiosk(input)).rejects.toThrow();
    await api.signIn();
    expect(await api.session()).toBe(true);
    await api.signOut();
    for (const read of [api.users, api.payments, api.kiosks, api.pictures, api.overview]) {
      await expect(read()).rejects.toThrow();
    }
    await expect(api.setActive("SFG-KIOSK-001", false)).rejects.toThrow();
  });

  it("creates inactive kiosks, preserves activation on edit and updates totals", async () => {
    const api = setup();
    await api.signIn();
    const before = await api.overview();
    const kiosk = await api.saveKiosk(input);
    expect(kiosk).toMatchObject({ active: false, name: "Demo site" });
    await api.setActive(kiosk.id, true);
    const saved = await api.saveKiosk({ ...input, latitude: -90, longitude: 180 }, kiosk.id);
    expect(saved).toMatchObject({ active: true, latitude: -90, longitude: 180 });
    expect(await api.overview()).toMatchObject({ active: before.active + 1, kiosks: before.kiosks + 1 });
    await api.setActive(kiosk.id, false);
    expect((await api.overview()).active).toBe(before.active);
    await expect(api.saveKiosk(input, "missing")).rejects.toThrow();
    await expect(api.setActive("missing", true)).rejects.toThrow();
  });

  it.each([
    { latitude: 90.1 },
    { latitude: NaN },
    { longitude: -181 },
    { longitude: Infinity },
    { name: " " },
    { merchant: "" },
    { location: "X".repeat(161) },
  ])("rejects invalid input %o", async (patch) => {
    const api = setup();
    await api.signIn();
    const before = await api.kiosks();
    await expect(api.saveKiosk({ ...input, ...patch })).rejects.toThrow();
    expect(await api.kiosks()).toEqual(before);
  });

  it("reconciles the overview with purchases at midnight in Kuching", async () => {
    const api = setup();
    await api.signIn();
    const data = await api.overview();
    const payments = await api.payments();
    expect(dateKey("2026-12-31T16:00:00Z")).toBe("2027-01-01");
    expect(data.users).toBe((await api.users()).length);
    expect(data.paymentsToday).toBe(payments.filter((p) => dateKey(p.timestamp) === data.today).length);
    expect(data.recent).toEqual(payments.slice(0, 4));
    expect(data.daily).toHaveLength(14);
    for (const { date, sen } of data.daily) {
      expect(sen).toBe(
        payments
          .filter((p) => p.status === "Completed" && dateKey(p.timestamp) === date)
          .reduce((total, p) => total + p.sen, 0),
      );
    }
    expect(money(123456)).toBe("RM 1,234.56");
  });

  it("limits returned records to display fields and creates pictures locally", async () => {
    const api = setup();
    await api.signIn();
    const users = await api.users();
    expect(Object.keys(users[0]).sort()).toEqual(["enrolled", "id", "registered", "status"]);
    expect(Object.keys((await api.payments())[0]).sort()).toEqual([
      "kiosk",
      "reference",
      "sen",
      "status",
      "timestamp",
    ]);
    for (const picture of await api.pictures()) {
      expect(users.some((u) => u.id === picture.userId)).toBe(true);
      expect(picture.src).toMatch(/^data:image\/svg\+xml/);
    }
  });
});
