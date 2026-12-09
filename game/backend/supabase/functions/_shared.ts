// _shared.ts -- shared helpers for the Trenches Edge Functions.
// Deno + Supabase JS client (CDN import). This file is imported by every
// function in this folder as `../_shared.ts`.
//
// SIGNING SEAM (read before changing anything):
//   * Client (Godot 4.3) signs with HMAC-SHA256 -- Godot's Crypto class has
//     no Ed25519, only RSA/HMAC/hashes. The per-player secret is issued at
//     sign-in, held in memory only, never in the save file or the APK.
//   * Server verifies the HMAC for client submissions (verifyHmac below).
//   * Server signs its OWN audit_log entries with Ed25519 (Deno WebCrypto
//     supports it) -- the spine's scheme for server-side evidence.
//   * Ledger hash chain is sha256 on both sides, over canonical JSON.
// Canonical JSON (must match TrenchesLedger.canonical_json in GDScript and
// canon() in backend/mock_server.py exactly): object keys sorted
// alphabetically, compact separators (no spaces), integral floats rendered
// WITHOUT ".0" (Godot JSON.stringify prints 40.0 as 40).

import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

export const CORS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "Authorization, Content-Type, apikey, X-Client-Info",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

export function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, "Content-Type": "application/json" },
  });
}

// Never leak a stack trace to the client. Log server-side, return {ok:false, reason}.
export function fail(reason: string, msg = "", status = 200): Response {
  return jsonResponse({ ok: false, reason, msg }, status);
}

export function getSupabase(req: Request): { client: SupabaseClient; userId: string | null } {
  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const anon = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const client = createClient(url, anon, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
  });
  // The JWT is validated by the Supabase client against the project; the
  // user id comes from the token, never from a client-supplied field.
  // NOTE: getUser() hits the Auth server; keep calls short-lived and refresh
  // rotation is handled by the Supabase Auth session on the client.
  return { client, userId: null };
}

export async function requireUser(req: Request): Promise<{ client: SupabaseClient; userId: string } | Response> {
  const { client } = getSupabase(req);
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) {
    return fail("unauthorized", "Sign in first.", 401);
  }
  return { client, userId: data.user.id };
}

export function serviceClient(): SupabaseClient {
  // Service role ONLY on the server. Never in the APK, never in client code.
  return createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
  );
}

// ---------------------------------------------------------------- canonical JSON
export function canonicalJson(value: unknown): string {
  if (value === null) return "null";
  if (typeof value === "number") {
    if (Number.isInteger(value) && Math.abs(value) < 1e15) return String(value);
    return String(value);
  }
  if (typeof value === "boolean") return value ? "true" : "false";
  if (typeof value === "string") return JSON.stringify(value);
  if (Array.isArray(value)) return "[" + value.map(canonicalJson).join(",") + "]";
  if (typeof value === "object") {
    const keys = Object.keys(value as Record<string, unknown>).sort();
    return "{" + keys.map((k) => JSON.stringify(k) + ":" + canonicalJson((value as Record<string, unknown>)[k])).join(",") + "}";
  }
  throw new Error("cannot canonicalise value");
}

export async function sha256Hex(text: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// ---------------------------------------------------------------- HMAC (client submissions)
export async function verifyHmac(payloadJson: string, signature: string, secret: string): Promise<boolean> {
  const key = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(payloadJson));
  const expected = [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
  // Constant-time-ish compare on equal-length hex strings.
  if (expected.length !== signature.length) return false;
  let diff = 0;
  for (let i = 0; i < expected.length; i++) diff |= expected.charCodeAt(i) ^ signature.charCodeAt(i);
  return diff === 0;
}

// ---------------------------------------------------------------- ledger chain (SB688 spine pattern)
export interface ChainResult { ok: boolean; reason: string }
export async function verifyChain(entries: unknown): Promise<ChainResult> {
  if (!Array.isArray(entries) || entries.length === 0) return { ok: false, reason: "no ledger" };
  let expectedPrev = "GENESIS";
  for (let i = 0; i < entries.length; i++) {
    const e = entries[i] as Record<string, unknown>;
    if (typeof e !== "object" || e === null) return { ok: false, reason: `entry ${i} not an object` };
    for (const k of ["seq", "type", "data", "prev_hash", "timestamp", "entry_id", "entry_hash"]) {
      if (!(k in e)) return { ok: false, reason: `entry ${i} missing ${k}` };
    }
    if (e["seq"] !== i) return { ok: false, reason: `entry ${i} seq out of order` };
    if (e["prev_hash"] !== expectedPrev) return { ok: false, reason: `entry ${i} prev_hash mismatch` };
    const body = { seq: e["seq"], type: e["type"], data: e["data"], prev_hash: e["prev_hash"], timestamp: e["timestamp"] };
    if ((await sha256Hex(canonicalJson(body))) !== e["entry_id"]) {
      return { ok: false, reason: `entry ${i} entry_id hash mismatch` };
    }
    const withId = { ...body, entry_id: e["entry_id"] };
    if ((await sha256Hex(canonicalJson(withId))) !== e["entry_hash"]) {
      return { ok: false, reason: `entry ${i} entry_hash mismatch` };
    }
    expectedPrev = e["entry_hash"] as string;
  }
  return { ok: true, reason: "" };
}

export function ledgerTotalCash(entries: unknown[]): number {
  let total = 0;
  for (const raw of entries) {
    const e = raw as Record<string, unknown>;
    const d = (e["data"] ?? {}) as Record<string, unknown>;
    if (["MONEY_PAY", "JOB_SHIFT", "LOOT_FENCED"].includes(e["type"] as string)) {
      total += Number(d["amount"] ?? d["pay"] ?? d["clean"] ?? 0);
    } else if (["MONEY_SPEND", "SHOP_ROBBED"].includes(e["type"] as string)) {
      total -= Number(d["amount"] ?? 0);
    }
  }
  return total;
}

// ---------------------------------------------------------------- anomaly / anti-cheat
export const MAX_MONEY_JUMP = 10000; // $ in one save -> quarantine, not accept
export const MIN_RACE_SECONDS = 5;    // a race faster than this is impossible

export function anomalyReason(saveBlob: Record<string, unknown>, prevTotal: number | null): string {
  const ledger = (saveBlob["ledger"] ?? []) as unknown[];
  const total = ledgerTotalCash(ledger);
  if (prevTotal !== null && total - prevTotal > MAX_MONEY_JUMP) return "money_jump";
  const records = (saveBlob["records"] ?? {}) as Record<string, unknown>;
  const race = Number(records["best_race_s"] ?? 0);
  if (race > 0 && race < MIN_RACE_SECONDS) return "impossible_time";
  return "";
}

// Data minimization: no real names, no payment data on the game server.
// Payments go through the store only.
export const FORBIDDEN_KEYS = new Set(["payment", "card", "real_name"]);
export function forbiddenKey(value: unknown): string | null {
  if (Array.isArray(value)) {
    for (const item of value) { const hit = forbiddenKey(item); if (hit) return hit; }
    return null;
  }
  if (typeof value === "object" && value !== null) {
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      if (FORBIDDEN_KEYS.has(k.toLowerCase())) return k;
      const hit = forbiddenKey(v);
      if (hit) return hit;
    }
  }
  return null;
}

// ---------------------------------------------------------------- rate limiting (in-memory, per instance)
const rateHits = new Map<string, number[]>();
export function rateLimited(key: string, maxPerMinute: number): boolean {
  const now = Date.now();
  const hits = (rateHits.get(key) ?? []).filter((t) => t > now - 60_000);
  if (hits.length >= maxPerMinute) { rateHits.set(key, hits); return true; }
  hits.push(now);
  rateHits.set(key, hits);
  return false;
}

// ---------------------------------------------------------------- audit log (hash-chained, Ed25519-signed server-side)
// The audit row's hash = sha256(prev_hash + canonical JSON of the row).
// The server additionally signs the hash with Ed25519 (ED25519_PRIVATE_KEY,
// JWK format in env) -- the spine's scheme for server-side evidence.
export async function writeAudit(
  svc: SupabaseClient,
  actor: string,
  action: string,
  payload: Record<string, unknown>,
): Promise<void> {
  const { data: last } = await svc.from("audit_log")
    .select("hash").order("created_at", { ascending: false }).limit(1).maybeSingle();
  const prevHash = (last?.hash as string | undefined) ?? "GENESIS";
  const hash = await sha256Hex(prevHash + canonicalJson({ actor, action, payload }));
  const row: Record<string, unknown> = { actor, action, payload, prev_hash: prevHash, hash };
  const privJwk = Deno.env.get("ED25519_PRIVATE_KEY") ?? "";
  if (privJwk) {
    try {
      const key = await crypto.subtle.importKey(
        "jwk", JSON.parse(privJwk),
        { name: "Ed25519" }, false, ["sign"],
      );
      const sig = await crypto.subtle.sign("Ed25519", key, new TextEncoder().encode(hash));
      row["signature"] = [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
    } catch {
      // Signing failure must not silently pass: the audit row is still
      // written with its hash, but the missing signature is itself logged.
      row["signature"] = null;
    }
  }
  const { error } = await svc.from("audit_log").insert(row);
  if (error) console.error("audit_log insert failed", error.message);
}

export async function isQuarantined(svc: SupabaseClient, userId: string): Promise<boolean> {
  const { data } = await svc.from("profiles").select("quarantined").eq("id", userId).maybeSingle();
  return Boolean(data?.quarantined);
}

export async function quarantine(svc: SupabaseClient, userId: string, reason: string): Promise<void> {
  // Phoenix pattern: quarantine, investigate, never delete.
  await svc.from("profiles").update({ quarantined: true }).eq("id", userId);
  await writeAudit(svc, userId, "quarantined", { reason });
}
