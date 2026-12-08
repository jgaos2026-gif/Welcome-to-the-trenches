extends Node3D

const WorldScript = preload("res://scripts/world_builder.gd")
const PlayerScript = preload("res://scripts/player_controller.gd")
const NPCScript = preload("res://scripts/npc_agent.gd")
const VehicleScript = preload("res://scripts/vehicle_controller.gd")
const HUDScript = preload("res://scripts/mobile_hud.gd")
const IntegrityScript = preload("res://scripts/save_integrity.gd")
const MissionFlow = preload("res://scripts/mission_flow.gd")
const GovernorScript = preload("res://scripts/mobile_governor.gd")
const BCTGateScript = preload("res://scripts/bct_gate.gd")
const EggManagerScript = preload("res://scripts/easter_egg_manager.gd")
const GameMenuScript = preload("res://scripts/game_menu.gd")
const BeliefLedgerScript = preload("res://scripts/belief_ledger.gd")

# Belief wiring. CALIBRATION DEBT: these four numbers are guesses, not measurements.
# GOSSIP_RADIUS_METERS=30 covers one block of 26th Street in this map (the two
# furthest residents are 26.5 m apart) so the rumour visibly moves; a real block
# would need per-location scoping, not a radius.
const GOSSIP_RADIUS_METERS := 30.0
# No NPC-to-NPC trust store exists yet, so every listener trusts every teller the same.
# This is on the ledger's 0..100 trust scale, not 0..1 (teller_reliability divides by 100):
# 50 gives a reliability of 0.60, so a rumour arrives at 0.60 x the teller's confidence.
const GOSSIP_LISTENER_TRUST := 50.0
# A belief under this is not spoken aloud by a resident.
const GREETING_CONFIDENCE_FLOOR := 0.35
# What the HUD number is made of. CALIBRATION DEBT: both weights are guesses.
# A witness's account weighs its full confidence; a rumour weighs 0.6 of it,
# because nobody has measured how much a block discounts a secondhand story.
const STANDING_WITNESS_WEIGHT := 1.0
const STANDING_HEARSAY_WEIGHT := 0.6
const CLAIM_PLAYER_ROUGH := "player_acted_rough"
const CLAIM_PLAYER_DECENT := "player_acted_decent"
# A shift costs four in-game hours (two real minutes at this clock rate) and 18
# energy. CALIBRATION DEBT: the hours bound the money faucet, the energy does not
# bound anything yet because nothing in the game reads energy as a rule.
const SHIFT_MINUTES := 240.0
const SHIFT_ENERGY := 18.0

var world: TrenchesWorld
var player: TrenchesPlayer
var hud: TrenchesHUD
var vehicle: TrenchesVehicle
var npcs: Array[TrenchesNPC] = []
var integrity: TrenchesSaveIntegrity
var governor: TrenchesMobileGovernor
var bct_gate: TrenchesBCTGate
var beliefs: TrenchesBeliefLedger
var belief_tick := 0
var egg_manager
var game_menu: TrenchesGameMenu
var active_character := "Marcus"
var money := {"Marcus": 15.0, "Renee": 22.0}
var reputation := {"Marcus": 0.0, "Renee": 0.0}
var fear := {"Marcus": 0.0, "Renee": 0.0}
var energy := {"Marcus": 100.0, "Renee": 100.0}
var inventory := {"Marcus": [], "Renee": []}
var character_positions := {"Marcus":[0.0, 0.15, 2.5], "Renee":[2.0, 0.15, 2.5]}
var mission_step := 0
var mission_complete := false
var nearby: Node3D
var play_time := 0.0
var world_minutes := 9.5 * 60.0
var day_count := 1
var last_lighting_minute := -1
var driving := false
var drive_input := Vector2.ZERO

const MISSION_TEXT := [
	"Find the payphone on 26th Street.",
	"Talk to Rosa at the taqueria.",
	"Check in with Mr. Johnson.",
	"Return to Rosa and hear what the neighborhood needs.",
	"First day complete. Explore, work, and build your name."
]

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.06, 0.08, 0.08))
	integrity = IntegrityScript.new()
	bct_gate = BCTGateScript.new()
	beliefs = BeliefLedgerScript.new()
	world = WorldScript.new()
	world.name = "LittleVillage_26thStreet"
	add_child(world)
	world.set_time_of_day(world_minutes / 60.0)
	last_lighting_minute = int(world_minutes)
	egg_manager = EggManagerScript.new()
	egg_manager.name = "EasterEggManager"
	add_child(egg_manager)
	player = PlayerScript.new()
	player.position = Vector3(0, 0.15, 2.5)
	add_child(player)
	for data in world.npc_spawns:
		var npc: TrenchesNPC = NPCScript.new()
		npc.configure(data, player)
		world.add_child(npc)
		npcs.append(npc)
	vehicle = VehicleScript.new()
	vehicle.position = world.vehicle_spawn
	world.add_child(vehicle)
	hud = HUDScript.new()
	add_child(hud)
	game_menu = GameMenuScript.new()
	add_child(game_menu)
	hud.move_changed.connect(_on_move)
	hud.look_dragged.connect(_on_look_dragged)
	hud.interact_pressed.connect(_interact)
	hud.switch_pressed.connect(_switch_character)
	hud.pause_pressed.connect(_save_game)
	governor = GovernorScript.new()
	governor.name = "MobilePerformanceGovernor"
	governor.quality_changed.connect(_on_quality_changed)
	add_child(governor)
	_load_game()
	_update_game_menu()
	_update_hud()
	integrity.record("WORLD_BOOT", {"district":"Little Village","street":"West 26th Street","year":2015})
	_show_intro()

func _process(delta: float) -> void:
	play_time += delta
	_advance_world_minutes(delta * 0.5)
	var minute_key := int(world_minutes)
	if minute_key != last_lighting_minute:
		world.set_time_of_day(world_minutes / 60.0)
		last_lighting_minute = minute_key
		# One belief tick per in-game minute. Monotonic, so it does not reset at midnight
		# like world_minutes does; decay would otherwise run backwards once a day.
		belief_tick += 1
	_find_nearby()
	_update_game_menu()
	if driving and is_instance_valid(vehicle):
		var throttle := -drive_input.y
		var steering := drive_input.x
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): throttle = 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): throttle = -0.7
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): steering = -1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): steering = 1.0
		vehicle.drive(throttle, steering, Input.is_key_pressed(KEY_SPACE))
	else:
		vehicle.drive(0.0, 0.0, true)
	if Input.is_action_just_pressed("ui_cancel"):
		_save_game()

func _physics_process(_delta: float) -> void:
	if not driving:
		player.set_controls(hud.move_vector)
	_update_hud()

func _on_look_dragged(delta_pixels: Vector2) -> void:
	if driving:
		player.camera.rotation.y -= delta_pixels.x * 0.004
		player.camera.rotation.x = clamp(player.camera.rotation.x - delta_pixels.y * 0.003, -0.65, 0.25)
	else:
		player.apply_look(delta_pixels)

func _on_move(value: Vector2) -> void:
	if driving:
		drive_input = value
		vehicle.drive(value.y * -1.0, value.x, false)
	else:
		player.set_controls(value)

## The one place the world clock moves, so a skipped shift cannot drift away
## from the day counter that the HUD and the lighting read.
func _advance_world_minutes(minutes: float) -> void:
	world_minutes += minutes
	if world_minutes >= 1440.0:
		world_minutes = fposmod(world_minutes, 1440.0)
		day_count += 1

func _find_nearby() -> void:
	nearby = null
	var origin := vehicle.global_position if driving else player.global_position
	var best := 3.3
	if driving:
		if origin.distance_to(player.global_position) < best: best = origin.distance_to(player.global_position)
	for npc in npcs:
		var d: float = origin.distance_to(npc.global_position)
		if d < best:
			best = d
			nearby = npc
	var hidden_find: Node3D = egg_manager.find_nearby(origin, best)
	if hidden_find != null:
		nearby = hidden_find
	if not driving and origin.distance_to(vehicle.global_position) < best:
		best = origin.distance_to(vehicle.global_position)
		nearby = vehicle
	if driving and origin.distance_to(player.global_position) < 4.0:
		nearby = player

func _interact() -> void:
	if driving:
		_exit_vehicle()
		return
	if nearby == null:
		_show_toast("Move closer to a person, vehicle, or location.")
		return
	if nearby.has_meta("easter_egg_id"):
			_discover_easter_egg(nearby)
	elif nearby == vehicle:
		_enter_vehicle()
	elif nearby == player:
		return
	else:
		_talk_to(nearby)

func _talk_to(npc: TrenchesNPC) -> void:
	var id: String = npc.npc_id
	var speaker: String = npc.display_name
	var line := "The block has a long memory. What brings you around?"
	var work: Dictionary = {}
	if id == "payphone": line = "A payphone on the corner. A folded number is tucked under the receiver. Make the call and start your first day."
	elif id == "rosa": line = "I'm Rosa. Everybody comes through here eventually. You new around 26th Street?"
	elif id == "johnson": line = "I have watched this neighborhood change for decades. People still make the place."
	elif id == "tony":
		line = "Cars don't fix themselves. You need work, you come see me."
		work = _work_offer(npc)
	elif id == "nia": line = "I'm putting together a neighborhood mural. Everybody's got a story."
	var belief_line := belief_greeting(npc, belief_tick)
	if belief_line != "":
		line = belief_line
	# The work line is added, not substituted: what he saw and what he will pay
	# are two sentences, and the second one carries the way back in.
	var work_line := _work_line(work)
	if work_line != "":
		line += " " + work_line
	var choices: Array[Dictionary]
	if id == "payphone":
		choices = [{"id":"neutral","label":"Call the number"}]
	else:
		choices = [
			{"id":"kind","label":"Be respectful"},
			{"id":"neutral","label":"Keep it casual"},
			{"id":"aggressive","label":"Come on strong"}
		]
	# The three social choices are never removed, refusal or not: closing the
	# transaction must not close the conversation, or the way back is unreachable.
	if id == "tony" and str(work.get("code", "")) != TrenchesWorkGate.CODE_WITNESSED_HARM:
		choices.append({"id":"shift","label":"Take the shift ($%d)" % int(work.get("rate", 0.0))})
	var on_choice := func(choice: String) -> void:
		if choice == "shift":
			_take_shift(npc)
			return
		_resolve_dialogue(npc, choice)
	hud.show_dialogue(speaker, line, choices, on_choice)

## What a resident does differently because of what they believe. Reads only the
## ledger; nothing here writes. A rumour can colour a greeting, but it can never
## produce the witnessed line, and a witnessed act does not get erased by a later
## kind word.
func belief_greeting(npc: TrenchesNPC, tick: int) -> String:
	var rough: Dictionary = beliefs.belief_for(npc.npc_id, CLAIM_PLAYER_ROUGH, tick)
	var decent: Dictionary = beliefs.belief_for(npc.npc_id, CLAIM_PLAYER_DECENT, tick)
	var rough_conf := float(rough.get("confidence", 0.0))
	var decent_conf := float(decent.get("confidence", 0.0))

	if beliefs.has_witnessed(npc.npc_id, CLAIM_PLAYER_ROUGH, tick):
		if beliefs.has_witnessed(npc.npc_id, CLAIM_PLAYER_DECENT, tick):
			return "I saw what you did. I also saw you be decent after. I'm counting both."
		return "I saw what you did. Don't stand there and smile at me like I didn't."
	if beliefs.has_witnessed(npc.npc_id, CLAIM_PLAYER_DECENT, tick):
		return "You were decent to me. I don't forget that part either."
	# Hearsay only. When the block carries both stories at the same weight, the bad
	# one is the one a cautious resident repeats.
	if rough_conf >= GREETING_CONFIDENCE_FLOOR and rough_conf >= decent_conf:
		return "Word on the block says you came at somebody hard. I don't know yet if it's true."
	if decent_conf >= GREETING_CONFIDENCE_FLOOR and decent_conf > rough_conf:
		return "Somebody said you were good to them. I'm willing to find out for myself."
	return ""

## Tony's offer, read from the ledger at the moment of asking. Derived, never stored.
func _work_offer(npc: TrenchesNPC) -> Dictionary:
	return TrenchesWorkGate.decide(beliefs, npc.npc_id, belief_tick)

## What the offer says out loud. A refusal has to name the act that reopens it,
## and that act is one of the choices sitting under this line.
func _work_line(work: Dictionary) -> String:
	match str(work.get("code", "")):
		TrenchesWorkGate.CODE_WITNESSED_HARM:
			return "There's no work for you. Not after what I watched you do. You want back on my floor, do right where I can see it, and I'm standing right here."
		TrenchesWorkGate.CODE_HEARSAY:
			return "Word says you came at somebody hard. I don't know if it's true, so it's half pay and I keep an eye on you."
		TrenchesWorkGate.CODE_REOPENED:
			return "You came at me rough and then you came back and did right by me. I count both. There's work."
	return ""

## A shift is paid through the same gate as every other money movement in this
## game, and it re-reads the offer rather than trusting the button that was drawn
## a frame ago. Working is not evidence of anything about the player, so it writes
## no belief: only the pay and the clock move.
func _take_shift(npc: TrenchesNPC) -> void:
	var work: Dictionary = _work_offer(npc)
	var pay := float(work.get("rate", 0.0))
	if str(work.get("code", "")) == TrenchesWorkGate.CODE_WITNESSED_HARM or pay <= 0.0:
		integrity.record("WORK_SHIFT_REFUSED", {"npc":npc.npc_id,"offer":str(work.get("code", ""))})
		_show_toast("The offer is off the table.")
		return
	var energy_after := maxf(0.0, energy[active_character] - SHIFT_ENERGY)
	var pay_before := {"cash":money[active_character],"energy":energy[active_character],"npc":npc.npc_id}
	var pay_after := {"cash":money[active_character] + pay,"energy":energy_after,"npc":npc.npc_id}
	var pre_hash := bct_gate.hash_state(pay_before)
	var post_hash := bct_gate.hash_state(pay_after)
	var gate_record: Dictionary = bct_gate.assess_transition(
		"WORK_SHIFT_PAY",
		"EXECUTION",
		"MEMORY",
		TrenchesBCTGate.RiskTier.T2,
		["NPC:" + npc.npc_id, "OFFER:" + str(work.get("code", "")), "CASH_BEFORE:" + pre_hash, "CASH_AFTER:" + post_hash],
		["PLAYER_SESSION"],
		pre_hash,
		post_hash,
		active_character
	)
	if not bct_gate.verify_local_record(gate_record):
		integrity.record("EVENT_QUARANTINED", gate_record)
		_show_toast("Shift pay quarantined. No money was issued.")
		return
	integrity.record("BCT_STAGE_TRANSITION", gate_record)
	money[active_character] += pay
	energy[active_character] = energy_after
	_advance_world_minutes(SHIFT_MINUTES)
	integrity.record("WORK_SHIFT_PAID", {"npc":npc.npc_id,"character":active_character,"pay":pay,"offer":str(work.get("code", ""))})
	_show_toast("Shift worked for %s. +$%d" % [npc.display_name, int(pay)])
	_save_game()
	_update_hud()

## Records what a resident saw, then lets the nearest ones hear it secondhand.
## The witness gets a direct observation; everyone else in range gets hearsay with
## the witness named as provenance. Neutral choices are not evidence of anything.
func _record_player_act(npc: TrenchesNPC, choice: String, event_id: String) -> void:
	var claim := ""
	if choice == "aggressive":
		claim = CLAIM_PLAYER_ROUGH
	elif choice == "kind":
		claim = CLAIM_PLAYER_DECENT
	if claim == "" or npc.npc_id == "payphone":
		return
	if beliefs == null:
		return
	var tick := belief_tick
	var location_id := "west_26th"
	var written = beliefs.observe(npc.npc_id, claim, event_id, tick, location_id,
		"%s %s in front of %s" % [active_character, choice, npc.display_name])
	if written == null:
		return
	for other in npcs:
		if not is_instance_valid(other) or other == npc or other.npc_id == "payphone":
			continue
		if other.global_position.distance_to(npc.global_position) > GOSSIP_RADIUS_METERS:
			continue
		beliefs.hear_from(other.npc_id, beliefs, npc.npc_id, claim, event_id, tick, location_id,
			"%s told the block" % npc.display_name, GOSSIP_LISTENER_TRUST)

func _resolve_dialogue(npc: TrenchesNPC, choice: String) -> void:
	var payload := {"character":active_character,"npc":npc.npc_id,"choice":choice,"mission_step":mission_step}
	# OBSERVED -> PROPOSED -> LOCAL_VERIFY -> VALIDATE -> COMMIT. This is a local BCT-inspired gate, not formal BCT certification.
	var candidate_ok: bool = npc != null and choice in ["kind", "neutral", "aggressive"] and money[active_character] >= 0.0
	if not candidate_ok:
		integrity.record("EVENT_QUARANTINED", payload)
		_show_toast("Choice held: validation failed.")
		return
	var npc_before := {"trust":npc.trust,"grudge":npc.grudge,"loyalty":npc.loyalty,"suspicion":npc.suspicion}
	var pre_state_hash := bct_gate.hash_state(npc_before)
	if npc.npc_id != "payphone": npc.react_to_choice(choice)
	var npc_after := {"trust":npc.trust,"grudge":npc.grudge,"loyalty":npc.loyalty,"suspicion":npc.suspicion}
	var post_state_hash := bct_gate.hash_state(npc_after)
	var input_hash := bct_gate.hash_state(payload)
	var gate_record: Dictionary = bct_gate.assess_transition(
		"NPC_CHOICE",
		"EXECUTION",
		"MEMORY",
		TrenchesBCTGate.RiskTier.T2,
		["PLAYER_INPUT:" + input_hash, "NPC_PRESTATE:" + pre_state_hash, "NPC_POSTSTATE:" + post_state_hash],
		["PLAYER_SESSION"],
		pre_state_hash,
		post_state_hash,
		active_character
	)
	if not bct_gate.verify_local_record(gate_record):
		npc.trust = npc_before["trust"]
		npc.grudge = npc_before["grudge"]
		npc.loyalty = npc_before["loyalty"]
		npc.suspicion = npc_before["suspicion"]
		integrity.record("EVENT_QUARANTINED", gate_record)
		_show_toast("Choice quarantined: evidence or policy gate failed.")
		return
	integrity.record("BCT_STAGE_TRANSITION", gate_record)
	var entry: Dictionary = integrity.record("NPC_CHOICE_COMMITTED", payload)
	if not integrity.verify_chain():
		npc.trust = npc_before["trust"]
		npc.grudge = npc_before["grudge"]
		npc.loyalty = npc_before["loyalty"]
		npc.suspicion = npc_before["suspicion"]
		integrity.record("ROLLBACK", {"failed_sequence":entry["sequence"]})
		_show_toast("Integrity check failed. Choice rolled back.")
		return
	_record_player_act(npc, choice, "dialogue:%d" % int(entry["sequence"]))
	# With a ledger the standing is derived from what residents believe. Without
	# one (a scene built without beliefs) the old per-action counter stands, so
	# nothing that used to work stops working.
	if beliefs == null:
		if choice == "kind": reputation[active_character] = clamp(reputation[active_character] + 2.0, 0.0, 100.0)
		if choice == "aggressive": fear[active_character] = clamp(fear[active_character] + 2.0, 0.0, 100.0)
	else:
		_sync_public_standing()
	var previous_step := mission_step
	mission_step = MissionFlow.advance(mission_step, npc.npc_id)
	if mission_step != previous_step:
		integrity.record("MISSION_STEP", {"from":previous_step,"to":mission_step,"npc":npc.npc_id})
	if MissionFlow.is_complete(mission_step) and not mission_complete:
		var reward_before := {"mission_step":mission_step,"cash":money[active_character]}
		var reward_after := {"mission_step":mission_step,"cash":money[active_character] + 35.0}
		var reward_pre_hash := bct_gate.hash_state(reward_before)
		var reward_post_hash := bct_gate.hash_state(reward_after)
		var reward_gate: Dictionary = bct_gate.assess_transition(
			"MISSION_REWARD",
			"EXECUTION",
			"MEMORY",
			TrenchesBCTGate.RiskTier.T3,
			["MISSION_COMPLETE", "ROSA_RETURN", "CASH_BEFORE:" + reward_pre_hash, "CASH_AFTER:" + reward_post_hash],
			["PLAYER_SESSION"],
			reward_pre_hash,
			reward_post_hash,
			active_character
		)
		if bct_gate.verify_local_record(reward_gate):
			integrity.record("BCT_STAGE_TRANSITION", reward_gate)
			mission_complete = true
			money[active_character] += 35.0
			energy[active_character] = maxf(0.0, energy[active_character] - 4.0)
			integrity.record("MISSION_REWARD", {"character":active_character,"cash":35.0})
		else:
			integrity.record("EVENT_QUARANTINED", reward_gate)
	_show_toast("Neighborhood remembers. Choice committed.")
	_save_game()
	_update_hud()

func _discover_easter_egg(egg: Node3D) -> void:
	var previous_ids: Array[String] = egg_manager.get_discovered_ids()
	var result: Dictionary = egg_manager.discover(egg)
	if result.is_empty():
		return
	var egg_id: String = str(result.get("id", ""))
	var reward: float = float(result.get("reward", 5.0))
	var found_count: int = int(result.get("found_count", 0))
	var completion_bonus := 100.0 if found_count == 20 else 0.0
	var reward_before := {"cash":money[active_character],"discovered":previous_ids.size()}
	var reward_after := {"cash":money[active_character] + reward + completion_bonus,"discovered":found_count}
	var pre_hash: String = bct_gate.hash_state(reward_before)
	var post_hash: String = bct_gate.hash_state(reward_after)
	var gate_record: Dictionary = bct_gate.assess_transition(
		"EASTER_EGG_REWARD",
		"EXECUTION",
		"MEMORY",
		TrenchesBCTGate.RiskTier.T2,
		["EASTER_EGG_ID:" + egg_id, "DISCOVERY_COUNT:" + str(found_count), "CASH_BEFORE:" + pre_hash, "CASH_AFTER:" + post_hash],
		["PLAYER_SESSION"],
		pre_hash,
		post_hash,
		active_character
	)
	if not bct_gate.verify_local_record(gate_record):
		egg_manager.restore_discovered(previous_ids)
		integrity.record("EVENT_QUARANTINED", gate_record)
		_show_toast("Keepsake reward quarantined. No money was issued.")
		_save_game()
		return
	integrity.record("BCT_STAGE_TRANSITION", gate_record)
	money[active_character] += reward + completion_bonus
	integrity.record("EASTER_EGG_FOUND", {"id":egg_id,"title":result.get("title", ""), "character":active_character,"reward":reward})
	if found_count == 20:
		integrity.record("EASTER_EGG_SET_COMPLETE", {"set":"Little Village 2015","count":20,"bonus":completion_bonus})
		_show_toast("All 20 neighborhood secrets found. The block has a long memory. $100 bonus!")
	else:
		_show_toast("Hidden memory found: %s. +$%d (%d/20)" % [result.get("title", "Keepsake"), int(reward), found_count])
	_save_game()
	_update_hud()

func _enter_vehicle() -> void:
	if vehicle.fuel_percent <= 0.0:
		_show_toast("The tank is empty. Find fuel before driving.")
		return
	driving = true
	player.enter_vehicle(vehicle)
	integrity.record("VEHICLE_ENTER", {"vehicle":vehicle.display_name})
	_show_toast("Driving. WASD / arrows or touch stick. INTERACT to exit.")

func _exit_vehicle() -> void:
	driving = false
	player.exit_vehicle()
	vehicle.drive(0.0, 0.0, true)
	integrity.record("VEHICLE_EXIT", {"vehicle":vehicle.display_name})
	_show_toast("Back on foot.")

func _switch_character() -> void:
	if driving:
		_show_toast("Park and exit before switching.")
		return
	character_positions[active_character] = [player.position.x, player.position.y, player.position.z]
	active_character = "Renee" if active_character == "Marcus" else "Marcus"
	var next_position: Array = character_positions[active_character]
	player.position = Vector3(next_position[0], next_position[1], next_position[2])
	integrity.record("CHARACTER_SWITCH", {"active":active_character})
	_show_toast(active_character + " is now active.")
	_update_hud()
	_save_game()

func _show_intro() -> void:
	hud.show_dialogue("WELCOME TO THE TRENCHES", "Chicago, Summer 2015. Little Village. A new day on West 26th Street. Your choices shape relationships, opportunity, and the life you build here.", [{"id":"start","label":"Let's go"}], func(_choice: String): hud.hide_dialogue())

func _update_game_menu() -> void:
	if not is_instance_valid(game_menu):
		return
	var map_points: Array[Dictionary] = [
		{"name":"Little Village Arch", "position":Vector3(-33.0, 0.0, -4.5)},
		{"name":"Taqueria Rosa", "position":Vector3(8.0, 0.0, -10.8)},
		{"name":"Mr. Johnson", "position":Vector3(-7.0, 0.0, 11.0)},
		{"name":"Tony's Auto", "position":Vector3(28.0, 0.0, -10.8)},
		{"name":"Golden Gym", "position":Vector3(13.0, 0.0, 18.0)},
		{"name":"Vehicle", "position":vehicle.global_position}
	]
	var map_position: Vector3 = vehicle.global_position if driving else player.global_position
	game_menu.update_world(map_position, map_points)
	game_menu.update_inventory(inventory.get(active_character, []))

## What the block currently believes about the player, averaged over the residents
## who could hold a belief. Not a count of the player's own actions: the same act
## reads higher once the rumour has travelled and lower as it fades.
func public_standing() -> Dictionary:
	var residents := 0
	var rough_total := 0.0
	var decent_total := 0.0
	if beliefs != null:
		var tick := belief_tick
		for resident in npcs:
			if not is_instance_valid(resident) or resident.npc_id == "payphone":
				continue
			residents += 1
			rough_total += _standing_weight(beliefs.belief_for(resident.npc_id, CLAIM_PLAYER_ROUGH, tick))
			decent_total += _standing_weight(beliefs.belief_for(resident.npc_id, CLAIM_PLAYER_DECENT, tick))
	if residents == 0:
		return {"reputation":0.0, "fear":0.0, "residents":0}
	return {
		"reputation": clampf(decent_total / float(residents) * 100.0, 0.0, 100.0),
		"fear": clampf(rough_total / float(residents) * 100.0, 0.0, 100.0),
		"residents": residents,
	}

func _standing_weight(belief: Dictionary) -> float:
	var confidence := float(belief.get("confidence", 0.0))
	if confidence <= 0.0:
		return 0.0
	var weight := STANDING_WITNESS_WEIGHT if bool(belief.get("is_witnessed_fact", false)) else STANDING_HEARSAY_WEIGHT
	return confidence * weight

## The HUD number is written from the ledger, never incremented. A scene with no
## ledger keeps whatever the scalars hold.
func _sync_public_standing() -> void:
	var standing := public_standing()
	if int(standing["residents"]) <= 0:
		return
	reputation[active_character] = float(standing["reputation"])
	fear[active_character] = float(standing["fear"])

func _update_hud() -> void:
	if not is_instance_valid(hud): return
	_sync_public_standing()
	hud.set_status(active_character, money[active_character], reputation[active_character], fear[active_character], energy[active_character])
	var hour := int(world_minutes / 60.0) % 24
	var minute := int(world_minutes) % 60
	var secret_count: int = egg_manager.get_discovered_ids().size()
	hud.set_mission("%s  |  DAY %d %02d:%02d  |  SECRETS %d/20" % [MISSION_TEXT[mission_step], day_count, hour, minute, secret_count])
	if is_instance_valid(vehicle):
		hud.interact_button.text = "EXIT" if driving else ("COLLECT" if nearby != null and nearby.has_meta("easter_egg_id") else "INTERACT")

func _save_game() -> void:
	var state := {
		"active_character":active_character,
		"money":money,
		"reputation":reputation,
		"fear":fear,
		"energy":energy,
		"inventory":inventory,
		"character_positions":character_positions,
		"mission_step":mission_step,
		"mission_complete":mission_complete,
		"player_position":[player.global_position.x, player.global_position.y, player.global_position.z],
		"vehicle_position":[vehicle.global_position.x, vehicle.global_position.y, vehicle.global_position.z],
		"vehicle_fuel":vehicle.fuel_percent,
		"vehicle_engine_condition":vehicle.engine_condition,
		"vehicle_body_condition":vehicle.body_condition,
		"npc_state":_capture_npc_state(),
		"world_time":play_time,
		"world_minutes":world_minutes,
		"day_count":day_count,
		"easter_eggs":egg_manager.get_discovered_ids(),
		"bct_gate_clock":bct_gate.logical_clock,
		"bct_gate_head":bct_gate.previous_record_hash,
		"beliefs":beliefs.to_state(),
		"belief_tick":belief_tick
	}
	integrity.record("SAVE_COMMIT", {"mission_step":mission_step,"character":active_character})
	character_positions[active_character] = state["player_position"]
	state["character_positions"] = character_positions
	var ok: bool = integrity.save_state(state)
	_show_toast("Game saved." if ok else "Save failed. Storage unavailable.")

func _load_game() -> void:
	var state: Dictionary = integrity.load_state()
	if state.is_empty(): return
	bct_gate.restore_checkpoint(int(state.get("bct_gate_clock", 0)), str(state.get("bct_gate_head", "GENESIS")))
	active_character = str(state.get("active_character", "Marcus"))
	if not money.has(active_character): active_character = "Marcus"
	character_positions = state.get("character_positions", character_positions)
	money = state.get("money", money)
	reputation = state.get("reputation", reputation)
	fear = state.get("fear", fear)
	energy = state.get("energy", energy)
	inventory = state.get("inventory", inventory)
	mission_step = clampi(int(state.get("mission_step", 0)), 0, 4)
	mission_complete = bool(state.get("mission_complete", false))
	var pp: Array = state.get("player_position", [0.0, 0.15, 2.5])
	player.position = Vector3(pp[0], pp[1], pp[2])
	character_positions[active_character] = pp
	var vp: Array = state.get("vehicle_position", [5.0, 0.15, 4.0])
	vehicle.position = Vector3(vp[0], vp[1], vp[2])
	vehicle.fuel_percent = clampf(float(state.get("vehicle_fuel", 82.0)), 0.0, 100.0)
	vehicle.engine_condition = clampf(float(state.get("vehicle_engine_condition", 94.0)), 0.0, 100.0)
	vehicle.body_condition = clampf(float(state.get("vehicle_body_condition", 100.0)), 0.0, 100.0)
	play_time = maxf(0.0, float(state.get("world_time", 0.0)))
	world_minutes = fposmod(float(state.get("world_minutes", 570.0)), 1440.0)
	day_count = maxi(1, int(state.get("day_count", 1)))
	world.set_time_of_day(world_minutes / 60.0)
	last_lighting_minute = int(world_minutes)
	egg_manager.restore_discovered(state.get("easter_eggs", []))
	_restore_npc_state(state.get("npc_state", {}))
	# Beliefs are restored only if the record proves itself. A refused load leaves
	# the block knowing nothing about the player, which is the honest state, and
	# the toast says so instead of pretending the block remembered.
	var beliefs_restored: bool = false
	if state.has("beliefs"):
		beliefs_restored = beliefs.restore_state(state["beliefs"])
		if not beliefs_restored:
			_show_toast("Saved memories could not be trusted; the block starts out not knowing you.")
	if beliefs_restored:
		# The clock must never sit behind a record it has to decay, or elapsed time
		# goes negative and the belief stops fading.
		belief_tick = maxi(int(state.get("belief_tick", belief_tick)), beliefs.latest_tick())
	if state.get("integrity_error", false):
		_show_toast("Save integrity conflict. New session started.")


func _capture_npc_state() -> Dictionary:
	var snapshot: Dictionary = {}
	for npc in npcs:
		if not is_instance_valid(npc):
			continue
		snapshot[npc.npc_id] = {
			"trust": npc.trust,
			"loyalty": npc.loyalty,
			"grudge": npc.grudge,
			"suspicion": npc.suspicion,
			"position": [npc.global_position.x, npc.global_position.y, npc.global_position.z]
		}
	return snapshot


func _restore_npc_state(snapshot: Variant) -> void:
	if not snapshot is Dictionary:
		return
	for npc in npcs:
		var saved: Variant = snapshot.get(npc.npc_id)
		if not saved is Dictionary:
			continue
		npc.trust = clampf(float(saved.get("trust", npc.trust)), 0.0, 100.0)
		npc.loyalty = clampf(float(saved.get("loyalty", npc.loyalty)), 0.0, 100.0)
		npc.grudge = clampf(float(saved.get("grudge", npc.grudge)), 0.0, 100.0)
		npc.suspicion = clampf(float(saved.get("suspicion", npc.suspicion)), 0.0, 100.0)
		var saved_position: Variant = saved.get("position", [])
		if saved_position is Array and saved_position.size() == 3:
			npc.global_position = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))


func _on_quality_changed(tier_name: String, frame_time_ms: float, memory_mb: float) -> void:
	integrity.record("MOBILE_QUALITY_TIER", {"tier":tier_name,"frame_time_ms":frame_time_ms,"memory_mb":memory_mb,"thermal":"UNAVAILABLE","battery":"UNAVAILABLE"})

func _show_toast(message: String) -> void:
	if not is_instance_valid(hud): return
	hud.mission_label.text = "NOTICE  " + message

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_game()
