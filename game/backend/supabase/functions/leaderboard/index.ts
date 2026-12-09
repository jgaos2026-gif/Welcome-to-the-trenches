// leaderboard/index.ts -- server-computed leaderboard, verified saves only.
// GET  -> top 20 verified rows (public read).
// POST -> recompute THIS player's rank_score from their verified saves only.
//        Never trusts a client-reported total: the score is derived from the
//        stored, chain-verified save's records.total_earned.

import {
  CORS, fail, jsonResponse, requireUser, serviceClient,
  verifyChain, rateLimited, writeAudit, isQuarantined,
} from "../_shared.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  const svc = serviceClient();

  if (req.method === "GET") {
    const { data, error } = await svc.from("leaderboard")
      .select("owner, rank_score, verified, created_at")
      .eq("verified", true).order("rank_score", { ascending: false }).limit(20);
    if (error) { console.error(error.message); return fail("internal", "Could not read the leaderboard."); }
    return jsonResponse({ ok: true, rows: data ?? [] });
  }

  if (req.method !== "POST") return fail("method_not_allowed", "", 405);
  const authed = await requireUser(req);
  if (authed instanceof Response) return authed;
  const { userId } = authed;
  if (rateLimited(`leaderboard:${userId}`, 10)) {
    return fail("rate_limited", "Too many requests -- slow down.", 429);
  }
  if (await isQuarantined(svc, userId)) {
    return jsonResponse({ ok: false, reason: "quarantined" });
  }

  const { data: save } = await svc.from("saves").select("save_blob, chain_ok")
    .eq("owner", userId).order("updated_at", { ascending: false }).limit(1).maybeSingle();
  if (!save) {
    return jsonResponse({ ok: false, reason: "no_verified_save", msg: "No verified save on file." });
  }
  const blob = save["save_blob"] as Record<string, unknown>;
  const chain = await verifyChain((blob["ledger"] ?? []) as unknown[]);
  if (!chain.ok || !save["chain_ok"]) {
    return jsonResponse({ ok: false, reason: "bad_chain", msg: "Stored save failed verification." });
  }
  // Server-computed: total_earned comes from the verified save, not the request.
  const records = (blob["records"] ?? {}) as Record<string, unknown>;
  const score = Math.floor(Number(records["total_earned"] ?? 0));
  const { error } = await svc.from("leaderboard").upsert(
    { owner: userId, rank_score: score, source_events: blob["ledger"], verified: true },
    { onConflict: "owner" },
  );
  if (error) { console.error(error.message); return fail("internal", "Could not update the leaderboard."); }
  await writeAudit(svc, userId, "leaderboard_recompute", { rank_score: score });
  return jsonResponse({ ok: true, rank_score: score });
});
