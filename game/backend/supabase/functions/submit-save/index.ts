// submit-save/index.ts -- accept a signed cloud save.
// POST { save_blob, signature, ledger_head } -> { ok, reason }.
// Verifies (in order): JWT, quarantine, HMAC signature, forbidden keys
// (data minimization), ledger hash chain, ledger_head match, anomaly check.
// A broken chain or an impossible money jump is REJECTED (jump -> quarantine).
// Never returns a stack trace. Never trusts a client-reported total.

import {
  CORS, fail, jsonResponse, requireUser, serviceClient,
  canonicalJson, verifyHmac, verifyChain, anomalyReason, ledgerTotalCash,
  forbiddenKey, rateLimited, writeAudit, isQuarantined, quarantine,
} from "../_shared.ts";

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return fail("method_not_allowed", "", 405);

  const authed = await requireUser(req);
  if (authed instanceof Response) return authed;
  const { userId } = authed;
  const svc = serviceClient();

  if (rateLimited(`submit-save:${userId}`, 10)) {
    return fail("rate_limited", "Too many requests -- slow down.", 429);
  }
  if (await isQuarantined(svc, userId)) {
    return jsonResponse({ ok: false, reason: "quarantined", msg: "Account quarantined -- investigate, never delete." });
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return fail("bad_json", "Request body is not valid JSON.", 400);
  }
  const saveBlob = body["save_blob"] as Record<string, unknown> | undefined;
  const signature = String(body["signature"] ?? "");
  const ledgerHead = String(body["ledger_head"] ?? "");
  if (!saveBlob || typeof saveBlob !== "object" || !signature || !ledgerHead) {
    return fail("bad_request", "save_blob, signature and ledger_head are required.", 400);
  }

  // 1. HMAC-SHA256: the client signs canonical JSON of save_blob with the
  // per-player secret issued at sign-in (EDGE_SECRET-derived, server-side).
  const secret = Deno.env.get("EDGE_SECRET") ?? "";
  const payloadJson = canonicalJson(saveBlob);
  if (!(await verifyHmac(payloadJson, signature, secret))) {
    await writeAudit(svc, userId, "submit_save_rejected", { reason: "bad_signature" });
    return jsonResponse({ ok: false, reason: "bad_signature", msg: "Signature verification failed." });
  }

  // 2. Data minimization: no payment / card / real-name data on the server.
  const hit = forbiddenKey(saveBlob);
  if (hit) {
    await writeAudit(svc, userId, "submit_save_rejected", { reason: "forbidden_key", key: hit });
    return jsonResponse({ ok: false, reason: "forbidden_key", msg: `Save contains forbidden key: ${hit}.` });
  }

  // 3. Ledger hash chain (the spine's proof). A broken chain is never trusted.
  const ledger = (saveBlob["ledger"] ?? []) as unknown[];
  const chain = await verifyChain(ledger);
  if (!chain.ok) {
    await writeAudit(svc, userId, "submit_save_rejected", { reason: "bad_chain", detail: chain.reason });
    return jsonResponse({ ok: false, reason: "bad_chain", msg: `Ledger chain failed: ${chain.reason}.` });
  }
  const last = ledger[ledger.length - 1] as Record<string, unknown>;
  if (last["entry_hash"] !== ledgerHead) {
    return jsonResponse({ ok: false, reason: "bad_chain", msg: "ledger_head does not match the chain head." });
  }

  // 4. Anomaly check against the player's last accepted total.
  const { data: prev } = await svc.from("saves").select("save_blob")
    .eq("owner", userId).order("updated_at", { ascending: false }).limit(1).maybeSingle();
  const prevTotal = prev ? ledgerTotalCash(
    ((prev["save_blob"] as Record<string, unknown>)["ledger"] ?? []) as unknown[],
  ) : null;
  const anomaly = anomalyReason(saveBlob, prevTotal);
  if (anomaly) {
    await quarantine(svc, userId, anomaly);
    return jsonResponse({ ok: false, reason: "quarantined", msg: `Impossible ${anomaly} -- account quarantined for review.` });
  }

  // 5. Store the save (upsert by owner) and audit it.
  const { error } = await svc.from("saves").upsert(
    { owner: userId, save_blob: saveBlob, ledger_head: ledgerHead, chain_ok: true },
    { onConflict: "owner" },
  );
  if (error) {
    console.error("saves upsert failed", error.message);
    return fail("internal", "Could not store the save.");
  }
  await writeAudit(svc, userId, "save_accepted", { ledger_head: ledgerHead, entries: ledger.length });
  return jsonResponse({ ok: true, reason: "accepted", ledger_head: ledgerHead });
});
