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
	_test_touch_stick_math()
	# _test_game_menu is a coroutine (it awaits a frame). Calling it without await
	# lets the rest of the suite run while it is still suspended, so any check it
	# would add lands after the summary. Await it to keep the order deterministic.
	var before_menu_checks := checks
	await _test_game_menu()
	_check(checks - before_menu_checks >= 3, "menu test executed all of its assertions")
	_test_mobile_joystick()
	_test_bct_gate()
	_test_belief_ledger()
	_test_testimony_evidence()
	var before_wiring_checks := checks
	await _test_belief_wiring()
	_check(checks - before_wiring_checks >= 8, "belief-wiring test executed all of its assertions")
	var before_persistence_checks := checks
	await _test_belief_persistence()
	_check(checks - before_persistence_checks >= 20, "belief-persistence test executed all of its assertions")
	var before_standing_checks := checks
	await _test_public_standing()
	_check(checks - before_standing_checks >= 9, "public-standing test executed all of its assertions")
	_test_work_gate_decisions()
	var before_work_checks := checks
	await _test_work_gate_dialogue()
	_check(checks - before_work_checks >= 6, "work-gate dialogue test executed all of its assertions")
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
	"res://scripts/game_menu.gd",
	"res://scripts/belief_ledger.gd",
	"res://scripts/work_gate.gd"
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


func _test_touch_stick_math() -> void:
	var hud_script = load("res://scripts/mobile_hud.gd")
	_check(hud_script != null, "mobile HUD script loads for touch-input validation")
	if hud_script == null:
		return
	var center: Vector2 = hud_script.normalize_stick(Vector2(85.0, 85.0))
	var dead_zone: Vector2 = hud_script.normalize_stick(Vector2(90.0, 85.0))
	var right: Vector2 = hud_script.normalize_stick(Vector2(140.0, 85.0))
	var diagonal: Vector2 = hud_script.normalize_stick(Vector2(140.0, 140.0))
	_check(center == Vector2.ZERO, "joystick center produces zero movement")
	_check(dead_zone == Vector2.ZERO, "joystick filters accidental micro-touch movement")
	_check(right.is_equal_approx(Vector2.RIGHT), "joystick full-right input reaches full normalized speed")
	_check(absf(diagonal.length() - 1.0) < 0.001, "joystick diagonal input is clamped to unit magnitude")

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
	# _update_stick takes a screen point now (InputEventScreenTouch.position is in
	# viewport space). Feed it the canvas position of a local stick offset, so this
	# check fails if the screen->local transform is ever dropped again.
	var stick_xf: Transform2D = hud.stick_control.get_global_transform_with_canvas()
	hud._update_stick(stick_xf * Vector2(140, 85))
	_check(hud.move_vector.x > 0.99 and absf(hud.move_vector.y) < 0.01, "touch joystick maps local control coordinates to full right input")
	hud._update_stick(stick_xf * Vector2(85, 30))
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

# Belief ledger port (scripts/belief_ledger.gd). Refusal cases intentionally push
# engine errors; failures are counted by _check, not by stderr noise.
func _test_belief_ledger() -> void:
	var Ledger = load("res://scripts/belief_ledger.gd")
	var seen = Ledger.new()

	seen.observe("rosa", "the car hit the boy", "evt-1", 0, "26th", "saw it happen",
		Ledger.BeliefRetention.STANDARD)
	var belief: Dictionary = seen.belief_for("rosa", "the car hit the boy", 0)
	_check(belief["is_witnessed_fact"], "observation is a witnessed fact")
	_check(is_equal_approx(belief["confidence"], 1.0), "observation is recorded at full confidence")
	_check(belief["provenance_event_id"] == "evt-1", "belief keeps the event that created it")
	_check(seen.may_testify_as_witness(belief), "a live witnessed fact may be testified to")

	var halved: Dictionary = seen.belief_for("rosa", "the car hit the boy", 3600)
	_check(absf(halved["confidence"] - 0.5) < 0.001, "standard belief halves every 3600 ticks")
	_check(halved["is_witnessed_fact"], "decay does not erase the witnessed-fact flag")
	var at_creation: Dictionary = seen.belief_for("rosa", "the car hit the boy", -5)
	_check(is_equal_approx(at_creation["confidence"], 1.0), "a tick before creation does not inflate confidence")

	var unknown: Dictionary = seen.belief_for("rosa", "the mayor is a vampire", 0)
	_check(unknown["best_source"] == Ledger.BeliefSource.UNKNOWN, "unknown claim reports Unknown, not Inference")
	_check(unknown["supporting_records"] == 0 and unknown["provenance_event_id"] == "", "unknown claim carries no provenance")

	var inferred = seen.infer("miguel", "rosa saw the crash", "evt-2", 0, "corner", "guessed from her face", 0.5)
	_check(inferred != null, "an inference with real confidence is accepted")
	_check(not seen.belief_for("miguel", "rosa saw the crash", 0)["is_witnessed_fact"], "an inference is never a witnessed fact")
	_check(seen.infer("miguel", "the block is cursed", "evt-3", 0, "corner", "felt it", 0.99) == null, "an inference cannot be near-certain")
	_check(seen.infer("miguel", "the block is cursed", "evt-3", 0, "corner", "felt it", 0.0) == null, "an inference needs confidence above zero")

	var told = seen.hear_from("ana", seen, "rosa", "the car hit the boy", "evt-1", 0, "porch", "rosa told me", 80.0)
	_check(told != null, "a rumour from a live witness is recorded")
	var rumour: Dictionary = seen.belief_for("ana", "the car hit the boy", 0)
	_check(not rumour["is_witnessed_fact"], "hearsay never becomes a witnessed fact")
	_check(rumour["confidence"] < 1.0, "a rumour never arrives at full confidence")
	_check(rumour["provenance_npc_id"] == "rosa", "hearsay keeps the teller as provenance")
	_check(rumour["best_source"] == Ledger.BeliefSource.HEARSAY, "hearsay keeps its own source class")

	var second = seen.hear_from("beto", seen, "ana", "the car hit the boy", "evt-1", 0, "corner", "ana told me", 80.0)
	_check(second != null and seen.belief_for("beto", "the car hit the boy", 0)["confidence"] < rumour["confidence"],
		"each hop of a rumour is weaker than the last")
	_check(seen.hear_from("ana", seen, "ana", "the car hit the boy", "evt-1", 0, "porch", "me", 80.0) == null,
		"an NPC cannot tell itself a rumour")
	_check(seen.hear_from("ana", seen, "", "the car hit the boy", "evt-1", 0, "porch", "someone", 80.0) == null,
		"hearsay needs a named teller")
	var empty_ledger = Ledger.new()
	_check(seen.hear_from("ana", empty_ledger, "rosa", "the car hit the boy", "evt-1", 0, "porch", "x", 80.0) == null,
		"hearsay from a teller holding nothing is refused")

	var stale = Ledger.new()
	stale.observe("cruz", "the taqueria is open", "evt-4", 0, "26th", "saw the sign",
		Ledger.BeliefRetention.TRANSIENT)
	_check(stale.forget("cruz", 600) == 0, "a transient belief survives its first half-life")
	_check(stale.forget("cruz", 3000) == 1, "a transient belief is forgotten once past the floor")
	_check(stale.count() == 0, "forgetting removes the record, not just the view")

	var tight = Ledger.new(2)
	tight.observe("juan", "the plant closed", "evt-5", 0, "26th", "read the notice", Ledger.BeliefRetention.DURABLE)
	tight.observe("juan", "it is raining", "evt-6", 1, "26th", "felt it")
	tight.observe("juan", "the bus is late", "evt-7", 2, "26th", "waited")
	_check(tight.count() == 2, "the ledger evicts to stay at capacity")
	_check(tight.belief_for("juan", "the plant closed", 2)["supporting_records"] == 1, "durable records survive eviction pressure")
	_check(tight.belief_for("juan", "it is raining", 2)["supporting_records"] == 0, "the oldest non-durable record is the one evicted")

	var sealed = Ledger.new(2)
	sealed.observe("pepe", "a", "evt-8", 0, "26th", "x", Ledger.BeliefRetention.DURABLE)
	sealed.observe("pepe", "b", "evt-9", 0, "26th", "x", Ledger.BeliefRetention.DURABLE)
	var refused = sealed.observe("pepe", "c", "evt-10", 0, "26th", "x", Ledger.BeliefRetention.DURABLE)
	_check(refused == null, "a write is refused when only durable records could be discarded")
	_check(sealed.count() == 2, "a refused write does not shrink the ledger")

	var cold = Ledger.new()
	cold.observe("lupe", "the mural is gone", "evt-11", 0, "26th", "x", Ledger.BeliefRetention.STANDARD)
	var faded: Dictionary = cold.belief_for("lupe", "the mural is gone", 30000)
	_check(not cold.may_testify_as_witness(faded), "a witnessed fact faded below the floor cannot testify")

	var order = Ledger.new()
	order.observe("sofia", "zeta", "evt-12", 0, "26th", "x")
	order.observe("sofia", "alpha", "evt-13", 0, "26th", "x")
	var sorted_claims: Array = []
	for entry in order.snapshot("sofia", 0):
		sorted_claims.append(entry["claim"])
	_check(sorted_claims == ["alpha", "zeta"], "snapshot is sorted and complete")


## Testimony rests on the witness evidence, not on the strongest record the NPC
## happens to hold. Before this test existed, a resident with one old sighting and
## one fresh rumour could testify as an eyewitness at the rumour's confidence, to
## the rumour's event, naming the teller as provenance. That passed every check.
func _test_testimony_evidence() -> void:
	var Ledger = load("res://scripts/belief_ledger.gd")
	var claim := "player_acted_rough"

	var mixed = Ledger.new()
	mixed.observe("rosa", claim, "evt-old", 100, "26th", "saw it myself")
	mixed.observe("nia", claim, "evt-fresh", 8000, "26th", "saw it myself")
	mixed.hear_from("rosa", mixed, "nia", claim, "evt-fresh", 8000, "26th", "nia told me", 80.0)

	var belief: Dictionary = mixed.belief_for("rosa", claim, 8000)
	_check(bool(belief["is_witnessed_fact"]), "one live sighting still marks the claim as first-hand")
	_check(str(belief["provenance_event_id"]) == "evt-fresh" and str(belief["provenance_npc_id"]) == "nia",
		"the strongest record is reported as the rumour it is, teller and event named")
	_check(str(belief["witness_event_id"]) == "evt-old",
		"the witness evidence points at the event she actually saw, not at the rumour's event")
	_check(float(belief["witness_confidence"]) < float(belief["confidence"]),
		"the eyewitness confidence is her own decayed sighting, not the rumour's strength")
	_check(not mixed.may_testify_as_witness(belief),
		"a fresh rumour cannot lend its confidence to a half-remembered sighting")

	# The same NPC, the same claim, but the sighting is still strong: testimony stands.
	var fresh = Ledger.new()
	fresh.observe("rosa", claim, "evt-old", 0, "26th", "saw it myself")
	fresh.observe("nia", claim, "evt-fresh", 0, "26th", "saw it myself")
	fresh.hear_from("rosa", fresh, "nia", claim, "evt-fresh", 0, "26th", "nia told me", 80.0)
	var fresh_belief: Dictionary = fresh.belief_for("rosa", claim, 0)
	_check(fresh.may_testify_as_witness(fresh_belief),
		"a strong live sighting may still be testified to when a rumour is also held")
	_check(str(fresh_belief["witness_event_id"]) == "evt-old"
		and str(fresh_belief["provenance_event_id"]) == "evt-old",
		"when her own sighting is the strongest record, both names point at it")

	# Hearsay alone, at any strength, never testifies, and a bundle without the
	# witness evidence fails closed instead of borrowing the overall confidence.
	var rumour_only = Ledger.new()
	rumour_only.observe("nia", claim, "evt-fresh", 0, "26th", "saw it myself")
	rumour_only.hear_from("rosa", rumour_only, "nia", claim, "evt-fresh", 0, "26th", "nia told me", 80.0)
	var rumour_belief: Dictionary = rumour_only.belief_for("rosa", claim, 0)
	_check(not bool(rumour_belief["is_witnessed_fact"]), "hearsay alone is not a witnessed fact")
	_check(not rumour_only.may_testify_as_witness(rumour_belief), "hearsay alone never testifies")
	_check(not rumour_only.may_testify_as_witness({"confidence": 0.99, "is_witnessed_fact": true}),
		"a belief with no witness evidence refuses testimony even when it claims to have seen it")
	_check(str(rumour_only.belief_for("rosa", claim, 0)["witness_event_id"]) == "",
		"a resident who only heard the rumour has no witnessed event to name")

## The milestone test: a resident's visible behaviour has to change because of what
## they believe, through the real dialogue loop, and the belief has to reach them
## the way it is supposed to (witness vs. hearsay).
func _test_belief_wiring() -> void:
	var main_scene = load("res://scenes/main.tscn")
	if main_scene == null:
		_check(false, "belief wiring: main scene loads")
		return
	var game = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)

	var residents: Array = game.get("npcs")
	var rosa = null
	var nia = null
	var johnson = null
	var tony = null
	for resident in residents:
		match resident.npc_id:
			"rosa": rosa = resident
			"nia": nia = resident
			"johnson": johnson = resident
			"tony": tony = resident
	if rosa == null or nia == null or johnson == null or tony == null:
		_check(false, "belief wiring: the four residents exist")
		game.queue_free()
		return

	game.set("belief_tick", 100)
	# Rosa watches the player come on strong.
	game.call("_resolve_dialogue", rosa, "aggressive")

	var ledger = game.get("beliefs")
	_check(ledger.has_witnessed("rosa", "player_acted_rough", 100),
		"the resident who saw it holds a witnessed fact")
	_check(game.call("belief_greeting", rosa, 100).contains("I saw what you did"),
		"the witness greets the player with what they saw")
	# And it is on screen, not just in a helper.
	game.call("_talk_to", rosa)
	_check(str(game.hud.dialogue_label.text).contains("I saw what you did"),
		"the witnessed line is what the dialogue box actually shows")

	var heard: Dictionary = ledger.belief_for("nia", "player_acted_rough", 100)
	_check(not bool(heard["is_witnessed_fact"]) and int(heard["supporting_records"]) > 0,
		"a resident in range holds the rumour as hearsay, not as a fact")
	_check(str(heard["provenance_npc_id"]) == "rosa" and str(heard["provenance_event_id"]).begins_with("dialogue:"),
		"the rumour keeps its teller and the committing event as provenance")
	var heard_line: String = game.call("belief_greeting", nia, 100)
	_check(heard_line.contains("Word on the block") and not heard_line.contains("I saw what you did"),
		"hearsay changes the greeting but never produces the witness line")

	# Kindness afterwards does not overwrite what Rosa saw with her own eyes.
	game.call("_resolve_dialogue", rosa, "kind")
	var after_kind: String = game.call("belief_greeting", rosa, 100)
	_check(after_kind.contains("I saw what you did"),
		"a witnessed act is not erased by a later kind word")

	# But a resident who only heard it can be answered with what they then see.
	game.call("_resolve_dialogue", nia, "kind")
	var nia_after: String = game.call("belief_greeting", nia, 100)
	_check(not nia_after.contains("Word on the block") and nia_after.contains("decent to me"),
		"a witnessed kindness outranks a rumour the resident only heard")

	# Neutral is not evidence: it must not add a record of any kind.
	var tony_records_before: int = ledger.count()
	game.call("_resolve_dialogue", tony, "neutral")
	_check(ledger.count() == tony_records_before,
		"a neutral exchange records no belief about the player")

	# Hearsay fades; the greeting stops carrying it once it is under the floor.
	_check(str(game.call("belief_greeting", johnson, 100)).contains("Word on the block"),
		"the third resident also picks up the rumour")
	_check(str(game.call("belief_greeting", johnson, 100 + 4000)) == "",
		"a rumour under the speaking floor no longer changes the greeting")

	game.queue_free()
	await process_frame


## Persistence: a belief has to survive the save file, and a save that has been
## messed with has to be refused whole rather than half-trusted.
func _test_belief_persistence() -> void:
	var Ledger = load("res://scripts/belief_ledger.gd")
	var claim := "player_acted_rough"

	var origin = Ledger.new()
	origin.observe("rosa", claim, "evt-1", 50, "26th", "saw it", Ledger.BeliefRetention.STANDARD)
	origin.hear_from("nia", origin, "rosa", claim, "evt-1", 50, "26th", "rosa told me", 80.0,
		Ledger.BeliefRetention.STANDARD)

	# The real save path is JSON text, not the in-memory dictionary.
	var decoded = JSON.parse_string(JSON.stringify(origin.to_state(), "", true, true))
	var restored = Ledger.new()
	_check(restored.restore_state(decoded), "belief state restores from the JSON the save file actually writes")
	_check(restored.count() == origin.count(), "every belief in the save comes back")
	_check(restored.has_witnessed("rosa", claim, 50), "a witnessed fact is still witnessed after a reload")
	var heard: Dictionary = restored.belief_for("nia", claim, 50)
	_check(int(heard["best_source"]) == Ledger.BeliefSource.HEARSAY and str(heard["provenance_npc_id"]) == "rosa",
		"a rumour reloads as hearsay, still naming the teller")
	_check(not bool(heard["is_witnessed_fact"]), "a reload never promotes a rumour to a fact")
	_check(absf(float(restored.belief_for("rosa", claim, 3650)["confidence"]) - 0.5) < 0.001,
		"decay keeps running across a reload instead of restarting")
	_check(restored.latest_tick() == 50, "the restored ledger reports the latest tick it holds")

	# Ids must not be re-issued after a reload: two events sharing one id is how a
	# provenance pointer starts pointing at the wrong event.
	var minted: Dictionary = restored.observe("rosa", "player_paid_up", "evt-2", 51, "26th", "saw it")
	_check(str(minted["id"]) == "rosa:belief:2", "a restored ledger keeps counting where it left off")
	var sequence_minted := str(restored.observe("rosa", "player_left", "evt-3", 52, "26th", "saw it")["id"])
	_check(sequence_minted == "rosa:belief:3", "the counter keeps climbing past the restored records")

	# A genuinely rewound counter: the save holds ids 1 and 2 but claims to be at 1.
	var rewound = JSON.parse_string(JSON.stringify(restored.to_state(), "", true, true))
	rewound["sequence_by_npc"]["rosa"] = 1
	var guarded = Ledger.new()
	guarded.observe("cruz", "the mural is gone", "evt-9", 10, "26th", "saw it")
	var guarded_before: int = guarded.count()
	_check(not guarded.restore_state(rewound), "a save whose id counter has been rewound is refused")
	_check(guarded.count() == guarded_before, "a refused save leaves the ledger that was already there untouched")

	# Every one of these is also a save that must be refused whole.
	var refusals := [
		["a rumour with its teller removed", func(state): state["records"][1]["source_npc_id"] = ""],
		["an observation stored at half confidence", func(state): state["records"][0]["confidence"] = 0.5],
		["a record whose source is unknown", func(state): state["records"][0]["source"] = 3],
		["a record with a missing field", func(state): state["records"][1].erase("claim")],
		["a state written by a newer schema", func(state): state["schema"] = 99],
		["two records sharing one id", func(state): state["records"][1]["id"] = str(state["records"][0]["id"])],
	]
	for entry in refusals:
		var tampered = JSON.parse_string(JSON.stringify(origin.to_state(), "", true, true))
		entry[1].call(tampered)
		var target = Ledger.new()
		target.observe("cruz", "the mural is gone", "evt-9", 10, "26th", "saw it")
		var before: int = target.count()
		_check(not target.restore_state(tampered), "a save with %s is refused" % entry[0])
		_check(target.count() == before, "the ledger survives the refused save with %s" % entry[0])

	# The on-screen consequence: save in one session, come back in another, and the
	# resident who watched the player come on strong still says so.
	var main_scene = load("res://scenes/main.tscn")
	if main_scene == null:
		_check(false, "belief persistence: main scene loads")
		return
	var game = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	var rosa = null
	for resident in game.get("npcs"):
		if resident.npc_id == "rosa":
			rosa = resident
	if rosa == null:
		_check(false, "belief persistence: rosa exists")
		game.queue_free()
		return
	game.set("belief_tick", 200)
	game.call("_resolve_dialogue", rosa, "aggressive")
	game.call("_save_game")
	# A reload only keeps what the file kept.
	game.set("beliefs", Ledger.new())
	game.set("belief_tick", 0)
	game.call("_load_game")
	_check(bool(game.get("beliefs").has_witnessed("rosa", claim, 200)),
		"a reloaded save brings rosa's witnessed fact back")
	_check(str(game.call("belief_greeting", rosa, 200)).contains("I saw what you did"),
		"the reloaded resident greets the player with what she watched him do")
	_check(int(game.get("belief_tick")) >= 200,
		"the belief clock is never restored behind a record it has to decay")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://trenches_chicago_save.json"))

## The two numbers on the HUD have to be what the block believes, not a counter of
## the player's own choices. Same act read two ways: the witness alone, then the
## block after it heard. Wired back to +2 per choice, this fails.
func _test_public_standing() -> void:
	var main_scene = load("res://scenes/main.tscn")
	if main_scene == null:
		_check(false, "standing: main scene loads")
		return
	# A save left by an earlier test would seed the block with beliefs this test
	# did not create, and the standing would start non-zero for the wrong reason.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://trenches_chicago_save.json"))
	var game = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)

	var start: Dictionary = game.call("public_standing")
	_check(int(start["residents"]) >= 4, "standing averages over the residents, not over the payphone")
	_check(is_equal_approx(float(start["fear"]), 0.0) and is_equal_approx(float(start["reputation"]), 0.0),
		"a new game starts at zero standing because nobody believes anything yet")

	var rosa = null
	for resident in game.get("npcs"):
		if resident.npc_id == "rosa":
			rosa = resident
	if rosa == null:
		_check(false, "standing: rosa exists")
		game.queue_free()
		return
	game.set("belief_tick", 100)
	game.call("_resolve_dialogue", rosa, "aggressive")

	var after_act: Dictionary = game.call("public_standing")
	var residents := int(after_act["residents"])
	_check(float(after_act["fear"]) > 0.0, "one witnessed act puts fear on the HUD")
	# The witness alone is worth her confidence and nothing else. The number on
	# screen is higher than that only because the block heard the rumour too.
	var ledger = game.get("beliefs")
	var witness_confidence := float(ledger.belief_for("rosa", "player_acted_rough", 100)["confidence"])
	var witness_only: float = witness_confidence / float(residents) * 100.0
	_check(float(after_act["fear"]) > witness_only,
		"the block's fear counts the residents who only heard it, not just the one who saw")
	_check(not is_equal_approx(float(after_act["fear"]), 2.0),
		"fear is no longer the flat +2 the per-choice counter added")

	var fear_map: Dictionary = game.get("fear")
	_check(is_equal_approx(float(fear_map[game.get("active_character")]), float(after_act["fear"])),
		"the saved scalar carries the derived standing, so a save cannot store the old counter")

	# Zero the scalar behind the HUD's back. If _update_hud only prints what the
	# commit path left in the dictionary, the screen goes back to zero here and
	# this fails: the check is the wire, not the value it happened to hold.
	fear_map[game.get("active_character")] = 0.0
	game.set("fear", fear_map)
	game.call("_update_hud")
	# set_status truncates with int(), so the test reads the label the same way.
	var shown := int(float(after_act["fear"]))
	_check(str(game.hud.status_label.text).contains("FEAR %d" % shown) and shown > 0,
		"the FEAR number on screen is rebuilt from the ledger, not left by the last commit")

	game.call("_resolve_dialogue", rosa, "kind")
	var after_kind: Dictionary = game.call("public_standing")
	_check(float(after_kind["reputation"]) > 0.0, "a witnessed kindness puts reputation on the HUD")
	_check(float(after_kind["fear"]) > 0.0, "a later kindness does not erase the fear the block still holds")

	game.set("belief_tick", 100 + 4000)
	var faded: Dictionary = game.call("public_standing")
	_check(float(faded["fear"]) < float(after_kind["fear"]),
		"the number falls on its own as the belief fades, with no new act from the player")

	game.queue_free()
	await process_frame

## The decision half of the work gate, in isolation. A rumour changes the terms of
## the deal; only what the man watched himself takes it away, and only decency that
## came after the harm buys it back. Order is the whole point, so it is tested.
func _test_work_gate_decisions() -> void:
	var WorkGate = load("res://scripts/work_gate.gd")
	var Ledger = load("res://scripts/belief_ledger.gd")
	var rough := "player_acted_rough"
	var decent := "player_acted_decent"

	# A scene built without beliefs keeps the plain economy instead of refusing
	# every offer, which would be the worse failure.
	var none: Dictionary = WorkGate.decide(null, "tony", 100)
	_check(str(none["code"]) == WorkGate.CODE_NO_LEDGER and is_equal_approx(float(none["rate"]), WorkGate.FULL_RATE),
		"without a ledger the work is offered at the full rate")

	var clean: Dictionary = WorkGate.decide(Ledger.new(), "tony", 100)
	_check(str(clean["code"]) == WorkGate.CODE_CLEAR and is_equal_approx(float(clean["rate"]), WorkGate.FULL_RATE),
		"a resident who believes nothing about the player offers the full rate")

	var hearsay = Ledger.new()
	hearsay.observe("rosa", rough, "evt-r", 100, "26th", "saw it")
	hearsay.hear_from("tony", hearsay, "rosa", rough, "evt-r", 100, "26th", "rosa told me", 80.0)
	var wary: Dictionary = WorkGate.decide(hearsay, "tony", 100)
	_check(str(wary["code"]) == WorkGate.CODE_HEARSAY, "a rumour makes the offer wary, never refused")
	_check(float(wary["rate"]) < float(WorkGate.FULL_RATE), "a wary shift pays less than a clear one")

	var saw = Ledger.new()
	saw.observe("tony", rough, "evt-1", 100, "26th", "saw it")
	var refused: Dictionary = WorkGate.decide(saw, "tony", 100)
	_check(str(refused["code"]) == WorkGate.CODE_WITNESSED_HARM, "a witnessed harm closes the work")
	_check(is_equal_approx(float(refused["rate"]), 0.0), "a refusal pays nothing")

	# The exit has to exist, or the only man who pays has walled the player out.
	saw.observe("tony", decent, "evt-2", 200, "26th", "saw it")
	_check(str(WorkGate.decide(saw, "tony", 200)["code"]) == WorkGate.CODE_REOPENED,
		"decency seen after the harm reopens the work")

	# Order matters, and a tie fails closed: at one tick there is no order to appeal to.
	var kindness_first = Ledger.new()
	kindness_first.observe("tony", decent, "evt-1", 100, "26th", "saw it")
	kindness_first.observe("tony", rough, "evt-2", 200, "26th", "saw it")
	_check(str(WorkGate.decide(kindness_first, "tony", 200)["code"]) == WorkGate.CODE_WITNESSED_HARM,
		"kindness from before the harm does not undo it")
	var tied = Ledger.new()
	tied.observe("tony", rough, "evt-1", 100, "26th", "saw it")
	tied.observe("tony", decent, "evt-2", 100, "26th", "saw it")
	_check(str(WorkGate.decide(tied, "tony", 100)["code"]) == WorkGate.CODE_WITNESSED_HARM,
		"a tie between the harm and the decency fails closed")

	# Hearsay is not a witness, so it can never be read as decency that clears a sighting.
	var rumoured_kindness = Ledger.new()
	rumoured_kindness.observe("tony", rough, "evt-1", 100, "26th", "saw it")
	rumoured_kindness.observe("nia", decent, "evt-2", 200, "26th", "saw it")
	rumoured_kindness.hear_from("tony", rumoured_kindness, "nia", decent, "evt-2", 200, "26th", "nia told me", 90.0)
	_check(str(WorkGate.decide(rumoured_kindness, "tony", 200)["code"]) == WorkGate.CODE_WITNESSED_HARM,
		"hearsay about decency never clears a harm he watched himself")

## The same decision, through the real dialogue box and the real button a player
## taps. If the refusal stays only in a helper and the menu still offers the shift,
## the belief never reached the player's hands.
func _test_work_gate_dialogue() -> void:
	var main_scene = load("res://scenes/main.tscn")
	if main_scene == null:
		_check(false, "work gate: main scene loads")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://trenches_chicago_save.json"))
	var game = main_scene.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)

	var tony = null
	for resident in game.get("npcs"):
		if resident.npc_id == "tony":
			tony = resident
	if tony == null:
		_check(false, "work gate: tony exists")
		game.queue_free()
		return

	game.set("belief_tick", 100)
	game.call("_talk_to", tony)
	_check(_dialogue_has_shift(game.hud), "the shift is on the menu before anything happens")

	# He watches the player come on strong.
	game.call("_resolve_dialogue", tony, "aggressive")
	game.call("_talk_to", tony)
	_check(not _dialogue_has_shift(game.hud), "a witnessed harm takes the shift off the menu")
	_check(str(game.hud.dialogue_label.text).contains("do right where I can see it"),
		"the refusal names the act that reopens it")
	_check(_dialogue_button_count(game.hud) >= 3,
		"the social choices stay open after a refusal, so the way back is reachable")

	# Doing right in front of him, one conversation later, puts the work back.
	game.set("belief_tick", 400)
	game.call("_resolve_dialogue", tony, "kind")
	game.call("_talk_to", tony)
	_check(_dialogue_has_shift(game.hud), "doing right where he can see it reopens the work")

	# And tapping it pays, through the gate, onto the ledger and the save.
	var cash_before := float(game.get("money")[game.get("active_character")])
	var minutes_before := float(game.get("world_minutes"))
	var events_before: int = game.integrity.ledger.size()
	_check(_press_shift(game.hud), "the shift button is a real button a player can tap")
	_check(float(game.get("money")[game.get("active_character")]) > cash_before, "taking the shift pays the player")
	_check(not is_equal_approx(float(game.get("world_minutes")), minutes_before), "a shift costs time on the world clock")
	var paid := false
	for index in range(events_before, game.integrity.ledger.size()):
		if str(game.integrity.ledger[index].get("type", "")) == "WORK_SHIFT_PAID":
			paid = true
	_check(paid, "the pay is a recorded event, not a quiet bump to a number")

	# A stale tap cannot pay after a denial: the pay re-reads the offer. The money
	# check alone is decoration here (a refused shift carries a rate of zero, so the
	# balance cannot move either way), so the proof is in the record.
	game.call("_resolve_dialogue", tony, "aggressive")
	var cash_after_denial := float(game.get("money")[game.get("active_character")])
	var events_before_denial: int = game.integrity.ledger.size()
	game.call("_take_shift", tony)
	_check(is_equal_approx(float(game.get("money")[game.get("active_character")]), cash_after_denial),
		"a shift invoked after a refusal pays nothing")
	var denial_recorded := false
	var payment_recorded := false
	for index in range(events_before_denial, game.integrity.ledger.size()):
		var kind := str(game.integrity.ledger[index].get("type", ""))
		if kind == "WORK_SHIFT_REFUSED":
			denial_recorded = true
		if kind == "WORK_SHIFT_PAID":
			payment_recorded = true
	_check(denial_recorded and not payment_recorded,
		"a denied shift is written down as a refusal and never as a payment")

	game.queue_free()
	await process_frame
	# This test wrote a real save file through _take_shift. Leave the sandbox as the
	# next test expects to find it, or the runtime scene boots into this shift's clock.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://trenches_chicago_save.json"))

func _dialogue_button_count(hud) -> int:
	return _dialogue_buttons(hud).size()

func _dialogue_buttons(hud) -> Array:
	var buttons: Array = []
	for child in hud.choice_box.get_children():
		if child is Button and not child.is_queued_for_deletion():
			buttons.append(child)
	return buttons

func _dialogue_has_shift(hud) -> bool:
	for button in _dialogue_buttons(hud):
		if str(button.text).to_lower().contains("shift"):
			return true
	return false

func _press_shift(hud) -> bool:
	for button in _dialogue_buttons(hud):
		if str(button.text).to_lower().contains("shift"):
			button.emit_signal("pressed")
			return true
	return false
