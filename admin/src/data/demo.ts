import { validate } from "../validate";
import { dateKey } from "../format";
import type { AdminData, Kiosk, Payment, User } from "./types";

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
}));

// Integer sen throughout. Preserve the kiosk label at time of purchase.
const payments: Payment[] = [36, 50, 45, 41, 26, 33, 20, 22, 37, 31, 25, 27, 24, 34]
  .flatMap((count, d) =>
    Array.from({ length: count }, (_, i) => ({
      kiosk: sites[i % 8][0],
      timestamp: new Date(Date.parse(daysAgo(d) + "T10:45:00+08:00") - i * 7 * 60000).toISOString(),
      sen: [2400, 1200, 800, 3600][i] ?? 1250 + ((i * 725 + d * 50) % 5200),
      status: i === 2 ? ("Pending" as const) : i === 3 ? ("Failed" as const) : ("Completed" as const),
    })),
  )
  .map((p, i) => ({ ...p, reference: "PAY-" + (1042 - i) }));

export function createDemo(storage: () => Storage): AdminData {
  function requireSession() {
    if (!storage().getItem(sessionKey)) throw Error("Sign in first.");
  }
  function readKiosks(): Kiosk[] {
    requireSession();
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
    storage().setItem(kioskKey, JSON.stringify(kiosks));
    return saved;
  }
  function find(kiosks: Kiosk[], id: string) {
    const kiosk = kiosks.find((k) => k.id === id);
    if (!kiosk) throw Error("Kiosk no longer available.");
    return kiosk;
  }

  return {
    async session() {
      return !!storage().getItem(sessionKey);
    },
    async signIn() {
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
      requireSession();
      return structuredClone(users);
    },
    async payments() {
      requireSession();
      return structuredClone(payments);
    },
    async pictures() {
      requireSession();
      const [{ createAvatar }, style] = await Promise.all([
        import("@dicebear/core"),
        import("@dicebear/big-smile"),
      ]);
      return users.slice(0, 12).map(({ id }, i) => ({
        userId: id,
        submitted: daysAgo(Math.floor(i / 2)),
        src: createAvatar(style, {
          seed: id,
          backgroundColor: [["fde3cd", "dce9ff", "ede4fc", "d7f2eb", "fff1bf"][i % 5]],
        }).toDataUri(),
      }));
    },
    async overview() {
      const kiosks = readKiosks();
      const daily = Array.from({ length: 14 }, (_, i) => ({ date: daysAgo(13 - i), sen: 0 }));
      let paymentsToday = 0;
      for (const payment of payments) {
        const date = dateKey(payment.timestamp);
        if (date === today) paymentsToday++;
        const bucket = daily.find((b) => b.date === date);
        if (bucket && payment.status === "Completed") bucket.sen += payment.sen;
      }
      return {
        today,
        users: users.length,
        kiosks: kiosks.length,
        active: kiosks.filter((k) => k.active).length,
        paymentsToday,
        daily,
        recent: structuredClone(payments.slice(0, 4)),
      };
    },
  };
}
