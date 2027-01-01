import { createClient } from "@supabase/supabase-js";
import { createDemo } from "./demo";
import { AdminError } from "./errors";
import { createSupabase } from "./supabase";
import type { AdminData } from "./types";

export const demo = import.meta.env.MODE !== "supabase";
export const accessLost = new EventTarget();

function client() {
  const url = import.meta.env.VITE_SUPABASE_URL;
  const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;
  if (!url?.startsWith("https://") || !key?.startsWith("sb_publishable_")) {
    throw new AdminError("Missing Supabase URL or publishable key. Check the build settings.");
  }
  return createClient(url, key, {
    auth: { persistSession: false, detectSessionInUrl: false, autoRefreshToken: true },
  });
}
export const admin: AdminData = demo
  ? createDemo(() => window.sessionStorage)
  : createSupabase(client, (message) =>
      accessLost.dispatchEvent(new CustomEvent("lost", { detail: message })),
    );
