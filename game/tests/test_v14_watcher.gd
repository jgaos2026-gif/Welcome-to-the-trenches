extends Node
## TITAN Watcher Agent tests (v1.4.0) — assessments well-formed (all
## seven fields), Ω gaps flagged once, director beat follows the
## decision, NPC area intents fire one-shot, event-only (no per-frame
## cost), watcher never moves money, braid crossings assessed.
## Run: godot --headless --path <project> res://tests/test_v14_watcher.tscn
## Exits 0 when all pass, 1 when any fail.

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
	_test_well_formed()
	_test_omega_flagged()
	_test_beats()
	_test_intents()
	_test_event_only()
	_test_never_moves_money()
	_test_observe_crossing()
	print("V14 WATCHER TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _witness_data(gang: String = "", enemy: int = 0) -> Dictionary:
	return {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "witnessed", "trust": 1.0, "context": "saw the player at the payphone", "facts": ["at the payphone"], "unknowns": [], "position": Vector3(92, 0, 0), "gang": gang, "minutes": 480}

func _test_well_formed() -> void:
	var t := Game.abc_observe("witness", _witness_data())
	for f in ["a", "b", "c", "x", "y", "z", "omega"]:
		_check("assessment has field " + f, t.has(f))
	_check("assessment has decision", t.has("decision"))
	_check("assessment has director_beat", t.has("director_beat"))
	_check("assessment event recorded", String(t.get("event", "")) == "witness")
	_check("trace provenance keeps the observation kind", String(t.get("provenance", "")) == "witnessed")

func _test_omega_flagged() -> void:
	Game.abc_observe("rumor", {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "hearsay", "trust": 0.4, "context": "heard about a robbery", "facts": [], "unknowns": ["who did it"], "position": Vector3.ZERO, "gang": "", "minutes": 480})
	_check("omega gap flagged once per session", bool(Game.titan_watcher.flagged_gaps.get("who did it", false)))

func _test_beats() -> void:
	var d := _witness_data("gang_a", 60)
	d["relationship"] = {"friend": 0, "enemy": 60}
	Game.abc_observe("witness", d)
	_check("hostile witness -> chase beat", Game.titan_watcher.beat() == "chase", Game.titan_watcher.beat())
	Game.abc_observe("rumor", {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "hearsay", "trust": 0.1, "context": "a weak rumor", "facts": [], "unknowns": [], "position": Vector3.ZERO, "gang": "", "minutes": 480})
	_check("dismissed rumor -> quiet beat", Game.titan_watcher.beat() == "quiet", Game.titan_watcher.beat())

func _test_intents() -> void:
	Game.abc_observe("witness", _witness_data("gang_a", 60))
	var gather := Game.take_npc_intent("npc_gang_a", "gang_a", Vector3(85, 0, 0))
	_check("gang member gathers toward the event", not gather.is_empty() and String(gather.get("mode", "")) == "gather", str(gather))
	_check("gather target is the event position", (gather.get("target", Vector3.ZERO) as Vector3).distance_to(Vector3(92, 0, 0)) < 0.5, str(gather.get("target", Vector3.ZERO)))
	var again := Game.take_npc_intent("npc_gang_a", "gang_a", Vector3(85, 0, 0))
	_check("intent is one-shot (consumed)", again.is_empty())
	var disperse := Game.take_npc_intent("npc_other", "gang_b", Vector3(85, 0, 0))
	_check("other gang disperses away", not disperse.is_empty() and String(disperse.get("mode", "")) == "disperse", str(disperse))

func _test_event_only() -> void:
	_check("watcher is RefCounted (no _process, no node)", Game.titan_watcher is RefCounted)
	_check("watcher has no _process", not Game.titan_watcher.has_method("_process"))
	var obs_before := Game.titan_watcher.observations
	var size_before := Game.ledger.size()
	var _b := Game.titan_watcher.beat()
	var _i := Game.titan_watcher.area_intent_for("npc_x", "gang_a", Vector3.ZERO, 480)
	_check("beat()/intent calls do not observe", Game.titan_watcher.observations == obs_before)
	_check("beat()/intent calls do not ledger", Game.ledger.size() == size_before)

func _money_entry_count() -> int:
	var n := 0
	for e in Game.ledger:
		if String(e.get("type", "")).begins_with("MONEY_"):
			n += 1
	return n

func _test_never_moves_money() -> void:
	var cash_before := float(Game.active_char()["cash"])
	var money_before := _money_entry_count()
	Game.abc_observe("witness", _witness_data("gang_a", 60))
	Game.abc_observe("rumor", {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "hearsay", "trust": 0.4, "context": "a rumor", "facts": [], "unknowns": [], "position": Vector3.ZERO, "gang": "", "minutes": 480})
	Game.braid_cross("CINEMA-CUT", "WORLD-HOT", {"camera": "first"})
	_check("watcher never moves cash", is_equal_approx(float(Game.active_char()["cash"]), cash_before))
	_check("watcher writes no MONEY_* entries", _money_entry_count() == money_before)

func _test_observe_crossing() -> void:
	var obs_before := Game.titan_watcher.observations
	var crossing := {"a": "CINEMA-CUT", "b": "WORLD-HOT", "rule": "legal", "data": {}, "at": 0}
	var t := Game.titan_watcher.observe_crossing(crossing)
	for f in ["a", "b", "c", "x", "y", "z", "omega"]:
		_check("crossing assessment has field " + f, t.has(f))
	_check("crossing assessment event is braid_crossing", String(t.get("event", "")) == "braid_crossing")
	_check("crossing assessment provenance inferred", String(t.get("provenance", "")) == "inferred")
	_check("cut crossing -> close beat", String(t.get("director_beat", "")) == "close", str(t.get("director_beat", "")))
	_check("crossing assessment has omega", (t.get("omega", []) as Array).size() > 0, str(t.get("omega", [])))
	_check("one observation per crossing", Game.titan_watcher.observations == obs_before + 1)
