extends Node
## TITAN governance tests (v1.2.0) — headless, GDScript port of TITAN
## Stages 1–2 rules: admission gate, hash-chained ledger, clip-brick
## declarations, human gates, HMAC checkpoints.
## Run: godot --headless --path <project> res://tests/test_titan_governance.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.
## These tests prove the GOVERNANCE layer only — they do not prove the game
## plays on a phone, and they do not prove the Python/Rust TITAN core
## (which is the reference implementation, not the code running here).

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
	_test_bricks_load()
	_test_gate_admit_reject()
	_test_human_gates()
	_test_brick_loading_from_disk()
	_test_ledger_through_gate()
	_test_checkpoint()
	_test_wiring()
	_test_p1_workspace_inventory()
	print("TITAN TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _test_bricks_load() -> void:
	_check("spine initialized", Game.titan_spine != null)
	_check("bricks initialized", Game.titan_bricks != null)
	var ids: Array = Game.titan_bricks.brick_ids()
	_check("core_play brick loaded", ids.has("core_play"))
	_check("commerce brick loaded", ids.has("commerce"))
	_check("street brick loaded", ids.has("street"))
	_check("bricks loaded from JSON, not fallback", Game.titan_bricks.brick_ids().size() == 3 and Game.titan_bricks.load_errors.is_empty(), str(Game.titan_bricks.load_errors))

func _test_gate_admit_reject() -> void:
	var ok := Game.titan_gate("MONEY_PAY", {"amount": 40.0})
	_check("gate admits small pay", bool(ok.get("ok", false)) and String(ok.get("state", "")) == "COMMITTED")
	var over := Game.titan_gate("MONEY_SPEND", {"amount": 99999.0})
	_check("gate refuses over-cap spend", not bool(over.get("ok", true)))
	_check("over-cap refusal names the cap", "cap" in String(over.get("reason", "")))
	var bad := Game.titan_gate("LEDGER_REWRITE", {})
	_check("gate refuses prohibited kind", not bool(bad.get("ok", true)))
	var unknown := Game.titan_gate("TELEPORT", {})
	_check("gate refuses unknown kind", not bool(unknown.get("ok", true)))
	var neg := Game.titan_gate("MONEY_PAY", {"amount": -5.0})
	_check("gate refuses negative amount", not bool(neg.get("ok", true)))
	var decided: Array = Game.titan_spine.decisions_for("MONEY_PAY")
	_check("gate decisions are recorded", decided.size() >= 2)

func _test_human_gates() -> void:
	var pub := Game.titan_gate("PUBLISH", {})
	_check("publish refused by human gate", not bool(pub.get("ok", true)))
	_check("publish refusal names human gate", "human gate" in String(pub.get("reason", "")))
	var charge := Game.titan_gate("CHARGE", {"amount": 1.0})
	_check("charge refused by human gate", not bool(charge.get("ok", true)))
	var req := Game.titan_spine.request_human_gate("FIRST_CONTACT", {})
	_check("human-gate request never auto-approves", not bool(req.get("ok", true)))

func _test_brick_loading_from_disk() -> void:
	var dir_path := "user://titan_test_bricks"
	DirAccess.make_dir_recursive_absolute(dir_path)
	# A valid new brick: a new capability by declaration only, no code.
	var good := {
		"id": "test_brick", "name": "Test Brick", "version": 1,
		"permits": ["TEST_KIND"], "prohibits": [],
		"caps": {}, "owner_gates": [],
	}
	var f := FileAccess.open(dir_path + "/test_brick.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(good))
	f.close()
	# A malformed brick: must be refused, never enter the active set.
	var bad := FileAccess.open(dir_path + "/bad_brick.json", FileAccess.WRITE)
	bad.store_string('{"id": "bad_brick", "permits": "not-an-array"}')
	bad.close()
	# A brick that tries to permit a human-gated kind: refused by schema.
	var sneaky := FileAccess.open(dir_path + "/sneaky_brick.json", FileAccess.WRITE)
	sneaky.store_string(JSON.stringify({
		"id": "sneaky", "name": "Sneaky", "version": 1,
		"permits": ["PUBLISH"], "prohibits": [], "caps": {}, "owner_gates": [],
	}))
	sneaky.close()
	var loader := TitanClipBricks.new()
	var res: Dictionary = loader.load_from_dir(dir_path)
	_check("temp bricks load", int(res.get("loaded", 0)) == 1, str(res))
	_check("malformed + sneaky bricks reported as errors", loader.load_errors.size() == 2, str(loader.load_errors))
	_check("new kind permitted by declaration alone", bool(loader.permits("TEST_KIND").get("ok", false)))
	_check("bad brick kind not permitted", not bool(loader.permits("BAD_KIND").get("ok", false)))
	_check("sneaky brick did not smuggle PUBLISH", not bool(loader.permits("PUBLISH").get("ok", false)))
	_check("schema validation refuses non-array permits", TitanClipBricks.validate_declaration({"id": "x", "name": "x", "version": 1, "permits": "nope", "prohibits": [], "caps": {}, "owner_gates": []}) != "")
	_check("schema validation refuses human-gated permit", TitanClipBricks.validate_declaration({"id": "x", "name": "x", "version": 1, "permits": ["CHARGE"], "prohibits": [], "caps": {}, "owner_gates": []}) != "")

func _test_ledger_through_gate() -> void:
	Game.new_game()
	Game.ledger.clear()
	Game.ledger_append("GENESIS", {"game": "titan-test"})
	var before := Game.ledger.size()
	_check("pay through gate succeeds", Game.pay(40.0, "titan test pay"))
	_check("gate pay appended exactly one entry", Game.ledger.size() == before + 1)
	_check("chain verifies after gated pay", TrenchesLedger.verify_chain(Game.ledger))
	var tampered: Array = Game.ledger.duplicate(true)
	(tampered[1] as Dictionary)["data"] = {"character": "marcus", "amount": 9999.0}
	_check("ledger tamper detected", not TrenchesLedger.verify_chain(tampered))
	var pulse: Dictionary = TrenchesLedger.pulse_check(tampered)
	_check("pulse check finds the bad brick", not bool(pulse.get("ok", true)) and int(pulse.get("bad_index", -1)) == 1)

func _test_checkpoint() -> void:
	Game.new_game()
	Game.ledger.clear()
	Game.ledger_append("GENESIS", {"game": "titan-test"})
	Game.pay(40.0, "checkpoint pay")
	var cp: Dictionary = Game.titan_checkpoint()
	_check("checkpoint has a signature", String(cp.get("sig", "")) != "")
	_check("checkpoint verifies", Game.titan_spine.verify_checkpoint(cp, TrenchesLedger.head_hash(Game.ledger), Game.ledger.size()))
	var bad_head := cp.duplicate()
	bad_head["head"] = "deadbeef"
	_check("checkpoint rejects tampered head", not Game.titan_spine.verify_checkpoint(bad_head, TrenchesLedger.head_hash(Game.ledger), Game.ledger.size()))
	var bad_count := cp.duplicate()
	bad_count["count"] = int(cp.get("count", 0)) + 5
	_check("checkpoint rejects tampered count", not Game.titan_spine.verify_checkpoint(bad_count, TrenchesLedger.head_hash(Game.ledger), Game.ledger.size()))

func _test_wiring() -> void:
	Game.new_game()
	var c := Game.active_char()
	# Over-cap spend is refused by the GATE (not by funds): give the
	# character far more cash than the cap and it must still refuse.
	c["cash"] = 100000.0
	_check("wiring: over-cap spend refused", not Game.spend(99999.0, "titan wiring"))
	_check("wiring: cash unchanged after gate refusal", float(c["cash"]) == 100000.0)
	_check("wiring: small spend still works", Game.spend(45.0, "titan wiring small"))
	_check("wiring: small pay still works", Game.pay(40.0, "titan wiring pay"))
	var take := Game.take_job("rosa_store")
	_check("wiring: job take gated and admitted", bool(take.get("ok", false)), String(take.get("msg", "")))
	var fin := Game.finish_shift("rosa_store", 4, 4)
	_check("wiring: shift gated and admitted", bool(fin.get("ok", false)))
	var h := Missions.do_hustle("hustle_furniture")
	_check("wiring: hustle gated and admitted", bool(h.get("ok", false)))
	var h_dec: Array = Game.titan_spine.decisions_for("HUSTLE")
	_check("wiring: hustle decision recorded", h_dec.size() >= 1 and String(h_dec[h_dec.size() - 1].get("state", "")) == "COMMITTED")

func _test_p1_workspace_inventory() -> void:
	# P1 (repo game/ tree) was a RichTextLabel rendering raw BBCode because
	# bbcode_enabled defaults to false. This workspace tree renders the
	# inventory with plain Labels — there is no BBCode path to break.
	# Guard the class of bug here: the workspace HUD must contain no
	# RichTextLabel and no BBCode literals at all.
	var text := FileAccess.get_file_as_string("res://scripts/hud.gd")
	_check("P1 workspace: no RichTextLabel in hud", not ("RichTextLabel" in text))
	_check("P1 workspace: no BBCode literals in hud", not ("[color=" in text) and not ("[b]" in text))
