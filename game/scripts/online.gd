class_name TrenchesOnline
extends RefCounted
## Online client for Welcome to the Trenches v1.1 (ADDITIVE backend layer).
##
## John's Nov 16 offline rule holds: the game plays FULLY OFFLINE and
## local-first. This client NEVER gates single-player. When there is no
## server configured (or the server is unreachable), every online function
## returns an explicit offline/local result and the local systems keep
## working; signed saves are queued in user://online_pending.json for later
## sync. It NEVER fakes online play.
##
## Honest state (pause panel text): "Online: local only — no server".
##
## Security:
##   * Config lives in user://online_config.json -- a file the PLAYER creates,
##     never shipped in the APK. It holds the project URL + anon key (+ the
##     short-lived JWT and the per-player HMAC secret issued at sign-in).
##     The SERVICE key is NEVER in client code or config.
##   * TLS only for real servers: a non-localhost http:// URL is REFUSED.
##     http://localhost / 127.0.0.1 is allowed for the local mock server only.
##   * Submissions are signed with HMAC-SHA256 (Godot 4.3's Crypto class has
##     no Ed25519 -- only RSA/HMAC/hashes). The secret is held in memory
##     only, never written to the save file or the APK. The server verifies
##     the HMAC and signs its own audit_log entries with Ed25519.
##   * HTTPRequest errors are caught and return {ok: false} -- never a crash.
##
## The client takes a SceneTree (RefCounted has no tree access); HTTPRequest
## nodes are created on demand and added to the tree root.

const API_BASE := "https://<project>.supabase.co/functions/v1"
const SYNC_STATUS := "offline-local"
const CONFIG_PATH := "user://online_config.json"
const PENDING_PATH := "user://online_pending.json"
const ONLINE_STATUS_TEXT := "Online: local only — no server"
const TEST_JWT := "test-jwt"  # TEST ONLY -- the mock server accepts this; never ship a real JWT in code.

# Preloaded (not the global class cache) so this file parses even before
# the editor re-imports the project and registers the new class_name.
const Ledger := preload("res://scripts/ledger.gd")

const ENDPOINTS := {
	"submit_save": "/submit-save",
	"leaderboard": "/leaderboard",
	"session": "/session",
	"live_events": "/live-events",
	"feed": "/feed",
	"saves": "/saves",
}

var _tree: SceneTree = null
var _api_base: String = ""
var _anon_key: String = ""
var _jwt: String = ""
var _hmac_secret: String = ""
var _configured: bool = false

func init(tree: SceneTree) -> TrenchesOnline:
	_tree = tree
	_load_config()
	return self

func _load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		_configured = false
		return
	var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		_configured = false
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		_configured = false
		return
	var cfg: Dictionary = parsed
	if cfg.has("functions_url") and String(cfg["functions_url"]) != "":
		_api_base = String(cfg["functions_url"]).trim_suffix("/")
	elif cfg.has("supabase_url") and String(cfg["supabase_url"]) != "":
		_api_base = String(cfg["supabase_url"]).trim_suffix("/") + "/functions/v1"
	_anon_key = String(cfg.get("anon_key", ""))
	_jwt = String(cfg.get("jwt", ""))
	_hmac_secret = String(cfg.get("hmac_secret", ""))
	_configured = _api_base != "" and not _api_base.begins_with("https://<project>")
	if _configured and not _url_allowed(_api_base):
		_configured = false
		_api_base = ""

func is_configured() -> bool:
	return _configured

func api_base() -> String:
	return _api_base if _configured else API_BASE

func status_text() -> String:
	if not _configured:
		return ONLINE_STATUS_TEXT
	return "Online: connected to server"

## The one TLS rule: https:// always for real servers. Plain http:// is
## refused unless the host is localhost (the test mock only).
func _url_allowed(url: String) -> bool:
	if url.begins_with("https://"):
		return true
	if url.begins_with("http://"):
		var rest := url.trim_prefix("http://")
		var host := rest.split("/")[0].split(":")[0].to_lower()
		return host in ["localhost", "127.0.0.1", "[::1]"]
	return false

## HMAC-SHA256 hex (64 chars) of payload_json under secret.
## Godot 4.3: Crypto.hmac_digest(hash_type, key, msg) -> PackedByteArray.
static func sign_payload(payload_json: String, secret: String) -> String:
	var crypto := Crypto.new()
	var digest: PackedByteArray = crypto.hmac_digest(
		HashingContext.HASH_SHA256, secret.to_utf8_buffer(), payload_json.to_utf8_buffer()
	)
	return digest.hex_encode()

## Canonical JSON -- must match TrenchesLedger.canonical_json exactly
## (sorted keys, compact). The server verifies the signature over this form.
static func canonical_json(value: Variant) -> String:
	return JSON.stringify(value, "", true)

func _game() -> Node:
	if _tree == null or _tree.root == null:
		return null
	return _tree.root.get_node_or_null("Game")

## Build the save blob from local state (Game.save shape: ledger + records).
## Returns {} when there is no local game state to submit.
func build_save_blob() -> Dictionary:
	var game := _game()
	if game == null:
		return {}
	var ledger: Array = game.get("ledger")
	var records: Dictionary = game.get("records")
	return {
		"version": 1,
		"ledger": ledger,
		"records": records,
		"ledger_head": Ledger.head_hash(ledger),
	}

func _http_json(method: int, path: String, body: Dictionary = {}) -> Dictionary:
	if _tree == null:
		return {"ok": false, "reason": "no_tree", "msg": "No scene tree -- local only."}
	var url := _api_base + path
	if not _url_allowed(url):
		return {"ok": false, "reason": "insecure_url", "msg": "Refused non-localhost http:// URL."}
	var req := HTTPRequest.new()
	_tree.root.add_child(req)
	# When called during SceneTree startup (e.g. a `-s` test script), the
	# root may not be inside the tree yet; wait one frame so the request
	# node is actually in the tree before requesting. In normal play the
	# tree is already live and this is a no-op.
	if not req.is_inside_tree():
		await _tree.process_frame
	if not req.is_inside_tree():
		req.queue_free()
		return {"ok": false, "reason": "no_tree", "msg": "HTTPRequest could not enter the scene tree."}
	var headers := PackedStringArray(["Content-Type: application/json"])
	if _anon_key != "":
		headers.append("apikey: " + _anon_key)
	if _jwt != "":
		headers.append("Authorization: Bearer " + _jwt)
	var payload := "" if body.is_empty() else JSON.stringify(body)
	var err := req.request(url, headers, method, payload)
	if err != OK:
		req.queue_free()
		return {"ok": false, "reason": "request_failed", "msg": "Could not start request."}
	var res: Array = await req.request_completed
	req.queue_free()
	if res.size() < 4:
		return {"ok": false, "reason": "no_response", "msg": "No response from server."}
	var status: int = res[1]
	var raw: PackedByteArray = res[3]
	if status == 429:
		return {"ok": false, "reason": "rate_limited", "msg": "Rate limited -- slow down."}
	if status < 200 or status >= 300:
		return {"ok": false, "reason": "http_%d" % status, "msg": "Server returned HTTP %d." % status}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "bad_response", "msg": "Server returned invalid JSON."}
	return parsed

func _queue_save(blob: Dictionary) -> void:
	var pending: Array = []
	if FileAccess.file_exists(PENDING_PATH):
		var f := FileAccess.open(PENDING_PATH, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		if typeof(parsed) == TYPE_ARRAY:
			pending = parsed
	pending.append(blob)
	var w := FileAccess.open(PENDING_PATH, FileAccess.WRITE)
	if w != null:
		w.store_string(JSON.stringify(pending))

func pending_count() -> int:
	if not FileAccess.file_exists(PENDING_PATH):
		return 0
	var f := FileAccess.open(PENDING_PATH, FileAccess.READ)
	if f == null:
		return 0
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return (parsed as Array).size() if typeof(parsed) == TYPE_ARRAY else 0

## Sign + POST the save. On any failure returns {ok: false} and queues the
## save for later sync -- local-first, the local save is never lost.
## Pass an explicit blob (tests) or omit it to build one from Game.
func submit_save(save_blob: Dictionary = {}) -> Dictionary:
	var blob := save_blob if not save_blob.is_empty() else build_save_blob()
	if blob.is_empty():
		return {"ok": false, "reason": "no_save", "msg": "No local save to submit."}
	if not _configured:
		_queue_save(blob)
		return {"ok": false, "reason": "offline", "msg": "No server configured — local only."}
	var ledger: Array = blob.get("ledger", [])
	if not Ledger.verify_chain(ledger):
		return {"ok": false, "reason": "bad_chain", "msg": "Local ledger failed verification -- nothing was sent."}
	var head := Ledger.head_hash(ledger)
	var payload_json := canonical_json(blob)
	var signature := sign_payload(payload_json, _hmac_secret)
	var res := await _http_json(HTTPClient.METHOD_POST, ENDPOINTS["submit_save"], {
		"save_blob": blob, "signature": signature, "ledger_head": head,
	})
	if not bool(res.get("ok", false)):
		_queue_save(blob)
		return {"ok": false, "reason": String(res.get("reason", "sync_failed")),
			"msg": String(res.get("msg", "Sync failed -- save queued for later."))}
	return {"ok": true, "msg": "Save synced.", "ledger_head": head}

func sync_to_server() -> Dictionary:
	if not _configured:
		return {"ok": false, "reason": "offline", "msg": "No server configured — local only."}
	return await submit_save()

## Matchmaking: join the first open session of the mode, else create one.
## Offline: explicit not-available, never a fake session.
func find_match(mode: String = "co-op") -> Dictionary:
	if not _configured:
		return {"ok": false, "reason": "offline", "msg": "No server configured — local only."}
	var res := await _http_json(HTTPClient.METHOD_POST, ENDPOINTS["session"], {
		"action": "join", "mode": mode,
	})
	if not bool(res.get("ok", false)):
		return {"ok": false, "reason": String(res.get("reason", "match_failed")),
			"msg": String(res.get("msg", "Could not find a match."))}
	return {"ok": true, "session": res.get("session", {}), "created": bool(res.get("created", false))}

## Leaderboard: server top 20 when online; LOCAL records when offline.
func fetch_leaderboard() -> Array:
	if not _configured:
		return _local_leaderboard()
	var res := await _http_json(HTTPClient.METHOD_GET, ENDPOINTS["leaderboard"])
	if not bool(res.get("ok", false)):
		return _local_leaderboard()
	return res.get("rows", [])

func _local_leaderboard() -> Array:
	var game := _game()
	var records: Dictionary = game.get("records") if game != null else {}
	return [{
		"owner": "local",
		"rank_score": int(float(records.get("total_earned", 0.0))),
		"best_race_s": float(records.get("best_race_s", 0.0)),
		"best_stunt_s": float(records.get("best_stunt_s", 0.0)),
		"most_cash": float(records.get("most_cash", 500.0)),
		"total_earned": float(records.get("total_earned", 0.0)),
		"verified": false, "source": "local",
	}]

## Block feed: server moderated posts when online; the local Block Feed
## (Game.block_feed(), generated from the ledger) when offline.
func fetch_feed() -> Array:
	if not _configured:
		return _local_feed()
	var res := await _http_json(HTTPClient.METHOD_GET, ENDPOINTS["feed"] + "?limit=20")
	if not bool(res.get("ok", false)):
		return _local_feed()
	return res.get("posts", [])

func _local_feed() -> Array:
	var game := _game()
	if game == null:
		return []
	# A Game that never started a run has no characters yet (e.g. the
	# backend tests run under -s) — the feed is empty, not an error.
	var chars: Dictionary = game.get("characters") if game.get("characters") != null else {}
	if chars.is_empty():
		return []
	return game.call("block_feed")

## Live events: server events when online; the REAL-DATE system when offline
## (events keyed to real dates, never the in-game clock).
func fetch_live_events() -> Array:
	if not _configured:
		return local_live_events()
	var res := await _http_json(HTTPClient.METHOD_GET, ENDPOINTS["live_events"])
	if not bool(res.get("ok", false)):
		return local_live_events()
	return res.get("events", [])

static func local_live_events() -> Array:
	var today := Time.get_date_dict_from_system()
	var month: int = today["month"]
	var day: int = today["day"]
	var events: Array = []
	if month == 7 and day == 4:
		events.append({"event_key": "fireworks-july4", "title": "July 4th Fireworks on 26th",
			"payload": {"reward_cash": 250, "reward": "fireworks_show"}})
	if month == 12 and day == 25:
		events.append({"event_key": "christmas-block", "title": "Christmas on the Block",
			"payload": {"reward_cash": 500, "reward": "christmas_bonus"}})
	return events

## Post to the shared Block feed (online only; offline keeps the local feed).
func post_to_feed(body: String, kind: String = "post") -> Dictionary:
	if not _configured:
		return {"ok": false, "reason": "offline", "msg": "No server configured — local only."}
	if body.length() > 280:
		return {"ok": false, "reason": "too_long", "msg": "Posts are max 280 characters."}
	return await _http_json(HTTPClient.METHOD_POST, ENDPOINTS["feed"], {"body": body, "kind": kind})
