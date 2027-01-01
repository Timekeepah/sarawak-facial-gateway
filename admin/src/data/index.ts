import { createDemo } from "./demo";
import type { AdminData } from "./types";

// Single composition point. The demo never creates a client or contacts Supabase.
// Pass these public values to the staff adapter once the contract is approved.
export const supabaseConfig = {
  url: import.meta.env.VITE_SUPABASE_URL,
  publishableKey: import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY,
};

export const admin: AdminData = createDemo(() => window.sessionStorage);
