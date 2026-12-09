extends SceneTree
## Headless backend tests for Welcome to the Trenches v1.1.
## Run (mock server must be running first):
##   python3 backend/mock_server.py --port 8765 &
##   godot --headless --path <project> -s res://tests/test_backend.gd
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.
## These tests hit the LOCAL MOCK ONLY (http://127.0.0.1:8765). They never
## touch a real Supabase project and never ship a real secret: the test
## secret "test-secret-do-not-ship" and JWT "test-jwt" are mock-only.
##
## NOTE: this file deliberately avoids the Game autoload (the parent worker
## may be editing game_state.gd concurrently). The offline/local paths are
## tested through the client alone; the local leaderboard/feed fallbacks
## read Game only when the autoload node exists.

# Preloaded (not the global class cache) so this test parses even before
# the editor re-imports the project and registers the new class_names.
const Online := preload("res://scripts/online.gd")
const Ledger := preload("res://scripts/ledger.gd")

const MOCK_BASE := "http://127.0.0.1:8765"
const TEST_SECRET := "test-secret-do-not-ship"
const CONFIG_PATH := "user://online_config.json"

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _initialize() -> void:
	_run_tests()

func _write_config(cfg: Dictionary) -> void:
	var f := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cfg))

func _clear_config() -> void:
	if FileAccess.file_exists(CONFIG_PATH):
		DirAccess.remove_absolute(CONFIG_PATH)

func _run_tests() -> void:
	# (1) sign_payload returns a 64-hex-char HMAC-SHA256.
	var sig := Online.sign_payload("msg", "key")
	_check("hmac is 64 hex chars", sig.length() == 64 and sig == sig.to_lower(),
		"got: " + sig)
	var is_hex := true
	for ch in sig:
		if ch not in "0123456789abcdef":
			is_hex = false
	_check("hmac is hex only", is_hex)
	_check("hmac matches known vector (key/msg)", sig == "2d93cbc1be167bcb1637a4a23cbff01a7878f0c50ee833954ea5221bb1b8c628",
		"got: " + sig)
	_check("hmac differs with a different secret",
		Online.sign_payload("msg", "other-key") != sig)
	_check("hmac differs with a different payload",
		Online.sign_payload("other", "key") != sig)

	# (2) sync_to_server with NO config returns {ok:false, msg has "local only"}.
	_clear_config()
	var offline_client := Online.new().init(self)
	_check("no config means not configured", not offline_client.is_configured())
	_check("status text is the honest offline state",
		offline_client.status_text() == Online.ONLINE_STATUS_TEXT)
	var sync_res: Dictionary = await offline_client.sync_to_server()
	_check("sync with no config returns ok:false", not bool(sync_res.get("ok", true)))
	_check("sync with no config says local only", "local only" in String(sync_res.get("msg", "")),
		"msg: " + String(sync_res.get("msg", "")))
	var match_res: Dictionary = await offline_client.find_match("co-op")
	_check("find_match offline returns ok:false", not bool(match_res.get("ok", true)))
	var lb_off: Array = await offline_client.fetch_leaderboard()
	_check("offline leaderboard is local records", lb_off.size() == 1
		and String((lb_off[0] as Dictionary).get("source", "")) == "local")
	var feed_off: Array = await offline_client.fetch_feed()
	_check("offline feed is empty without Game", feed_off.is_empty())
	var ev_off: Array = await offline_client.fetch_live_events()
	_check("offline live events is an array", ev_off is Array)

	# (3) The client REFUSES a non-localhost http:// URL.
	_write_config({"functions_url": "http://example.com/functions/v1", "anon_key": "x", "jwt": "y"})
	var bad_client := Online.new().init(self)
	_check("non-localhost http url refused (not configured)", not bad_client.is_configured())
	_write_config({"functions_url": "https://example.supabase.co/functions/v1", "anon_key": "x"})
	var https_client := Online.new().init(self)
	_check("https url is accepted as configured", https_client.is_configured())

	# (4) + (5) need the mock server on localhost:8765.
	_write_config({"functions_url": MOCK_BASE, "anon_key": "test-anon",
		"jwt": Online.TEST_JWT, "hmac_secret": TEST_SECRET})
	var client := Online.new().init(self)
	_check("mock config is configured", client.is_configured())
	var health: Dictionary = await client._http_json(HTTPClient.METHOD_GET, "/health")
	if not bool(health.get("ok", false)):
		_check("mock server is running on :8765 (start: python3 backend/mock_server.py --port 8765)", false,
			"health: " + JSON.stringify(health))
		_finish()
		return

	# A valid signed save: GENESIS + one honest pay, chain intact.
	var entries: Array = []
	entries.append(Ledger.new_entry(0, "GENESIS", {"game": "test"}, Ledger.GENESIS, 1700000000))
	entries.append(Ledger.new_entry(1, "MONEY_PAY", {"character": "marcus", "amount": 40.0},
		String(entries[0]["entry_hash"]), 1700000001))
	var blob := {
		"version": 1,
		"ledger": entries,
		"records": {"total_earned": 40.0, "most_cash": 540.0, "best_race_s": 0.0, "best_stunt_s": 0.0},
		"ledger_head": Ledger.head_hash(entries),
	}
	var accepted: Dictionary = await client.submit_save(blob)
	_check("valid signed save accepted by mock", bool(accepted.get("ok", false)),
		"res: " + JSON.stringify(accepted))

	# (5) A TAMPERED save is rejected by the mock: change the amount after
	# the chain was built, then re-sign correctly (so the HMAC passes and
	# only the chain check can catch it).
	var tampered: Dictionary = blob.duplicate(true)
	(tampered["ledger"] as Array)[1]["data"]["amount"] = 9999.0
	var tampered_sig := Online.sign_payload(Online.canonical_json(tampered), TEST_SECRET)
	var tampered_res: Dictionary = await client._http_json(HTTPClient.METHOD_POST, "/submit-save", {
		"save_blob": tampered, "signature": tampered_sig,
		"ledger_head": String((tampered["ledger"] as Array)[1]["entry_hash"]),
	})
	_check("tampered save rejected by mock", not bool(tampered_res.get("ok", true)),
		"res: " + JSON.stringify(tampered_res))
	_check("tampered save rejected for bad_chain", String(tampered_res.get("reason", "")) == "bad_chain",
		"reason: " + String(tampered_res.get("reason", "")))

	# Leaderboard + feed + live events come back from the mock.
	var board: Dictionary = await client._http_json(HTTPClient.METHOD_POST, "/leaderboard", {})
	_check("leaderboard recompute from verified save", bool(board.get("ok", false)),
		"res: " + JSON.stringify(board))
	var rows: Array = await client.fetch_leaderboard()
	_check("leaderboard fetch returns rows", rows.size() >= 1)
	var events: Array = await client.fetch_live_events()
	_check("live events fetch returns the active test event", events.size() >= 1)
	var feed: Array = await client.fetch_feed()
	_check("feed fetch returns moderated posts", feed.size() >= 1)

	_clear_config()
	_finish()

func _finish() -> void:
	print("BACKEND TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
