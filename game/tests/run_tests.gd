extends SceneTree

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	_test_scripts_load()
	_test_integrity_chain()
	_test_integrity_tamper()
	_test_save_roundtrip()
	_test_mission_sequence_contract()
	_test_relationship_bounds()
	_test_mobile_governor()
	_test_easter_egg_manager()
	# _test_game_menu is a coroutine (it awaits a frame). Calling it without await
	# lets the rest of the suite run while it is still suspended, so any check it
	# would add lands after the summary. Await it to keep the order deterministic.
	var before_menu_checks := checks
	await _test_game_menu()
	_check(checks - before_menu_checks >= 3, "menu test executed all of its assertions")
	_test_mobile_joystick()
	_test_bct_gate()
	var main_scene = load("res://scenes/main.tscn")
	_check(main_scene != null, "main game scene resource loads")
	if main_scene != null:
		var instance = main_scene.instantiate()
		root.add_child(instance)
		await process_frame
		_check(instance.get_node_or_null("Player") != null, "runtime scene creates the player")
		_check(instance.get_node_or_null("LittleVillage_26thStreet") != null, "runtime scene builds the neighborhood")
		_check(instance.get_node_or_null("MobilePerformanceGovernor") != null, "runtime scene starts the mobile governor")
		var district = instance.get_node_or_null("LittleVillage_26thStreet")
		if district != null:
			district.set_time_of_day(0.0)
			var night_energy: float = district.sun_light.light_energy
			district.set_time_of_day(12.0)
			var day_energy: float = district.sun_light.light_energy
			_check(day_energy > night_energy, "world lighting transitions from night to daytime")
		else:
			_check(false, "district exposes the day/night lighting controller")
		var boot_events: Array = instance.integrity.ledger
		var boot_payload: Dictionary = JSON.parse_string(str(boot_events[0].get("payload_json", "{}"))) if not boot_events.is_empty() else {}
		_check(boot_payload.get("year", 0) == 2015, "native world boot is stamped with the canonical 2015 setting")
		_check(absf(float(instance.get("world_minutes")) - 570.0) < 1.0, "new game begins at 09:30 local game time")
		var residents: Array = instance.get("npcs")
		if not residents.is_empty():
			var resident = residents[0]
			var original_trust: float = resident.trust
			var snapshot: Dictionary = instance.call("_capture_npc_state")
			resident.trust = 1.0
			instance.call("_restore_npc_state", snapshot)
			_check(is_equal_approx(resident.trust, original_trust), "NPC relationship state restores from the persistent snapshot")
			_check(snapshot.has(resident.npc_id), "NPC snapshot is keyed by stable resident ID")
		else:
			_check(false, "runtime scene provides residents for persistence validation")
		instance.queue_free()
		await process_frame
	print("TRENCHES_TESTS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)


const COMPILED_SCRIPTS := [
	"res://scripts/game.gd",
	"res://scripts/world_builder.gd",
	"res://scripts/player_controller.gd",
	"res://scripts/npc_agent.gd",
	"res://scripts/vehicle_controller.gd",
	"res://scripts/mobile_hud.gd",
	"res://scripts/save_integrity.gd",
	"res://scripts/mission_flow.gd",
	"res://scripts/mobile_governor.gd",
	"res://scripts/bct_gate.gd",
	"res://scripts/easter_egg_manager.gd",
	"res://scripts/game_menu.gd"
]

func _test_scripts_load() -> void:
	# load() returns a non-null Script even when the source failed to parse, so a
	# null check here can never fail. can_instantiate() is false exactly when the
	# script did not compile (verified against a deliberately broken GDScript).
	for path in COMPILED_SCRIPTS:
		var script: Script = load(path)
		_check(script != null and script.can_instantiate(), "script compiles: " + path)

func _test_integrity_chain() -> void:
	var integrity = load("res://scripts/save_integrity.gd").new()
	integrity.record("BOOT", {"district":"Little Village"})
	integrity.record("CHOICE", {"npc":"Rosa","choice":"kind"})
	_check(integrity.verify_chain(), "append-only event hash chain verifies")

func _test_integrity_tamper() -> void:
	var integrity = load("res://scripts/save_integrity.gd").new()
	integrity.record("CHOICE", {"cash":10})
	var altered_payload: Dictionary = JSON.parse_string(integrity.ledger[0]["payload_json"])
	altered_payload["cash"] = 999
	integrity.ledger[0]["payload_json"] = JSON.stringify(altered_payload, "", true, true)
	_check(not integrity.verify_chain(), "modified event payload is detected")
	var head_only = load("res://scripts/save_integrity.gd").new()
	head_only.last_hash = "FORGED_HEAD"
	_check(not head_only.verify_chain(), "forged ledger head is rejected even with an empty ledger")


func _test_save_roundtrip() -> void:
	var writer = load("res://scripts/save_integrity.gd").new()
	writer.record("CHECKPOINT", {"mission_step":2})
	var saved: bool = writer.save_state({"cash":17,"mission_step":2})
	_check(saved, "save checkpoint writes successfully")
	var reader = load("res://scripts/save_integrity.gd").new()
	var state: Dictionary = reader.load_state()
	_check(state.get("cash", -1) == 17 and reader.verify_chain(), "save reload restores state and validates ledger head")
	var save_path := ProjectSettings.globalize_path("user://trenches_chicago_save.json")
	var raw := FileAccess.open("user://trenches_chicago_save.json", FileAccess.READ)
	var envelope: Dictionary = JSON.parse_string(raw.get_as_text())
	raw.close()
	var altered_state: Dictionary = JSON.parse_string(envelope["state_json"])
	altered_state["cash"] = 999
	envelope["state_json"] = JSON.stringify(altered_state, "", true, true)
	var tamper_file := FileAccess.open("user://trenches_chicago_save.json", FileAccess.WRITE)
	tamper_file.store_string(JSON.stringify(envelope))
	tamper_file.close()
	var tamper_reader = load("res://scripts/save_integrity.gd").new()
	var tampered_state: Dictionary = tamper_reader.load_state()
	_check(tampered_state.get("integrity_error", false), "modified save snapshot is rejected against its ledger commitment")
	DirAccess.remove_absolute(save_path)

func _test_mission_sequence_contract() -> void:
	var flow = load("res://scripts/mission_flow.gd")
	var step := 0
	step = flow.advance(step, "tony")
	_check(step == 0, "unrelated NPC cannot advance the mission")
	step = flow.advance(step, "payphone")
	_check(step == 1, "payphone advances the opening objective")
	step = flow.advance(step, "rosa")
	_check(step == 2, "Rosa advances the second objective")
	step = flow.advance(step, "johnson")
	_check(step == 3, "Mr Johnson advances the third objective")
	step = flow.advance(step, "rosa")
	_check(flow.is_complete(step), "returning to Rosa completes the first-day mission")
	_check(flow.advance(step, "rosa") == step, "completed mission cannot advance beyond its terminal state")


func _test_bct_gate() -> void:
	var gate = load("res://scripts/bct_gate.gd").new()
	var pre_hash: String = gate.hash_state({"trust":40})
	var post_hash: String = gate.hash_state({"trust":48})
	var valid: Dictionary = gate.assess_transition("NPC_CHOICE", "EXECUTION", "MEMORY", 2, ["player-input", "npc-state"], ["PLAYER_SESSION"], pre_hash, post_hash, "Marcus")
	_check(gate.verify_local_record(valid), "six-strand local gate verifies evidence-backed T2 transition")
	var no_evidence: Dictionary = gate.assess_transition("NPC_CHOICE", "EXECUTION", "MEMORY", 2, [], ["PLAYER_SESSION"], pre_hash, post_hash, "Marcus")
	_check(no_evidence.get("trust_state") == "QUARANTINED", "BCT gate quarantines transitions without evidence")
	var no_owner: Dictionary = gate.assess_transition("HIGH_RISK", "EXECUTION", "GOVERNANCE", 4, ["evidence"], ["PLAYER_SESSION"], pre_hash, post_hash, "Marcus")
	_check(no_owner.get("trust_state") == "QUARANTINED", "T4 transition requires human-owner authority")
	var owner_approved: Dictionary = gate.assess_transition("HIGH_RISK", "EXECUTION", "GOVERNANCE", 4, ["evidence"], ["HUMAN_OWNER"], pre_hash, post_hash, "Marcus")
	_check(gate.verify_local_record(owner_approved), "T4 transition passes only with human-owner authority")
	var saved_clock: int = gate.logical_clock
	var saved_head: String = gate.previous_record_hash
	var restored_gate = load("res://scripts/bct_gate.gd").new()
	restored_gate.restore_checkpoint(saved_clock, saved_head)
	var next_record: Dictionary = restored_gate.assess_transition("NEXT", "EXECUTION", "MEMORY", 2, ["evidence"], ["PLAYER_SESSION"], pre_hash, post_hash, "Renee")
	_check(next_record.get("logical_clock") == saved_clock + 1 and next_record.get("causal_parents", [])[0] == saved_head, "BCT logical clock and causal head survive checkpoint restoration")

func _test_mobile_governor() -> void:
	var governor = load("res://scripts/mobile_governor.gd")
	_check(governor.classify(16.0, 250.0) == governor.QualityTier.HIGH, "mobile governor selects high quality inside budget")
	_check(governor.classify(20.0, 300.0) == governor.QualityTier.BALANCED, "mobile governor selects balanced quality under moderate pressure")
	_check(governor.classify(26.0, 700.0) == governor.QualityTier.PERFORMANCE, "mobile governor selects performance tier under pressure")



func _test_easter_egg_manager() -> void:
	var manager_script = load("res://scripts/easter_egg_manager.gd")
	_check(manager_script != null, "Easter egg manager script loads")
	if manager_script == null:
		return
	var manager = manager_script.new()
	root.add_child(manager)
	_check(manager.get_child_count() == 20, "twenty hidden neighborhood Easter eggs are created")
	var first_egg: Node3D = manager.get_child(0)
	var first_id := str(first_egg.get_meta("easter_egg_id"))
	var found: Dictionary = manager.discover(first_egg)
	_check(found.get("id", "") == first_id and found.get("found_count", 0) == 1, "first Easter egg discovery returns stable identity and count")
	_check(manager.discover(first_egg).is_empty(), "duplicate Easter egg discovery is rejected")
	var saved_ids: Array = manager.get_discovered_ids()
	var restored = manager_script.new()
	root.add_child(restored)
	restored.restore_discovered(saved_ids)
	_check(restored.get_discovered_ids().size() == 1 and not restored.get_child(0).visible, "Easter egg discovery survives snapshot restoration")
	manager.queue_free()
	restored.queue_free()

func _test_mobile_joystick() -> void:
	var hud_script = load("res://scripts/mobile_hud.gd")
	var hud = hud_script.new()
	root.add_child(hud)
	await process_frame
	hud._update_stick(Vector2(140, 85))
	_check(hud.move_vector.x > 0.99 and absf(hud.move_vector.y) < 0.01, "touch joystick maps local control coordinates to full right input")
	hud._update_stick(Vector2(85, 30))
	_check(hud.move_vector.y < -0.99 and absf(hud.move_vector.x) < 0.01, "touch joystick maps local control coordinates to full forward input")
	hud.queue_free()
	await process_frame

func _test_game_menu() -> void:
	var menu_script = load("res://scripts/game_menu.gd")
	_check(menu_script != null, "district map and inventory menu script loads")
	if menu_script == null:
		return
	var menu = menu_script.new()
	root.add_child(menu)
	await process_frame
	# update_world declares Array[Dictionary]; passing an untyped literal raises a
	# runtime error, which aborts this function and silently drops every _check
	# below it while the suite still reports zero failures.
	var markers: Array[Dictionary] = [{"name":"Taqueria Rosa", "position":Vector3(8, 0, -10.8)}]
	menu.update_world(Vector3(0, 0, 2.5), markers)
	menu.update_inventory([{"id":"water", "name":"Water", "quantity":2}])
	menu.show_map()
	_check(menu.panel.visible and menu.active_view == "MAP", "map opens with live player and landmark state")
	menu.show_inventory()
	_check(menu.panel.visible and menu.active_view == "BAG" and menu.body_label.text.contains("Water"), "inventory renders saved item quantities")
	menu.hide_panel()
	_check(not menu.panel.visible, "map and inventory overlay closes cleanly")
	menu.queue_free()
	await process_frame

func _test_relationship_bounds() -> void:
	var npc = load("res://scripts/npc_agent.gd").new()
	npc.trust = 99
	npc.react_to_choice("kind")
	_check(npc.trust == 100.0, "NPC trust clamps at 100")
	npc.suspicion = 95
	npc.react_to_choice("aggressive")
	_check(npc.suspicion == 100.0, "NPC suspicion clamps at 100")
	npc.free()
