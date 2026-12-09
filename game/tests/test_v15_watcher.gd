extends Node
## v1.5.0 fix #5 — watcher nonce lane + same-tick exclusion tests.
## The watcher's assessments run on its OWN nonce lane (proposer
## "titan_watcher", monotonic nonces, never an NPC lane), and its
## ABCxXYZ crossings are excluded from the set it assesses in the same
## tick. The braid walk still terminates (assessment crossings never
## re-trigger assessment).
## Run: godot --headless --path <project> res://tests/test_v15_watcher.tscn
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
	_test_nonce_lane()
	_test_npc_lanes_untouched()
	_test_same_tick_exclusion()
	_test_walk_terminates()
	print("V15 WATCHER TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _witness_data(actor: String) -> Dictionary:
	return {"actor": actor, "other": "marcus", "relationship": {"friend": 0, "enemy": 60}, "observation": "witnessed", "trust": 0.9, "context": "saw the player rob a shop", "facts": ["robbery"], "unknowns": ["whether the player will strike again"], "position": Vector3.ZERO, "gang": "", "minutes": 480}

func _test_nonce_lane() -> void:
	var w := Game.titan_watcher
	Game.abc_observe("witness", _witness_data("rosa"))
	Game.abc_observe("witness", _witness_data("marta"))
	Game.braid_cross("CINEMA-CUT", "WORLD-HOT", {"camera": "first"})
	var nonces: Array = []
	var all_watcher := true
	for a in w.assessments:
		var t := a as Dictionary
		if String(t.get("proposer", "")) != TitanWatcher.WATCHER_PROPOSER:
			all_watcher = false
		nonces.append(int(t.get("nonce", 0)))
	_check("every assessment carries the watcher proposer id", all_watcher)
	_check("watcher nonces are 1..N with no gaps or duplicates", nonces == [1, 2, 3], "got %s" % str(nonces))
	_check("lane counter matches the assessment count", w.lane_nonce(TitanWatcher.WATCHER_PROPOSER) == 3)
	var no_borrow := true
	for a in w.assessments:
		var p := String((a as Dictionary).get("proposer", ""))
		if p == "rosa" or p == "marta" or p == "marcus":
			no_borrow = false
	_check("no assessment borrows an NPC id as proposer", no_borrow)

func _test_npc_lanes_untouched() -> void:
	var w := Game.titan_watcher
	_check("rosa lane untouched by watcher assessments", w.lane_nonce("rosa") == 0)
	_check("marta lane untouched by watcher assessments", w.lane_nonce("marta") == 0)
	_check("an NPC lane starts at 1 when first drawn", w.next_nonce("rosa") == 1)
	_check("a second NPC lane is independent", w.next_nonce("marta") == 1)
	_check("drawing an NPC lane does not advance the watcher lane", w.lane_nonce(TitanWatcher.WATCHER_PROPOSER) == 3)
	Game.abc_observe("witness", _witness_data("rosa"))
	var last: Dictionary = w.assessments[w.assessments.size() - 1]
	_check("watcher lane continues monotonically after NPC draws", int(last.get("nonce", 0)) == 4 and String(last.get("proposer", "")) == TitanWatcher.WATCHER_PROPOSER)

func _assessment_crossing() -> Dictionary:
	for e in Game.ledger:
		if String(e.get("type", "")) != "BRAID_CROSSING":
			continue
		var d: Dictionary = e.get("data", {})
		if String(d.get("a", "")) == "MIND-OMEGA" and String(d.get("b", "")) == "LEDGER-COLD":
			var inner: Dictionary = d.get("data", {})
			if bool(inner.get("from_watcher", false)):
				return {"a": String(d.get("a", "")), "b": String(d.get("b", "")), "rule": String(d.get("rule", "")), "data": inner}
	return {}

func _test_same_tick_exclusion() -> void:
	var w := Game.titan_watcher
	var tick := int(Game.world.get("minutes", 0))
	var crossing := _assessment_crossing()
	_check("an assessment crossing was written back", not crossing.is_empty())
	_check("write-back is stamped from_watcher + tick", bool((crossing.get("data", {}) as Dictionary).get("from_watcher", false)) and int((crossing.get("data", {}) as Dictionary).get("tick", -1)) == tick)
	var obs_before := w.observations
	var nonce_before := w.lane_nonce(TitanWatcher.WATCHER_PROPOSER)
	var refused := w.observe_crossing(crossing, tick)
	_check("same-tick watcher crossing is refused", refused.is_empty())
	_check("refusal counts as a same-tick exclusion", w.same_tick_exclusions == 1)
	_check("refusal consumes no observation", w.observations == obs_before)
	_check("refusal consumes no nonce", w.lane_nonce(TitanWatcher.WATCHER_PROPOSER) == nonce_before)
	var later := w.observe_crossing(crossing, tick + 1)
	_check("a later tick may assess it (it is history now)", not later.is_empty())
	_check("later-tick assessment is on the watcher lane", String(later.get("proposer", "")) == TitanWatcher.WATCHER_PROPOSER)
	var no_tick := w.observe_crossing(crossing)
	_check("no tick given -> refused fail-closed", no_tick.is_empty())
	_check("fail-closed refusal counts too", w.same_tick_exclusions == 2)
	var plain := w.observe_crossing({"a": "CINEMA-CUT", "b": "WORLD-HOT", "rule": "legal", "data": {}}, tick)
	_check("a non-watcher crossing is never excluded", not plain.is_empty())

func _test_walk_terminates() -> void:
	Game.new_game()
	var w := Game.titan_watcher
	Game.braid_cross("CINEMA-CUT", "WORLD-HOT", {"camera": "first"})
	_check("one crossing -> one observation", w.observations == 1, "got %d" % w.observations)
	var braid_crossings := 0
	var watcher_assessments := 0
	var assessment_writebacks := 0
	for e in Game.ledger:
		if String(e.get("type", "")) == "BRAID_CROSSING":
			braid_crossings += 1
			var d: Dictionary = e.get("data", {})
			if String(d.get("a", "")) == "MIND-OMEGA" and String(d.get("b", "")) == "LEDGER-COLD":
				assessment_writebacks += 1
		if String(e.get("type", "")) == "WATCHER_ASSESSMENT":
			watcher_assessments += 1
	_check("exactly two braid crossings (real + write-back)", braid_crossings == 2, "got %d" % braid_crossings)
	_check("exactly one assessment write-back", assessment_writebacks == 1)
	_check("exactly one watcher assessment (no re-trigger)", watcher_assessments == 1, "got %d" % watcher_assessments)
	Game.braid_cross("WORLD-HOT", "LEDGER-HOT", {"district": "little_village"})
	_check("second crossing -> second observation, walk still ends", w.observations == 2, "got %d" % w.observations)
