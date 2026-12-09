// feed/index.ts -- the shared Block feed.
// GET  ?limit&offset -> moderated feed posts, newest first (paginated).
// POST { body, kind? } -> create a post. Rules, all server-side:
//   * max 280 characters (also a DB CHECK constraint),
//   * max 5 posts/hour per author (edge check + DB trigger),
//   * a post starts UNMODERATED and is only visible after moderation.
// Empty posts and non-JSON bodies are rejected. Never a stack trace.

import {
  CORS, fail, jsonResponse, requireUser, serviceClient,
  rateLimited, writeAudit,
} from "../_shared.ts";

const FEED_MAX_LEN = 280;
const FEED_MAX_PER_HOUR = 5;

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  const svc = serviceClient();

  if (req.method === "GET") {
    const url = new URL(req.url);
    const limit = Math.max(1, Math.min(Number(url.searchParams.get("limit") ?? 20), 50));
    const offset = Math.max(0, Number(url.searchParams.get("offset") ?? 0));
    const { data, error, count } = await svc.from("feed_posts")
      .select("*", { count: "exact" }).eq("moderated", true)
      .order("created_at", { ascending: false }).range(offset, offset + limit - 1);
    if (error) { console.error(error.message); return fail("internal", "Could not read the feed."); }
    return jsonResponse({ ok: true, posts: data ?? [], total: count ?? 0 });
  }

  if (req.method !== "POST") return fail("method_not_allowed", "", 405);
  const authed = await requireUser(req);
  if (authed instanceof Response) return authed;
  const { userId } = authed;
  if (rateLimited(`feed:${userId}`, 10)) {
    return fail("rate_limited", "Too many requests -- slow down.", 429);
  }
  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return fail("bad_json", "Request body is not valid JSON.", 400); }
  const text = String(body["body"] ?? "");
  if (!text.trim()) return jsonResponse({ ok: false, reason: "empty_post" });
  if (text.length > FEED_MAX_LEN) {
    return jsonResponse({ ok: false, reason: "too_long", msg: `Posts are max ${FEED_MAX_LEN} characters.` });
  }
  // 5/hour per author (the DB trigger enforces the same rule).
  const hourAgo = new Date(Date.now() - 3_600_000).toISOString();
  const { count } = await svc.from("feed_posts").select("id", { count: "exact", head: true })
    .eq("author", userId).gte("created_at", hourAgo);
  if ((count ?? 0) >= FEED_MAX_PER_HOUR) {
    return jsonResponse({ ok: false, reason: "rate_limited", msg: `Max ${FEED_MAX_PER_HOUR} posts per hour.` });
  }
  const { data: post, error } = await svc.from("feed_posts").insert({
    author: userId, body: text.slice(0, FEED_MAX_LEN),
    kind: String(body["kind"] ?? "post").slice(0, 32),
    moderated: false, // visible only after moderation
  }).select().single();
  if (error) {
    // The DB trigger raises on the 6th post/hour; surface it as rate_limited.
    if (error.message.includes("rate limit")) {
      return jsonResponse({ ok: false, reason: "rate_limited", msg: `Max ${FEED_MAX_PER_HOUR} posts per hour.` });
    }
    console.error(error.message);
    return fail("internal", "Could not create the post.");
  }
  await writeAudit(svc, userId, "feed_post", { post_id: post["id"] });
  return jsonResponse({ ok: true, post, msg: "Posted -- visible after moderation." });
});
