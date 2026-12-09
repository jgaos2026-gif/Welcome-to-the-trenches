extends Node
## v1.5.0 fix #4 game-mirror tests — checkpoint key rotation + sub-tick
## fencing in TitanSpine (GDScript port).
## Run: godot --headless --path <project> res://tests/test_v15_spine.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	Game.new_game()
	_test_key_rotation()
	_test_old_checkpoint_rejected()
	_test_checkpoint_still_works()
	_test_sub_tick_fencing()
	print("V15 SPINE TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _hmac_with_key(head: String, count: int, key: String) -> String:
	var payload := "titan-checkpoint-v1|%s|%d" % [head, count]
	var ctx := HMACContext.new()
	ctx.start(HashingContext.HASH_SHA256, key.to_utf8_buffer())
	ctx.update(payload.to_utf8_buffer())
	return ctx.finish().hex_encode()

func _test_key_rotation() -> void:
	_check("checkpoint key is v1.5.0 per-build", TitanSpine.CHECKPOINT_KEY.begins_with("titan-v1.5.0-"))
	_check("checkpoint key is not the v1.2.0 value", TitanSpine.CHECKPOINT_KEY != "titan-v1.2.0-trenches-checkpoint")
	var raw := FileAccess.get_file_as_string("res://data/key_manifest.json")
	_check("key manifest exists", raw != "")
	var parsed: Dictionary = JSON.parse_string(raw)
	_check("key manifest parses", not parsed.is_empty())
	var ck: Dictionary = parsed.get("checkpoint_key", {})
	_check("manifest key id is v15", String(ck.get("key_id", "")) == "titan-trenches-checkpoint-v15-2026-12-09")
	var fp_ctx := HashingContext.new()
	fp_ctx.start(HashingContext.HASH_SHA256)
	fp_ctx.update(TitanSpine.CHECKPOINT_KEY.to_utf8_buffer())
	var fp := fp_ctx.finish().hex_encode()
	_check("manifest fingerprint matches the key", String(ck.get("key_sha256", "")) == fp)
	_check("manifest custody is PENDING, not claimed", "PENDING" in String(ck.get("custody", "")))
	_check("manifest rotated_from names the old key", String(ck.get("rotated_from", "")) == "titan-v1.2.0-trenches-checkpoint")

func _test_old_checkpoint_rejected() -> void:
	var head := TrenchesLedger.head_hash(Game.ledger)
	var count := Game.ledger.size()
	var old_sig := _hmac_with_key(head, count, "titan-v1.2.0-trenches-checkpoint")
	var old_cp := {"head": head, "count": count, "sig": old_sig}
	_check("v1.4.0 checkpoint does NOT verify under the v1.5.0 key", not Game.titan_spine.verify_checkpoint(old_cp, head, count))
	var cur: Dictionary = Game.titan_checkpoint()
	_check("current checkpoint verifies under the v1.5.0 key", Game.titan_spine.verify_checkpoint(cur, head, count))
	_check("old and new signatures differ", String(cur.get("sig", "")) != old_sig)

func _test_checkpoint_still_works() -> void:
	Game.pay(40.0, "v15 checkpoint pay")
	var cp: Dictionary = Game.titan_checkpoint()
	_check("checkpoint has a signature", String(cp.get("sig", "")) != "")
	var head := TrenchesLedger.head_hash(Game.ledger)
	var count := Game.ledger.size()
	_check("checkpoint verifies", Game.titan_spine.verify_checkpoint(cp, head, count))
	var bad_head := {"head": "00" + String(cp.get("head", "")).substr(2), "count": count, "sig": String(cp.get("sig", ""))}
	_check("checkpoint rejects tampered head", not Game.titan_spine.verify_checkpoint(bad_head, head, count))
	var bad_count := {"head": head, "count": count + 1, "sig": String(cp.get("sig", ""))}
	_check("checkpoint rejects tampered count", not Game.titan_spine.verify_checkpoint(bad_count, head, count))

func _test_sub_tick_fencing() -> void:
	_check("sub_tick declared non-authoritative", TitanSpine.SUB_TICK_NON_AUTHORITATIVE == true)
	var a := Game.titan_gate("MONEY_PAY", {"amount": 40.0, "sub_tick": 0})
	var b := Game.titan_gate("MONEY_PAY", {"amount": 40.0, "sub_tick": 99})
	_check("sub_tick 0 admitted", bool(a.get("ok", false)) and String(a.get("state", "")) == "COMMITTED")
	_check("sub_tick 99 admitted identically", bool(b.get("ok", false)) and String(b.get("state", "")) == "COMMITTED")
	_check("same brick for both", String(a.get("brick", "")) == String(b.get("brick", "")))
	var decided: Array = Game.titan_spine.decisions_for("MONEY_PAY")
	var leaked := false
	for d in decided:
		var data: Dictionary = d.get("data", {})
		if data.has("sub_tick"):
			leaked = true
	_check("decision log never stores sub_tick", not leaked and decided.size() >= 2)
	var over_a := Game.titan_gate("MONEY_SPEND", {"amount": 99999.0, "sub_tick": 0})
	var over_b := Game.titan_gate("MONEY_SPEND", {"amount": 99999.0, "sub_tick": 7})
	_check("over-cap refused at sub_tick 0", not bool(over_a.get("ok", true)))
	_check("over-cap refused identically at sub_tick 7", not bool(over_b.get("ok", true)) and String(over_a.get("reason", "")) == String(over_b.get("reason", "")))
	var pub := Game.titan_spine.request_human_gate("PUBLISH", {"sub_tick": 5})
	_check("human gate still refused with sub_tick", not bool(pub.get("ok", true)))
	var pub_decided: Array = Game.titan_spine.decisions_for("PUBLISH")
	var pub_leaked := false
	for d in pub_decided:
		var data: Dictionary = d.get("data", {})
		if data.has("sub_tick"):
			pub_leaked = true
	_check("human-gate log never stores sub_tick", not pub_leaked)
