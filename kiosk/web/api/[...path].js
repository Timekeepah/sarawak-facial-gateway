export const config = { api: { bodyParser: false } };

const readBody = async (request) => {
  const chunks = [];
  for await (const chunk of request) chunks.push(chunk);
  return Buffer.concat(chunks);
};

export default async function handler(request, response) {
  const trustedBase = process.env.TRUSTED_API_BASE_URL?.replace(/\/$/, "");
  const kioskKey = process.env.SFG_KIOSK_KEY;
  if (!trustedBase || !kioskKey) {
    return response.status(503).json({
      error: "trusted_service_unavailable",
      message: "The trusted kiosk service is not configured.",
    });
  }

  const segments = Array.isArray(request.query.path)
    ? request.query.path
    : [request.query.path].filter(Boolean);
  const target = `${trustedBase}/${segments.map(encodeURIComponent).join("/")}`;
  const headers = {
    "X-Kiosk-Key": kioskKey,
    accept: request.headers.accept || "application/json",
  };
  if (request.headers["content-type"]) headers["content-type"] = request.headers["content-type"];

  try {
    const upstream = await fetch(target, {
      method: request.method,
      headers,
      body: ["GET", "HEAD"].includes(request.method) ? undefined : await readBody(request),
    });
    const payload = Buffer.from(await upstream.arrayBuffer());
    response.status(upstream.status);
    response.setHeader("Cache-Control", "no-store");
    response.setHeader("Content-Type", upstream.headers.get("content-type") || "application/json");
    return response.send(payload);
  } catch {
    return response.status(503).json({
      error: "trusted_service_unavailable",
      message: "The trusted kiosk service could not be reached.",
    });
  }
}
