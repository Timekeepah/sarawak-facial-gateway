import { validate } from "../validate";
import { dateKey } from "../format";
import { dailyPurchases, matches } from "./ledger";
import { AdminError, denied, requestError } from "./errors";
import type { AdminData, Audit, Kiosk, Payment, User } from "./types";

const sites: [string, string, string, number, number][] = [
  ["UTC Kuching", "Sarawak Mart", "Kuching", 1.5543, 110.3489],
  ["Plaza Merdeka", "Merdeka Market", "Kuching", 1.5584, 110.3435],
  ["Riverside Mall", "River Café", "Kuching", 1.5575, 110.3521],
  ["Vivacity Megamall", "City Grocer", "Kuching", 1.5272, 110.3782],
  ["The Spring", "Spring Market", "Kuching", 1.535, 110.3574],
  ["Sibu Central", "Central Sundries", "Sibu", 2.286, 111.828],
  ["Bintang Megamall", "Bintang Foods", "Miri", 4.3965, 113.994],
  ["Parkcity Mall", "Parkcity Coffee", "Bintulu", 3.173, 113.041],
  ["Waterfront", "River Café", "Kuching", 1.559, 110.346],
  ["Boulevard Mall", "Boulevard Mart", "Miri", 4.415, 114.011],
];
const kioskId = (n: number) => "SFG-KIOSK-" + String(n).padStart(3, "0");
const initialKiosks: Kiosk[] = sites.map(([name, merchant, location, latitude, longitude], i) => ({
  id: kioskId(i + 1),
  name,
  merchant,
  location,
  latitude,
  longitude,
  active: i < 8,
}));
const sessionKey = "sfg-admin.demo.session";
const kioskKey = "sfg-admin.demo.kiosks.v1";

// A fixed demo day keeps the chart and ledger consistent across refreshes.
const today = "2027-01-01";
const daysAgo = (n: number) => new Date(Date.parse(today) - n * 86400000).toISOString().slice(0, 10);
const users: User[] = Array.from({ length: 248 }, (_, i) => ({
  id: "USR-" + (1248 - i),
  registered: daysAgo(Math.floor(i / 2)),
  status: i % 5 === 1 ? "Pending" : i % 13 === 4 ? "Suspended" : "Active",
  enrolled: i % 5 !== 1,
  hasPicture: i < 24 && i % 2 === 0,
}));

// Integer sen throughout. Preserve the kiosk label at time of purchase.
const walletOwners = new Set(users.filter((u) => u.enrolled).map((u) => u.id));
const payments: Payment[] = [36, 50, 45, 41, 26, 33, 20, 22, 37, 31, 25, 27, 24, 34]
  .flatMap((count, d) =>
    Array.from({ length: count }, (_, i) => ({
      type: (d === 0 ? i < 7 : i % 5 !== 4)
        ? ("purchase" as const)
        : (["topup", "transfer_out", "transfer_in", "reversal"] as const)[i % 4],
      kiosk: (d === 0 ? i < 7 : i % 5 !== 4) ? sites[i % 8][0] : "—",
      timestamp: new Date(Date.parse(daysAgo(d) + "T10:45:00+08:00") - i * 7 * 60000).toISOString(),
      sen: [2400, 1200, 800, 3600][i] ?? 1250 + ((i * 725 + d * 50) % 5200),
      status: i === 2 ? ("Pending" as const) : i === 3 ? ("Failed" as const) : ("Completed" as const),
    })),
  )
  .map((p, i) => ({ ...p, reference: "PAY-" + (1042 - i) }));

const changesKey = "sfg-admin.demo.changes.v2";
type Changes = { states: Record<string, User["status"]>; audit: Audit[]; kiosks?: Kiosk[] };
const seedAudit: Audit[] = [
  "ADMIN_KIOSK_UPSERTED",
  "ADMIN_PROFILE_STATE_CHANGED",
  "ADMIN_KIOSK_UPSERTED",
  "ADMIN_PROFILE_STATE_CHANGED",
].map((event, i) => ({
  id: String(i),
  event,
  timestamp: daysAgo(i) + "T09:00:00+08:00",
  citizenId: i % 2 ? users[i + 3].id : null,
  kioskId: i % 2 ? null : kioskId(i + 1),
  authorization: null,
  access: null,
}));

export function createDemo(storage: () => Storage) {
  function changes(): Changes {
    requireSession();
    const raw = storage().getItem(changesKey);
    return raw ? JSON.parse(raw) : { states: {}, audit: structuredClone(seedAudit) };
  }
  function record(data: Changes, event: string, citizenId: string | null, kioskId: string | null) {
    data.audit.unshift({
      id: String(data.audit.length),
      event,
      citizenId,
      kioskId,
      timestamp: new Date().toISOString(),
      authorization: null,
      access: null,
    });
    // Changes and their audit event are written atomically.
    storage().setItem(changesKey, JSON.stringify(data));
  }
  function profiles() {
    const { states } = changes();
    return users.map((u) => ({ ...u, status: states[u.id] ?? u.status }));
  }
  async function avatar(id: string) {
    requireSession();
    const i = users.findIndex((u) => u.id === id && u.hasPicture);
    if (i < 0) return undefined;
    const [{ createAvatar }, style] = await Promise.all([
      import("@dicebear/core"),
      import("@dicebear/big-smile"),
    ]);
    return createAvatar(style, {
      seed: id,
      backgroundColor: [["fde3cd", "dce9ff", "ede4fc", "d7f2eb", "fff1bf"][i % 5]],
    }).toDataUri();
  }
  function requireSession() {
    if (!storage().getItem(sessionKey)) throw Error("Sign in first.");
  }
  function readKiosks(): Kiosk[] {
    requireSession();
    const saved = changes().kiosks;
    if (saved) return saved;
    const raw = storage().getItem(kioskKey);
    if (!raw) return structuredClone(initialKiosks);
    const rows: Kiosk[] = JSON.parse(raw);
    if (
      !Array.isArray(rows) ||
      rows.some(
        (k) =>
          typeof k?.name !== "string" ||
          typeof k.id !== "string" ||
          typeof k.merchant !== "string" ||
          typeof k.location !== "string" ||
          typeof k.active !== "boolean" ||
          (k.latitude !== null && !Number.isFinite(k.latitude)) ||
          (k.longitude !== null && !Number.isFinite(k.longitude)),
      )
    )
      throw Error("Invalid demo data.");
    return rows;
  }
  function write(kiosks: Kiosk[], saved: Kiosk) {
    record({ ...changes(), kiosks }, "ADMIN_KIOSK_UPSERTED", null, saved.id);
    return saved;
  }
  function find(kiosks: Kiosk[], id: string) {
    const kiosk = kiosks.find((k) => k.id === id);
    if (!kiosk) throw Error("Kiosk no longer available.");
    return kiosk;
  }

  const api: AdminData = {
    async session() {
      return !!storage().getItem(sessionKey);
    },
    async signIn(credentials) {
      if (credentials && "demoNonAdmin" in credentials) {
        storage().removeItem(sessionKey);
        throw new AdminError(denied);
      }
      storage().setItem(sessionKey, "demo");
    },
    async signOut() {
      storage().removeItem(sessionKey);
    },
    async kiosks() {
      return readKiosks();
    },
    async saveKiosk(input, id) {
      const kiosks = readKiosks();
      const error = validate(input);
      if (error) throw Error(error);
      const fields = {
        name: input.name.trim(),
        merchant: input.merchant.trim(),
        location: input.location.trim(),
        latitude: input.latitude,
        longitude: input.longitude,
      };
      if (id !== undefined) return write(kiosks, Object.assign(find(kiosks, id), fields));
      const saved = { ...fields, active: false, id: kioskId(kiosks.length + 1) };
      kiosks.unshift(saved);
      return write(kiosks, saved);
    },
    async setActive(id, active) {
      const kiosks = readKiosks();
      const kiosk = find(kiosks, id);
      if (active && (kiosk.latitude == null || kiosk.longitude == null)) throw Error("Missing coordinates.");
      kiosk.active = active;
      return write(kiosks, kiosk);
    },
    async users() {
      return profiles();
    },
    async setUserStatus(id, status) {
      const user = profiles().find((u) => u.id === id);
      if (!user) throw requestError("profile_not_found");
      if (status === "Suspended" && user.status !== "Active") throw requestError("profile_not_active");
      if (status === "Active" && (user.status !== "Suspended" || !user.enrolled))
        throw requestError("profile_not_reactivatable");
      const data = changes();
      data.states[id] = status;
      record(data, "ADMIN_PROFILE_STATE_CHANGED", id, null);
    },
    async audit() {
      return changes().audit;
    },
    async payments(filters = {}) {
      requireSession();
      return structuredClone(payments.filter((p) => matches(p, filters)));
    },
    avatar,
    async pictures() {
      return Promise.all(
        profiles()
          .filter((u) => u.hasPicture)
          .map(async (u) => ({
            userId: u.id,
            submitted: u.registered,
            src: await avatar(u.id),
          })),
      );
    },
    async overview() {
      const kiosks = readKiosks();
      const rows = profiles();
      const daily = dailyPurchases(today, payments);
      return {
        today,
        users: rows.length,
        activeUsers: rows.filter((u) => u.status === "Active").length,
        pendingUsers: rows.filter((u) => u.status === "Pending").length,
        suspendedUsers: rows.filter((u) => u.status === "Suspended").length,
        wallets: walletOwners.size,
        transactions: payments.length,
        paymentsToday: payments.filter((p) => dateKey(p.timestamp) === today).length,
        collectedSen: daily.at(-1)!.sen,
        kiosks: kiosks.length,
        active: kiosks.filter((k) => k.active).length,
        daily,
        recent: structuredClone(payments.slice(0, 4)),
      };
    },
  };
  // Stand-ins for the read-only decisions made by the other two clients.
  // They are deliberately outside the staff interface and never move money.
  return {
    ...api,
    checkKioskPayment(userId: string) {
      return profiles().some((p) => p.id === userId && p.status === "Active")
        ? "eligible"
        : "account_unavailable";
    },
    locatorRows() {
      return readKiosks().filter((k) => k.latitude !== null && k.longitude !== null);
    },
  };
}
