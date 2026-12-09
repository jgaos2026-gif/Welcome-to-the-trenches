extends Node
## 66-strand braid tests (v1.4.0) — every strand exists and is named,
## every legal crossing produces a ledger entry, illegal crossings are
## refused, QUARANTINE crossings are fail-closed and ledgered as holds,
## MIND-OMEGA crosses anything as a gap flag, watcher assessments are
## well-formed and only on crossings, gate crossings batch into
## BRAID_WORD at save, no per-frame cost.
## Honest limit (design file): the braid in the game is a structure
## built by construction; the braid relation of BCT as a whole is still
## NOT proven (V7 proven as stated only).
## Run: godot --headless --path <project> res://tests/test_v14_braid.tscn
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
	_test_strands()
	_test_legal_crossings()
	_test_illegal()
	_test_quarantine()
	_test_omega()
	_test_watcher_on_crossings()
	_test_braid_word()
	_test_word_order()
	_test_no_per_frame()
	_check("ledger chain verifies after all crossings", TrenchesLedger.verify_chain(Game.ledger))
	print("V14 BRAID TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _braid_count(a: String, b: String) -> int:
	var n := 0
	for e in Game.ledger:
		if String(e.get("type", "")) == "BRAID_CROSSING":
			var d: Dictionary = e.get("data", {})
			if String(d.get("a", "")) == a and String(d.get("b", "")) == b:
				n += 1
	return n

func _type_count(entry_type: String) -> int:
	var n := 0
	for e in Game.ledger:
		if String(e.get("type", "")) == entry_type:
			n += 1
	return n

func _test_strands() -> void:
	var names := TitanBraid.strand_names()
	_check("66 strands exist", names.size() == 66, "got %d" % names.size())
	var seen := {}
	var all_named := true
	for n in names:
		var s := String(n)
		if seen.has(s) or TitanBraid.describe(s) == "":
			all_named = false
		seen[s] = true
		var sys := TitanBraid.strand_system(s)
		var kind := TitanBraid.strand_kind(s)
		if not (sys in TitanBraid.SYSTEMS) or not (kind in TitanBraid.KINDS):
			all_named = false
	_check("every strand is unique, named, and parses", all_named)
	_check("6 systems x 11 kinds = 66", TitanBraid.SYSTEMS.size() * TitanBraid.KINDS.size() == 66)

func _test_legal_crossings() -> void:
	for pair in TitanBraid.LEGAL_CROSSINGS:
		var parts := String(pair).split("|")
		var a := parts[0]
		var b := parts[1]
		var before := _braid_count(a, b)
		var res := Game.braid_cross(a, b, {"test": true})
		_check("legal crossing ok: %s x %s" % [a, b], bool(res.get("ok", false)), str(res.get("reason", "")))
		_check("legal crossing ledgered: %s x %s" % [a, b], _braid_count(a, b) == before + 1, "before %d after %d" % [before, _braid_count(a, b)])

func _test_illegal() -> void:
	var res := Game.braid_cross("SPINE-CUT", "WORLD-COLD", {"test": true})
	_check("illegal crossing refused", not bool(res.get("ok", true)))
	_check("illegal crossing names the rule", String(res.get("rule", "")) == "illegal", str(res.get("rule", "")))
	_check("illegal crossing ledgered nothing", _braid_count("SPINE-CUT", "WORLD-COLD") == 0)
	var unknown := Game.braid_cross("NOPE-X", "MIND-HOT", {"test": true})
	_check("unknown strand refused", not bool(unknown.get("ok", true)) and String(unknown.get("rule", "")) == "unknown_strand", str(unknown.get("rule", "")))

func _test_quarantine() -> void:
	var before := _type_count("BRAID_QUARANTINE")
	var res := Game.braid_cross("SPINE-PROPOSE", "SPINE-QUARANTINE", {"test": true})
	_check("quarantine crossing refused", not bool(res.get("ok", true)))
	_check("quarantine crossing flags quarantined", bool(res.get("quarantined", false)))
	_check("quarantine hold is ledgered", _type_count("BRAID_QUARANTINE") == before + 1)
	_check("quarantine crossing never happens", _braid_count("SPINE-PROPOSE", "SPINE-QUARANTINE") == 0)

func _test_omega() -> void:
	var res := Game.braid_cross("MIND-OMEGA", "PLAYER-HOT", {"test": true})
	_check("MIND-OMEGA x any strand is legal", bool(res.get("ok", false)), str(res.get("reason", "")))
	_check("MIND-OMEGA crossing rule is omega_gap", String(res.get("rule", "")) == "omega_gap", str(res.get("rule", "")))

func _test_watcher_on_crossings() -> void:
	Game.new_game()
	_check("watcher starts with 0 observations", Game.titan_watcher.observations == 0)
	Game.braid_cross("CINEMA-CUT", "WORLD-HOT", {"camera": "first"})
	_check("one observation per crossing", Game.titan_watcher.observations == 1)
	_check("cut crossing -> close beat", Game.titan_watcher.beat() == "close", Game.titan_watcher.beat())
	Game.braid_cross("WORLD-HOT", "LEDGER-HOT", {"district": "little_village"})
	_check("second crossing -> second observation", Game.titan_watcher.observations == 2)
	var last_assessment := {}
	var last_provenance := ""
	for e in Game.ledger:
		if String(e.get("type", "")) == "WATCHER_ASSESSMENT":
			var d: Dictionary = e.get("data", {})
			last_assessment = d.get("assessment", {})
			last_provenance = String(d.get("provenance", ""))
	_check("crossing assessment is an observation, not a fact", last_provenance == "observation", last_provenance)
	_check("crossing assessment trace provenance is inferred", String(last_assessment.get("provenance", "")) == "inferred", str(last_assessment.get("provenance", "")))
	var well_formed := true
	for f in ["a", "b", "c", "x", "y", "z", "omega"]:
		if not last_assessment.has(f):
			well_formed = false
	_check("crossing assessment well-formed (7 fields)", well_formed)
	_check("crossing assessment has omega", (last_assessment.get("omega", []) as Array).size() > 0)

func _test_braid_word() -> void:
	Game.new_game()
	var size_before := Game.ledger.size()
	var word_before := Game.braid_word.size()
	var res := Game.titan_gate("MONEY_PAY", {"amount": 10.0})
	_check("gate still admits a small pay", bool(res.get("ok", false)))
	_check("gate ledgers nothing live", Game.ledger.size() == size_before, "before %d after %d" % [size_before, Game.ledger.size()])
	_check("gate appends two crossings to the braid word", Game.braid_word.size() == word_before + 2, "word %d" % Game.braid_word.size())
	_check("word first: PLAYER-PROPOSE x SPINE-ADMIT", String(Game.braid_word[word_before].get("a", "")) == "PLAYER-PROPOSE" and String(Game.braid_word[word_before].get("b", "")) == "SPINE-ADMIT")
	_check("word second: SPINE-COMMIT x LEDGER-COLD", String(Game.braid_word[word_before + 1].get("a", "")) == "SPINE-COMMIT" and String(Game.braid_word[word_before + 1].get("b", "")) == "LEDGER-COLD")
	# Batch at save: every crossing reaches the ledger, in order.
	var save_existed := FileAccess.file_exists(Game.SAVE_PATH)
	var saved := Game.save_game()
	_check("save succeeds with a braid word", bool(saved.get("ok", false)), str(saved.get("msg", "")))
	var found := false
	for e in Game.ledger:
		if String(e.get("type", "")) == "BRAID_WORD":
			found = true
			_check("BRAID_WORD batch has both crossings", int(e.get("data", {}).get("count", 0)) >= 2, "count %d" % int(e.get("data", {}).get("count", 0)))
	_check("BRAID_WORD entry ledgered at save", found)
	_check("braid word clears after save", Game.braid_word.is_empty())
	if not save_existed:
		DirAccess.remove_absolute(Game.SAVE_PATH)

func _test_word_order() -> void:
	Game.new_game()
	Game.braid_cross("PLAYER-PROPOSE", "SPINE-ADMIT", {"test": true}, false)
	Game.braid_cross("SPINE-COMMIT", "LEDGER-COLD", {"test": true}, false)
	var first := -1
	var second := -1
	for i in Game.ledger.size():
		var e: Dictionary = Game.ledger[i]
		if String(e.get("type", "")) != "BRAID_CROSSING":
			continue
		var d: Dictionary = e.get("data", {})
		if String(d.get("a", "")) == "PLAYER-PROPOSE" and first == -1:
			first = i
		elif String(d.get("a", "")) == "SPINE-COMMIT" and first != -1:
			second = i
	_check("braid word order is the run order", first != -1 and second != -1 and first < second, "first %d second %d" % [first, second])

func _test_no_per_frame() -> void:
	_check("braid is RefCounted (no _process, no node)", Game.titan_braid is RefCounted)
	_check("braid has no _process", not Game.titan_braid.has_method("_process"))
	_check("watcher has no _process", not Game.titan_watcher.has_method("_process"))
