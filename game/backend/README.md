# Trenches Backend — v1.1 (Supabase + Godot client)

Full-stack backend + security layer for **Welcome to the Trenches** (Godot 4.3,
GL Compatibility, package `com.jga.trenches`). **Additive only**: the game
plays fully offline (John's Nov 16 rule — "everything works with no data")
and local-first. This backend adds multiplayer, cloud saves, leaderboards,
the shared Block feed, and live events. It **never** gates single-player.
When offline, the local versions keep working and sync later.

Built on the existing integrity architecture: the SB688 spine, SB689
verification, SB712 quorum, Phoenix recovery, Ed25519 signed evidence.
The white paper's law: **"No unverified state becomes trusted state."**

## What lives here

| Path | What it is |
|---|---|
| `supabase/migrations/001_init.sql` | Postgres tables + RLS + functions (see below) |
| `supabase/functions/_shared.ts` | CORS, JSON helper, HMAC + chain verification, anomaly check, rate limiter, audit writer |
| `supabase/functions/submit-save/index.ts` | Signed cloud-save intake |
| `supabase/functions/leaderboard/index.ts` | Server-computed top 20 / recompute |
| `supabase/functions/session/index.ts` | Multiplayer matchmaking (join first open, else create) |
| `supabase/functions/live-events/index.ts` | Real-date events + reward claims |
| `supabase/functions/feed/index.ts` | Shared Block feed (moderated, rate-limited) |
| `mock_server.py` | Stdlib-only Python mock of the Edge Functions on localhost:8765 (testing) |
| `../scripts/online.gd` | Godot client (`TrenchesOnline`, `RefCounted`) |
| `../tests/test_backend.gd` | Headless Godot tests against the mock |

## Tables (migration 001)

- **profiles** — `id` (= `auth.users` id), `display_name`, `quarantined` (Phoenix pattern: quarantine, investigate, never delete), `created_at`. RLS: own row only.
- **saves** — `owner`, `save_blob` (jsonb), `ledger_head`, `chain_ok`. RLS: owner only.
- **leaderboard** — `owner`, `rank_score`, `source_events`, `verified`. Public read of verified rows; **no client writes** — the edge function recomputes from verified saves only.
- **sessions** — `host`, `mode`, `players` (jsonb), `state` (`open`/`in_progress`/`closed`). RLS: read only sessions you are in.
- **feed_posts** — `author`, `body` (max 280 chars, DB CHECK), `kind`, `likes`, `moderated` (default false). Public read of moderated posts only; author writes own rows; **max 5 posts/hour per author** (edge check + DB trigger).
- **live_events** — `event_key` unique, `title`, `starts_at`, `ends_at`, `payload`. Public read. Seeded: July 4th fireworks, Christmas.
- **audit_log** — append-only, hash-chained (`hash = sha256(prev_hash + canonical JSON)`), same ledger pattern as `scripts/ledger.gd`. Insert via service role only; read own rows; no UPDATE/DELETE policy on purpose.

## The signing seam (read this first)

Godot 4.3's `Crypto` class has **no Ed25519** (only RSA/HMAC/hashes), so the
client and server sign different things:

| Side | Scheme | What it signs |
|---|---|---|
| **Client** (Godot) | **HMAC-SHA256** (`Crypto.hmac_digest`, verified against the 4.3 binary) | The canonical JSON of the save blob, with a per-player secret issued at sign-in. Held in memory only — never in the save file or the APK. |
| **Server** (Edge Functions) | **HMAC verification** for client submissions + **Ed25519** (Deno WebCrypto) for its own `audit_log` entries | Audit rows are hash-chained and Ed25519-signed server-side — the spine's scheme for server-side evidence. |
| **Both** | **sha256 hash chain** over canonical JSON | Every ledger entry: `entry_id = sha256(canon({seq,type,data,prev_hash,timestamp}))`, `entry_hash = sha256(canon(body + entry_id))`. |

**Canonical JSON** (must match in all three implementations —
`TrenchesLedger.canonical_json`, `_shared.ts` `canonicalJson`, `mock_server.py`
`canon()`): object keys sorted alphabetically, compact separators (no
spaces), integral floats rendered **without** `.0` (Godot prints `40.0` as
`40`). Verified byte-identical between Godot and the Python mock during
testing; the Deno implementation follows the same rules.

**Chain-check split (explicit):** Postgres `jsonb` cannot reproduce Godot's
canonical JSON, so `verify_save_chain()` in the SQL does the **structural**
check (seq order, `prev_hash` linkage, well-formed 64-hex hashes,
`ledger_head` match). The **cryptographic recompute** of every entry hash
runs in the Edge Function (`_shared.ts` `verifyChain`, Deno WebCrypto) and
in the mock. The SQL function is defense-in-depth, not the proof.

## Endpoints

| Function | Method | Contract |
|---|---|---|
| `/submit-save` | POST `{save_blob, signature, ledger_head}` | Verifies JWT → quarantine → HMAC → forbidden keys → chain → anomaly. Returns `{ok, reason}` — never a stack trace. |
| `/leaderboard` | GET / POST | GET: top 20 verified. POST: recompute **your** score from your verified save only. |
| `/session` | GET `?id=` / POST `{action: join\|leave, mode?, session_id?}` | Join first open session of the mode, else create. Max 4 players. |
| `/live-events` | GET / POST `{action: claim, event_key}` | GET: events active **today** (real date). POST claim: server checks the event is active today + a verified ledger on file. |
| `/feed` | GET `?limit&offset` / POST `{body, kind?}` | GET: moderated posts, newest first. POST: ≤280 chars, ≤5/hour, starts unmoderated. |
| mock only | GET `/health`, GET `/saves?owner=` | Health; RLS simulation (cross-user read → 403). |

## Security (implemented + tested, not just documented)

- **TLS everywhere** for real servers; the client **refuses** any
  non-localhost `http://` URL (tested). `http://127.0.0.1` is allowed for
  the local mock only.
- **No secrets in the client**: no service key anywhere in the APK — anon key
  + RLS only. The client reads its config from `user://online_config.json`
  (a file the player creates, not shipped). Env vars hold every server secret.
- **Auth**: JWT sessions validated via the Supabase client in every edge
  function (`requireUser`); short-lived tokens, refresh rotation handled by
  Supabase Auth. The mock accepts `Bearer test-jwt` **for testing only**.
- **Server-side validation**: the server never trusts client-reported totals.
  Every money/rank/mission claim is re-checked against the submitted ledger
  hash chain; a broken chain or impossible jump is rejected.
- **Signed evidence**: client HMAC-SHA256 on every submission; server
  verifies before accepting anything; server audit rows Ed25519-signed.
- **Rate limiting + strict input validation**: mock enforces 10 req/min per
  client (11th → 429); edge functions enforce 5 feed posts/hour per author
  + 280-char limit + JSON schema checks on every endpoint.
- **Append-only audit log**: hash-chained (ledger pattern) in SQL + edge
  functions + mock (in-memory).
- **RLS**: players read/write only their own rows (SQL enforces it; the mock
  simulates it by keying rows by the test user id and rejecting cross-user
  reads — tested, 403).
- **Anti-cheat**: anomaly detection (money jump > $10,000 in one save,
  impossible race time < 5s) → **quarantine** the account (Phoenix pattern:
  quarantine, investigate, never delete). Quarantined accounts get
  `{ok:false, reason:"quarantined"}`.
- **Data minimization**: no real names, no payment data on the game server —
  payments go through the store only. `submit-save` rejects any save blob
  containing the keys `payment`, `card`, or `real_name` (tested).
- **Secrets env-only**: no real secrets in the repo or the APK. Placeholders
  only (`<YOUR_ANON_KEY>` etc.); the test secret `test-secret-do-not-ship`
  appears **only** in the mock + tests, labelled test-only.

## Deploy (needs John's Supabase project + keys)

```bash
# 1. Create a Supabase project (dashboard) and note the project URL.
# 2. Apply the migration (dashboard SQL editor, or CLI):
supabase db push        # or paste backend/supabase/migrations/001_init.sql
# 3. Set the Edge Function secrets (dashboard -> Edge Functions -> Secrets):
#    SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY (server only),
#    EDGE_SECRET (HMAC secret for client submissions),
#    ED25519_PRIVATE_KEY (JWK JSON, server-side audit signing)
# 4. Deploy the functions:
supabase functions deploy submit-save leaderboard session live-events feed
# 5. On the phone/player side, create user://online_config.json:
#    {"supabase_url": "https://<project>.supabase.co",
#     "anon_key": "<YOUR_ANON_KEY>"}
#    (jwt + hmac_secret are filled in at sign-in; the service key NEVER goes here.)
```

## Local verification (what was actually run on this VM)

Mock server (stdlib only, no installs):

```bash
python3 backend/mock_server.py --port 8765
```

Godot backend tests (mock must be running first):

```bash
~/workspace/tools/Godot_v4.3-stable_linux.x86_64 --headless \
  --path ~/workspace/goals/welcome-to-the-trenches-vr/files/trenches-godot \
  -s res://tests/test_backend.gd
```

### Security test results (mock, curl/python — all 9 attacks)

| # | Attack | Result |
|---|---|---|
| (a) | Valid signed save | **Accepted** (`ok:true`, `ledger_head` matches) |
| (b) | Tampered ledger chain (amount changed after signing, re-signed so only the chain check can catch it) | **Rejected** (`bad_chain`) |
| (c) | Bad HMAC signature | **Rejected** (`bad_signature`) |
| (d) | Impossible money jump (>$10,000 in one save) | **Rejected + quarantined** (`quarantined`; later requests for that user return `quarantined`) |
| (e) | 11 rapid requests from one client | **Rate-limited** (11th → HTTP 429 `rate_limited`) |
| (f) | Cross-user read (`GET /saves?owner=<other>`) | **Rejected** (HTTP 403 `forbidden`) |
| (g) | Save blob containing a `payment` key | **Rejected** (`forbidden_key`) |
| (h) | Feed post > 280 chars | **Rejected** (`too_long`) |
| (i) | 6 feed posts in one hour | **Rejected** (6th → `rate_limited`) |

Plus: unauthenticated request → 401; empty feed post → `empty_post`;
claim on an inactive event → `event_not_active`; leaderboard recompute
derives the score from the stored verified save, never the request body.

### What is verified locally vs what needs John's keys

- **Verified locally**: mock server validation logic (all 9 attacks above);
  Godot client HMAC (known test vector), offline fallbacks, URL refusal,
  mock round-trip (submit → leaderboard → feed → live events); TypeScript
  syntax of all six function files (Node strip-types check with Deno imports
  stubbed — see below); SQL sanity check (balanced parens/quotes, no obvious
  errors — Python).
- **NOT verified / needs John's Supabase project + keys**: the SQL has never
  been executed against a real Postgres (no Postgres on this VM) — RLS
  policies, the feed rate-limit trigger, and `verify_save_chain()` need a
  live deploy to prove; the Edge Functions have never run on Deno/Supabase
  (syntax-checked only); no real JWT flow has been exercised (mock uses
  `test-jwt`); no real TLS endpoint exists yet.

### TypeScript syntax check (Node, Deno imports stubbed in /tmp, not shipped)

```bash
# for each file: replace the CDN / Deno imports with stubs, then node --check
node --check <stubbed .mjs>
```

All six files pass: `_shared.ts`, `submit-save`, `leaderboard`, `session`,
`live-events`, `feed`. This checks syntax only — Deno runtime behavior
(`Deno.serve`, `Deno.env`, Supabase client) is verified only on deploy.

## Client config (`user://online_config.json`)

```json
{
  "supabase_url": "https://<project>.supabase.co",
  "anon_key": "<YOUR_ANON_KEY>",
  "jwt": "<issued at sign-in, short-lived>",
  "hmac_secret": "<issued at sign-in, per-player>"
}
```

`functions_url` may replace `supabase_url` (used for the local mock:
`{"functions_url": "http://127.0.0.1:8765", "jwt": "test-jwt",
"hmac_secret": "test-secret-do-not-ship"}`). The pause panel shows
**"Online: local only — no server"** until a valid config exists.
