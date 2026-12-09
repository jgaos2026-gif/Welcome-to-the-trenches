extends Node
## ABC×XYZ cognition tests (v1.4.0) — traces well-formed (all seven
## fields A/B/C/X/Y/Z/Ω), witnessed vs hearsay decisions, Ω recorded
## in the ledger, deterministic, rumor weights, shopkeeper mood math,
## ledger chain still verifies after traces.
## Run: godot --headless --path <project> res://tests/test_v14_cognition.tscn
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
	_test_trace_shape()
	_test_witnessed_hostile()
	_test_hearsay_trust()
	_test_omega_recorded()
	_test_deterministic()
	_test_rumor_weight()
	_test_mood()
	_test_ledger_chain()
	print("V14 COGNITION TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _base() -> Dictionary:
	return {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "inferred", "trust": -1.0, "context": "the player walked past", "facts": [], "unknowns": []}

func _test_trace_shape() -> void:
	var t := AbcXyz.assess(_base())
	for f in ["a", "b", "c", "x", "y", "z", "omega"]:
		_check("trace has field " + f, t.has(f))
	_check("trace has decision", t.has("decision"))
	_check("trace has confidence", t.has("confidence"))
	_check("trace has provenance", t.has("provenance"))

func _test_witnessed_hostile() -> void:
	var d := _base()
	d["observation"] = "witnessed"
	d["relationship"] = {"friend": 0, "enemy": 60}
	var t := AbcXyz.assess(d)
	_check("witnessed + enemy 60 -> hostile", String(t.get("decision", "")) == "hostile", str(t.get("decision", "")))
	_check("witnessed confidence 0.9", is_equal_approx(float(t.get("confidence", 0.0)), 0.9))
	_check("witnessed provenance stays witnessed", String(t.get("provenance", "")) == "witnessed")

func _test_hearsay_trust() -> void:
	var low := _base()
	low["observation"] = "hearsay"
	low["trust"] = 0.2
	var t1 := AbcXyz.assess(low)
	_check("hearsay trust 0.2 -> dismiss", String(t1.get("decision", "")) == "dismiss", str(t1.get("decision", "")))
	_check("hearsay provenance stays hearsay (low trust)", String(t1.get("provenance", "")) == "hearsay")
	var high := _base()
	high["observation"] = "hearsay"
	high["trust"] = 0.9
	var t2 := AbcXyz.assess(high)
	_check("hearsay trust 0.9 -> act_as_if", String(t2.get("decision", "")) == "act_as_if", str(t2.get("decision", "")))
	_check("hearsay provenance stays hearsay (high trust)", String(t2.get("provenance", "")) == "hearsay")

func _omega_gap_count() -> int:
	var n := 0
	for e in Game.ledger:
		if String(e.get("type", "")) == "OMEGA_GAP":
			n += 1
	return n

func _test_omega_recorded() -> void:
	var before := _omega_gap_count()
	Game.abc_observe("rumor", {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "hearsay", "trust": 0.4, "context": "a rumor about the corner store", "facts": [], "unknowns": ["whether the rumor is true"], "position": Vector3(-60, 0, 0), "gang": "", "minutes": 480})
	_check("omega gaps recorded in ledger", _omega_gap_count() > before, "before %d after %d" % [before, _omega_gap_count()])
	var found := false
	for e in Game.ledger:
		if String(e.get("type", "")) == "OMEGA_GAP" and String(e.get("data", {}).get("gap", "")) == "whether the rumor is true":
			found = true
	_check("omega gap names the unknown", found)

func _test_deterministic() -> void:
	var a := AbcXyz.assess(_base())
	var b := AbcXyz.assess(_base())
	_check("same input -> same trace", JSON.stringify(a) == JSON.stringify(b))

func _test_rumor_weight() -> void:
	_check("rumor_weight 0 -> 0", is_equal_approx(AbcXyz.rumor_weight(0.0, 1), 0.0))
	_check("rumor_weight 1 -> 1", is_equal_approx(AbcXyz.rumor_weight(1.0, 1), 1.0))
	_check("rumor_weight 0.5 -> 0.5", is_equal_approx(AbcXyz.rumor_weight(0.5, 1), 0.5))

func _test_mood() -> void:
	var moods := {}
	_check("fresh shop mood 0", is_equal_approx(AbcXyz.mood_delta(moods, "taqueria"), 0.0))
	AbcXyz.nudge_mood(moods, "taqueria", "witnessed_crime")
	_check("witnessed crime +0.05", is_equal_approx(AbcXyz.mood_delta(moods, "taqueria"), 0.05))
	AbcXyz.nudge_mood(moods, "taqueria", "kindness")
	_check("kindness -0.05 back to 0", is_equal_approx(AbcXyz.mood_delta(moods, "taqueria"), 0.0))
	AbcXyz.nudge_mood(moods, "taqueria", "kindness")
	_check("kindness again -0.05", is_equal_approx(AbcXyz.mood_delta(moods, "taqueria"), -0.05))
	AbcXyz.nudge_mood(moods, "taqueria", "kindness")
	_check("mood clamps at -0.05", is_equal_approx(AbcXyz.mood_delta(moods, "taqueria"), -0.05))

func _test_ledger_chain() -> void:
	Game.abc_observe("witness", {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "witnessed", "trust": 1.0, "context": "saw the player at the payphone", "facts": ["at the payphone"], "unknowns": [], "position": Vector3(92, 0, 0), "gang": "", "minutes": 480})
	Game.abc_observe("rumor", {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "hearsay", "trust": 0.4, "context": "heard about a robbery", "facts": [], "unknowns": ["who did it"], "position": Vector3.ZERO, "gang": "", "minutes": 480})
	_check("ledger chain verifies after traces", TrenchesLedger.verify_chain(Game.ledger))
