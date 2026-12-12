// Supabase Edge Function entrypoint for `llm-proxy` (Increment I5 — Cloud).
// Upstream LLM API keys live strictly in Supabase Function Secrets.

import { handleLlmProxyRequest, SlidingWindowRateLimiter } from "./handler.ts";

const env = Deno.env.toObject();
const parsedLimit = Number.parseInt(env.LLM_PROXY_RATE_LIMIT_PER_MIN ?? "", 10);
const rateLimiter = new SlidingWindowRateLimiter(
  Number.isFinite(parsedLimit) && parsedLimit > 0 ? parsedLimit : 30,
);

Deno.serve((req: Request): Promise<Response> =>
  handleLlmProxyRequest(req, { env, rateLimiter }),
);
