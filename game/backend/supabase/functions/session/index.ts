// session/index.ts -- multiplayer sessions (matchmaking).
// POST { action: "join" | "leave", mode?, session_id? }:
//   join: join the first open session of the requested mode, else create one.
//   leave: remove the player; an empty session closes.
// GET ?id=<session_id> -> session state (only if the player is in it --
//   enforced by RLS on the table and re-checked here).
// Returns the session + the players. Never exposes sessions the caller is
// not part of.

import {
  CORS, fail, jsonResponse, requireUser, serviceClient,
  rateLimited, writeAudit,
} from "../_shared.ts";

const MAX_PLAYERS = 4;

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  const authed = await requireUser(req);
  if (authed instanceof Response) return authed;
  const { userId } = authed;
  const svc = serviceClient();
  if (rateLimited(`session:${userId}`, 20)) {
    return fail("rate_limited", "Too many requests -- slow down.", 429);
  }

  if (req.method === "GET") {
    const id = new URL(req.url).searchParams.get("id") ?? "";
    const { data: sess, error } = await svc.from("sessions").select("*").eq("id", id).maybeSingle();
    if (error || !sess) return fail("not_found", "Session not found.", 404);
    const players = (sess["players"] ?? []) as string[];
    if (sess["host"] !== userId && !players.includes(userId)) {
      return fail("forbidden", "You are not in this session.", 403);
    }
    return jsonResponse({ ok: true, session: sess });
  }

  if (req.method !== "POST") return fail("method_not_allowed", "", 405);
  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return fail("bad_json", "Request body is not valid JSON.", 400); }
  const action = String(body["action"] ?? "");
  const mode = String(body["mode"] ?? "co-op").slice(0, 32);

  if (action === "join") {
    const { data: open } = await svc.from("sessions").select("*")
      .eq("mode", mode).eq("state", "open").order("created_at", { ascending: true }).limit(10);
    for (const sess of open ?? []) {
      const players = (sess["players"] ?? []) as string[];
      if (players.length < MAX_PLAYERS) {
        const next = players.includes(userId) ? players : [...players, userId];
        await svc.from("sessions").update({ players: next }).eq("id", sess["id"]);
        await writeAudit(svc, userId, "session_join", { session_id: sess["id"] });
        return jsonResponse({ ok: true, session: { ...sess, players: next }, created: false });
      }
    }
    const { data: created, error } = await svc.from("sessions").insert(
      { host: userId, mode, players: [userId], state: "open" },
    ).select().single();
    if (error || !created) { console.error(error?.message); return fail("internal", "Could not create a session."); }
    await writeAudit(svc, userId, "session_create", { session_id: created["id"], mode });
    return jsonResponse({ ok: true, session: created, created: true });
  }

  if (action === "leave") {
    const sessionId = String(body["session_id"] ?? "");
    const { data: sess } = await svc.from("sessions").select("*").eq("id", sessionId).maybeSingle();
    if (!sess) return fail("not_found", "Session not found.", 404);
    const players = ((sess["players"] ?? []) as string[]).filter((p) => p !== userId);
    const state = players.length === 0 ? "closed" : sess["state"];
    await svc.from("sessions").update({ players, state }).eq("id", sessionId);
    return jsonResponse({ ok: true, session: { ...sess, players, state } });
  }

  return fail("bad_action", "action must be join or leave.", 400);
});
