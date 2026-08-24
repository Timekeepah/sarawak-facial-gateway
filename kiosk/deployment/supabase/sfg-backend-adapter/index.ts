import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const expectedTokenHash = "5e51358fa593c79c171be957751226d3dc460a6af5777a2871960842f1097fe4";

async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

function json(value: unknown, status = 200): Response {
  return new Response(JSON.stringify(value), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const backendKey = request.headers.get("x-sfg-backend-key") ?? "";
  if (!backendKey || await sha256(backendKey) !== expectedTokenHash) return json({ error: "unauthorized" }, 401);

  try {
    const body = await request.json() as Record<string, unknown>;
    const client = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
      { auth: { persistSession: false, autoRefreshToken: false } },
    );
    let fn = "";
    let args: Record<string, unknown> = {};
    switch (body.action) {
      case "get_kiosk": fn = "sfg_backend_get_kiosk"; args = { p_kiosk_id: body.kiosk_id }; break;
      case "load_templates": fn = "sfg_backend_load_templates"; args = { p_encryption_version: body.encryption_version }; break;
      case "grant_consent": fn = "sfg_backend_grant_consent"; args = { p_citizen_id: body.citizen_id }; break;
      case "confirm_details": fn = "sfg_backend_confirm_details"; args = { p_citizen_id: body.citizen_id, p_full_name: body.full_name, p_ic: body.ic }; break;
      case "save_template": fn = "sfg_backend_save_template"; args = { p_citizen_id: body.citizen_id, p_encrypted_payload: body.encrypted_payload, p_nonce: body.nonce, p_compatibility_fingerprint: body.compatibility_fingerprint, p_encryption_version: body.encryption_version }; break;
      case "set_pin": fn = "sfg_backend_set_pin"; args = { p_citizen_id: body.citizen_id, p_pin: body.pin }; break;
      case "verify_pin": fn = "sfg_backend_verify_pin"; args = { p_citizen_id: body.citizen_id, p_pin: body.pin }; break;
      case "record_audit": fn = "sfg_backend_record_audit"; args = { p_correlation_id: body.correlation_id, p_citizen_id: body.citizen_id, p_kiosk_id: body.kiosk_id }; break;
      default: return json({ error: "action_not_allowed" }, 400);
    }
    const { data, error } = await client.rpc(fn, args);
    if (error) return json({ error: "database_operation_failed" }, 503);
    if (body.action === "get_kiosk") return json({ kiosk: data });
    if (body.action === "load_templates") return json({ templates: data });
    return json(data ?? {});
  } catch {
    return json({ error: "adapter_failure" }, 503);
  }
});
