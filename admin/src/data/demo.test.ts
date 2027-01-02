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
          .filter((p) => p.status === "Completed" && p.type === "purchase" && dateKey(p.timestamp) === date)
          .reduce((total, p) => total + p.sen, 0),
      );
    }
    expect(money(123456)).toBe("RM 1,234.56");
  });

  it("limits returned records to display fields and creates pictures locally", async () => {
    const api = setup();
    await api.signIn();
    const users = await api.users();
    expect(Object.keys(users[0]).sort()).toEqual(["enrolled", "hasPicture", "id", "registered", "status"]);
    expect(Object.keys((await api.payments())[0]).sort()).toEqual([
      "kiosk",
      "reference",
      "sen",
      "status",
      "timestamp",
      "type",
    ]);
    for (const picture of await api.pictures()) {
      expect(users.some((u) => u.id === picture.userId)).toBe(true);
      expect(picture.src).toMatch(/^data:image\/svg\+xml/);
    }
  });
});

describe("A1–A6 staff scenarios with demo records", () => {
  it("A1 refuses non-admin access even from a previously signed-in tab", async () => {
    const api = setup();
    await api.signIn();
    await expect(api.signIn({ demoNonAdmin: true })).rejects.toThrow("This account is not an admin.");
    await expect(api.audit()).rejects.toThrow();
    await expect(api.overview()).rejects.toThrow();
  });
  it("A2 counts reconcile with profiles, ledger and kiosk rows", async () => {
    const api = setup();
    await api.signIn();
    const users = await api.users();
    const summary = await api.overview();
    expect(summary.activeUsers).toBe(users.filter((u) => u.status === "Active").length);
    expect(summary.activeUsers + summary.suspendedUsers + summary.pendingUsers).toBe(users.length);
    expect(summary.wallets).toBe(198);
    expect(summary.transactions).toBe((await api.payments()).length);
    expect(summary.active).toBe((await api.kiosks()).filter((k) => k.active).length);
    expect(summary.collectedSen).toBe(
      (await api.payments({ from: summary.today, type: "purchase", status: "Completed" })).reduce(
        (total, p) => total + p.sen,
        0,
      ),
    );
  });
  it("A3 suspension blocks demo kiosk eligibility and A6 records the change", async () => {
    const api = setup();
    await api.signIn();
    const [active, pending] = await api.users();
    expect(api.checkKioskPayment(active.id)).toBe("eligible");
    await api.setUserStatus(active.id, "Suspended");
    expect(api.checkKioskPayment(active.id)).toBe("account_unavailable");
    expect((await api.audit())[0]).toMatchObject({
      citizenId: active.id,
      event: "ADMIN_PROFILE_STATE_CHANGED",
    });
    await api.setUserStatus(active.id, "Active");
    expect(api.checkKioskPayment(active.id)).toBe("eligible");
    await expect(api.setUserStatus(pending.id, "Active")).rejects.toThrow("This account can’t be reactivated.");
    expect(await api.avatar(pending.id)).toBeUndefined();
  });
  it("A4 updates coordinates in the refreshed demo locator, even before activation", async () => {
    const api = setup();
    await api.signIn();
    const added = await api.saveKiosk(input);
    expect(api.locatorRows()).toContainEqual(added);
    await api.saveKiosk({ ...input, latitude: 2, longitude: 111 }, added.id);
    expect(api.locatorRows().find((k) => k.id === added.id)).toMatchObject({ latitude: 2, longitude: 111 });
  });
  it("A5 includes the last day and can narrow seven transactions to five", async () => {
    const api = setup();
    await api.signIn();
    const filters = { from: "2027-01-01", to: "2027-01-03", type: "purchase" } as const;
    expect(await api.payments(filters)).toHaveLength(7);
    expect(await api.payments({ ...filters, status: "Completed" })).toHaveLength(5);
    expect(await api.payments({ ...filters, to: filters.from })).toHaveLength(7);
  });
});
