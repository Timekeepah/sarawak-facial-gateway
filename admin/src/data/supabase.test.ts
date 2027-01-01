import type { SupabaseClient } from "@supabase/supabase-js";
import { describe, it, expect, vi } from "vitest";
import { createSupabase } from "./supabase";
import { denied, expired, offline } from "./errors";

const counts = {
  users_total: 3,
  users_active: 1,
  users_pending: 1,
  users_suspended: 1,
  wallets_total: 2,
  transactions_total: 501,
  transactions_today: 7,
  purchase_volume_today: "24.50",
};
const site = {
  id: "K-1",
  kiosk_name: "Test",
  merchant_name: "Demo",
  merchant_location: null,
  latitude: 1,
  longitude: 110,
  is_active: true,
};
const profile = {
  id: "sample",
  full_name: "Demo",
  profile_state: "active",
  enrolment_status: "ENROLMENT_COMPLETED",
  created_at: "2027-01-01",
  avatar_path: "sample/avatar.jpg",
  email: "omit",
  ic_masked: "omit",
};
const purchase = {
  reference: "TEST",
  type: "purchase",
  status: "completed",
  amount: "24.50",
  created_at: "2027-01-01T09:00:00+08:00",
  kiosk_id: "K-1",
  user_name: "omit",
};
const success = (data: unknown) => ({ data, error: null });
const refused = { data: null, error: { code: "42501", message: "admin_required" } };
function mock() {
  const invalidate = vi.fn();
  let onEvent: (event: string) => void = () => {};
  const auth = {
    signInWithPassword: vi.fn(async () => success({ session: {} })),
    signOut: vi.fn(async () => success(null)),
    onAuthStateChange: vi.fn((cb: typeof onEvent) => {
      onEvent = cb;
      return { data: { subscription: { unsubscribe: vi.fn() } } };
    }),
  };
  const storage = { createSignedUrl: vi.fn(async () => success({ signedUrl: "local-avatar" })) };
  const from = vi.fn(() => storage);
  const rpc = vi.fn(async (name: string, args?: Record<string, unknown>): Promise<unknown> => {
    switch (name) {
      case "sfg_admin_dashboard_counts":
        return success([counts]);
      case "sfg_admin_list_profiles":
        return success([profile, { ...profile, id: "absent", avatar_path: null }]);
      case "sfg_admin_list_transactions":
        if (args?.p_limit === 4) return success(Array(4).fill(purchase));
        return success(args?.p_offset === 0 ? Array(500).fill(purchase) : [purchase]);
      case "sfg_admin_list_kiosks":
        return success([site]);
      case "sfg_admin_upsert_kiosk":
        return success(args?.p_id);
      case "sfg_admin_set_profile_state":
        return success(null);
      case "sfg_admin_list_audit":
        return success([
          {
            audit_event_id: "test",
            audit_event_type: "ADMIN_PROFILE_STATE_CHANGED",
            citizen_id: "sample",
            created_at: "2027-01-01",
            kiosk_id: null,
            detail: "omit",
          },
        ]);
      default:
        throw Error("Unexpected RPC");
    }
  });
  const api = createSupabase(
    () => ({ rpc, auth, storage: { from } }) as unknown as SupabaseClient,
    invalidate,
  );
  const login = () => api.signIn({ login: "staff", password: crypto.randomUUID() });
  return { api, auth, rpc, storage, from, login, invalidate, expire: () => onEvent("SIGNED_OUT") };
}

describe("Supabase adapter with SDK responses only", () => {
  it("A1 checks the role before returning any access and revokes on expiry", async () => {
    const { api, login, rpc, expire, invalidate } = mock();
    await expect(api.users()).rejects.toThrow(expired);
    await login();
    expect(rpc).toHaveBeenCalledExactlyOnceWith("sfg_admin_dashboard_counts");
    expect(await api.session()).toBe(true);
    expire();
    expect(invalidate).toHaveBeenCalledWith(expired);
    await expect(api.audit()).rejects.toThrow(expired);
  });
  it("A1 signs out a non-admin without loading any lists", async () => {
    const { api, login, rpc, auth } = mock();
    rpc.mockResolvedValueOnce(refused);
    await expect(login()).rejects.toThrow(denied);
    expect(auth.signOut).toHaveBeenCalled();
    expect(await api.session()).toBe(false);
    await expect(api.overview()).rejects.toThrow(expired);
    expect(rpc).toHaveBeenCalledTimes(1);
  });
  it("clears access if an RPC later returns admin_required", async () => {
    const { api, login, rpc, invalidate } = mock();
    await login();
    rpc.mockResolvedValueOnce(refused);
    await expect(api.setUserStatus("sample", "Suspended")).rejects.toThrow(denied);
    expect(invalidate).toHaveBeenCalledWith(denied);
    expect(await api.session()).toBe(false);
  });
  it("fails closed without a connection during authentication", async () => {
    const { api, login, auth, rpc } = mock();
    auth.signInWithPassword.mockRejectedValueOnce(new TypeError("Failed to fetch"));
    await expect(login()).rejects.toThrow(offline);
    expect(rpc).not.toHaveBeenCalled();
    expect(await api.session()).toBe(false);
  });
  it("discards partial rows if a later page loses connection", async () => {
    const { api, login, rpc } = mock();
    await login();
    rpc
      .mockResolvedValueOnce(success(Array(500).fill(purchase)))
      .mockResolvedValueOnce({ status: 0, data: null, error: { message: "Failed to fetch" } });
    await expect(api.payments()).rejects.toThrow(offline);
  });
  it("A2 maps counts, integer sen and kiosk status", async () => {
    const { api, login } = mock();
    await login();
    expect(await api.overview()).toMatchObject({
      users: 3,
      activeUsers: 1,
      suspendedUsers: 1,
      pendingUsers: 1,
      wallets: 2,
      transactions: 501,
      paymentsToday: 7,
      collectedSen: 2450,
      kiosks: 1,
      active: 1,
    });
  });
  it("A2 still shows the latest payments after a quiet fortnight", async () => {
    const { api, login, rpc } = mock();
    await login();
    const history = [{ ...purchase, created_at: "2020-01-01T00:00:00Z" }];
    rpc.mockImplementation(async (name, args) => {
      if (name === "sfg_admin_dashboard_counts") return success([counts]);
      if (name === "sfg_admin_list_kiosks") return success([site]);
      return success(args?.p_from ? [] : history);
    });
    const data = await api.overview();
    expect(data.daily).toHaveLength(14);
    expect(data.daily.every((day) => day.sen === 0)).toBe(true);
    expect(data.recent.map((row) => row.reference)).toEqual(["TEST"]);
    expect(rpc).toHaveBeenCalledWith("sfg_admin_list_transactions", { p_limit: 4, p_offset: 0 });
  });
  it("A3 maps display fields only, handles absent pictures, signs private paths and changes state", async () => {
    const { api, login, rpc, from, storage } = mock();
    await login();
    const rows = await api.users();
    expect(rows[0]).not.toHaveProperty("email");
    expect(rows[0]).not.toHaveProperty("ic_masked");
    expect(rows[1].hasPicture).toBe(false);
    expect(await api.pictures()).toEqual([{ userId: "sample" }]);
    expect(await api.avatar("sample")).toEqual("local-avatar");
    expect(from).toHaveBeenCalledWith("avatars");
    expect(storage.createSignedUrl).toHaveBeenCalledWith("sample/avatar.jpg", 3600);
    await api.setUserStatus("sample", "Suspended");
    expect(rpc).toHaveBeenCalledWith("sfg_admin_set_profile_state", { p_id: "sample", p_state: "suspended" });
    rpc.mockResolvedValueOnce({ data: null, error: { message: "profile_not_reactivatable" } });
    await expect(api.setUserStatus("sample", "Active")).rejects.toThrow("This account can’t be reactivated.");
  });
  it("explains refused changes without exposing server messages", async () => {
    const { api, login, rpc } = mock();
    await login();
    for (const [message, expected] of [
      ["coordinates_required_for_active", "Add latitude and longitude"],
      ["profile_not_active", "Only active accounts"],
      ["unexpected database detail", "Request failed. Please try again."],
    ]) {
      rpc.mockResolvedValueOnce({ data: null, error: { message } });
      await expect(api.setUserStatus("sample", "Suspended")).rejects.toThrow(expected);
    }
  });
  it("A4 never switches off on edit and preserves coordinates when toggling", async () => {
    const { api, login, rpc } = mock();
    await login();
    const input = { name: "Edited", merchant: "Demo", location: "", latitude: -3, longitude: 100 };
    await api.saveKiosk(input, site.id);
    expect(rpc).toHaveBeenLastCalledWith("sfg_admin_upsert_kiosk", {
      p_id: site.id,
      p_kiosk_name: "Edited",
      p_merchant_name: "Demo",
      p_merchant_location: null,
      p_is_active: null,
      p_latitude: -3,
      p_longitude: 100,
    });
    expect((await api.saveKiosk(input)).id).toMatch(/^[A-Z0-9-]{32}$/);
    await api.setActive(site.id, false);
    expect(rpc).toHaveBeenLastCalledWith(
      "sfg_admin_upsert_kiosk",
      expect.objectContaining({
        p_is_active: false,
        p_latitude: null,
        p_longitude: null,
      }),
    );
  });
  it("A5 translates inclusive dates to Kuching boundaries and reads past the RPC cap", async () => {
    const { api, login, rpc } = mock();
    await login();
    const rows = await api.payments({
      from: "2027-01-01",
      to: "2027-01-03",
      type: "purchase",
      status: "Completed",
    });
    expect(rows).toHaveLength(501);
    expect(rows[0]).not.toHaveProperty("user_name");
    expect(rpc).toHaveBeenLastCalledWith("sfg_admin_list_transactions", {
      p_from: "2026-12-31T16:00:00.000Z",
      p_to: "2027-01-03T16:00:00.000Z",
      p_type: "purchase",
      p_status: "completed",
      p_limit: 500,
      p_offset: 500,
    });
  });
  it("A6 keeps free-form details out of the audit viewer", async () => {
    const { api, login } = mock();
    await login();
    const [event] = await api.audit();
    expect(event.event).toBe("ADMIN_PROFILE_STATE_CHANGED");
    expect(event).not.toHaveProperty("detail");
  });
});
