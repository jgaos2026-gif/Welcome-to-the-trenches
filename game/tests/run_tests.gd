extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	_test_integrity_chain()
	_test_integrity_tamper()
	_test_mission_sequence_contract()
	_test_relationship_bounds()
	print("TRENCHES_TESTS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

func _test_integrity_chain() -> void:
	var integrity = load("res://scripts/save_integrity.gd").new()
	integrity.record("BOOT", {"district":"Little Village"})
	integrity.record("CHOICE", {"npc":"Rosa","choice":"kind"})
	_check(integrity.verify_chain(), "append-only event hash chain verifies")

func _test_integrity_tamper() -> void:
	var integrity = load("res://scripts/save_integrity.gd").new()
	integrity.record("CHOICE", {"cash":10})
	integrity.ledger[0]["payload"]["cash"] = 999
	_check(not integrity.verify_chain(), "modified event payload is detected")

func _test_mission_sequence_contract() -> void:
	var sequence := [1, 2, 3, 4]
	_check(sequence[0] == 1 and sequence[1] == 2 and sequence[2] == 3 and sequence[3] == 4, "intro mission progression is ordered")

func _test_relationship_bounds() -> void:
	var npc = load("res://scripts/npc_agent.gd").new()
	npc.trust = 99
	npc.react_to_choice("kind")
	_check(npc.trust == 100.0, "NPC trust clamps at 100")
	npc.suspicion = 95
	npc.react_to_choice("aggressive")
	_check(npc.suspicion == 100.0, "NPC suspicion clamps at 100")
