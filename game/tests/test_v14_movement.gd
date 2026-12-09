extends Node
## Movement tests (v1.4.0) — NPC limb-swing blend eases in/out,
## turns are gradual (not snapped) with turn lean, the Watcher's
## movement intent is consumed one-shot at retarget, and no ledger
## entries or watcher observations happen across physics frames
## without an event. (Player display yaw/pitch smoothing is covered
## by the 100 s main-scene run — the player only exists in the main
## scene, not in a unit test.)
## Run: godot --headless --path <project> res://tests/test_v14_movement.tscn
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
	_test_blend()
	_test_turn()
	_test_lean()
	_test_intent_consumed()
	await _test_no_ledger_growth()
	print("V14 MOVEMENT TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _make_npc(npc_id: String) -> TrenchNPC:
	var npc := TrenchNPC.new()
	add_child(npc)
	npc.setup(npc_id, "Test", "pedestrian", Color(0.5, 0.5, 0.5), false, false, Vector3(-50, 0, 5), Vector3(-40, 0, 5))
	return npc

func _test_blend() -> void:
	var npc := _make_npc("test_blend")
	npc.state = "walk"
	for i in 6:
		npc._animate_limbs(0.1, true)
	_check("blend rises toward 1 while walking", npc._move_blend > 0.5, "blend %.2f" % npc._move_blend)
	npc.state = "idle"
	for i in 12:
		npc._animate_limbs(0.1, false)
	_check("blend falls toward 0 while idle", npc._move_blend < 0.1, "blend %.2f" % npc._move_blend)
	npc.state = "chase"
	for i in 6:
		npc._animate_limbs(0.1, true)
	_check("blend rises toward 1.5 while chasing", npc._move_blend > 1.2, "blend %.2f" % npc._move_blend)
	npc.queue_free()

func _test_turn() -> void:
	var npc := _make_npc("test_turn")
	npc.rotation.y = 0.0
	npc._prev_yaw = 0.0
	var target := npc.global_position + Vector3(10, 0, 0)
	npc._walk_toward(target, 0.016)
	var full := atan2(-10.0, 0.0)
	_check("turn is gradual, not snapped", npc.rotation.y != full and npc.rotation.y < 0.0 and npc.rotation.y > full, "yaw %.3f full %.3f" % [npc.rotation.y, full])
	npc.queue_free()

func _test_lean() -> void:
	var npc := _make_npc("test_lean")
	npc.rotation.y = 0.0
	npc._animate_limbs(0.016, true)
	npc.rotation.y = 0.5
	npc._animate_limbs(0.016, true)
	_check("turn lean is non-zero after a fast turn", absf(npc._mesh.rotation.z) > 0.05, "lean %.3f" % npc._mesh.rotation.z)
	_check("turn lean clamps at 0.15", absf(npc._mesh.rotation.z) <= 0.15 + 0.001, "lean %.6f" % npc._mesh.rotation.z)
	npc.queue_free()

func _test_intent_consumed() -> void:
	Game.abc_observe("witness", {"actor": "npc_rosa", "other": "player", "relationship": {"friend": 0, "enemy": 0}, "observation": "witnessed", "trust": 1.0, "context": "saw the player at the payphone", "facts": ["at the payphone"], "unknowns": [], "position": Vector3(92, 0, 0), "gang": "gang_a", "minutes": 480})
	var intent := Game.take_npc_intent("npc_gang_a", "gang_a", Vector3(85, 0, 0))
	_check("watcher intent is offered at retarget", not intent.is_empty() and String(intent.get("mode", "")) == "gather", str(intent))
	var again := Game.take_npc_intent("npc_gang_a", "gang_a", Vector3(85, 0, 0))
	_check("watcher intent is one-shot", again.is_empty())

func _test_no_ledger_growth() -> void:
	var npc := _make_npc("test_frames")
	var size_before := Game.ledger.size()
	var obs_before := Game.titan_watcher.observations
	for i in 10:
		await get_tree().physics_frame
	_check("no ledger growth across 10 physics frames", Game.ledger.size() == size_before, "before %d after %d" % [size_before, Game.ledger.size()])
	_check("no watcher observations across frames", Game.titan_watcher.observations == obs_before)
	npc.queue_free()
