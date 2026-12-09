extends Node
## v1.5.0 fix #6 — crossing-table semantics tests.
## Illegal = "not in the table" (refused, ledgered as BRAID_REFUSED).
## The table grows ONLY through a gated, ledgered crossing-addition
## event (permit CROSSING_ADD, receipt COMMITTED). A table addition
## without a gate receipt is refused. A table addition with a receipt
## works, and the new crossing is then legal. The new_game bootstrap
## adds the LOD rung crossings through the same gated path, so a rung
## change produces a ledgered BRAID_CROSSING.
## Run: godot --headless --path <project> res://tests/test_v15_crossing_table.tscn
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
	_test_bootstrap()
	_test_illegal_refused_and_ledgered()
	_test_add_without_receipt_refused()
	_test_add_with_receipt_works()
	_test_add_guards()
	_test_rung_crossing_legal()
	_test_brick_sync()
	print("V15 CROSSING TABLE TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _type_count(entry_type: String) -> int:
	var n := 0
	for e in Game.ledger:
		if String(e.get("type", "")) == entry_type:
			n += 1
	return n

func _test_bootstrap() -> void:
	_check("bootstrap added the 3 rung crossings", Game.titan_braid.added_crossings.size() == 3, "got %d" % Game.titan_braid.added_crossings.size())
	_check("bootstrap ledgered 3 BRAID_TABLE_ADD entries", _type_count("BRAID_TABLE_ADD") == 3)
	_check("rung pair WORLD-HOT x WORLD-WARM is legal", Game.titan_braid.is_legal("WORLD-HOT", "WORLD-WARM"))
	_check("rung pair WORLD-WARM x WORLD-COLD is legal", Game.titan_braid.is_legal("WORLD-WARM", "WORLD-COLD"))
	_check("rung pair WORLD-HOT x WORLD-COLD is legal", Game.titan_braid.is_legal("WORLD-HOT", "WORLD-COLD"))
	_check("static table still has its 10", TitanBraid.LEGAL_CROSSINGS.size() == 10)
	_check("live table is 10 static + 3 added", Game.titan_braid.legal_crossings().size() == 13)

func _test_illegal_refused_and_ledgered() -> void:
	var before := _type_count("BRAID_REFUSED")
	var res := Game.braid_cross("SPINE-CUT", "WORLD-COLD", {"test": true})
	_check("illegal crossing refused", not bool(res.get("ok", true)))
	_check("illegal crossing names the rule", String(res.get("rule", "")) == "illegal")
	_check("refusal is ledgered as BRAID_REFUSED", _type_count("BRAID_REFUSED") == before + 1)
	var last := {}
	for e in Game.ledger:
		if String(e.get("type", "")) == "BRAID_REFUSED":
			last = e.get("data", {})
	_check("BRAID_REFUSED names the pair", String(last.get("a", "")) == "SPINE-CUT" and String(last.get("b", "")) == "WORLD-COLD")
	# The refusal ledgered nothing as a crossing.
	var crossings := 0
	for e in Game.ledger:
		if String(e.get("type", "")) == "BRAID_CROSSING":
			var d: Dictionary = e.get("data", {})
			if String(d.get("a", "")) == "SPINE-CUT":
				crossings += 1
	_check("refused crossing never becomes a BRAID_CROSSING", crossings == 0)

func _test_add_without_receipt_refused() -> void:
	var before := _type_count("BRAID_TABLE_ADD_REFUSED")
	var no_receipt := Game._braid_table_add_receipt("CINEMA-HOT", "WORLD-HOT", {})
	_check("addition with an empty receipt is refused", not bool(no_receipt.get("ok", true)))
	var discarded := Game._braid_table_add_receipt("CINEMA-HOT", "WORLD-HOT", {"ok": false, "state": "DISCARDED", "reason": "no brick permits it"})
	_check("addition with a discarded receipt is refused", not bool(discarded.get("ok", true)))
	_check("both refusals are ledgered", _type_count("BRAID_TABLE_ADD_REFUSED") == before + 2)
	_check("the table did not grow", not Game.titan_braid.is_legal("CINEMA-HOT", "WORLD-HOT"))
	# Public path, gate refusing: strip CROSSING_ADD from the live
	# bricks, attempt, restore immediately (no early return between).
	var bricks_obj: TitanClipBricks = Game.titan_spine.bricks
	var saved: Array = (bricks_obj.bricks as Array).duplicate(true)
	for b in bricks_obj.bricks:
		(b.get("permits", []) as Array).erase("CROSSING_ADD")
	var gated := Game.braid_table_add("CINEMA-HOT", "WORLD-HOT")
	_check("gate refusal blocks the public addition", not bool(gated.get("ok", true)))
	bricks_obj.bricks = saved
	_check("the table still did not grow", not Game.titan_braid.is_legal("CINEMA-HOT", "WORLD-HOT"))

func _test_add_with_receipt_works() -> void:
	var before := _type_count("BRAID_TABLE_ADD")
	var added := Game.braid_table_add("CINEMA-HOT", "WORLD-HOT")
	_check("gated addition works", bool(added.get("ok", false)), str(added.get("reason", "")))
	_check("addition is ledgered as BRAID_TABLE_ADD", _type_count("BRAID_TABLE_ADD") == before + 1)
	_check("the new crossing is now legal", Game.titan_braid.is_legal("CINEMA-HOT", "WORLD-HOT"))
	var res := Game.braid_cross("CINEMA-HOT", "WORLD-HOT", {"test": true})
	_check("the added crossing now crosses", bool(res.get("ok", false)))
	_check("the added crossing is ledgered", _type_count("BRAID_CROSSING") > 0)

func _test_add_guards() -> void:
	var dup := Game.braid_table_add("CINEMA-HOT", "WORLD-HOT")
	_check("adding a legal crossing again is refused", not bool(dup.get("ok", true)))
	var unknown := Game.braid_table_add("NOPE-X", "WORLD-HOT")
	_check("adding an unknown strand is refused", not bool(unknown.get("ok", true)))
	var quar := Game.braid_table_add("MIND-HOT", "SPINE-QUARANTINE")
	_check("a QUARANTINE pair is never table-legal", not bool(quar.get("ok", true)))
	var omega := Game.braid_table_add("MIND-OMEGA", "WORLD-HOT")
	_check("an OMEGA pair needs no table entry", not bool(omega.get("ok", true)))

func _test_rung_crossing_legal() -> void:
	# The #1 ladder's rung change attempts WORLD-WARM x WORLD-HOT:
	# after the bootstrap it must produce a ledgered BRAID_CROSSING,
	# not a refusal. (The count grows by 2: the rung crossing plus
	# the watcher's MIND-OMEGA x LEDGER-COLD write-back.)
	var before := _rung_crossing_count()
	var res := Game.braid_cross("WORLD-WARM", "WORLD-HOT", {"district": "little_village", "from": "warm", "to": "hot"})
	_check("rung change crossing is legal after bootstrap", bool(res.get("ok", false)), str(res.get("reason", "")))
	_check("rung change is ledgered as BRAID_CROSSING", _rung_crossing_count() == before + 1)

func _rung_crossing_count() -> int:
	var n := 0
	for e in Game.ledger:
		if String(e.get("type", "")) != "BRAID_CROSSING":
			continue
		var d: Dictionary = e.get("data", {})
		if (String(d.get("a", "")) == "WORLD-WARM" and String(d.get("b", "")) == "WORLD-HOT") or (String(d.get("a", "")) == "WORLD-HOT" and String(d.get("b", "")) == "WORLD-WARM"):
			n += 1
	return n

func _test_brick_sync() -> void:
	# CROSSING_ADD is permitted by the JSON bricks and by the fallback.
	var perm: Dictionary = Game.titan_spine.bricks.permits("CROSSING_ADD")
	_check("core_play permits CROSSING_ADD", bool(perm.get("ok", false)), str(perm.get("reason", "")))
	var fallback := TitanClipBricks.new()
	var loaded: Dictionary = fallback.load_from_dir("res://does_not_exist_dir")
	_check("missing dir falls back to compiled-in bricks", bool(loaded.get("fallback", false)))
	var fperm: Dictionary = fallback.permits("CROSSING_ADD")
	_check("fallback permits CROSSING_ADD", bool(fperm.get("ok", false)))
	var cutscene: Dictionary = fallback.permits("CUTSCENE_PLAY")
	_check("fallback permits CUTSCENE_PLAY (pre-existing gap fixed)", bool(cutscene.get("ok", false)))
	var json_perm: Dictionary = Game.titan_spine.bricks.permits("CUTSCENE_PLAY")
	_check("JSON bricks permit CUTSCENE_PLAY", bool(json_perm.get("ok", false)))
