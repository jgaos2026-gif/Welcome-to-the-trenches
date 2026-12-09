// live-events/index.ts -- real-date live events.
// GET  -> currently active live events (filtered by the REAL date/time --
//        events are keyed to real dates, e.g. July 4th fireworks, Christmas).
// POST { action: "claim", event_key } -> claim an event reward. The server
//        verifies the event is active TODAY and the player has a verified
//        ledger on file. Never trusts the client's clock.

import {
  CORS, fail, jsonResponse, requireUser, serviceClient,
  verifyChain, rateLimited, writeAudit,
} from "../_shared.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  const svc = serviceClient();

  if (req.method === "GET") {
    const now = new Date().toISOString();
    const { data, error } = await svc.from("live_events").select("*")
      .lte("starts_at", now).gte("ends_at", now).order("starts_at", { ascending: true });
    if (error) { console.error(error.message); return fail("internal", "Could not read live events."); }
    return jsonResponse({ ok: true, events: data ?? [] });
  }

  if (req.method !== "POST") return fail("method_not_allowed", "", 405);
  const authed = await requireUser(req);
  if (authed instanceof Response) return authed;
  const { userId } = authed;
  if (rateLimited(`live-events:${userId}`, 10)) {
    return fail("rate_limited", "Too many requests -- slow down.", 429);
  }
  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return fail("bad_json", "Request body is not valid JSON.", 400); }
  if (body["action"] !== "claim") return fail("bad_action", "action must be claim.", 400);
  const eventKey = String(body["event_key"] ?? "");

  const { data: ev } = await svc.from("live_events").select("*").eq("event_key", eventKey).maybeSingle();
  if (!ev) return fail("not_found", "Event not found.", 404);
  const now = new Date();
  if (!(new Date(ev["starts_at"] as string) <= now && now <= new Date(ev["ends_at"] as string))) {
    return jsonResponse({ ok: false, reason: "event_not_active", msg: "That event is not active today." });
  }
  const { data: save } = await svc.from("saves").select("save_blob")
    .eq("owner", userId).order("updated_at", { ascending: false }).limit(1).maybeSingle();
  const ledger = ((save?.["save_blob"] as Record<string, unknown> | undefined)?.["ledger"] ?? []) as unknown[];
  const chain = await verifyChain(ledger);
  if (!save || !chain.ok) {
    return jsonResponse({ ok: false, reason: "no_verified_save", msg: "Claim needs a verified save on file." });
  }
  await writeAudit(svc, userId, "event_claim", { event_key: eventKey });
  return jsonResponse({ ok: true, reward: ev["payload"] });
});
