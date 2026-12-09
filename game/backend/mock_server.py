#!/usr/bin/env python3
"""Local mock of the Trenches Supabase Edge Functions (test-only).

Stdlib only -- no pip installs. Mimics the Edge Functions' API contract on
localhost (default port 8765) with the SAME validation logic:
HMAC-SHA256 verification, ledger hash-chain verification, anomaly detection
(>$10,000 money jump -> quarantine), rate limiting (10 req/min per client),
feed rules (max 280 chars, max 5 posts/hour per author), data-minimization
rejection (save_blob keys "payment" / "card" / "real_name"), and an
in-memory hash-chained audit log.

Test credentials ONLY: secret "test-secret-do-not-ship", JWT "test-jwt".
Never deploy this mock, never ship these values.

Usage:
    python3 mock_server.py [--port 8765]
    curl http://127.0.0.1:8765/health

Canonical JSON (must match Godot TrenchesLedger.canonical_json and the
Deno _shared.ts canonicalJson exactly):
  - object keys sorted alphabetically, compact separators (no spaces)
  - integral floats rendered WITHOUT ".0" (Godot JSON.stringify prints
    40.0 as 40, 500.0 as 500) -- this is the one place Python's json
    module differs, so canonicalisation is hand-rolled below.
  - ledger entry_id  = sha256(canon({seq,type,data,prev_hash,timestamp}))
  - ledger entry_hash = sha256(canon(body + entry_id))
"""
import argparse
import hashlib
import hmac as hmac_mod
import json
import time
import uuid
from collections import defaultdict, deque
from datetime import date, datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

TEST_SECRET = "test-secret-do-not-ship"  # TEST ONLY -- never ship, never deploy
TEST_JWT = "test-jwt"                    # TEST ONLY -- accepted for testing only
MAX_MONEY_JUMP = 10000.0
MIN_RACE_SECONDS = 5.0          # a race faster than this is impossible
RATE_LIMIT_PER_MIN = 10         # requests/minute per client
FEED_MAX_LEN = 280
FEED_MAX_PER_HOUR = 5
FORBIDDEN_KEYS = {"payment", "card", "real_name"}

# ---------------------------------------------------------------- canonical JSON
def canon(v):
    """Godot-compatible canonical JSON (see module docstring)."""
    if v is None:
        return "null"
    if v is True:
        return "true"
    if v is False:
        return "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        if v == int(v) and abs(v) < 1e15:
            return str(int(v))
        return repr(v)
    if isinstance(v, str):
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, (list, tuple)):
        return "[" + ",".join(canon(x) for x in v) + "]"
    if isinstance(v, dict):
        keys = sorted(v.keys())
        return "{" + ",".join(json.dumps(k, ensure_ascii=False) + ":" + canon(v[k]) for k in keys) + "}"
    raise TypeError("cannot canonicalise %r" % type(v))

def sha256_hex(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()

# ---------------------------------------------------------------- ledger chain
def verify_chain(entries):
    """Mirror of TrenchesLedger.verify_chain. Returns (ok, reason)."""
    expected_prev = "GENESIS"
    for i, e in enumerate(entries):
        if not isinstance(e, dict):
            return False, "entry %d not an object" % i
        for k in ("seq", "type", "data", "prev_hash", "timestamp", "entry_id", "entry_hash"):
            if k not in e:
                return False, "entry %d missing %s" % (i, k)
        if int(e["seq"]) != i:
            return False, "entry %d seq out of order" % i
        if str(e["prev_hash"]) != expected_prev:
            return False, "entry %d prev_hash mismatch" % i
        body = {"seq": e["seq"], "type": e["type"], "data": e["data"],
                "prev_hash": e["prev_hash"], "timestamp": e["timestamp"]}
        if sha256_hex(canon(body)) != str(e["entry_id"]):
            return False, "entry %d entry_id hash mismatch" % i
        with_id = dict(body)
        with_id["entry_id"] = e["entry_id"]
        if sha256_hex(canon(with_id)) != str(e["entry_hash"]):
            return False, "entry %d entry_hash mismatch" % i
        expected_prev = str(e["entry_hash"])
    return True, ""

def ledger_total_cash(entries):
    """Sum of money amounts in the ledger (pay - spend), for anomaly checks."""
    total = 0.0
    for e in entries:
        if not isinstance(e, dict):
            continue
        d = e.get("data") or {}
        if e.get("type") in ("MONEY_PAY", "JOB_SHIFT", "LOOT_FENCED"):
            total += float(d.get("amount", d.get("pay", d.get("clean", 0.0))) or 0.0)
        elif e.get("type") in ("MONEY_SPEND", "SHOP_ROBBED"):
            total -= float(d.get("amount", 0.0) or 0.0)
    return total

def contains_forbidden_keys(v):
    if isinstance(v, dict):
        for k, val in v.items():
            if str(k).lower() in FORBIDDEN_KEYS:
                return str(k)
            hit = contains_forbidden_keys(val)
            if hit:
                return hit
    elif isinstance(v, list):
        for item in v:
            hit = contains_forbidden_keys(item)
            if hit:
                return hit
    return None

# ---------------------------------------------------------------- in-memory store
class Store:
    def __init__(self):
        self.saves = {}            # user_id -> save_blob (latest accepted)
        self.save_totals = {}      # user_id -> last accepted total cash
        self.quarantined = set()   # user_ids
        self.leaderboard = []      # {owner, rank_score, verified, created_at}
        self.sessions = {}         # session_id -> session dict
        self.feed_posts = []       # {id, author, body, kind, likes, moderated, created_at}
        self.audit_log = []        # {id, actor, action, payload, prev_hash, hash, created_at}
        self.feed_times = defaultdict(deque)   # author -> deque of post timestamps
        self.rate_hits = defaultdict(deque)    # client key -> deque of request timestamps
        self._seed()

    def _seed(self):
        today = date.today()
        self.live_events = [
            {"event_key": "fireworks-july4", "title": "July 4th Fireworks on 26th",
             "starts_at": "%d-07-04T00:00:00Z" % today.year,
             "ends_at": "%d-07-04T23:59:59Z" % today.year,
             "payload": {"reward_cash": 250, "reward": "fireworks_show"}},
            {"event_key": "christmas-block", "title": "Christmas on the Block",
             "starts_at": "%d-12-25T00:00:00Z" % today.year,
             "ends_at": "%d-12-25T23:59:59Z" % today.year,
             "payload": {"reward_cash": 500, "reward": "christmas_bonus"}},
            # Always-active test event (yesterday -> tomorrow) so the
            # offline/online live-event path is testable any day.
            {"event_key": "test-street-fair", "title": "Test Street Fair (mock)",
             "starts_at": (datetime.now(timezone.utc) - timedelta(days=1)).isoformat().replace("+00:00", "Z"),
             "ends_at": (datetime.now(timezone.utc) + timedelta(days=1)).isoformat().replace("+00:00", "Z"),
             "payload": {"reward_cash": 50, "reward": "street_fair_token"}},
        ]
        self.feed_posts.append({
            "id": str(uuid.uuid4()), "author": "rosa", "body": "Welcome to the block. Keep your ledger clean.",
            "kind": "announcement", "likes": 12, "moderated": True,
            "created_at": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        })

    def audit(self, actor, action, payload):
        prev = self.audit_log[-1]["hash"] if self.audit_log else "GENESIS"
        row = {"id": str(uuid.uuid4()), "actor": actor, "action": action,
               "payload": payload, "prev_hash": prev, "created_at":
               datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")}
        row["hash"] = sha256_hex(prev + canon({"actor": actor, "action": action, "payload": payload}))
        self.audit_log.append(row)
        return row

    def rate_limited(self, client_key):
        now = time.time()
        q = self.rate_hits[client_key]
        while q and q[0] <= now - 60:
            q.popleft()
        if len(q) >= RATE_LIMIT_PER_MIN:
            return True
        q.append(now)
        return False

STORE = Store()

# ---------------------------------------------------------------- HTTP handler
class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass  # keep test output clean

    def _send(self, status, obj):
        body = json.dumps(obj).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _auth_user(self):
        """Test auth: Bearer test-jwt, or X-Test-User header. Returns user_id or None."""
        auth = self.headers.get("Authorization", "")
        if auth == "Bearer " + TEST_JWT:
            return self.headers.get("X-Test-User", "test-user")
        return None

    def _read_json(self):
        length = int(self.headers.get("Content-Length") or 0)
        if not length:
            return {}
        try:
            return json.loads(self.rfile.read(length).decode("utf-8"))
        except Exception:
            return None

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type, X-Test-User")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        self._route()

    def do_POST(self):
        self._route()

    def _route(self):
        parsed = urlparse(self.path)
        path = parsed.path.rstrip("/") or "/"
        query = parse_qs(parsed.query)
        client_key = self.headers.get("X-Test-User") or self.client_address[0]
        if STORE.rate_limited(client_key):
            self._send(429, {"ok": False, "reason": "rate_limited",
                             "msg": "Too many requests -- slow down."})
            return
        try:
            if path == "/health":
                self._send(200, {"ok": True, "service": "trenches-mock", "audit_rows": len(STORE.audit_log)})
            elif path == "/submit-save":
                self._submit_save()
            elif path == "/leaderboard":
                self._leaderboard(query)
            elif path == "/session":
                self._session(query)
            elif path == "/live-events":
                self._live_events()
            elif path == "/feed":
                self._feed(query)
            elif path == "/saves":
                self._saves(query)
            else:
                self._send(404, {"ok": False, "reason": "not_found"})
        except (BrokenPipeError, ConnectionResetError):
            pass
        except Exception as exc:  # never leak a stack trace
            self._send(500, {"ok": False, "reason": "internal"})

    # ------------------------------------------------------------- endpoints
    def _submit_save(self):
        if self.command != "POST":
            return self._send(405, {"ok": False, "reason": "method_not_allowed"})
        user = self._auth_user()
        if user is None:
            return self._send(401, {"ok": False, "reason": "unauthorized"})
        if user in STORE.quarantined:
            return self._send(200, {"ok": False, "reason": "quarantined",
                                    "msg": "Account quarantined -- investigate, never delete."})
        body = self._read_json()
        if body is None:
            return self._send(400, {"ok": False, "reason": "bad_json"})
        save_blob = body.get("save_blob")
        signature = body.get("signature", "")
        ledger_head = body.get("ledger_head", "")
        if not isinstance(save_blob, dict) or not signature or not ledger_head:
            return self._send(400, {"ok": False, "reason": "bad_request",
                                    "msg": "save_blob, signature and ledger_head are required."})
        # 1. HMAC verification (client signs canonical JSON of save_blob).
        expected = hmac_mod.new(TEST_SECRET.encode(), canon(save_blob).encode(),
                                hashlib.sha256).hexdigest()
        if not hmac_mod.compare_digest(expected, str(signature)):
            STORE.audit(user, "submit_save_rejected", {"reason": "bad_signature"})
            return self._send(200, {"ok": False, "reason": "bad_signature",
                                    "msg": "Signature verification failed."})
        # 2. Data minimization: no payment / card / real-name data on the server.
        hit = contains_forbidden_keys(save_blob)
        if hit:
            STORE.audit(user, "submit_save_rejected", {"reason": "forbidden_key", "key": hit})
            return self._send(200, {"ok": False, "reason": "forbidden_key",
                                    "msg": "Save contains forbidden key: %s." % hit})
        # 3. Ledger hash-chain verification.
        ledger = save_blob.get("ledger")
        if not isinstance(ledger, list) or not ledger:
            return self._send(200, {"ok": False, "reason": "bad_chain",
                                    "msg": "Save has no ledger."})
        ok, why = verify_chain(ledger)
        if not ok:
            STORE.audit(user, "submit_save_rejected", {"reason": "bad_chain", "detail": why})
            return self._send(200, {"ok": False, "reason": "bad_chain",
                                    "msg": "Ledger chain failed: %s." % why})
        if ledger[-1].get("entry_hash") != ledger_head:
            return self._send(200, {"ok": False, "reason": "bad_chain",
                                    "msg": "ledger_head does not match the chain head."})
        # 4. Anomaly detection: impossible money jump -> quarantine (Phoenix pattern).
        total = ledger_total_cash(ledger)
        records = save_blob.get("records") or {}
        prev = STORE.save_totals.get(user)
        if prev is not None and total - prev > MAX_MONEY_JUMP:
            STORE.quarantined.add(user)
            STORE.audit(user, "quarantined", {"reason": "money_jump", "from": prev, "to": total})
            return self._send(200, {"ok": False, "reason": "quarantined",
                                    "msg": "Impossible money jump -- account quarantined for review."})
        try:
            if float(records.get("best_race_s") or 0) and float(records["best_race_s"]) < MIN_RACE_SECONDS:
                STORE.quarantined.add(user)
                STORE.audit(user, "quarantined", {"reason": "impossible_time"})
                return self._send(200, {"ok": False, "reason": "quarantined",
                                        "msg": "Impossible completion time -- account quarantined."})
        except (TypeError, ValueError):
            pass
        STORE.saves[user] = save_blob
        STORE.save_totals[user] = total
        STORE.audit(user, "save_accepted", {"ledger_head": ledger_head, "entries": len(ledger)})
        self._send(200, {"ok": True, "reason": "accepted", "ledger_head": ledger_head})

    def _leaderboard(self, query):
        if self.command == "POST":
            user = self._auth_user()
            if user is None:
                return self._send(401, {"ok": False, "reason": "unauthorized"})
            if user in STORE.quarantined:
                return self._send(200, {"ok": False, "reason": "quarantined"})
            # Server-computed ONLY: never trusts a client-reported total.
            save = STORE.saves.get(user)
            if save is None:
                return self._send(200, {"ok": False, "reason": "no_verified_save",
                                        "msg": "No verified save on file."})
            ok, _ = verify_chain(save.get("ledger") or [])
            if not ok:
                return self._send(200, {"ok": False, "reason": "bad_chain"})
            score = int(float((save.get("records") or {}).get("total_earned", 0.0)))
            STORE.leaderboard = [r for r in STORE.leaderboard if r["owner"] != user]
            STORE.leaderboard.append({"owner": user, "rank_score": score, "verified": True,
                                      "created_at": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")})
            STORE.leaderboard.sort(key=lambda r: -r["rank_score"])
            STORE.audit(user, "leaderboard_recompute", {"rank_score": score})
            return self._send(200, {"ok": True, "rank_score": score})
        rows = sorted(STORE.leaderboard, key=lambda r: -r["rank_score"])[:20]
        self._send(200, {"ok": True, "rows": rows})

    def _session(self, query):
        if self.command == "GET":
            sid = (query.get("id") or [""])[0]
            sess = STORE.sessions.get(sid)
            if sess is None:
                return self._send(404, {"ok": False, "reason": "not_found"})
            user = self._auth_user()
            if user is None or user not in sess["players"]:
                return self._send(403, {"ok": False, "reason": "forbidden",
                                        "msg": "You are not in this session."})
            return self._send(200, {"ok": True, "session": sess})
        user = self._auth_user()
        if user is None:
            return self._send(401, {"ok": False, "reason": "unauthorized"})
        body = self._read_json()
        if body is None:
            return self._send(400, {"ok": False, "reason": "bad_json"})
        action = body.get("action", "")
        mode = str(body.get("mode", "co-op"))[:32]
        if action == "join":
            for sess in STORE.sessions.values():
                if sess["mode"] == mode and sess["state"] == "open" and len(sess["players"]) < 4:
                    if user not in sess["players"]:
                        sess["players"].append(user)
                    STORE.audit(user, "session_join", {"session_id": sess["id"]})
                    return self._send(200, {"ok": True, "session": sess, "created": False})
            sess = {"id": str(uuid.uuid4()), "host": user, "mode": mode,
                    "players": [user], "state": "open",
                    "created_at": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")}
            STORE.sessions[sess["id"]] = sess
            STORE.audit(user, "session_create", {"session_id": sess["id"], "mode": mode})
            return self._send(200, {"ok": True, "session": sess, "created": True})
        if action == "leave":
            sid = body.get("session_id", "")
            sess = STORE.sessions.get(sid)
            if sess is None:
                return self._send(404, {"ok": False, "reason": "not_found"})
            if user in sess["players"]:
                sess["players"].remove(user)
            if not sess["players"]:
                sess["state"] = "closed"
            return self._send(200, {"ok": True, "session": sess})
        return self._send(400, {"ok": False, "reason": "bad_action"})

    def _live_events(self):
        if self.command == "POST":
            user = self._auth_user()
            if user is None:
                return self._send(401, {"ok": False, "reason": "unauthorized"})
            body = self._read_json()
            if body is None or body.get("action") != "claim":
                return self._send(400, {"ok": False, "reason": "bad_request"})
            key = str(body.get("event_key", ""))
            now = datetime.now(timezone.utc)
            ev = next((e for e in STORE.live_events if e["event_key"] == key), None)
            if ev is None:
                return self._send(404, {"ok": False, "reason": "not_found"})
            start = datetime.fromisoformat(ev["starts_at"].replace("Z", "+00:00"))
            end = datetime.fromisoformat(ev["ends_at"].replace("Z", "+00:00"))
            if not (start <= now <= end):
                return self._send(200, {"ok": False, "reason": "event_not_active",
                                        "msg": "That event is not active today."})
            save = STORE.saves.get(user)
            if save is None or not verify_chain(save.get("ledger") or [])[0]:
                return self._send(200, {"ok": False, "reason": "no_verified_save",
                                        "msg": "Claim needs a verified save on file."})
            STORE.audit(user, "event_claim", {"event_key": key})
            return self._send(200, {"ok": True, "reward": ev["payload"]})
        now = datetime.now(timezone.utc)
        active = []
        for ev in STORE.live_events:
            start = datetime.fromisoformat(ev["starts_at"].replace("Z", "+00:00"))
            end = datetime.fromisoformat(ev["ends_at"].replace("Z", "+00:00"))
            if start <= now <= end:
                active.append(ev)
        self._send(200, {"ok": True, "events": active})

    def _feed(self, query):
        if self.command == "POST":
            user = self._auth_user()
            if user is None:
                return self._send(401, {"ok": False, "reason": "unauthorized"})
            body = self._read_json()
            if body is None:
                return self._send(400, {"ok": False, "reason": "bad_json"})
            text = str(body.get("body", ""))
            if not text.strip():
                return self._send(200, {"ok": False, "reason": "empty_post"})
            if len(text) > FEED_MAX_LEN:
                return self._send(200, {"ok": False, "reason": "too_long",
                                        "msg": "Posts are max %d characters." % FEED_MAX_LEN})
            now = time.time()
            q = STORE.feed_times[user]
            while q and q[0] <= now - 3600:
                q.popleft()
            if len(q) >= FEED_MAX_PER_HOUR:
                return self._send(200, {"ok": False, "reason": "rate_limited",
                                        "msg": "Max %d posts per hour." % FEED_MAX_PER_HOUR})
            q.append(now)
            post = {"id": str(uuid.uuid4()), "author": user, "body": text[:FEED_MAX_LEN],
                    "kind": str(body.get("kind", "post"))[:32], "likes": 0,
                    "moderated": False,  # visible only after moderation
                    "created_at": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")}
            STORE.feed_posts.append(post)
            STORE.audit(user, "feed_post", {"post_id": post["id"]})
            return self._send(200, {"ok": True, "post": post,
                                    "msg": "Posted -- visible after moderation."})
        limit = int((query.get("limit") or ["20"])[0])
        offset = int((query.get("offset") or ["0"])[0])
        visible = [p for p in reversed(STORE.feed_posts) if p["moderated"]]
        self._send(200, {"ok": True, "posts": visible[offset:offset + max(1, min(limit, 50))],
                         "total": len(visible)})

    def _saves(self, query):
        # RLS simulation: a player reads ONLY their own rows.
        user = self._auth_user()
        if user is None:
            return self._send(401, {"ok": False, "reason": "unauthorized"})
        owner = (query.get("owner") or [user])[0]
        if owner != user:
            STORE.audit(user, "cross_user_read_rejected", {"owner": owner})
            return self._send(403, {"ok": False, "reason": "forbidden",
                                    "msg": "You can only read your own saves."})
        save = STORE.saves.get(user)
        self._send(200, {"ok": True, "saves": [save] if save else []})


def main():
    ap = argparse.ArgumentParser(description="Trenches backend mock server (test only)")
    ap.add_argument("--port", type=int, default=8765)
    args = ap.parse_args()
    srv = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    print("trenches mock server on http://127.0.0.1:%d (test-only, secret=%s)" % (args.port, TEST_SECRET))
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass

if __name__ == "__main__":
    main()
