import type { SupabaseClient } from "@supabase/supabase-js";
import { dateKey } from "../format";
import { validate } from "../validate";
import { AdminError, denied, expired, offline } from "./errors";
import { dailyPurchases, interval } from "./ledger";
import type { AdminData, Audit, Filters, Kiosk, Payment, TransactionType, User } from "./types";

type Counts = {
  users_total: number;
  users_active: number;
  users_pending: number;
  users_suspended: number;
  wallets_total: number;
  transactions_total: number;
  transactions_today: number;
  purchase_volume_today: number | string;
};
type ProfileRow = {
  id: string;
  full_name: string;
  profile_state: string;
  enrolment_status: string;
  created_at: string;
  avatar_path: string | null;
};
type SiteRow = {
  id: string;
  kiosk_name: string;
  merchant_name: string;
  merchant_location: string | null;
  latitude: number | null;
  longitude: number | null;
  is_active: boolean;
};
type TransactionRow = {
  reference: string;
  type: TransactionType;
  created_at: string;
  amount: number | string;
  status: "completed" | "pending" | "failed";
  kiosk_id: string | null;
};
type AuditRow = {
  audit_event_id: string;
  audit_event_type: string;
  created_at: string;
  citizen_id: string | null;
  kiosk_id: string | null;
  authorization_status: string | null;
  service_access_status: string | null;
};
type Args = Record<string, unknown>;
type Result = { data: unknown; error: { message: string; code?: string } | null; status?: number };
const sen = (amount: number | string) => Math.round(Number(amount) * 100);
const status = { pending: "Pending", failed: "Failed", completed: "Completed" } as const;
// Redact unexpected identity numbers in free text, including formatted variants.
const display = (text: string) => text.replace(/\d{6}[- ]?\d{2}[- ]?\d{4}/g, "••••");
const knownErrors = new Set([
  "invalid_state",
  "profile_not_found",
  "profile_not_active",
  "profile_not_reactivatable",
  "invalid_kiosk_id",
  "invalid_kiosk_text",
  "coordinates_incomplete",
  "coordinates_out_of_range",
  "coordinates_required_for_active",
  "Invalid login credentials",
]);

// A client belongs to one sign-in attempt. No unverified client can serve a page.
export function createSupabase(
  makeClient: () => SupabaseClient,
  invalidate: (message: string) => void,
): AdminData {
  let verified: SupabaseClient | undefined;
  let unsubscribe: (() => void) | undefined;

  function current() {
    if (!verified) throw new AdminError(expired);
    return verified;
  }
  function clear(client: SupabaseClient, message?: string) {
    if (client !== verified) return;
    verified = undefined;
    unsubscribe?.();
    unsubscribe = undefined;
    if (message) invalidate(message);
  }
  async function request<T>(client: SupabaseClient, work: () => PromiseLike<Result>): Promise<T> {
    let response: Result;
    try {
      response = await work();
    } catch {
      throw new AdminError(offline);
    }
    const { data, error, status } = response;
    if (!error) return data as T;
    if (error.message === "admin_required" || error.code === "PGRST301" || status === 401) {
      const message = error.message === "admin_required" ? denied : expired;
      if (verified === client) {
        clear(client, message);
        void client.auth.signOut({ scope: "local" }).catch(() => {});
      }
      throw new AdminError(message);
    }
    if (status === 0 || /fetch|network|connection|timeout/i.test(error.message))
      throw new AdminError(offline);
    throw new AdminError(
      knownErrors.has(error.message) ? error.message : "Request failed. Please try again.",
    );
  }
  function rpc<T>(name: string, args: Args = {}) {
    const client = current();
    return request<T>(client, () => client.rpc("sfg_admin_" + name, args));
  }
  async function all<T>(name: string, args: Args, limit: number) {
    const client = current();
    const results: T[] = [];
    for (;;) {
      if (client !== verified) throw new AdminError(expired);
      const rows = await rpc<T[]>(name, { ...args, p_limit: limit, p_offset: results.length });
      results.push(...rows);
      if (rows.length < limit) return results;
    }
  }
  async function users(): Promise<User[]> {
    const rows = await all<ProfileRow>("list_profiles", { p_state: null, p_search: null }, 200);
    return rows.map((p) => ({
      id: p.id,
      name: display(p.full_name),
      registered: p.created_at,
      enrolled: p.enrolment_status === "ENROLMENT_COMPLETED",
      hasPicture: p.avatar_path === p.id + "/avatar.jpg",
      status:
        p.profile_state === "active" ? "Active" : p.profile_state === "suspended" ? "Suspended" : "Pending",
    }));
  }
  async function kiosks(): Promise<Kiosk[]> {
    const rows = await rpc<SiteRow[]>("list_kiosks");
    return rows.map((k) => ({
      id: k.id,
      name: k.kiosk_name,
      merchant: k.merchant_name,
      location: k.merchant_location ?? "",
      latitude: k.latitude,
      longitude: k.longitude,
      active: k.is_active,
    }));
  }
  async function upsert(k: Kiosk, active: boolean | null) {
    const id = await rpc<string>("upsert_kiosk", {
      p_id: k.id,
      p_kiosk_name: k.name.trim(),
      p_merchant_name: k.merchant.trim(),
      p_merchant_location: k.location.trim() || null,
      p_latitude: active === null ? k.latitude : null,
      p_longitude: active === null ? k.longitude : null,
      p_is_active: active,
    });
    return { ...k, id, active: active ?? k.active };
  }
  async function existing(id: string) {
    const kiosk = (await kiosks()).find((k) => k.id === id);
    if (!kiosk) throw new AdminError("Kiosk unavailable. Refresh and try again.");
    return kiosk;
  }
  async function payments(filters: Filters = {}): Promise<Payment[]> {
    const rows = await all<TransactionRow>(
      "list_transactions",
      {
        ...interval(filters),
        p_type: filters.type ?? null,
        p_status: filters.status?.toLowerCase() ?? null,
      },
      500,
    );
    return rows.map(payment);
  }
  function payment(p: TransactionRow): Payment {
    return {
      reference: display(p.reference),
      timestamp: p.created_at,
      type: p.type,
      status: status[p.status],
      sen: sen(p.amount),
      kiosk: p.kiosk_id ?? "—",
    };
  }
  return {
    async session() {
      return !!verified;
    },
    async signIn(credentials) {
      if (!credentials || !("login" in credentials)) throw new AdminError("Enter your staff login.");
      const login = credentials.login.trim();
      const email = /^\d{12}$/.test(login) ? "ic-" + login + "@login.sfg.example" : login;
      const client = makeClient();
      try {
        const auth = await request<{ session: unknown }>(client, () =>
          client.auth.signInWithPassword({ email, password: credentials.password }),
        );
        if (!auth.session) throw new AdminError(expired);
        // The RPC itself checks is_admin(). A successful Auth login alone is insufficient.
        const counts = await request<Counts[]>(client, () => client.rpc("sfg_admin_dashboard_counts"));
        if (!counts?.length) throw new AdminError(denied);
        verified = client;
        const { data } = client.auth.onAuthStateChange((event) => {
          if (event === "SIGNED_OUT") clear(client, expired);
        });
        unsubscribe = () => data.subscription.unsubscribe();
      } catch (error) {
        clear(client);
        void client.auth.signOut({ scope: "local" }).catch(() => {});
        throw error;
      }
    },
    async signOut() {
      const client = current();
      clear(client);
      // Remove the staff UI immediately even if remote revocation is slow or unavailable.
      void client.auth.signOut({ scope: "local" }).catch(() => {});
    },
    users,
    kiosks,
    payments,
    async setUserStatus(id, state) {
      await rpc("set_profile_state", { p_id: id, p_state: state.toLowerCase() });
    },
    async pictures() {
      return (await users()).filter((u) => u.hasPicture).map((u) => ({ userId: u.id }));
    },
    async avatar(id) {
      const client = current();
      const image = await request<{ signedUrl: string }>(client, () =>
        client.storage.from("avatars").createSignedUrl(id + "/avatar.jpg", 3600),
      );
      return image.signedUrl;
    },
    async saveKiosk(input, id) {
      const issue = validate(input);
      if (issue) throw new AdminError(issue);
      const kiosk = id
        ? await existing(id)
        : {
            id: "SFG-" + crypto.randomUUID().replaceAll("-", "").slice(0, 28).toUpperCase(),
            active: false,
          };
      // A null flag preserves a previous state. SQL defaults new kiosks to inactive.
      return upsert({ ...kiosk, ...input }, null);
    },
    async setActive(id, active) {
      return upsert(await existing(id), active);
    },
    async audit(): Promise<Audit[]> {
      return (await all<AuditRow>("list_audit", {}, 500)).map((a) => ({
        id: a.audit_event_id,
        timestamp: a.created_at,
        event: a.audit_event_type,
        citizenId: a.citizen_id,
        kioskId: a.kiosk_id,
        authorization: a.authorization_status,
        access: a.service_access_status,
      }));
    },
    async overview() {
      const today = dateKey(new Date());
      const from = dailyPurchases(today, [])[0].date;
      const [[counts], sites, transactions, recent] = await Promise.all([
        rpc<Counts[]>("dashboard_counts"),
        kiosks(),
        payments({ from, to: today }),
        // The chart has a date range. The latest four rows can fall outside it.
        rpc<TransactionRow[]>("list_transactions", { p_limit: 4, p_offset: 0 }),
      ]);
      return {
        today,
        users: counts.users_total,
        activeUsers: counts.users_active,
        pendingUsers: counts.users_pending,
        suspendedUsers: counts.users_suspended,
        wallets: counts.wallets_total,
        transactions: counts.transactions_total,
        paymentsToday: counts.transactions_today,
        collectedSen: sen(counts.purchase_volume_today),
        kiosks: sites.length,
        active: sites.filter((k) => k.active).length,
        daily: dailyPurchases(today, transactions),
        recent: recent.map(payment),
      };
    },
  };
}
