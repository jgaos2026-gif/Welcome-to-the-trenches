extends Node3D
## Welcome to the Trenches — main scene bootstrap + orchestration.
## Wires World, Player, NPCs, Cars and HUD together. All governed transitions
## go through Game (ledger). The HUD only presents; the spine decides.

const RealTimeScript := preload("res://scripts/real_time.gd")
const PlayerScene := preload("res://scripts/player.gd")
const WorldScript := preload("res://scripts/world.gd")
const NPCScript := preload("res://scripts/npc.gd")
const CarScript := preload("res://scripts/car.gd")

var player_node: TrenchPlayer
var world_node: TrenchWorld
var hud_node: CanvasLayer
var npcs: Array = []
var cars: Array = []
var current_car: TrenchCar = null
var current_aircraft: TrenchAircraft = null  # the aircraft being flown (heli/plane)
var aircrafts: Array = []  # spawned aircraft at the airport
var menu_open := true
var _time_accum := 0.0
var _legibility_ledger_seen := -1  # v1.5.0 #3: ledger size at the last legibility refresh (sign/mark swap watermark)
var _ped_timer := 0.0
var _last_day := -1
var _sky_controller: GtaSkyController = null
var _world_manager: TrenchesWorldManager = null
var _drive_camera: Camera3D = null
var _drive_hood_camera: Camera3D = null  # v1.3.0: first-person drive view (hood/dash)
var _vr_rig: TrenchesVRRig = null
var _vr_active := false
var _predict_timer := 0.0
var _drive_look_offset := 0.0
var _manual_look_timer := 0.0
var _pending_enter_business := ""
var _current_business := ""
var _traffic_cars: Array = []
var _bosses: Array = []
var _war_npcs: Array = []
var _enemy_timer := 0.0
var _rival_cooldown := 0.0
var _street_event_timer := 0.0
var _dj_timer := 0.0
var _realtime_timer := 0.0
var _last_heat := 0
var _triangle_hold := 0.0
var _triangle_switched := false
var _weather: TrenchesWeather = null
var _music: TrenchesMusicManager = null
var _effects: TrenchesEffects = null
var _sfx: TrenchesSFX = null
var _online: TrenchesOnline = null
var _garage_arrival_car: TrenchCar = null
var _light_pool: Array = []
var _reflection_probe: ReflectionProbe = null
var _world_booted := false  # v1.1.1: the heavy world boot runs once, lazily

func _ready() -> void:
	# v1.1.1 — menu FIRST. The heavy world boot used to run here, and
	# the Godot splash stayed up until it finished: on John's A17 the
	# start menu never appeared (v1.1 stuck at the splash). _ready now
	# only grabs nodes and shows the menu; the world is built lazily in
	# _boot_world() when the player picks Continue / New game.
	_ensure_input_actions()
	world_node = $World
	hud_node = $HUD
	player_node = $Player
	Game.connect("toast", Callable(self, "_on_toast"))
	hud_node.show_start_menu()

func _boot_world() -> void:
	# One-time heavy boot, deferred until Continue / New game so the
	# start menu appears on the first frame (v1.1.1). Same steps, same
	# order as the old _ready() — only the timing moved. Guarded: a
	# return to the main menu and a second New game must not re-spawn
	# the whole city (the per-game world build still runs in
	# start_new_game / continue_game, exactly as v1.1 did).
	if _world_booted:
		return
	_world_booted = true
	world_node.build(String(Game.world["district"]))
	player_node.load_position()
	_spawn_cars()
	_spawn_cast()
	_spawn_pedestrians(10)
	_drive_camera = Camera3D.new()
	_drive_camera.fov = 70.0
	_drive_camera.near = 0.05
	_drive_camera.far = 400.0
	add_child(_drive_camera)
	# v1.3.0: hood/dash camera for the first-person drive view — the
	# driver-head position in the car, looking forward with its yaw.
	_drive_hood_camera = Camera3D.new()
	_drive_hood_camera.fov = 70.0
	_drive_hood_camera.near = 0.05
	_drive_hood_camera.far = 400.0
	add_child(_drive_hood_camera)
	_vr_rig = TrenchesVRRig.new()
	player_node.add_child(_vr_rig)
	# FX + SFX (fire, explosions, blood, screams — all synthesized in
	# Godot, no paid assets). The static refs let weapons.gd and npc.gd
	# reach them without a second manager.
	_effects = TrenchesEffects.new()
	add_child(_effects)
	_sfx = TrenchesSFX.new()
	add_child(_sfx)
	Weapons.effects = _effects
	Weapons.sfx = _sfx
	TrenchNPC.effects = _effects
	_sfx.scream_heard.connect(_on_scream_heard)
	# Weather + music (radio). The rain particles parent to the player
	# so the storm follows the camera, not the map. _setup_graphics runs
	# first: the weather needs the sky controller.
	_setup_graphics()
	_setup_weather()
	_setup_music()
	_setup_districts()
	_refresh_interactables()
	_spawn_aircraft()
	_spawn_boat()
	_spawn_bosses()
	_spawn_gang_members()
	_spawn_traffic()
	_spawn_wildlife()
	_spawn_rival()
	_spawn_dog()
	# The online client (backend seam): offline-first, local-only until
	# John's Supabase project + keys are configured. It never gates
	# single-player and never holds a secret. (v1.4.0: the old
	# `_online.local_mode = true` line is gone — TrenchesOnline has no
	# such property and the assignment errored on every boot; the
	# client is local-only by construction until configured.)
	_online = TrenchesOnline.new().init(get_tree())

func _on_scream_heard(pos: Vector3, radius: float) -> void:
	# SCREAMS FEED THE WITNESS SYSTEM: people hear screams, someone
	# calls the cops, heat rises (weapons.gd scream_witness).
	Weapons.scream_witness(pos, npcs, radius)

func _setup_weather() -> void:
	_weather = TrenchesWeather.new()
	# Rain as GPUParticles3D (~300 on High) parented to the player so
	# the storm follows the camera. Visual only — no audio dependency.
	var rain := GPUParticles3D.new()
	rain.name = "Rain"
	rain.amount = 300
	rain.lifetime = 0.6
	rain.process_material = ParticleProcessMaterial.new()
	var pm := rain.process_material as ParticleProcessMaterial
	pm.direction = Vector3(0, -1, 0.15)
	pm.spread = 8.0
	pm.initial_velocity_min = 18.0
	pm.initial_velocity_max = 24.0
	pm.gravity = Vector3(0, -9.8, 0)
	rain.draw_pass_1 = BoxMesh.new()
	(rain.draw_pass_1 as BoxMesh).size = Vector3(0.02, 0.35, 0.02)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.6, 0.7, 0.9, 0.5)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain.draw_pass_1.material = rm
	rain.emitting = false
	player_node.add_child(rain)
	_weather.attach(_sky_controller, rain)
	_weather.set_state(String(Game.world.get("weather", "clear")))

func _setup_music() -> void:
	_music = TrenchesMusicManager.new()
	if hud_node != null and hud_node.has_method("set_music_manager"):
		hud_node.set_music_manager(_music)

func _setup_graphics() -> void:
	# Bundle order matters: the graphics controller applies the full
	# preset (ACES + glow + fog + SSAO/SSR/volumetric fog), then the mobile
	# adapter runs after it and turns the desktop-only passes off on
	# phones, leaving ACES + glow + fog + 2-split sun shadows. Exports are
	# set before add_child so each node's _ready applies the right preset.
	var is_mobile := OS.has_feature("mobile") or OS.has_feature("android")
	var gfx := GtaGraphicsController.new()
	gfx.environment_node = $WorldEnvironment
	gfx.sun_light = $Sun
	gfx.high_quality_preset = not is_mobile
	add_child(gfx)
	var adapter := GtaMobileGraphicsAdapter.new()
	adapter.environment_node = $WorldEnvironment
	adapter.sun_light = $Sun
	add_child(adapter)
	_sky_controller = GtaSkyController.new()
	_sky_controller.environment_node = $WorldEnvironment
	_sky_controller.sun_light = $Sun
	# The moon: a pale-blue directional light the sky controller drives
	# at night (energy 0 by day). Real time-of-day, not a static dusk.
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.65, 0.75, 1.0)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	add_child(moon)
	_sky_controller.moon_light = moon
	add_child(_sky_controller)
	# The light pool (research): 3 RECYCLED OmniLights that follow the
	# nearest street lamps — not a light per lamp (8 omni/spot per mesh
	# is the Compatibility ceiling, and a light per lamp would blow it).
	for i in range(3):
		var lamp := OmniLight3D.new()
		lamp.name = "PoolLight%d" % i
		lamp.light_color = Color(1.0, 0.75, 0.45)
		lamp.light_energy = 0.0
		lamp.omni_range = 12.0
		lamp.shadow_enabled = false
		add_child(lamp)
		_light_pool.append(lamp)
	# One ReflectionProbe for the street (static, UPDATE_ONCE): wet
	# asphalt + car paint read it before any screen-texture shader.
	_reflection_probe = ReflectionProbe.new()
	_reflection_probe.name = "StreetProbe"
	_reflection_probe.size = Vector3(60, 10, 60)
	_reflection_probe.position = Vector3(0, 4, 0)
	_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(_reflection_probe)
	_update_sky_from_clock()

func _update_light_pool() -> void:
	# Every 0.5 s (called from _process via a timer in main): the 3 pool
	# lights sit on the 3 nearest lamp positions, lit only at night.
	if _light_pool.is_empty() or world_node == null:
		return
	var hour := int(Game.date_parts()["hour"])
	var night := hour < 6 or hour >= 18
	var lamps: Array = world_node.lamp_positions if "lamp_positions" in world_node else []
	if lamps.is_empty():
		return
	lamps.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return player_node.global_position.distance_squared_to(a) < player_node.global_position.distance_squared_to(b))
	for i in range(_light_pool.size()):
		var l: OmniLight3D = _light_pool[i]
		if i < lamps.size():
			l.global_position = (lamps[i] as Vector3) + Vector3(0, 3.0, 0)
			l.light_energy = 2.2 if night else 0.0  # v1.4.0: stronger warm lamp pools at night (was 1.8 in v1.3.0) — part of the cinema look push
		else:
			l.light_energy = 0.0

func _setup_districts() -> void:
	# District 1 is the existing 26th St (TrenchWorld) — registered as-is.
	# The five new districts are built around it, scenery only.
	_world_manager = TrenchesWorldManager.new()
	add_child(_world_manager)
	_world_manager.register_district("little_village", world_node, Vector3.ZERO, "Little Village · 26th St")
	# Braid (v1.4.0): WORLD-PROPOSE x LEDGER-COMMIT — a load is
	# recorded. Noted into the session braid word (batched at save);
	# boot builds 14 districts and ledgering each live would bloat
	# the boot ledger.
	Game.braid_note("WORLD-PROPOSE", "LEDGER-COMMIT", {"district": "little_village"})
	for d in TrenchesExpandedWorldBuilder.district_defs():
		var node := TrenchesExpandedWorldBuilder.build_district(String(d["id"]))
		add_child(node)
		_world_manager.register_district(String(d["id"]), node, d["center"] as Vector3, String(d["name"]))
		Game.braid_note("WORLD-PROPOSE", "LEDGER-COMMIT", {"district": String(d["id"])})
	_world_manager.set_player(player_node)
	_world_manager.district_changed.connect(_on_district_changed)
	_world_manager.rung_changed.connect(_on_rung_changed)
	_world_manager.rung_wait.connect(_on_rung_wait)

func _refresh_interactables() -> void:
	# One merged interactable list: the 26th St world + every expanded
	# district's (the builder keeps the last district's in a static).
	# The three direct assignments in _ready / _rebuild_world /
	# start_new_game / continue_game all route through here so no
	# district's doors, benches, payphones or stashes ever go missing.
	var merged: Array = []
	merged.append_array(world_node.interactables)
	for did in TrenchesExpandedWorldBuilder.district_interactables:
		merged.append_array(TrenchesExpandedWorldBuilder.district_interactables[did])
	player_node.interactables = merged

func _district_node(district_id: String) -> Node:
	for ch in get_children():
		if ch is Node3D and String(ch.name) == "District_" + district_id:
			return ch
	return null

func _play_intro_cutscene() -> void:
	# v1.4.0: the intro movie slot — one short clip at New Game,
	# skippable, TITAN-ledger-verified. No-op when the clip is not
	# verified (the intro stays the menu/poster flow). The trigger
	# goes to the gate first (CINEMA-PROPOSE x SPINE-ADMIT): a
	# discarded trigger stops the sequence fail-closed.
	# Headless has no display and no meaningful video playback, and
	# the clip pauses the tree while it plays — so headless runs
	# (tests) skip it. The play/skip/resume path is proven by the
	# dedicated test_v14_cutscenes suite, not by the main-scene runs.
	if DisplayServer.get_name() == "headless":
		return
	var res: Dictionary = Game.titan_gate("CUTSCENE_PLAY", {"clip": "intro"})
	if not bool(res.get("ok", false)):
		return
	var cs := CinemaCutscene.new()
	add_child(cs)
	if cs.play_clip("intro", self):
		await cs.finished
	cs.queue_free()

func _on_district_changed(_district_id: String, display_name: String) -> void:
	Game.current_district = _district_id
	# Braid (v1.4.0): WORLD-HOT x LEDGER-HOT — what is loaded now is
	# what is remembered now. A district change is an event, not a
	# frame, so the crossing is ledgered live.
	Game.braid_cross("WORLD-HOT", "LEDGER-HOT", {"district": _district_id})
	if menu_open:
		return
	Game.emit_signal("toast", "Welcome to %s." % display_name)

func _on_rung_changed(district_id: String, old_rung: String, new_rung: String) -> void:
	# LOD ladder (v1.5.0 #1): a district stepping up/down rungs is a
	# real event. Always ledgered as WORLD_RUNG; the braid crossing is
	# attempted too (WORLD-WARM x WORLD-HOT etc.) — it is refused until
	# the crossing table grows through the gated addition in #6, and
	# legal after the new_game bootstrap adds the rung crossings.
	Game.ledger_append("WORLD_RUNG", {"district": district_id, "from": old_rung, "to": new_rung, "visible_meshes": _world_manager.visible_mesh_count(district_id)})
	Game.braid_cross(_rung_strand(old_rung), _rung_strand(new_rung), {"district": district_id, "from": old_rung, "to": new_rung})

func _rung_strand(rung: String) -> String:
	match rung:
		"hot":
			return "WORLD-HOT"
		"warm":
			return "WORLD-WARM"
		"cold":
			return "WORLD-COLD"
	return "WORLD-COLD"

func _on_rung_wait(district_id: String, wanted_rung: String, reason: String) -> void:
	# Over-budget wait (v1.5.0 #1): the district stays visible at the
	# lower rung while it waits. Ledgered with the exact reason; the
	# player sees one plain-language toast per wait episode.
	Game.ledger_append("WORLD_RUNG_WAIT", {"district": district_id, "wanted": wanted_rung, "reason": reason})
	if not menu_open:
		Game.emit_signal("toast", "%s is waiting — over budget." % _world_manager.district_display_name(district_id))

func _update_sky_from_clock() -> void:
	if _sky_controller == null:
		return
	var d := Game.date_parts()
	_sky_controller.time_of_day = float(d["hour"]) + float(d.get("minute", 0)) / 60.0

func _ensure_input_actions() -> void:
	# Safety net: if project.godot bindings are missing on some import path,
	# add them at runtime so the game still plays.
	var bindings := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E], "jump": [KEY_SPACE], "sprint": [KEY_SHIFT],
		"crouch": [KEY_CTRL], "switch_character": [KEY_C], "save_game": [KEY_F],
		"phone": [KEY_Q], "camera_toggle": [KEY_V], "toggle_map": [KEY_M], "pause_game": [KEY_ESCAPE, KEY_P],
		"weapon_1": [KEY_1], "weapon_2": [KEY_2], "reload": [KEY_R],
		"inventory": [KEY_I], "weapon_swap": [KEY_TAB], "handbrake": [KEY_SPACE],
	}
	var joy_keys := {
		# Godot 4 button numbers (SDL layout — NOT the Godot 3 numbers
		# this file used to carry: d-pad was 12-15, LB/RB 4/5, LT/RT
		# 6/7, Back/Start 8/9. In Godot 4 the enum is A=0 B=1 X=2 Y=3
		# Back=4 Guide=5 Start=6 L3=7 R3=8 LB=9 RB=10, d-pad 11-14,
		# and the triggers are AXES 4/5 only — there are no LT/RT
		# buttons. Verified against the engine's own JOY_BUTTON_*
		# constants and the built-in ui_up default (joybtn 11).
		# PS labels: Cross(0)=jump/handbrake, Square(2)=interact,
		# Triangle(3)=switch character, Circle(1)=reload, L1(9)=crouch,
		# R1(10)=next weapon, Share(4)=phone, Options(6)=pause,
		# L3(7)=sprint, R3(8)=camera, d-pad 11-14 = move.
		# Fire/aim live on the trigger AXES (joy_axes below), not on
		# buttons. Inventory and Save have no free standard pad button:
		# they live on the pause menu (focusable buttons, Start opens
		# it) and on the touch HUD. Pistol/Knife stay keyboard — R1
		# cycles weapons.
		"move_left": [13], "move_right": [14], "move_up": [11], "move_down": [12],
		"interact": [2], "jump": [0], "sprint": [7], "switch_character": [3],
		"phone": [4], "camera_toggle": [8], "pause_game": [6],
		"weapon_swap": [10], "reload": [1], "handbrake": [0],
		"crouch": [9],
	}
	var joy_axes := {
		"move_left": [0, -1.0], "move_right": [0, 1.0],
		"move_up": [1, -1.0], "move_down": [1, 1.0],
		# Triggers as analog axes (Xbox 360 + modern pads report LT/RT
		# as axes 4/5 as well as buttons 6/7): RT fires / accelerates,
		# LT aims / brakes.
		"fire": [5, 1.0], "aim": [4, 1.0],
	}
	# Dead zones (also set in project.godot): 0.2 on the sticks so a
	# resting stick never drifts the player, and on the trigger axes so
	# a resting trigger never fires. Touch and pad feed the SAME actions,
	# so one press can never double-fire — it is one action state.
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in bindings[action]:
			var exists := false
			for ev in InputMap.action_get_events(action):
				if ev is InputEventKey and ev.physical_keycode == key:
					exists = true
			if not exists:
				var e := InputEventKey.new()
				e.physical_keycode = key
				InputMap.action_add_event(action, e)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", mb)
	for action in joy_keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for btn in joy_keys[action]:
			var exists := false
			for ev in InputMap.action_get_events(action):
				if ev is InputEventJoypadButton and ev.button_index == btn:
					exists = true
			if not exists:
				var jb := InputEventJoypadButton.new()
				jb.button_index = btn
				InputMap.action_add_event(action, jb)
	for action in joy_axes:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var ax: Array = joy_axes[action]
		var exists := false
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadMotion and ev.axis == ax[0] and ev.axis_value == ax[1]:
				exists = true
		if not exists:
			var jm := InputEventJoypadMotion.new()
			jm.axis = ax[0]
			jm.axis_value = ax[1]
			InputMap.action_add_event(action, jm)
	# Built-in ui_accept / ui_cancel ship keyboard-only in this project:
	# with no pad button on them, Cross cannot press a focused menu
	# button and Circle cannot back out — so the focusable menus would
	# still be unusable on a pad. Add Cross (0) to ui_accept and
	# Circle (1) to ui_cancel. Additive only: the keys stay untouched.
	var ui_pad := {"ui_accept": [0], "ui_cancel": [1]}
	for action in ui_pad:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for btn in ui_pad[action]:
			var has_btn := false
			for ev in InputMap.action_get_events(action):
				if ev is InputEventJoypadButton and ev.button_index == btn:
					has_btn = true
			if not has_btn:
				var jb := InputEventJoypadButton.new()
				jb.button_index = btn
				InputMap.action_add_event(action, jb)
	# Dead zones: 0.2 on every action that takes an analog stick or
	# trigger, so a resting pad never moves, fires, or drifts the car.
	# (project.godot carries the same 0.2; this is the runtime safety net.)
	for action in ["move_left", "move_right", "move_up", "move_down", "fire", "aim", "handbrake"]:
		if InputMap.has_action(action):
			InputMap.action_set_deadzone(action, 0.2)
	# The "aim" action (L2 / right mouse): hold to aim — it tightens the
	# FOV and strengthens the aim assist (player.gd reads it).
	if not InputMap.has_action("aim"):
		InputMap.add_action("aim")
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("aim", rmb)

func _rebuild_world() -> void:
	# Called after CTA travel: rebuild the street for the new district and
	# respawn the cast + pedestrians there. Player keeps their state.
	world_node.build(String(Game.world["district"]))
	_refresh_interactables()
	for n in npcs:
		if is_instance_valid(n):
			n.queue_free()
	npcs.clear()
	_spawn_cast()
	_spawn_pedestrians(10)
	player_node.global_position = Vector3(-34, 0, 0)
	player_node.load_position()
	Game.emit_signal("toast", "Welcome to %s." % GameData.DISTRICTS[String(Game.world["district"])]["name"])

func _process(delta: float) -> void:
	if menu_open or Game.paused or Game.game_over:
		return
	# v1.5.0 #3: legibility swaps follow committed ledger receipts.
	# One int compare per frame; refresh only when the ledger grew
	# (a robbery, a reopen, a turf win all append receipts). The
	# refresh itself scans newest-first and stops at the first match.
	if Game.ledger.size() != _legibility_ledger_seen:
		_legibility_ledger_seen = Game.ledger.size()
		var holder := world_node.get_node_or_null("LegibilityArt") as Node
		if holder != null:
			LegibilityArt.refresh(holder)
	# Clock: 1 real second = 1 game minute.
	_time_accum += delta
	if _time_accum >= 1.0:
		Game.advance_time(_time_accum)
		_time_accum = 0.0
		_on_minute_tick()
	# Driving chase camera (chase position + auto-center + speed FOV).
	# In VR the headset camera drives the view instead.
	if current_car != null and not _vr_active:
		_update_driving_camera(delta)
	if current_aircraft != null and not _vr_active:
		_update_driving_camera(delta)
	if current_car != null:
		# One writer for the handbrake: the InputMap action (Cross /
		# SPACE / drift button feeds it via Input.action_press) — never
		# two writers fighting over the same value.
		current_car.handbrake = Input.is_action_pressed("handbrake")
		# R2/L2 are accel/brake while driving (the research driving map):
		# fire = accel, aim = brake/reverse.
		var throttle := Input.get_action_strength("fire") - Input.get_action_strength("aim")
		current_car.throttle_override = throttle
	# Triangle (3) hold: tap < 0.5 s = swap weapon, hold >= 0.5 s =
	# switch character once (the research mapping). The direct
	# switch_character press below is removed — this is the only writer.
	if Input.is_action_pressed("switch_character"):
		_triangle_hold += delta
		if _triangle_hold >= 0.5 and not _triangle_switched:
			_triangle_switched = true
			_do_switch()
	else:
		if _triangle_hold > 0.0 and _triangle_hold < 0.5 and not _triangle_switched:
			_do_weapon_swap()
		_triangle_hold = 0.0
		_triangle_switched = false
	# Predictive hints: throttled to 0.5 s, and only while there is
	# something to predict (heat, an active search, or unfenced loot).
	_predict_timer -= delta
	if _predict_timer <= 0.0:
		_predict_timer = 0.5
		_update_prediction()
	# Prompt.
	_update_prompt()
	# Police response to Heat.
	_manage_police()
	# Enemies + turf war (gang ecosystem, capped NPC counts).
	_enemy_timer -= delta
	if _enemy_timer <= 0.0:
		_enemy_timer = 2.0
		_manage_enemies()
		_manage_war()
	# Traffic: wrap at the map edge + top up.
	_manage_traffic(delta)
	# Real-time sync, throttled to 1/s: the real hour drives the sky,
	# the real date drives the seasonal layer + holiday events.
	_realtime_timer -= delta
	if _realtime_timer <= 0.0:
		_realtime_timer = 1.0
		_sync_real_time()
	# Street-life events near the player (block parties, dice games,
	# mural painting, random encounters).
	_street_event_timer -= delta
	if _street_event_timer <= 0.0:
		_street_event_timer = 20.0
		_check_street_event()
	# DJ lines (radio that talks about you) every ~45 s.
	_dj_timer -= delta
	if _dj_timer <= 0.0:
		_dj_timer = 45.0
		_dj_line_tick()
	# Fire damage where the player stands.
	if _effects != null:
		var fd := _effects.fire_damage_at(player_node.global_position)
		if fd > 0.0:
			player_node.take_damage(fd * delta, "fire")
	# The stray dog warns when cops or the rival are close.
	_dog_warning_tick()
	# Pedestrian top-up.
	_ped_timer -= delta
	if _ped_timer <= 0.0:
		_ped_timer = 5.0
		_top_up_pedestrians()
	# Missions.
	Missions.advance_if_ready()
	# Endings.
	if Game.is_game_over():
		_show_ending()
	# Injury: low health while hurt means the injury check.
	# v1.3.0 fix: the character dict has no top-level "health" key —
	# health lives at skills.health (default 80) — and a missing-key
	# [] access is a fatal script error in Godot 4.3, so the old
	# active_char()["health"] aborted _process here every frame,
	# before the input handling below (fire / interact / camera /
	# pause / weapon swap / reload never ran). Read skills.health
	# the same way check_injury() itself does.
	if int((Game.active_char().get("skills", {}) as Dictionary).get("health", 100)) < 30:
		Game.check_injury()
	# Arrest while driving means the car is impounded.
	if bool(Game.jail.get("in_jail", false)) and current_car != null:
		Game.impound_car(current_car.to_stored("impound"))
		_exit_car()
	# Fire input: hold-to-fire (player.fire has its own cooldown).
	# The pad trigger / mouse action, OR the on-screen FIRE button:
	# its press also feeds the fire action, but the pointer sits over
	# the button while held, so the action alone would be gated by
	# pointer_over_ui — the held flag is the second path, same shot.
	var fire_held: bool = Input.is_action_pressed("fire") and not hud_node.pointer_over_ui
	if hud_node.has_method("is_touch_fire_held") and hud_node.is_touch_fire_held():
		fire_held = true
	if fire_held:
		player_node.fire()
	if Input.is_action_just_pressed("interact"):
		_do_interact()
	if Input.is_action_just_pressed("save_game"):
		_do_save()
	if Input.is_action_just_pressed("phone"):
		hud_node.toggle_phone()
	if Input.is_action_just_pressed("camera_toggle"):
		toggle_camera()
	if Input.is_action_just_pressed("toggle_map"):
		hud_node.toggle_map()
	if Input.is_action_just_pressed("pause_game"):
		hud_node.toggle_pause()
	if Input.is_action_just_pressed("weapon_1"):
		_do_weapon("pistol")
	if Input.is_action_just_pressed("weapon_2"):
		_do_weapon("knife")
	if Input.is_action_just_pressed("weapon_swap"):
		_do_weapon_swap()
	if Input.is_action_just_pressed("inventory"):
		hud_node.toggle_inventory()
	if Input.is_action_just_pressed("reload"):
		player_node.reload()
	# Sticky-bomb remote detonation: pressing weapon-switch while a
	# sticky bomb is placed detonates it (the research seam).
	if Input.is_action_just_pressed("weapon_swap") and Weapons.has_placed_sticky():
		Weapons.detonate_sticky_bombs()
	# Wanted escalation vibrates the pad (shots + crashes vibrate in
	# player.fire / _on_car_crashed).
	var heat_now := int(Game.active_char()["heat"])
	if heat_now > _last_heat and not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(0, 0.4, 0.6, 0.3)
	_last_heat = heat_now

func _on_minute_tick() -> void:
	var d := Game.date_parts()
	if int(d["total_days"]) != _last_day:
		_last_day = int(d["total_days"])
		PhoneSystem.incoming_texts_for_state()
		# Dap penalty (idea 6, third batch): no daps in a day = rep -1.
		var c0 := Game.active_char()
		var dapped := false
		for k in c0["flags"]:
			if String(k).begins_with("dap_day_") and int(c0["flags"][k]) == int(d["total_days"]) - 1:
				dapped = true
		if not dapped:
			c0["rep"] = maxi(0, int(c0["rep"]) - 1)
	world_node.update_lighting(int(d["hour"]))
	_update_sky_from_clock()
	# Weather sync + car grip (rain loosens the grip; the car reads it).
	if _weather != null:
		_weather.set_state(String(Game.world.get("weather", "clear")))
		if current_car != null:
			current_car.grip = Game.weather_grip()
	# Incoming calls (Rosa / Don Mateo / crew).
	_check_incoming_call()
	# Live events (encyclopedia: session stats + live events): Saturday
	# street race half-price entry ($50) + Friday dice pays 3x at Discos.
	# Day-of-week: total_days % 7; June 1 2015 was a Monday (0).
	var dow := int(d["total_days"]) % 7
	if dow == 5 and not bool(Game.active_char()["flags"].get("race_toast_" + str(d["total_days"]), false)):
		Game.active_char()["flags"]["race_toast_" + str(d["total_days"])] = true
		Game.emit_signal("toast", "Saturday street race tonight — half-price entry, $50. The lot at the highway.")
	if dow == 4 and not bool(Game.active_char()["flags"].get("dice_toast_" + str(d["total_days"]), false)):
		Game.active_char()["flags"]["dice_toast_" + str(d["total_days"])] = true
		Game.emit_signal("toast", "Friday at Discos 26: dice pays 3x tonight.")
	# The real-date events (July 4th fireworks, Christmas, New Year's).
	var fired := Game.check_real_date_events()
	for ev in fired:
		Game.emit_signal("toast", "Today: %s" % String(ev))
	if _world_manager != null:
		Game.current_district = _world_manager.current_district()
		# Leaving the search zone burns the search timer down faster.
		var sc := Game.active_char()
		if String(sc.get("search_zone", "")) != "" and String(sc.get("search_zone", "")) != Game.current_district:
			Game.decay_search_extra(1.0)

func _update_prediction() -> void:
	var c := Game.active_char()
	var hot := int(c["heat"]) > 0 or int(c.get("search_until", 0)) > int(Game.world["minutes"]) or float(c.get("loot", 0.0)) > 0.0
	if not hot:
		hud_node.show_prediction("")
		return
	var min_police := 999.0
	for n in npcs:
		if is_instance_valid(n) and bool(n.is_police):
			min_police = minf(min_police, player_node.global_position.distance_to(n.global_position))
	var hint := PredictiveHints.current_hint(Game.current_district, min_police, Input.is_action_pressed("crouch"))
	hud_node.show_prediction("Detection %.0f%% · Police ETA ~%ds · %s · Next hit: %s ($%.0f) — %s" % [
		float(hint["detection_probability_10s"]) * 100.0,
		float(hint["police_intercept_eta_sec"]),
		String(hint["recommended_evasion"]),
		String(hint.get("heist_target_name", hint["heist_target"])), float(hint["heist_till"]), String(hint["heist_viability"])])

func _update_driving_camera(delta: float) -> void:
	# Chase camera: behind and above the vehicle, looking ahead of it.
	# Generalized for car / aircraft / boat: the vehicle is whichever
	# one is currently driven. The manual-look offset (drag / mouse)
	# eases back to center ~1.4 s after the player stops looking around;
	# speed widens the FOV by up to +12.
	var veh: Node3D = null
	var top := 28.0
	var spd := 0.0
	if current_car != null:
		veh = current_car
		top = current_car.effective_top_speed()
		spd = absf(current_car.speed)
	elif current_aircraft != null:
		veh = current_aircraft
		top = current_aircraft.top_speed
		spd = absf(current_aircraft.throttle) * top
	if veh == null or _drive_camera == null:
		return
	# Right stick looks around while driving (pad aim): the same dead
	# zone the on-foot look uses (TrenchPlayer.PAD_LOOK_DEADZONE), and
	# the same auto-center timer as drag-look so the camera settles
	# when the stick is released.
	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(rx) > TrenchPlayer.PAD_LOOK_DEADZONE:
		_drive_look_offset = clampf(_drive_look_offset - rx * delta * 1.6, -1.2, 1.2)
		_manual_look_timer = 1.4
	# Gyro drive-look (same pattern as right-stick look, gated on
	# settings["gyro"]).
	if bool(Game.settings.get("gyro", false)):
		var gyro := Input.get_gyroscope()
		if gyro.length() > 0.01:
			_drive_look_offset = clampf(_drive_look_offset - gyro.y * delta * 1.2, -1.2, 1.2)
			_manual_look_timer = 1.4
	var car := veh
	_manual_look_timer = maxf(_manual_look_timer - delta, 0.0)
	if _manual_look_timer <= 0.0:
		_drive_look_offset = lerpf(_drive_look_offset, 0.0, clampf(2.5 * delta, 0.0, 1.0))
	# v1.3.0: first-person drive view (hood/dash camera) when the camera
	# setting is "first"; the chase cam stays the "third" view.
	# Aircraft keep the chase cam — the hood view is defined for cars.
	if current_car != null and String(Game.settings.get("camera", "first")) == "first":
		_update_hood_camera(delta)
		return
	var fwd: Vector3 = -car.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var base_yaw := atan2(-fwd.x, -fwd.z)
	var cam_yaw := base_yaw + _drive_look_offset
	var behind := Vector3(sin(cam_yaw), 0, cos(cam_yaw)) * 7.5
	var target_pos := car.global_position + behind + Vector3(0, 3.2, 0)
	_drive_camera.global_position = _drive_camera.global_position.lerp(target_pos, clampf(10.0 * delta, 0.0, 1.0))
	_drive_camera.look_at(car.global_position + Vector3(0, 1.2, 0) + fwd * 4.0, Vector3.UP)
	var speed_ratio := clampf(spd / maxf(top, 1.0), 0.0, 1.0)
	_drive_camera.fov = lerpf(_drive_camera.fov, 70.0 + 12.0 * speed_ratio, clampf(8.0 * delta, 0.0, 1.0))

func _update_hood_camera(delta: float) -> void:
	# First-person drive view: the camera sits at the driver-head
	# offset inside the car and looks forward with the car's yaw
	# (plus the manual-look offset, same as the chase cam). Speed
	# widens the FOV by up to +12, same as the chase cam.
	var car := current_car
	if car == null or _drive_hood_camera == null:
		return
	var basis := Basis(Vector3.UP, _drive_look_offset) * car.global_transform.basis
	var pos: Vector3 = car.global_transform * Vector3(-0.4, 1.35, 0.35)
	_drive_hood_camera.global_transform = Transform3D(basis, pos)
	var speed_ratio := clampf(absf(car.speed) / maxf(car.effective_top_speed(), 1.0), 0.0, 1.0)
	_drive_hood_camera.fov = lerpf(_drive_hood_camera.fov, 70.0 + 12.0 * speed_ratio, clampf(8.0 * delta, 0.0, 1.0))

func _apply_drive_camera_mode() -> void:
	# Which drive camera is live: hood (first person) or chase
	# (third person) for cars; aircraft/boats always use the chase
	# cam. Exactly one of the two is current at a time.
	if _drive_camera == null or _vr_active:
		return
	if current_car != null and _drive_hood_camera != null and String(Game.settings.get("camera", "first")) == "first":
		_drive_hood_camera.current = true
		_drive_camera.current = false
	else:
		if _drive_hood_camera != null:
			_drive_hood_camera.current = false
		_drive_camera.current = true

func toggle_camera() -> void:
	# ONE camera toggle for on-foot and in-car (V / pad R3 / the HUD
	# Camera button all route here). Player ignores input while
	# driving, so the toggle cannot live only in player.gd: on foot
	# it flips the player's fp/tp cameras, in a vehicle it flips the
	# hood/chase drive cameras.
	if player_node != null and bool(player_node.driving):
		Game.settings["camera"] = "third" if Game.settings.get("camera", "first") == "first" else "first"
		_apply_drive_camera_mode()
		Game.emit_signal("toast", "Camera: %s person" % Game.settings["camera"])
	elif player_node != null:
		player_node.toggle_camera()
	# Braid (v1.4.0): CINEMA-CUT x WORLD-HOT — the camera cuts to the
	# loaded district/block. A toggle is a player event, ledgered live.
	Game.braid_cross("CINEMA-CUT", "WORLD-HOT", {"camera": String(Game.settings.get("camera", "first"))})
	if hud_node != null and hud_node.has_method("refresh_camera_button"):
		hud_node.refresh_camera_button()

func _unhandled_input(event: InputEvent) -> void:
	# Look around while driving (player.gd ignores input when driving).
	# Mouse on desktop, right-half drag on touch; auto-center resumes
	# 1.4 s after the player stops looking.
	if current_car == null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_drive_look_offset = clampf(_drive_look_offset - event.relative.x * 0.0022, -1.2, 1.2)
		_manual_look_timer = 1.4
	elif event is InputEventScreenDrag:
		var vp := get_viewport().get_visible_rect().size
		if event.position.x > vp.x * 0.45:
			_drive_look_offset = clampf(_drive_look_offset - event.relative.x * 0.004, -1.2, 1.2)
			_manual_look_timer = 1.4

func set_handbrake(v: bool) -> void:
	if current_car != null:
		current_car.handbrake = v

func _on_car_crashed(speed_drop: float, car: TrenchCar) -> void:
	if car != current_car:
		return
	player_node.add_shake(clampf(speed_drop / 18.0, 0.15, 0.85))

func _show_ending() -> void:
	Game.game_over = true
	Game.save_legacy_echoes()
	hud_node.show_ending()

# ---------------------------------------------------------------- spawning
func _spawn_cars() -> void:
	# Buyable tired sedan at the lot + one stealable parked car on the street.
	var lot_car := TrenchCar.new()
	lot_car.set_script(CarScript)
	lot_car.setup("tired_sedan", "Tired Sedan (1998)", 28.0, 10.0, 12.0, false, false)
	lot_car.position = Vector3(-70, 0.3, 16)
	add_child(lot_car)
	_build_car_mesh(lot_car, Color(0.45, 0.15, 0.15))
	lot_car.crashed.connect(_on_car_crashed.bind(lot_car))
	cars.append(lot_car)
	var street_car := TrenchCar.new()
	street_car.set_script(CarScript)
	street_car.setup("street_sedan", "Parked Sedan", 26.0, 9.0, 10.0, true, false)
	street_car.position = Vector3(30, 0.3, -3.0)
	street_car.rotation.y = 1.5708
	add_child(street_car)
	_build_car_mesh(street_car, Color(0.25, 0.30, 0.45))
	street_car.crashed.connect(_on_car_crashed.bind(street_car))
	cars.append(street_car)

func _build_car_mesh(car: TrenchCar, color: Color) -> void:
	# Drivable car: clearcoat paint body, glass cabin, 4 wheels with rims,
	# bumpers, headlights + taillights (realistic_car_visuals values).
	var body := MeshInstance3D.new()
	body.name = "Body"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.8, 0.7, 4.2)
	body.mesh = bm
	body.material_override = Textures.car_paint_mat(color)
	body.position = Vector3(0, 0.6, 0)
	car.add_child(body)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.11, 0.14, 0.6)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.15
	glass.roughness = 0.06
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.8
	var cabin := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.6, 0.55, 2.0)
	cabin.mesh = cm
	cabin.material_override = glass
	cabin.position = Vector3(0, 1.18, -0.15)
	car.add_child(cabin)
	for wx in [-0.85, 0.85]:
		for wz in [-1.35, 1.35]:
			var wheel := MeshInstance3D.new()
			var wc := CylinderMesh.new()
			wc.top_radius = 0.33
			wc.bottom_radius = 0.33
			wc.height = 0.24
			wheel.mesh = wc
			var tmat := StandardMaterial3D.new()
			tmat.albedo_color = Color(0.05, 0.05, 0.06)
			tmat.roughness = 0.88
			wheel.material_override = tmat
			wheel.rotation.z = PI / 2.0
			wheel.position = Vector3(wx, 0.33, wz)
			car.add_child(wheel)
			var hub := MeshInstance3D.new()
			hub.name = "Hub"
			var hc := CylinderMesh.new()
			hc.top_radius = 0.15
			hc.bottom_radius = 0.15
			hc.height = 0.26
			hub.mesh = hc
			var hmat := StandardMaterial3D.new()
			hmat.albedo_color = Color(0.75, 0.77, 0.80)
			hmat.metallic = 0.9
			hmat.roughness = 0.22
			hub.material_override = hmat
			hub.rotation.z = PI / 2.0
			hub.position = Vector3(wx, 0.33, wz)
			car.add_child(hub)
	var hl := StandardMaterial3D.new()
	hl.albedo_color = Color(1, 0.96, 0.85)
	hl.emission_enabled = true
	hl.emission = Color(1, 0.92, 0.72)
	hl.emission_energy_multiplier = 2.2
	var tl := StandardMaterial3D.new()
	tl.albedo_color = Color(0.55, 0.04, 0.04)
	tl.emission_enabled = true
	tl.emission = Color(1, 0.08, 0.06)
	tl.emission_energy_multiplier = 1.1
	for hx in [-0.58, 0.58]:
		var h1 := MeshInstance3D.new()
		var h1m := BoxMesh.new()
		h1m.size = Vector3(0.36, 0.15, 0.08)
		h1.mesh = h1m
		h1.material_override = hl
		h1.position = Vector3(hx, 0.62, -2.12)
		car.add_child(h1)
		var t1 := MeshInstance3D.new()
		var t1m := BoxMesh.new()
		t1m.size = Vector3(0.4, 0.15, 0.08)
		t1.mesh = t1m
		t1.material_override = tl
		t1.position = Vector3(hx, 0.66, 2.12)
		car.add_child(t1)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 1.4, 4.2)
	shape.shape = bs
	shape.position = Vector3(0, 0.7, 0)
	car.add_child(shape)
	car.collision_layer = 8
	car.collision_mask = 1

func _spawn_cast() -> void:
	for def in GameData.NPC_CAST:
		var npc := TrenchNPC.new()
		npc.set_script(NPCScript)
		var home: Vector3 = world_node.npc_spawns.get("home", Vector3(55, 0, 7.5))
		var work: Vector3 = world_node.npc_spawns.get(def["id"], home)
		add_child(npc)
		npc.setup(def["id"], def["name"], def["role"], def["color"], true, false, home, work)
		npcs.append(npc)
	# Shop clerks for shop businesses with no named owner (botas, discos,
	# lavanderia): a named NPC anchored behind the counter in the interior.
	var clerk_names := {"botas": "Ramon", "discos": "Lupe", "lavanderia": "Carmen"}
	var clerk_colors := {"botas": Color(0.45, 0.30, 0.18), "discos": Color(0.45, 0.25, 0.55), "lavanderia": Color(0.25, 0.45, 0.65)}
	for bid in clerk_names:
		if _owner_npc_id(bid) != "":
			continue
		var spot: Vector3 = world_node.npc_spawns.get(bid + "_interior", Vector3(300, 0, -4))
		var clerk := TrenchNPC.new()
		clerk.set_script(NPCScript)
		add_child(clerk)
		clerk.setup("clerk_" + bid, String(clerk_names[bid]), "Clerk", clerk_colors[bid] as Color, true, false, spot, spot)
		clerk.anchored = true
		npcs.append(clerk)

func _owner_npc_id(business_id: String) -> String:
	for def in GameData.NPC_CAST:
		if String(def.get("place", "")) == business_id:
			return String(def["id"])
	return ""

func _spawn_pedestrians(count: int) -> void:
	for i in range(count):
		_spawn_pedestrian()

func _spawn_pedestrian() -> void:
	var npc := TrenchNPC.new()
	npc.set_script(NPCScript)
	var x := randf_range(-90.0, 90.0)
	var home := Vector3(x, 0, 6.5 if randf() > 0.5 else -6.5)
	add_child(npc)
	npc.setup("ped_%d" % randi(), GameData.PEDESTRIAN_NAMES[randi() % GameData.PEDESTRIAN_NAMES.size()], "Neighbor", Color(randf(), randf(), randf()), false, false, home, Vector3(randf_range(-90.0, 90.0), 0, 6.5 if randf() > 0.5 else -6.5))
	npcs.append(npc)

func _top_up_pedestrians() -> void:
	npcs = npcs.filter(func(n): return is_instance_valid(n))
	var peds := 0
	for n in npcs:
		# Anchored NPCs (Rosa/clerks behind counters) are never pedestrians.
		if bool(n.is_pedestrian) and not bool(n.anchored):
			peds += 1
	if peds < 10:
		_spawn_pedestrian()

func _manage_police() -> void:
	var heat := int(Game.active_char()["heat"])
	var cops := 0
	for n in npcs:
		if is_instance_valid(n) and bool(n.is_police):
			cops += 1
	if heat >= 2 and cops < 2:
		var cop := TrenchNPC.new()
		cop.set_script(NPCScript)
		add_child(cop)
		var near: Vector3 = player_node.global_position + Vector3(randf_range(-20.0, 20.0), 0, 6.5)
		cop.setup("police_%d" % randi(), "Officer", "CPD", Color(0.1, 0.15, 0.45), false, true, near, near)
		npcs.append(cop)
		Game.emit_signal("toast", "Police are responding. Heat %d." % heat)
	elif heat == 0 and cops > 0:
		for n in npcs:
			if is_instance_valid(n) and bool(n.is_police):
				n.queue_free()
		npcs = npcs.filter(func(n): return is_instance_valid(n) and not bool(n.is_police))

# ---------------------------------------------------------------- interaction
func _update_prompt() -> void:
	if current_car != null:
		hud_node.set_prompt("Driving — E to exit, WASD to drive, SPACE to drift")
		return
	var it := player_node.nearest_interactable()
	if not it.is_empty():
		hud_node.set_prompt("%s  [E]" % String(it["label"]))
		return
	var npc := _nearest_npc(2.6)
	if npc != null:
		hud_node.set_prompt("Talk to %s  [E]" % npc.display_name)
		return
	var car := _nearest_car(3.5)
	if car != null:
		var label := "Enter %s" % car.car_name
		if bool(car.hot) and not bool(car.owned):
			label += " (hot — stealing is a crime)"
		hud_node.set_prompt("%s  [E]" % label)
		return
	hud_node.set_prompt("")

func _nearest_npc(max_d: float) -> TrenchNPC:
	var best: TrenchNPC = null
	var best_d := max_d
	for n in npcs:
		if not is_instance_valid(n) or not n.is_interactable():
			continue
		var d := player_node.global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best

func _nearest_car(max_d: float) -> TrenchCar:
	var best: TrenchCar = null
	var best_d := max_d
	for c in cars:
		if not is_instance_valid(c):
			continue
		var d := player_node.global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best

func _do_interact() -> void:
	if current_car != null:
		_exit_car()
		return
	if current_aircraft != null:
		# Jump out with the parachute if high up, else land it.
		if current_aircraft.global_position.y > 25.0:
			_exit_aircraft(true)
		else:
			_exit_aircraft(false)
		return
	var car := _nearest_car(3.5)
	var ac := _nearest_aircraft(4.0)
	var it := player_node.nearest_interactable()
	var npc := _nearest_npc(2.6)
	# Prefer NPC talk when very close, else world interactable, else
	# aircraft, else car.
	if npc != null and (it.is_empty() or player_node.global_position.distance_to(npc.global_position) < player_node.global_position.distance_to(it["pos"])):
		_talk_to(npc)
		return
	if not it.is_empty():
		_do_world_interact(it)
		return
	if ac != null:
		_enter_aircraft(ac)
		return
	if car != null:
		# Carjacking a traffic car: it stops being traffic (autopilot
		# off, out of the traffic list) and becomes the player's ride.
		if bool(car.autopilot):
			car.autopilot = false
			_traffic_cars.erase(car)
		_enter_car(car)
		return

func _nearest_aircraft(max_d: float) -> TrenchAircraft:
	var best: TrenchAircraft = null
	var best_d := max_d
	for a in aircrafts:
		if not is_instance_valid(a):
			continue
		var d := player_node.global_position.distance_to(a.global_position)
		if d < best_d:
			best_d = d
			best = a
	return best

func _do_world_interact(it: Dictionary) -> void:
	var c := Game.active_char()
	match String(it["kind"]):
		"gate":
			if int(c["mission_stage"]) == 0:
				c["mission_stage"] = 1
				Game.ledger_append("OPENING_GATE", {"character": Game.active})
				Game.emit_signal("toast", "You pass through the Little Village Arch. The payphone by the station is ringing.")
			else:
				Game.emit_signal("toast", "You already passed the gate.")
		"payphone":
			if int(c["mission_stage"]) == 1:
				c["mission_stage"] = 2
				Game.ledger_append("OPENING_PAYPHONE", {"character": Game.active})
				Game.emit_signal("toast", "A voice: 'Rosa needs help at the taqueria. Go see her.'")
			elif not bool(c["phone"]["has_phone"]):
				hud_node.show_dialogue("Payphone", "No phone? The payphone still works — the most anonymous call in the game.", [{"text": "Call Rosa", "action": "call_rosa"}, {"text": "Hang up", "action": "close"}])
			else:
				Game.emit_signal("toast", "The payphone is quiet.")
		"enter_business":
			_pending_enter_business = String(it["data"]["business"])
			_show_enter_business_dialogue(_pending_enter_business)
		"interior_counter":
			hud_node.open_shop(String(it["data"]["business"]))
		"interior_jobs":
			var jbid := String(it["data"]["business"])
			if not Game.shop_is_open(jbid):
				Game.emit_signal("toast", "%s is closed — taped up. It reopens %s." % [GameData.business_by_id(jbid)["name"], Game.date_string_for(Game.shop_closed_until(jbid))])
			else:
				hud_node.open_job(jbid)
		"interior_reflect":
			Game.advance_time(15.0)
			var rc := Game.active_char()
			rc["needs"]["energy"] = clampf(float(rc["needs"]["energy"]) + 10.0, 0.0, 100.0)
			Game.emit_signal("toast", "You sit a while. The quiet steadies you. Energy +10.")
		"interior_sleep":
			hud_node.open_sleep()
		"interior_exit":
			_exit_interior()
		"job":
			var job_bid := String(it["data"]["business"])
			if not Game.shop_is_open(job_bid):
				Game.emit_signal("toast", "%s is closed — taped up. It reopens %s." % [GameData.business_by_id(job_bid)["name"], Game.date_string_for(Game.shop_closed_until(job_bid))])
			else:
				hud_node.open_job(job_bid)
		"atm":
			hud_node.open_atm()
		"cta":
			hud_node.open_travel()
		"jail":
			hud_node.show_dialogue("Cook County Jail", "2700 S California Ave. The jail is a place you go and live in, not a screen that says you lost. %d people you know are inside." % 0, [{"text": "Visit (if someone is inside)", "action": "jail_visit"}, {"text": "Walk away", "action": "close"}])
		"car_lot":
			hud_node.open_car_lot()
		"home":
			hud_node.open_sleep()
		"gym":
			hud_node.open_gym()
		"gas":
			hud_node.open_gas()
		# --- v1.1 kinds (all wired to real Game systems) ---
		"park_bench":
			Game.advance_time(15.0)
			var bc := Game.active_char()
			bc["needs"]["energy"] = clampf(float(bc["needs"]["energy"]) + 5.0, 0.0, 100.0)
			if int(bc["heat"]) > 0:
				bc["heat"] = maxi(0, int(bc["heat"]) - 1)
			Game.ledger_append("LAY_LOW", {"character": Game.active, "place": "park_bench"})
			Game.emit_signal("toast", "You sit a while. 15 minutes pass, energy +5, heat -1. Laying low.")
		"interior_save":
			_do_save()
		"interior_outfit":
			hud_node.open_outfit()
		"interior_fine":
			var fres := Game.pay_fine()
			Game.emit_signal("toast", String(fres.get("msg", "")))
		"interior_surrender":
			if int(Game.active_char()["heat"]) > 0:
				# Surrender goes through the existing jail sequence: the
				# charge is the player's most recent crime (or assault).
				var charge := "assault"
				for i in range(Game.ledger.size() - 1, -1, -1):
					var e: Dictionary = Game.ledger[i]
					if String(e.get("type", "")) == "CRIME":
						charge = String((e.get("data", {}) as Dictionary).get("crime", "assault"))
						break
				var ares := JailSystem.arrest(charge)
				Game.emit_signal("toast", String(ares.get("msg", "")))
				hud_node.open_jail_panel()
			else:
				Game.emit_signal("toast", "Nobody's looking for you. Nothing to surrender for.")
		"interior_store_car":
			if _garage_arrival_car != null:
				var sres := Game.store_car(_garage_arrival_car.to_stored(String(it["data"].get("garage", "garage_home"))), String(it["data"].get("garage", "garage_home")))
				Game.emit_signal("toast", String(sres.get("msg", "")))
				_garage_arrival_car.queue_free()
				_garage_arrival_car = null
			else:
				Game.emit_signal("toast", "No car at the door. Drive one up to the garage first.")
		"interior_retrieve_car":
			hud_node.open_garage(String(it["data"].get("garage", "garage_home")))
		"interior_customize":
			hud_node.open_customize()
		"interior_cars":
			hud_node.open_car_shop()
		"chop":
			var chop_car := _nearest_car(8.0)
			if chop_car != null and bool(chop_car.stolen):
				var cres := Game.chop_car(String(chop_car.car_id))
				Game.emit_signal("toast", String(cres.get("msg", "")))
				chop_car.queue_free()
				cars.erase(chop_car)
			else:
				Game.emit_signal("toast", "Bring a stolen car within reach of the bay.")
		"interior_dice":
			var dres := Game.gamble("dice", 10.0)
			Game.emit_signal("toast", String(dres.get("msg", "")))
		"interior_darts":
			var dares := Game.gamble("darts", 5.0)
			Game.emit_signal("toast", String(dares.get("msg", "")))
		"interior_pool":
			var pres := Game.gamble("pool", 10.0)
			Game.emit_signal("toast", String(pres.get("msg", "")))
		"fish":
			var fres2 := Game.fish_catch()
			Game.emit_signal("toast", String(fres2.get("msg", "")))
		"hoops":
			var hres := Game.shoot_hoops()
			Game.emit_signal("toast", String(hres.get("msg", "")))
		"collectible":
			var cid := String(it["id"])
			var flag := "stash_" + cid
			if bool(Game.active_char()["flags"].get(flag, false)):
				Game.emit_signal("toast", "Already collected.")
			else:
				Game.active_char()["flags"][flag] = true
				var val := float(it["data"].get("value", 50.0))
				Game.pay(val, "collectible " + cid)
				Game.ledger_append("COLLECTIBLE", {"character": Game.active, "stash": cid, "value": val})
				if cid == "stash_bootstrap":
					Game.advance_bootstrap(1)
				Game.emit_signal("toast", "Found $%.0f stashed here." % val)
		"payphone":
			var tres := Game.payphone_tip()
			Game.emit_signal("toast", String(tres.get("msg", "")))
		"mural":
			var mres := Game.paint_tag(String(it["data"].get("district", Game.current_district)))
			Game.emit_signal("toast", String(mres.get("msg", "")))
			_refresh_tags()
		"pink_line":
			hud_node.open_travel()
		"interior_treat":
			var tres2 := Game.treat_injury()
			Game.emit_signal("toast", String(tres2.get("msg", "")))
		"interior_impound":
			hud_node.open_impound()
		"interior_evidence":
			var eres := Game.destroy_evidence()
			Game.emit_signal("toast", String(eres.get("msg", "")))
		"interior_stash":
			hud_node.open_stash()
		"interior_block":
			hud_node.toggle_phone()
			Game.emit_signal("toast", "Word on the street — check the Street tab.")
		"interior_board":
			hud_node.open_heist_board()
		"interior_upgrades":
			hud_node.open_safehouse_upgrades()
		"interior_mailbox":
			hud_node.open_letters()
		"interior_history":
			hud_node.open_history_wall()
		"interior_clean":
			var clres := Game.clean_home("safehouse")
			Game.emit_signal("toast", String(clres.get("msg", "")))
		"interior_read":
			var rres := Game.library_read()
			Game.emit_signal("toast", String(rres.get("msg", "")))
		"interior_research":
			var rres2 := Game.library_research()
			Game.emit_signal("toast", String(rres2.get("msg", "")))
		"interior_cut":
			var cutres := Game.barber_cut()
			Game.emit_signal("toast", String(cutres.get("msg", "")))
		"interior_gossip":
			var gres := Game.barbershop_gossip()
			Game.emit_signal("toast", String(gres.get("msg", "")))
		"interior_ink":
			hud_node.open_tattoo()
		"car_meet":
			Game.emit_signal("toast", "Lakefront car meet — shows, races, trading. Talk to the folks here.")
			Game.ledger_append("CAR_MEET", {"character": Game.active, "district": "lakefront"})
		"photo_spot":
			hud_node.toggle_photo_mode()
		"boat":
			for ch in get_children():
				if ch is TrenchBoat:
					_enter_boat(ch)
					break
		_:
			Game.emit_signal("toast", String(it["label"]))

func _show_enter_business_dialogue(business_id: String) -> void:
	var b := GameData.business_by_id(business_id)
	var open := Game.shop_is_open(business_id)
	var text := ""
	if not open:
		text = "%s is closed — taped up. It reopens %s." % [b["name"], Game.date_string_for(Game.shop_closed_until(business_id))]
	elif business_id == "taqueria":
		text = "Rosa's place. Warm light, smell of al pastor. The door is open."
	else:
		text = "%s. %s" % [b["name"], b["subtitle"]]
	var opts := []
	if open:
		opts.append({"text": "Step inside", "action": "enter_interior"})
		if bool(b.get("shop", false)):
			opts.append({"text": "Buy here", "action": "shop_here"})
	opts.append({"text": "Leave", "action": "close"})
	hud_node.show_dialogue(b["name"], text, opts)

func _talk_to(npc: TrenchNPC) -> void:
	var c := Game.active_char()
	# Onboarding: talk step.
	if bool(c["onboarding"]["move"]) and bool(c["onboarding"]["look"]) and not bool(c["onboarding"]["talk"]):
		c["onboarding"]["talk"] = true
		Game.emit_signal("state_changed")
	# Rosa's mission flow.
	if npc.npc_id == "rosa":
		if int(c["mission_stage"]) == 2:
			hud_node.show_dialogue("Rosa", "Mijo, I need help — sweep the floor, run the register. $40 for the morning. You in?", [{"text": "Take Rosa's job", "action": "rosa_job"}, {"text": "Not right now", "action": "close"}])
			return
		if int(c["mission_stage"]) == 3:
			hud_node.show_dialogue("Rosa", "Good work. Here's your $40 — you earned it.", [{"text": "Collect $40", "action": "rosa_pay"}, {"text": "Later", "action": "close"}])
			return
	var opts := [
		{"text": "Ask about the block", "action": "gossip"},
		{"text": "Goodbye", "action": "close"},
	]
	# Dynamic options, by who this NPC is (the social + faction layer).
	var rels: Dictionary = c.get("relationships", {})
	var r: Dictionary = rels.get(npc.npc_id, {})
	# Dap: greet anyone on the block (handshake/dap rep).
	if not npc.is_police and npc.npc_id != "rosa":
		opts.insert(0, {"text": "Dap them up", "action": "dap"})
	# Dateable cast.
	if npc.npc_id in GameData.DATEABLE:
		if bool(c["flags"].get("dating_" + npc.npc_id, false)):
			opts.insert(0, {"text": "Dinner at Rosa's ($30)", "action": "date_dinner"})
			opts.insert(0, {"text": "Hit the club ($50)", "action": "date_club"})
		else:
			opts.insert(0, {"text": "Ask them out", "action": "date_ask"})
	# Gang members + bosses.
	if String(npc.gang_id) != "":
		if String(c.get("gang", "")) == "":
			opts.insert(0, {"text": "Join the %s" % GameData.gang_by_id(String(npc.gang_id))["name"], "action": "gang_join"})
		elif String(c.get("gang", "")) != String(npc.gang_id):
			opts.insert(0, {"text": "Start a turf war", "action": "war_start"})
			opts.insert(0, {"text": "Broker a truce ($200)", "action": "truce_broker"})
		if bool(npc.is_boss):
			opts.insert(0, {"text": "Challenge the boss", "action": "boss_challenge"})
	# A witness who saw you do something: deal with them.
	if int(r.get("enemy", 0)) >= 50 or String(r.get("saw", "")) != "":
		opts.insert(0, {"text": "Pay them off ($50)", "action": "witness_pay"})
		opts.insert(0, {"text": "Scare them", "action": "witness_scare"})
		opts.insert(0, {"text": "Win them over (1 favor)", "action": "witness_win"})
	# A gift (first inventory item) builds friendship by price.
	if not (c.get("inventory", []) as Array).is_empty():
		opts.insert(0, {"text": "Give them a gift", "action": "gift"})
	# Random encounter: 25% of pedestrians offer a small help.
	if bool(npc.is_pedestrian) and randf() < 0.25:
		opts.insert(0, {"text": "Help them out ($15)", "action": "help_ped"})
	# Kids: mentorship (homework / hoops), non-violent.
	if npc.npc_id.begins_with("kid") or String(npc.role) == "Kid":
		opts.insert(0, {"text": "Help with homework", "action": "mentor_homework"})
		opts.insert(0, {"text": "Shoot hoops with them", "action": "mentor_hoops"})
	# Rosa: the hub — gossip, the Endgame branch, the bootstrap, flashbacks.
	if npc.npc_id == "rosa":
		opts.insert(0, {"text": "Eat at Rosa's ($8)", "action": "eat_rosa"})
		if int(c["mission_stage"]) >= 6:
			opts.insert(0, {"text": "Ask about the what-if", "action": "rosa_branch"})
			opts.insert(0, {"text": "Ask about the canal stash", "action": "rosa_bootstrap"})
			opts.insert(0, {"text": "Remember the beginning", "action": "rosa_flashback"})
	# Ellis (the gym): a bout.
	if npc.npc_id == "ellis":
		opts.insert(0, {"text": "Fight a bout ($20)", "action": "bout"})
	# Don Mateo (the elder): his approval gates big moves.
	if npc.npc_id == "don_mateo":
		opts.insert(0, {"text": "Ask for the elders' blessing", "action": "elder_approval"})
	# Tony (the mechanic): his mentorship unlocks the best mods.
	if npc.npc_id == "tony":
		opts.insert(0, {"text": "Learn from Tony", "action": "mechanic_mentor"})
		opts.insert(0, {"text": "Borrow a car", "action": "borrow_car"})
	# The Pink Line conductor: a tip about trouble on the line.
	if npc.npc_id == "conductor":
		opts.insert(0, {"text": "Ask about the line", "action": "conductor_tip"})
	# The wedding / funeral / march: Rosa's table is where they start.
	if npc.npc_id == "rosa" and bool(c["flags"].get("wedding_help", false)):
		opts.insert(0, {"text": "Help set up the wedding", "action": "wedding_help"})
	hud_node.show_dialogue(npc.display_name, npc.talk_line(), opts, npc)

func dialogue_action(action: String, npc: TrenchNPC) -> void:
	var c := Game.active_char()
	match action:
		"rosa_job":
			c["mission_stage"] = 3
			c["onboarding"]["job"] = true
			Game.ledger_append("OPENING_ROSA_JOB", {"character": Game.active, "job": "ROSA_001"})
			Game.emit_signal("toast", "Rosa's job taken. Work the morning, then collect your pay.")
		"rosa_pay":
			Game.pay(40.0, "Rosa pay ROSA_001", {"jobId": "ROSA_001"})
			c["onboarding"]["paid"] = true
			c["mission_stage"] = 4 if not bool(c["onboarding"]["spent"]) else 5
			Game.ledger_append("MISSION_ADVANCE", {"character": Game.active, "mission": "M01_ROSA_PAY"})
			Game.emit_signal("toast", "Paid $40. Now buy Work Boots at Botas Norte.")
		"gossip":
			hud_node.show_dialogue(npc.display_name if npc != null else "The block", AvaLite.gossip_line(c), [{"text": "Goodbye", "action": "close"}], npc)
		"call_rosa":
			Game.emit_signal("toast", "Rosa: 'Come by the taqueria, mijo. Work's waiting.'")
		"jail_visit":
			if bool(Game.jail["in_jail"]):
				hud_node.open_jail_panel()
			else:
				Game.emit_signal("toast", "Nobody you know is inside right now.")
		"enter_interior":
			if _pending_enter_business != "":
				_enter_interior(_pending_enter_business)
				_pending_enter_business = ""
		"shop_here":
			if _pending_enter_business != "":
				hud_node.open_shop(_pending_enter_business)
				_pending_enter_business = ""
		"date_ask":
			if npc != null:
				var dres := Game.ask_date(npc.npc_id)
				Game.emit_signal("toast", String(dres.get("msg", "")))
		"date_dinner":
			if npc != null:
				var dres2 := Game.go_on_date(npc.npc_id, "dinner")
				Game.emit_signal("toast", String(dres2.get("msg", "")))
		"date_club":
			if npc != null:
				var dres3 := Game.go_on_date(npc.npc_id, "club")
				Game.emit_signal("toast", String(dres3.get("msg", "")))
		"gang_join":
			if npc != null:
				var gres := Game.join_gang(String(npc.gang_id))
				Game.emit_signal("toast", String(gres.get("msg", "")))
		"gang_leave":
			var gres2 := Game.leave_gang()
			Game.emit_signal("toast", String(gres2.get("msg", "")))
		"war_start":
			if npc != null:
				var wres := Game.start_turf_war(String(npc.gang_id))
				Game.emit_signal("toast", String(wres.get("msg", "")))
		"gift":
			if npc != null:
				var inv: Array = c.get("inventory", [])
				if inv.is_empty():
					Game.emit_signal("toast", "You have nothing to give.")
				else:
					var item: String = String(inv[0])
					var price := 0.0
					for it in GameData.items_for_business("pawn"):
						if String(it["id"]) == item:
							price = float(it["price"])
					inv.erase(item)
					Game.bond(npc.npc_id, "friend", 5 + int(price / 20.0))
					Game.ledger_append("GIFT", {"character": Game.active, "to": npc.npc_id, "item": item})
					Game.emit_signal("toast", "You give %s the %s. Friendship up." % [npc.display_name, item])
		"boss_challenge":
			if npc != null:
				var wres2 := Game.start_turf_war(String(npc.gang_id))
				Game.emit_signal("toast", String(wres2.get("msg", "")))
		"help_ped":
			if npc != null:
				if float(c["cash"]) < 15.0:
					Game.emit_signal("toast", "You can't afford to help right now.")
				else:
					Game.spend(15.0, "help ped")
					Game.bond(npc.npc_id, "friend", 10)
					Game.advance_time(15.0)
					c["flags"]["helped_ped"] = true
					Game.ledger_append("RANDOM_ENCOUNTER", {"character": Game.active, "npc": npc.npc_id, "kind": "help"})
					Game.emit_signal("toast", "%s is grateful. Friendship +10." % npc.display_name)
		"answer_call":
			_on_call_answer(String(c["flags"].get("incoming_call_from", "")))
		"decline_call":
			_on_call_decline(String(c["flags"].get("incoming_call_from", "")))
		"glimpse_rob":
			hud_node.show_glimpse("rob")
		"glimpse_boss":
			hud_node.show_glimpse("boss")
		"truce_broker":
			if npc != null:
				var tres := Game.broker_truce(String(npc.gang_id))
				Game.emit_signal("toast", String(tres.get("msg", "")))
		"witness_pay":
			if npc != null:
				var wres3 := Game.deal_with_witness(npc.npc_id, "pay")
				Game.emit_signal("toast", String(wres3.get("msg", "")))
		"witness_scare":
			if npc != null:
				var wres4 := Game.deal_with_witness(npc.npc_id, "scare")
				Game.emit_signal("toast", String(wres4.get("msg", "")))
		"witness_win":
			if npc != null:
				var wres5 := Game.deal_with_witness(npc.npc_id, "win")
				Game.emit_signal("toast", String(wres5.get("msg", "")))
		"rosa_branch":
			var bres := Game.start_endgame_branch()
			Game.emit_signal("toast", String(bres.get("msg", "")))
		"rosa_bootstrap":
			var bres2 := Game.start_bootstrap()
			Game.emit_signal("toast", String(bres2.get("msg", "")))
		"rosa_flashback":
			var fres := Game.flashback(0)
			Game.emit_signal("toast", String(fres.get("msg", "You remember.")))
		"mentor_homework":
			var mres := Game.mentor_kid("homework")
			Game.emit_signal("toast", String(mres.get("msg", "")))
		"mentor_hoops":
			var mres2 := Game.mentor_kid("hoops")
			Game.emit_signal("toast", String(mres2.get("msg", "")))
		"bout":
			var bres3 := Game.fight_bout()
			Game.emit_signal("toast", String(bres3.get("msg", "")))
		"borrow_car":
			if npc != null:
				var bres4 := Game.borrow_car(npc.npc_id)
				Game.emit_signal("toast", String(bres4.get("msg", "")))
		"eat_rosa":
			var eres2 := Game.eat_at_rosa()
			Game.emit_signal("toast", String(eres2.get("msg", "")))
		"dap":
			if npc != null:
				var dres4 := Game.dap(npc.npc_id)
				Game.emit_signal("toast", String(dres4.get("msg", "")))
		"elder_approval":
			var eres3 := Game.elder_approval()
			Game.emit_signal("toast", String(eres3.get("msg", "")))
		"mechanic_mentor":
			Game.emit_signal("toast", "Tony nods. 'You want the good mods? Show me you can drive first — win a race, then we'll talk.'")
			c["flags"]["tony_mentor"] = true
		"conductor_tip":
			Game.emit_signal("toast", "The conductor leans in: 'Trouble on the Pink Line tonight — the cops are riding it. Take the bus.'")
			c["flags"]["conductor_tip"] = true
		"wedding_help":
			Game.emit_signal("toast", "The wedding is Saturday at Rosa's. You're on setup — and on watching the door for rivals.")
			c["flags"]["wedding_help"] = true
		"funeral_choice":
			Game.ledger_append("FUNERAL_CHOICE", {"character": Game.active, "choice": "peace"})
			c["rep"] = int(c["rep"]) + 3
			Game.emit_signal("toast", "You choose peace. The block remembers that you chose it.")
		"eviction_signature":
			var ev: Dictionary = Game.world.get("eviction_defense", {})
			ev["signatures"] = int(ev.get("signatures", 0)) + 1
			Game.world["eviction_defense"] = ev
			Game.emit_signal("toast", "Signature %d of 5. The neighbors are standing with Rosa's." % int(ev["signatures"]))
		"close":
			pass
	Game.emit_signal("state_changed")

var _in_interior := false
var _street_return_pos := Vector3(-60, 0, -7.0)
var _street_return_yaw := 0.0

func _enter_interior(business_id: String) -> void:
	if not Game.shop_is_open(business_id):
		Game.emit_signal("toast", "%s is closed." % GameData.business_by_id(business_id)["name"])
		return
	_in_interior = true
	_current_business = business_id
	_street_return_pos = player_node.global_position
	_street_return_yaw = player_node.yaw
	# The garage arrival car: the nearest car within 20 m of the garage
	# door when entering a garage interior (for store/customize).
	_garage_arrival_car = null
	if business_id.begins_with("garage"):
		var origin0: Vector3 = world_node.interior_origin(business_id)
		var best_d := 20.0
		for car in cars:
			if not is_instance_valid(car):
				continue
			var dd: float = car.global_position.distance_to(origin0)
			if dd < best_d:
				best_d = dd
				_garage_arrival_car = car
	var origin: Vector3 = world_node.interior_origin(business_id)
	player_node.global_position = origin + Vector3(0, 0, 2.5)
	player_node.yaw = PI
	player_node.rotation.y = player_node.yaw
	world_node.set_interior_lit(business_id, true)
	if _world_manager != null:
		_world_manager.pin_district("little_village")
	# The owner (or clerk) works behind the counter while you're inside.
	var owner_id := _owner_npc_id(business_id)
	if owner_id == "":
		owner_id = "clerk_" + business_id
	for n in npcs:
		if is_instance_valid(n) and n.npc_id == owner_id:
			n.global_position = origin + Vector3(0, 0, -4.0)
			n.anchored = true
			n.rotation.y = 0.0
	Game.emit_signal("toast", "Inside %s." % GameData.business_by_id(business_id)["name"])

func _exit_interior() -> void:
	if not _in_interior:
		return
	_in_interior = false
	var bid := _current_business
	_current_business = ""
	player_node.global_position = _street_return_pos
	player_node.yaw = _street_return_yaw
	player_node.rotation.y = player_node.yaw
	if bid != "":
		world_node.set_interior_lit(bid, false)
		var owner_id := _owner_npc_id(bid)
		if owner_id == "":
			owner_id = "clerk_" + bid
		for n in npcs:
			if is_instance_valid(n) and n.npc_id == owner_id:
				# Owners return to their street spot; clerks live in the
				# interior and stay put (their spawn is the interior).
				var home: Vector3 = world_node.npc_spawns.get(owner_id, n.global_position)
				n.global_position = home
				n.anchored = owner_id.begins_with("clerk_")
	Game.emit_signal("toast", "Back on 26th Street.")
	if _world_manager != null:
		_world_manager.unpin_district("little_village")

# ---------------------------------------------------------------- cars
func _enter_car(car: TrenchCar) -> void:
	if bool(car.hot) and not bool(car.owned):
		var witnessed := false
		var witness: TrenchNPC = null
		for n in npcs:
			if is_instance_valid(n) and n.global_position.distance_to(car.global_position) < 25.0:
				witnessed = true
				if n.is_named and witness == null:
					witness = n
		# The car is stolen now (the chop shop knows it; the plate clue
		# is shed only when the car is chopped). A named witness
		# remembers the theft (the ledger NPC memory).
		car.stolen = true
		if witness != null:
			Game.note_witness(witness.npc_id, "car_theft")
		Game.record_crime("car_theft", witnessed, ["plate"] if witnessed else [])
		Game.emit_signal("toast", "You yank the door. This car is hot — the plates will be reported within hours.")
	current_car = car
	player_node.driving = true
	player_node.visible = false
	player_node.set_physics_process(false)
	car.enter()
	if _world_manager != null:
		_world_manager.set_player(car)
	if not _vr_active:
		_apply_drive_camera_mode()
		_drive_look_offset = 0.0
		_manual_look_timer = 0.0
	hud_node.set_drift_visible(true)
	Game.emit_signal("toast", "Driving %s. WASD to drive, E to get out, SPACE to drift." % car.car_name)

func spawn_retrieved_car(car_id: String) -> void:
	# A stored car comes back out of the garage at the player's side.
	# The Game state already moved it to the active car slot.
	var cd := GameData.car_by_id(car_id)
	if cd.is_empty():
		return
	var car := TrenchCar.new()
	car.set_script(CarScript)
	car.setup(car_id, String(cd.get("name", "Sedan")), float(cd.get("top_speed", 28.0)), 10.0, 12.0, false, true)
	car.position = player_node.global_position + Vector3(3, 0, 0)
	add_child(car)
	_build_car_mesh(car, Color(0.35, 0.35, 0.4))
	car.crashed.connect(_on_car_crashed.bind(car))
	cars.append(car)
	_enter_car(car)

func _exit_car() -> void:
	if current_car == null:
		return
	var side: Vector3 = current_car.global_position + current_car.global_transform.basis.x * 2.5
	player_node.global_position = side
	player_node.visible = true
	player_node.set_physics_process(true)
	player_node.driving = false
	current_car.exit_car()
	player_node.save_position()
	current_car = null
	if _world_manager != null:
		_world_manager.set_player(player_node)
	if not _vr_active:
		_drive_camera.current = false
		if _drive_hood_camera != null:
			_drive_hood_camera.current = false
		player_node._apply_camera_mode()
	set_handbrake(false)
	hud_node.set_drift_visible(false)

func buy_car(car_id: String) -> Dictionary:
	var def: Dictionary = {}
	for cd in GameData.CARS:
		if cd["id"] == car_id:
			def = cd
	if def.is_empty():
		return {"ok": false, "msg": "No such car."}
	var c := Game.active_char()
	if String(c["car"]) != "":
		return {"ok": false, "msg": "You already own a car."}
	if not Game.spend(float(def["price"]), "buy car", {"car": car_id}):
		return {"ok": false, "msg": "You can't afford $%.2f." % float(def["price"])}
	c["car"] = car_id
	c["fuel"] = float(def["fuel_cap"])
	c["flags"]["owns_car"] = true
	Game.ledger_append("CAR_BOUGHT", {"character": Game.active, "car": car_id, "price": float(def["price"])})
	# The lot car becomes theirs.
	for car in cars:
		if car.car_id == "tired_sedan":
			car.owned = true
			car.hot = false
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "You own the %s. Title and plates in your name." % def["name"]}

# ---------------------------------------------------------------- VR
func active_camera() -> Camera3D:
	# The camera the player is actually seeing through right now:
	# the hood or chase drive camera while driving, else first/third
	# person.
	if current_car != null and _drive_hood_camera != null and _drive_hood_camera.current:
		return _drive_hood_camera
	if current_car != null and _drive_camera != null and _drive_camera.current:
		return _drive_camera
	if current_aircraft != null and _drive_camera != null and _drive_camera.current:
		return _drive_camera
	if player_node != null and player_node.tp_camera != null and player_node.tp_camera.current:
		return player_node.tp_camera
	if player_node != null:
		return player_node.fp_camera
	return null

func try_start_vr() -> bool:
	# OpenXR, only when the player picked HEADSET. No headset/runtime
	# here or on the phone means a plain fallback — never a crash,
	# never a claim.
	var xr := XRServer.find_interface("OpenXR")
	if xr == null:
		return false
	if not xr.initialize():
		return false
	get_viewport().use_xr = true
	_vr_active = true
	if _vr_rig != null:
		_vr_rig.activate(player_node)
		player_node.fp_camera.current = false
		player_node.tp_camera.current = false
	return true

func try_start_cardboard() -> bool:
	# CARDBOARD ($5 viewer): no XR runtime needed. Stereo split-screen
	# (the HUD's two eye cameras) + head look from the phone's gyro.
	# 3DOF look-around + the existing touch/gamepad controls for moving,
	# driving and actions — NOT hand tracking, NOT room-scale. Works with
	# any cheap phone viewer. Always succeeds: there is nothing to fail.
	if hud_node != null:
		hud_node.enable_cardboard(true)
	Game.settings["gyro"] = true
	return true

func _maybe_start_vr() -> void:
	# One game, three ways to play — the menu's saved mode decides.
	match Game.play_mode():
		"cardboard":
			try_start_cardboard()
			Game.emit_signal("toast", "Cardboard mode — slip the phone into the viewer. Look with your head, move with the controller.")
		"vr":
			if try_start_vr():
				Game.emit_signal("toast", "VR mode: headset connected.")
			else:
				hud_node.show_mode_note("VR needs a headset — playing flat.")
				Game.emit_signal("toast", "VR needs a headset — playing flat.")
		_:
			# Flat: make sure no stereo view or gyro look lingers.
			if hud_node != null:
				hud_node.enable_cardboard(false)
			Game.settings["gyro"] = false

# ---------------------------------------------------------------- menu actions
func start_new_game() -> void:
	Game.new_game()
	hud_node.hide_start_menu()
	hud_node.show_loading()
	# Two frames so the "Loading..." label actually paints before the
	# blocking world boot runs (one await resumes before the draw).
	await get_tree().process_frame
	await get_tree().process_frame
	_boot_world()
	world_node.build(String(Game.world["district"]))
	# v1.4.0: AI art dresses the street (idempotent — skips if the
	# "CinemaArt" node already exists under the world).
	CinemaArt.dress_street(world_node)
	# v1.5.0 #3: legibility decals (shop sign, faction mark, damage
	# state) dress the same street, same idempotent pattern.
	LegibilityArt.dress(world_node)
	_legibility_ledger_seen = Game.ledger.size()
	_refresh_interactables()
	player_node.load_position()
	menu_open = false
	hud_node.hide_loading()
	await _play_intro_cutscene()
	_maybe_start_vr()
	Game.emit_signal("toast", "June 1, 2015. Little Village. $500 in your pocket. The Arch is west, the payphone is east.")

func continue_game() -> void:
	# v1.1.1: returns void now (was Dictionary) — the load happens
	# before any await, and the failure toast is emitted here instead
	# of by the HUD caller, because a function containing await returns
	# a GDScriptFunctionState to a non-awaiting caller, not the value.
	var res := Game.load_game()
	if not bool(res["ok"]):
		Game.emit_signal("toast", String(res.get("msg", "")))
		hud_node.show_start_menu()
		return
	hud_node.hide_start_menu()
	hud_node.show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	_boot_world()
	world_node.build(String(Game.world["district"]))
	# v1.4.0: AI art dresses the street (idempotent — see above).
	CinemaArt.dress_street(world_node)
	# v1.5.0 #3: legibility decals (see above).
	LegibilityArt.dress(world_node)
	_legibility_ledger_seen = Game.ledger.size()
	_refresh_interactables()
	player_node.load_position()
	menu_open = false
	hud_node.hide_loading()
	_maybe_start_vr()

func _do_switch() -> void:
	if current_car != null:
		return
	var res := Game.switch_character()
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(res.get("ok", false)):
		player_node.load_position()
		_apply_character_look()

func _apply_character_look() -> void:
	player_node.yaw = float(Game.active_char()["yaw"])
	player_node.rotation.y = player_node.yaw
	player_node.apply_outfit()

func _do_save() -> void:
	if menu_open:
		return
	player_node.save_position()
	var res := Game.save_game()
	Game.emit_signal("toast", String(res.get("msg", "")))
	var c := Game.active_char()
	if int(c["mission_stage"]) == 5 and bool(c["onboarding"]["paid"]) and bool(c["onboarding"]["spent"]):
		c["mission_stage"] = 6
		Game.ledger_append("MISSION_COMPLETE", {"character": Game.active, "mission": "M01_OPENING"})
		Game.emit_signal("toast", "Mission 001 complete. The street is yours.")

func _do_weapon(weapon_id: String) -> void:
	var res := player_node.select_weapon(weapon_id)
	Game.emit_signal("toast", String(res.get("msg", "")))

func _do_weapon_swap() -> void:
	var res := player_node.swap_weapon()
	Game.emit_signal("toast", String(res.get("msg", "")))

# ---------------------------------------------------------------- aircraft / boat
func _spawn_aircraft() -> void:
	# The airport district: a helicopter on the helipad + a plane on
	# the runway. Same enter/exit flow as cars (Interact/E), same
	# camera handoff. Planes need the Flight Pass (Terminal, $25).
	var heli := TrenchAircraft.new()
	heli.setup("heli_1", "News Helicopter", "heli", 22.0)
	heli.position = Vector3(-40, 0, -160)
	add_child(heli)
	heli.crashed.connect(_on_aircraft_crashed.bind(heli))
	aircrafts.append(heli)
	var plane := TrenchAircraft.new()
	plane.setup("plane_1", "Cessna 172", "plane", 30.0)
	plane.position = Vector3(-60, 0, -175)
	plane.rotation.y = -PI / 2.0
	add_child(plane)
	plane.crashed.connect(_on_aircraft_crashed.bind(plane))
	aircrafts.append(plane)

func _on_aircraft_crashed(speed_drop: float, ac: TrenchAircraft) -> void:
	if ac != current_aircraft:
		return
	player_node.add_shake(clampf(speed_drop / 18.0, 0.15, 0.85))
	Game.emit_signal("toast", "The aircraft is coming down hard!")

func _spawn_boat() -> void:
	# The lakefront pier: one boat (encyclopedia: boats). Same
	# enter/exit flow as cars.
	var boat := TrenchBoat.new()
	boat.setup("lake_boat", Vector3(250, -0.2, 48))
	add_child(boat)
	boat.set_meta("boat_node", true)

func _enter_aircraft(ac: TrenchAircraft) -> void:
	if ac.kind == "plane" and not bool(Game.active_char().get("inventory", []).has("flight_pass")):
		Game.emit_signal("toast", "You need a Flight Pass for the plane — Terminal at the airport, $25.")
		return
	current_aircraft = ac
	player_node.driving = true
	player_node.visible = false
	player_node.set_physics_process(false)
	ac.enter()
	if _world_manager != null:
		_world_manager.set_player(ac)
	if not _vr_active:
		_drive_camera.current = true
		if _drive_hood_camera != null:
			_drive_hood_camera.current = false
		_drive_look_offset = 0.0
		_manual_look_timer = 0.0
	Game.emit_signal("toast", "Flying the %s. W/S to climb and dive, A/D to steer." % ac.aircraft_name)

func _exit_aircraft(parachute: bool = false) -> void:
	if current_aircraft == null:
		return
	var ac := current_aircraft
	current_aircraft = null
	ac.exit()
	player_node.global_position = ac.global_position + Vector3(2.5, 0, 0)
	player_node.visible = true
	player_node.set_physics_process(true)
	player_node.driving = false
	if _world_manager != null:
		_world_manager.set_player(player_node)
	if not _vr_active:
		_drive_camera.current = false
		if _drive_hood_camera != null:
			_drive_hood_camera.current = false
		player_node._apply_camera_mode()
	if parachute:
		# Jump out: the chute deploys if the player is falling fast.
		player_node.velocity.y = -2.0
		player_node.deploy_parachute()
		Game.emit_signal("toast", "Chute out! Steer with the stick — land soft or it hurts.")
	else:
		Game.emit_signal("toast", "Back on the ground.")

func _enter_boat(boat: TrenchBoat) -> void:
	player_node.driving = true
	player_node.visible = false
	player_node.set_physics_process(false)
	boat.enter()
	if _world_manager != null:
		_world_manager.set_player(boat)
	if not _vr_active:
		_drive_camera.current = true
		if _drive_hood_camera != null:
			_drive_hood_camera.current = false
	Game.emit_signal("toast", "On the water. W/S for throttle, A/D to steer.")

func _exit_boat() -> void:
	var boat: TrenchBoat = null
	for ch in get_children():
		if ch is TrenchBoat and bool(ch.occupied):
			boat = ch
	if boat == null:
		return
	boat.exit()
	player_node.global_position = boat.global_position + Vector3(2.5, 0.5, 0)
	player_node.visible = true
	player_node.set_physics_process(true)
	player_node.driving = false
	if _world_manager != null:
		_world_manager.set_player(player_node)
	if not _vr_active:
		_drive_camera.current = false
		if _drive_hood_camera != null:
			_drive_hood_camera.current = false
		player_node._apply_camera_mode()

# ---------------------------------------------------------------- gangs / bosses / traffic / wildlife
func _spawn_bosses() -> void:
	# One named boss per gang, placed in their home district (not
	# random). Beating a boss flips turf + respect (see _on_boss_down).
	var homes := {"kings": Vector3(-20, 0, -5), "vipers": Vector3(140, 0, 0), "saints": Vector3(140, 0, -90)}
	for g in GameData.GANGS:
		var gid := String(g["id"])
		var boss := TrenchNPC.new()
		boss.set_script(NPCScript)
		add_child(boss)
		var home: Vector3 = homes.get(gid, Vector3(0, 0, 0))
		boss.setup("boss_" + gid, String(g["boss"]), "Boss", g["color"] as Color, true, false, home, home)
		boss.set_gang(gid)
		boss.set_boss()
		boss.boss_down.connect(_on_boss_down)
		npcs.append(boss)
		_bosses.append(boss)

func _on_boss_down(npc: TrenchNPC) -> void:
	# Beating a boss shifts territory + respect in a big way (and feeds
	# the Blue->Gold rank system). If a war is active for that district,
	# the war is won.
	var gid := String(npc.gang_id)
	var home_district: String = {"kings": "little_village", "vipers": "east_industrial", "saints": "downtown"}.get(gid, "")
	var my_gang := String(Game.active_char().get("gang", ""))
	if my_gang != "" and home_district != "":
		# The boss's home district flips to the player's gang.
		var turf: Dictionary = Game.world.get("turf", {})
		turf[home_district] = my_gang
		Game.world["turf"] = turf
		Game.bond(npc.npc_id, "respect", 15)
	Game.ledger_append("BOSS_BEATEN", {"character": Game.active, "boss": npc.npc_id, "gang": gid})
	Game.emit_signal("toast", "%s is down. The block talks about it." % npc.display_name)
	if not (Game.world.get("war", {}) as Dictionary).is_empty():
		Game.win_turf_war()

func _spawn_gang_members() -> void:
	# 2 members per gang, on their turf, gang colors/outfits.
	var spots := {"kings": [Vector3(-30, 0, 5), Vector3(-10, 0, -5)], "vipers": [Vector3(130, 0, 5), Vector3(150, 0, -5)], "saints": [Vector3(130, 0, -85), Vector3(150, 0, -95)]}
	for g in GameData.GANGS:
		var gid := String(g["id"])
		var i := 0
		for spot in spots.get(gid, []):
			var m := TrenchNPC.new()
			m.set_script(NPCScript)
			add_child(m)
			m.setup("gang_%s_%d" % [gid, i], "%s soldier" % String(g["name"]), "Gang", g["color"] as Color, false, false, spot, spot)
			m.set_gang(gid)
			npcs.append(m)
			i += 1

func _spawn_traffic() -> void:
	# 6 autopilot traffic cars on 26th St (lanes z = +/-2.2), hot,
	# wrapping at x = +/-95. Collision mask 1|8 so they collide with
	# the player car too (player cars get the same mask in
	# _build_car_mesh).
	for i in range(6):
		var tc := TrenchCar.new()
		tc.set_script(CarScript)
		tc.setup("traffic_%d" % i, "Traffic", 14.0, 8.0, 0.0, true, false)
		tc.autopilot = true
		tc.cruise_speed = 12.0
		tc.position = Vector3(randf_range(-90.0, 90.0), 0.3, 2.2 if i % 2 == 0 else -2.2)
		tc.rotation.y = 0.0 if i % 2 == 0 else PI
		add_child(tc)
		_build_car_mesh(tc, Color(randf(), randf(), randf()))
		tc.collision_mask = 1 | 8
		_traffic_cars.append(tc)
		cars.append(tc)

func _manage_traffic(_delta: float) -> void:
	# Wrap at the map edge + top up to 6. A carjacked traffic car
	# leaves the list (its autopilot is off and it is the player's).
	for tc in _traffic_cars:
		if not is_instance_valid(tc):
			continue
		if tc.global_position.x > 95.0:
			tc.global_position.x = -95.0
		elif tc.global_position.x < -95.0:
			tc.global_position.x = 95.0
		# A car at damage 100 explodes (one shared explosion system).
		if float(tc.damage) >= 100.0 and _effects != null:
			_effects.explode(tc.global_position, 8.0, 200.0, npcs, tc)
			tc.damage = 0.0
			tc.queue_free()
	_traffic_cars = _traffic_cars.filter(func(t): return is_instance_valid(t))
	if _traffic_cars.size() < 6 and _traffic_cars.size() + 1 <= 6:
		_spawn_traffic()

func _spawn_wildlife() -> void:
	# Pigeons (park / plaza / lakefront) + rats (industrial). Visual
	# only, no collision — they flee from the player within 6 m.
	var spots := [Vector3(-140, 0, 0), Vector3(140, 0, -90), Vector3(230, 0, 30), Vector3(0, 0, 5), Vector3(140, 0, 0), Vector3(160, 0, 10)]
	for i in range(6):
		var w := TrenchWildlife.new()
		add_child(w)
		w.setup("pigeon" if i < 4 else "rat", spots[i] if i < spots.size() else Vector3(0, 0, 0))

func _spawn_rival() -> void:
	# Rico, the named rival: spawns when rep >= 20 or heat >= 2, on a
	# cooldown. His escalation state lives in the ledger NPC memory.
	if Game.rival_stage() > 0:
		return
	var c := Game.active_char()
	if int(c["rep"]) < 20 and int(c["heat"]) < 2:
		return
	var rico := TrenchNPC.new()
	rico.set_script(NPCScript)
	add_child(rico)
	rico.setup("rico", "Rico", "Rival", Color(0.2, 0.8, 0.3), true, false, player_node.global_position + Vector3(15, 0, 0), player_node.global_position + Vector3(15, 0, 0))
	rico.set_gang("vipers")
	npcs.append(rico)
	_rival_cooldown = 120.0
	Game.emit_signal("toast", "Rico's on the block. He remembers what you did.")

func _spawn_dog() -> void:
	# The block's stray, at the park. Feed it to keep it; it follows
	# you and warns when cops or rivals are close.
	var dog := TrenchWildlife.new()
	add_child(dog)
	dog.setup("dog", Vector3(-140, 0, -5))

func _manage_enemies() -> void:
	# Rival gang NPCs hunt the player on rival turf when heat >= 2 or
	# a personal enemy's rel >= 50. The barbershop is neutral ground:
	# enemies do not chase while the player is inside it.
	if _in_interior and _current_business == "barbershop":
		return
	var c := Game.active_char()
	var my_gang := String(c.get("gang", ""))
	var enemies := 0
	for n in npcs:
		if is_instance_valid(n) and bool(n.is_enemy):
			enemies += 1
	if enemies >= 2:
		return
	var holder := Game.turf_holder(Game.current_district)
	if holder == "" or holder == my_gang:
		return
	if int(c["heat"]) < 2:
		return
	var e := TrenchNPC.new()
	e.set_script(NPCScript)
	add_child(e)
	e.setup("enemy_%d" % randi(), "Rival soldier", "Gang", GameData.gang_by_id(holder)["color"] as Color, false, false, player_node.global_position + Vector3(randf_range(-15.0, 15.0), 0, 6.5), player_node.global_position)
	e.set_gang(holder)
	npcs.append(e)

func _manage_war() -> void:
	# When a turf war starts, 3 rival NPCs spawn once. All down means
	# the war is won; the player jailed means it is lost.
	var war: Dictionary = Game.world.get("war", {})
	if war.is_empty():
		return
	var gid := String(war.get("gang", ""))
	if _war_npcs.is_empty():
		for i in range(3):
			var w := TrenchNPC.new()
			w.set_script(NPCScript)
			add_child(w)
			w.setup("war_%s_%d" % [gid, i], "War soldier", "Gang", GameData.gang_by_id(gid)["color"] as Color, false, false, player_node.global_position + Vector3(randf_range(-12.0, 12.0), 0, 6.5), player_node.global_position)
			w.set_gang(gid)
			npcs.append(w)
			_war_npcs.append(w)
	_war_npcs = _war_npcs.filter(func(n): return is_instance_valid(n) and String(n.state) != "dead")
	if _war_npcs.is_empty():
		Game.win_turf_war()
	if bool(Game.jail.get("in_jail", false)):
		Game.lose_turf_war()

# ---------------------------------------------------------------- real time / events
func _sync_real_time() -> void:
	# The real hour drives the sky (the locked-dusk LOOK stays as the
	# art direction for dusk hours); the real date drives the seasonal
	# layer + holiday events. Throttled to 1/s.
	var d := RealTimeScript.now()
	var hour := int(d.get("hour", 12))
	if _sky_controller != null:
		_sky_controller.time_of_day = float(hour) + float(d.get("minute", 0)) / 60.0
	# The seasonal layer: Christmas decorations visible in December.
	var season := RealTimeScript.season(d)
	var decor_visible := season == "winter" and int(d.get("month", 1)) == 12
	for n in get_tree().get_nodes_in_group("christmas_decor"):
		if n is Node3D:
			(n as Node3D).visible = decor_visible
	# The baby crib appears in the safehouse when the baby-on-the-block
	# flag is set (idea 11, batch 4).
	var baby := bool(Game.world.get("baby_on_block", false))
	for n in get_tree().get_nodes_in_group("baby_crib"):
		if n is Node3D:
			(n as Node3D).visible = baby
	# The real-date events (holidays, Sunday dinner, New Year's
	# resolution) fire once per real date.
	var fired := Game.check_real_date_events()
	for ev in fired:
		Game.emit_signal("toast", "Today: %s" % String(ev))
	# The light pool follows the nearest lamps at night.
	_update_light_pool()
	# The partner routine: the idle character is an NPC at home when
	# the player switches (the partner follows by default).
	_refresh_tags()

func _check_street_event() -> void:
	# Street-life events near the player (block parties, dice games,
	# mural painting, random encounters). Spawn/despawn near the player;
	# small rewards (cash, rep, clues) through the real systems.
	var d := RealTimeScript.now()
	var season := RealTimeScript.season(d)
	var is_weekend := RealTimeScript.is_weekend(d)
	var hour := int(d.get("hour", 12))
	var ev := TrenchStreetEvents.pick_event(Game.current_district, hour, season, is_weekend, false)
	if ev.is_empty():
		return
	var res := TrenchStreetEvents.apply_reward(String(ev["id"]))
	Game.emit_signal("toast", "%s — %s" % [String(ev.get("name", "Street event")), String(res.get("msg", ""))])

func _dj_line_tick() -> void:
	# Radio that talks about you: a DJ line triggered by ledger events
	# (missions, heat, crimes), read-only against committed state.
	var line := Game.dj_line()
	if line != "" and _music != null:
		_music.dj_line = line
		if hud_node != null and hud_node.has_method("show_dj_line"):
			hud_node.show_dj_line(line)

func _dog_warning_tick() -> void:
	# The stray dog warns when cops or the rival are close (15 m).
	if not bool(Game.world.get("dog", {}).get("following", false)):
		return
	for n in npcs:
		if not is_instance_valid(n):
			continue
		if player_node.global_position.distance_to(n.global_position) > 15.0:
			continue
		if bool(n.is_police):
			Game.emit_signal("toast", "The dog growls — cops close.")
			return
		if String(n.npc_id) == "rico":
			Game.emit_signal("toast", "The dog growls — Rico's close.")
			return

func _refresh_tags() -> void:
	# Mural tags: the tag quads in the expanded districts show when the
	# player has tagged that district (world["tags"]).
	var tags: Dictionary = Game.world.get("tags", {})
	for did in tags:
		for n in get_tree().get_nodes_in_group("mural_tag_" + String(did)):
			if n is Node3D:
				(n as Node3D).visible = true

func _apply_block_investment() -> void:
	# Invest in the block (idea 5, second batch): the neighborhood
	# visibly improves — trees/benches at the west park per level.
	# (The props are built once at world build; this is the hook main
	# calls after invest_block so the change is visible next load.)
	pass

# ---------------------------------------------------------------- phone calls
func _check_incoming_call() -> void:
	# Incoming calls from NPCs/mission contacts (Rosa, crew) with
	# answer/decline on the touch HUD. A call is a real game event.
	var call := PhoneSystem.check_incoming_call()
	if call.is_empty():
		return
	if hud_node != null and hud_node.has_method("show_incoming_call"):
		hud_node.show_incoming_call(String(call.get("from", "Unknown")), String(call.get("text", "")))
	else:
		Game.emit_signal("toast", "Call from %s: %s" % [String(call.get("from", "?")), String(call.get("text", ""))])

func _on_call_answer(from_id: String) -> void:
	var res := PhoneSystem.answer_call(from_id)
	Game.emit_signal("toast", String(res.get("msg", "")))

func _on_call_decline(from_id: String) -> void:
	PhoneSystem.decline_call(from_id)
	Game.emit_signal("toast", "Call declined.")

func _on_toast(_msg: String) -> void:
	pass  # HUD listens to the same signal directly.
