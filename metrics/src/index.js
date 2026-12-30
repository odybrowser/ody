import { capture, isSettled, pseudonym } from "./posthog.js";
import { MAX_BODY_BYTES, parse } from "./schema.js";

const PATH = "/v1/events";
const RETRYABLE = [404, 408, 429, 500, 502, 503, 504];

const answer = (status, headers = {}) =>
  new Response(null, { status, headers: { "Cache-Control": "no-store", ...headers } });

async function read(request) {
  const declared = Number(request.headers.get("Content-Length"));
  if (!(declared > 0 && declared <= MAX_BODY_BYTES)) return null;
  const bytes = await request.arrayBuffer();
  if (bytes.byteLength > MAX_BODY_BYTES) return null;
  try {
    return JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes));
  } catch {
    return null;
  }
}

async function allows(limiter, key) {
  return (await limiter.limit({ key })).success;
}

export default {
  async fetch(request, env) {
    if (new URL(request.url).pathname !== PATH) return answer(404);
    if (request.method !== "POST") return answer(405, { Allow: "POST" });
    if (!/^application\/json\b/i.test(request.headers.get("Content-Type") ?? "")) return answer(415);
    if (!env.POSTHOG_TOKEN || !env.POSTHOG_HOST || !env.INSTALLATION_SECRET) return answer(503);

    const address = request.headers.get("CF-Connecting-IP") ?? "unknown";
    if (!(await allows(env.ADDRESS_LIMITER, address))) return answer(429, { "Retry-After": "60" });

    const now = Date.now();
    const upload = parse(await read(request), now);
    if (!upload) return answer(400);
    if (!(await allows(env.INSTALLATION_LIMITER, upload.installation))) return answer(429, { "Retry-After": "60" });

    const distinctId = await pseudonym(upload.installation, env.INSTALLATION_SECRET);
    try {
      const response = await fetch(capture(upload.events, distinctId, env, now));
      if (await isSettled(response, upload.events)) return answer(202);
      if (response.status !== 200 && !RETRYABLE.includes(response.status)) return answer(502);
      const wait = response.headers.get("Retry-After");
      return answer(503, /^\d{1,5}$/.test(wait ?? "") ? { "Retry-After": wait } : {});
    } catch {
      return answer(503);
    }
  },
};
