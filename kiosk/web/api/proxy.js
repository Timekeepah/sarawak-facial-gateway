const ALLOWED_PATHS = new Set([
  "/pay/session",
  "/pay/identify",
  "/pay/identity/confirm",
  "/pay/confirm",
  "/pay/cancel",
]);

export default {
  async fetch(request) {
    const trustedBase = process.env.TRUSTED_API_BASE_URL?.replace(/\/$/, "");
    const kioskKey = process.env.SFG_KIOSK_KEY;
    if (!trustedBase || !kioskKey) {
      return Response.json(
        { error: "trusted_service_unavailable", message: "The trusted kiosk service is not configured." },
        { status: 503 },
      );
    }

    const path = new URL(request.url).searchParams.get("path");
    if (!path || !ALLOWED_PATHS.has(path)) {
      return Response.json({ error: "not_found", message: "The kiosk route was not found." }, { status: 404 });
    }

    const headers = new Headers({ "X-Kiosk-Key": kioskKey, accept: "application/json" });
    const contentType = request.headers.get("content-type");
    if (contentType) headers.set("content-type", contentType);

    try {
      const upstream = await fetch(`${trustedBase}${path}`, {
        method: request.method,
        headers,
        body: ["GET", "HEAD"].includes(request.method) ? undefined : await request.arrayBuffer(),
      });
      const responseHeaders = new Headers({
        "Cache-Control": "no-store",
        "Content-Type": upstream.headers.get("content-type") || "application/json",
      });
      return new Response(await upstream.arrayBuffer(), { status: upstream.status, headers: responseHeaders });
    } catch {
      return Response.json(
        { error: "trusted_service_unavailable", message: "The trusted kiosk service could not be reached." },
        { status: 503 },
      );
    }
  },
};
