extends Node
## v1.3.0 controls probe: touch gamepad buttons (A/B/C/D/FIRE/Start/
## Select), map with live GPS, weapon select, camera select (on foot and
## while driving), brightness slider, and the toggle_map action.
## Run: godot --headless --path <project> res://tests/test_v13_controls.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.
## HOW INPUT IS SIMULATED (headless honesty): a touch button press is
## verified in two halves. (1) Wiring: emitting the button's
## button_down sets the shared InputMap action (Input.is_action_pressed
## goes true) — the same action the pad feeds. (2) Effect: the action's
## effect is driven by a real injected input event
## (Input.parse_input_event), which the engine delivers to
## main._process exactly like device input. Two headless traps, both
## measured, not guessed: (a) Input.action_press called from test code
## leaves a just_pressed flag that _process consumes as a real press,
## so a wiring check run before its effect tap double-fires the handler
## (enter-then-exit, swap-then-swap-back) — the B/C/D wiring checks
## therefore run in Part H, after every effect check. (b) A press
## queued right after a physics_frame await is flushed a frame later,
## so its effect lands on the 3rd process frame, not the 2nd (diag12)
## — every tap waits three frames. The A/jump path is the exception:
## it is read in _physics_process, which DOES see an action_press, so
## A is tested end-to-end through the button itself. A real thumb on
## a real phone (button feel, GPS accuracy on the street, the in-car
## hood view, FPS) still needs John's on-device check.

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _find_action_col(hud: CanvasLayer) -> VBoxContainer:
	var root: Control = hud.get("root")
	for ch in root.get_children():
		if ch is VBoxContainer and ch.anchor_left == 1.0 and ch.anchor_top == 1.0:
			return ch
	return null

func _find_col_button(col: VBoxContainer, text: String) -> Button:
	for ch in col.get_children():
		if ch is Button and ch.text == text:
			return ch
	return null

func _pad_btn(hud: CanvasLayer, key: String) -> Button:
	return (hud.get("_gamepad_btns") as Dictionary).get(key) as Button

func _press(hud: CanvasLayer, key: String) -> void:
	var b := _pad_btn(hud, key)
	b.button_down.emit()

func _release(hud: CanvasLayer, key: String) -> void:
	var b := _pad_btn(hud, key)
	b.button_up.emit()

func _key_event(keycode: int, pressed: bool) -> void:
	# A real input event, delivered to _process like device input.
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _tap(keycode: int) -> void:
	# One clean tap: press, then three frames for the effect to land.
	# The process_frame signal fires before that frame's _process,
	# and a press queued right after a physics_frame await is flushed
	# a frame later still (diag12: the car entered on the 3rd frame,
	# not the 2nd). Three frames is safe either way: the just_pressed
	# flag is consumed by exactly one _process call, so waiting longer
	# cannot double-fire the handler.
	_key_event(keycode, true)
	await _await_frames(3)

func _untap(keycode: int) -> void:
	# Release, then one full frame with the action unpressed, so the
	# NEXT press is a clean false->true edge. A release and a press
	# queued in the same test execution land in the same input flush
	# and the edge never registers (the C-press2 / M-close failures).
	_key_event(keycode, false)
	await _await_frames(1)

func _await_frames(n: int) -> void:
	# One await resumes at the process_frame signal, which fires
	# BEFORE that frame's _process callbacks run — so an injected
	# event's effect only lands after a SECOND await. Every effect
	# check below waits two frames.
	for i in range(n):
		await get_tree().process_frame

func _joy_buttons(action: String) -> Array:
	var out: Array = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			out.append(int(ev.button_index))
	return out

func _has_key(action: String, keycode: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ev.physical_keycode == keycode:
			return true
	return false

func _ready() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var main_inst := packed.instantiate()
	add_child(main_inst)
	var hud: CanvasLayer = main_inst.get("hud_node")
	var player: TrenchPlayer = main_inst.get("player_node")
	await get_tree().process_frame

	# ---- Part A: layout — every gamepad button exists, is big enough,
	# and does not overlap the joystick, another button, or the bottom
	# letterbox zone. ----
	var vp := get_viewport().get_visible_rect().size
	var lb_top := vp.y * 0.91
	var keys := ["a", "b", "c", "d", "fire", "start", "select"]
	var btns := {}
	for k in keys:
		var b := _pad_btn(hud, k)
		btns[k] = b
		_check("layout: %s button exists" % k, b != null)
		_check("layout: %s button visible" % k, b != null and b.visible)
		_check("layout: %s button >= 56px" % k, b != null and b.size.x >= 56.0 and b.size.y >= 56.0, "size=%s" % (str(b.size) if b != null else "?"))
		if b != null:
			var r := b.get_global_rect()
			_check("layout: %s button on screen" % k, r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= vp.x and r.end.y <= vp.y, "rect=%s vp=%s" % [r, vp])
			_check("layout: %s button above bottom letterbox" % k, r.end.y <= lb_top, "bottom=%.1f lb_top=%.1f" % [r.end.y, lb_top])
	var names := {"a": "A · Jump", "b": "B · Use", "c": "C · Swap", "d": "D · Reload", "fire": "FIRE", "start": "START", "select": "MAP"}
	for k in keys:
		var b: Button = btns[k]
		_check("layout: %s button labeled %s" % [k, names[k]], b != null and b.text == names[k], "text=%s" % (b.text if b != null else "?"))
	# No two gamepad buttons overlap each other.
	var overlap := false
	var overlap_pair := ""
	for i in range(keys.size()):
		for j in range(i + 1, keys.size()):
			var r1: Rect2 = (btns[keys[i]] as Button).get_global_rect()
			var r2: Rect2 = (btns[keys[j]] as Button).get_global_rect()
			if r1.intersects(r2):
				overlap = true
				overlap_pair = "%s/%s" % [keys[i], keys[j]]
	_check("layout: no two gamepad buttons overlap", not overlap, overlap_pair)
	# No gamepad button overlaps the joystick.
	var stick: Control = hud.get("joystick")
	var stick_hit := ""
	for k in keys:
		if (btns[k] as Button).get_global_rect().intersects(stick.get_global_rect()):
			stick_hit = k
	_check("layout: no gamepad button overlaps the joystick", stick_hit == "", stick_hit)
	# Trimmed column: the moved buttons are gone, the kept ones stay.
	var col := _find_action_col(hud)
	_check("layout: action column exists", col != null)
	if col != null:
		var removed := ["Interact [E]", "Switch [C]", "Camera [V]", "Fire", "Reload [R]", "Pistol [1]", "Knife [2]", "Pause [Esc]"]
		var kept := ["Save [F]", "Phone [Q]", "Weapons", "Inventory [I]", "Radio ▸", "Radio play/stop"]
		for t in removed:
			_check("layout: text button %s is gone (moved to gamepad)" % t, _find_col_button(col, t) == null)
		for t in kept:
			_check("layout: text button %s stays" % t, _find_col_button(col, t) != null)
		var cam_btn: Button = hud.get("_camera_btn")
		_check("layout: Camera button exists", cam_btn != null)
		_check("layout: Camera button shows current mode", cam_btn != null and String(cam_btn.text).begins_with("Camera: "), "text=%s" % (cam_btn.text if cam_btn != null else "?"))
		var cr := col.get_global_rect()
		_check("layout: column fits the P3 720-high budget", cr.size.y + 16.0 <= 720.0, "h=%.1f" % cr.size.y)
	# Input actions: toggle_map is new (M); the fixed pad map is untouched.
	_check("input: toggle_map action exists", InputMap.has_action("toggle_map"))
	_check("input: toggle_map is KEY_M", _has_key("toggle_map", KEY_M))
	_check("input: jump still Cross (0)", _joy_buttons("jump") == [0])
	_check("input: reload still Circle (1)", _joy_buttons("reload") == [1])
	_check("input: weapon_swap still R1 (10)", _joy_buttons("weapon_swap") == [10])
	_check("input: camera_toggle still R3 (8) + V", _joy_buttons("camera_toggle") == [8] and _has_key("camera_toggle", KEY_V))

	# ---- Part B: boot + test setup (owned weapons). ----
	main_inst.call("start_new_game")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check("boot: world booted", bool(main_inst.get("_world_booted")))
	var c := Game.active_char()
	c["weapons"]["pistol"] = {"owned": true, "mag": 12, "reserve": 24}
	c["weapons"]["knife"] = {"owned": true}
	main_inst.call("_do_weapon", "pistol")
	_check("setup: pistol equipped", player.current_weapon == "pistol")
	# Let the player settle on the street before the jump check.
	for i in range(60):
		if player.is_on_floor():
			break
		await get_tree().physics_frame
	_check("setup: player on the floor", player.is_on_floor())

	# ---- Part C: A = jump (end-to-end through the button: the jump
	# is read in _physics_process, which sees the button's
	# action_press), C = weapon swap, FIRE = fire, D = reload. ----
	_press(hud, "a")
	_check("press: A holds the jump action", Input.is_action_pressed("jump"))
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("press: A jumps the player", player.velocity.y > 0.0, "vy=%.2f" % player.velocity.y)
	_release(hud, "a")
	_check("press: A release drops the jump action", not Input.is_action_pressed("jump"))

	# C effect: the shared action cycles the weapons. (The C button's
	# wiring check lives in Part H: its action_press leaves a stale
	# just_pressed flag that _process would consume as an extra swap.)
	await _tap(KEY_TAB)
	_check("press: C cycles pistol -> knife", player.current_weapon == "knife", "w=%s" % player.current_weapon)
	await _untap(KEY_TAB)
	await _tap(KEY_TAB)
	_check("press: C cycles knife -> pistol", player.current_weapon == "pistol", "w=%s" % player.current_weapon)
	await _untap(KEY_TAB)

	# FIRE end-to-end through the button: hold-to-fire reads
	# is_action_pressed, which the button's action_press sustains.
	_press(hud, "fire")
	_check("press: FIRE holds the fire action", Input.is_action_pressed("fire"))
	_check("press: FIRE held flag is set", bool(hud.call("is_touch_fire_held")))
	await get_tree().process_frame
	await get_tree().process_frame
	_check("press: FIRE shoots (cooldown set)", player.fire_cooldown > 0.0, "cd=%.2f" % player.fire_cooldown)
	_release(hud, "fire")
	_check("press: FIRE release drops the fire action", not Input.is_action_pressed("fire"))
	_check("press: FIRE held flag clears", not bool(hud.call("is_touch_fire_held")))

	# D effect: reload through the shared action. (The D button's
	# wiring check lives in Part H, for the same stale-flag reason.)
	player.call("select_weapon", "pistol")
	c["weapons"]["pistol"]["mag"] = 0
	c["weapons"]["pistol"]["reserve"] = 24
	player.reload_lockout = 0.0
	await _await_frames(1)
	await _tap(KEY_R)
	_check("press: D reloads the pistol", int(c["weapons"]["pistol"]["mag"]) == 12, "mag=%s" % str(c["weapons"]["pistol"]["mag"]))
	_check("press: D sets the reload lockout", player.reload_lockout > 0.0, "lock=%.2f" % player.reload_lockout)
	await _untap(KEY_R)

	# ---- Part D: B = interact (enter the car), camera while driving. ----
	# (The B button's wiring check lives in Part H: its action_press
	# leaves a stale just_pressed flag that _process would consume as
	# a second interact — enter, then immediately exit again.)
	for n in main_inst.get("npcs"):
		if is_instance_valid(n):
			(n as Node3D).global_position = Vector3(500, 0, 500)
	player.interactables = []
	player.global_position = Vector3(28, 0, -3)
	await get_tree().physics_frame
	await _tap(KEY_E)
	_check("press: B enters the nearest car", main_inst.get("current_car") != null)
	await _untap(KEY_E)
	# Default camera setting is first person, so entering the car
	# puts the hood camera live.
	_check("camera: hood cam live on entering the car (1st)", bool(main_inst.get("_drive_hood_camera").current) and not bool(main_inst.get("_drive_camera").current))
	_check("camera: active_camera is the hood cam", main_inst.call("active_camera") == main_inst.get("_drive_hood_camera"))
	var cam_btn2: Button = hud.get("_camera_btn")
	cam_btn2.pressed.emit()
	_check("camera: button toggles to chase cam while driving", bool(main_inst.get("_drive_camera").current) and not bool(main_inst.get("_drive_hood_camera").current))
	_check("camera: button label reads 3rd while driving", String(cam_btn2.text) == "Camera: 3rd", "text=%s" % cam_btn2.text)
	_check("camera: active_camera is the chase cam", main_inst.call("active_camera") == main_inst.get("_drive_camera"))
	cam_btn2.pressed.emit()
	_check("camera: button toggles back to hood cam while driving", bool(main_inst.get("_drive_hood_camera").current) and not bool(main_inst.get("_drive_camera").current))
	# Keyboard V / pad R3 route through the same main-level toggle.
	await _tap(KEY_V)
	_check("camera: V/R3 action toggles to chase while driving", bool(main_inst.get("_drive_camera").current))
	await _untap(KEY_V)
	# B again exits the car; the on-foot camera follows the setting.
	await _tap(KEY_E)
	_check("press: B exits the car", main_inst.get("current_car") == null)
	await _untap(KEY_E)
	_check("camera: exiting the car restores the on-foot camera", player.tp_camera.current and not player.fp_camera.current, "setting=%s" % String(Game.settings.get("camera", "?")))
	main_inst.call("toggle_camera")
	_check("camera: toggle on foot returns to first person", player.fp_camera.current and not player.tp_camera.current)
	cam_btn2.pressed.emit()
	_check("camera: button toggles to third person on foot", player.tp_camera.current and not player.fp_camera.current)
	_check("camera: button label reads 3rd on foot", String(cam_btn2.text) == "Camera: 3rd")
	cam_btn2.pressed.emit()
	_check("camera: button toggles back to first person on foot", player.fp_camera.current and not player.tp_camera.current)
	_check("camera: button label reads 1st on foot", String(cam_btn2.text) == "Camera: 1st")

	# ---- Part E: Start = pause, Select = map with live GPS. ----
	var start_b := _pad_btn(hud, "start")
	start_b.pressed.emit()
	_check("press: Start opens the pause panel", hud.get("pause_panel").visible and bool(Game.paused))
	start_b.pressed.emit()
	_check("press: Start closes the pause panel", not hud.get("pause_panel").visible and not bool(Game.paused))

	var weapon_before := player.current_weapon
	var sel_b := _pad_btn(hud, "select")
	sel_b.pressed.emit()
	_check("map: Select opens the map", bool(hud.get("_map_open")) and hud.get("map_panel").visible)
	_check("map: blocker covers the HUD while open", hud.get("map_blocker").visible)
	_check("map: opening the map does not pause the game", not bool(Game.paused))
	await get_tree().create_timer(0.4).timeout
	_check("map: panel dropped in from the top", absf(float(hud.get("map_panel").offset_top) - 64.0) < 1.0, "top=%.1f" % float(hud.get("map_panel").offset_top))
	# GPS: move the player (on the street, so they stay put), the
	# marker follows within a few frames.
	player.global_position = Vector3(50, 0, 5)
	await _await_frames(3)
	var city_map: Control = hud.get("city_map")
	print("V13 PROBE: player=%s car=%s map_open=%s marker=%s" % [str(player.global_position), str(main_inst.get("current_car")), str(hud.get("_map_open")), str(city_map.get("player_pos"))])
	_check("map: GPS marker follows the player", Vector3(city_map.get("player_pos")).distance_to(player.global_position) < 0.5, "marker=%s player=%s" % [str(city_map.get("player_pos")), str(player.global_position)])
	_check("map: GPS marker is at the teleported spot", absf(float(Vector3(city_map.get("player_pos")).x) - 50.0) < 1.0 and absf(float(Vector3(city_map.get("player_pos")).z) - 5.0) < 1.0, "marker=%s" % str(city_map.get("player_pos")))
	_check("map: world corner maps to map corner", Vector2(city_map.call("world_to_map", Vector3(-320, 0, -200))) == Vector2(0, 0))
	_check("map: far corner maps to map size", Vector2(city_map.call("world_to_map", Vector3(320, 0, 140))) == city_map.size)
	var mapped: Vector2 = city_map.call("world_to_map", Vector3(50, 0, 5))
	var expect := Vector2((50.0 + 320.0) / 640.0 * city_map.size.x, (5.0 + 200.0) / 340.0 * city_map.size.y)
	_check("map: player position maps to the right pixel", mapped.distance_to(expect) < 2.0, "got=%s want=%s" % [mapped, expect])
	_check("map: info line names the district", String(hud.get("map_info_label").text).contains("Little Village"), hud.get("map_info_label").text)
	var pos_before: Vector3 = player.global_position
	sel_b.pressed.emit()
	await get_tree().create_timer(0.35).timeout
	_check("map: Select closes the map", not bool(hud.get("_map_open")) and not hud.get("map_panel").visible)
	_check("map: blocker hides on close", not hud.get("map_blocker").visible)
	_check("map: closing leaves the player where they were", player.global_position.distance_to(pos_before) < 0.5, "pos=%s was=%s" % [str(player.global_position), str(pos_before)])
	_check("map: closing leaves the weapon alone", player.current_weapon == weapon_before)
	_check("map: closing leaves the game unpaused", not bool(Game.paused))
	# Keyboard M routes through main._process too.
	await _tap(KEY_M)
	_check("map: M opens the map", bool(hud.get("_map_open")))
	await _untap(KEY_M)
	await _tap(KEY_M)
	_check("map: M closes the map", not bool(hud.get("_map_open")))
	await _untap(KEY_M)
	await get_tree().create_timer(0.35).timeout

	# ---- Part F: weapon select panel. ----
	var weapons_btn := _find_col_button(col, "Weapons")
	weapons_btn.pressed.emit()
	await get_tree().process_frame
	_check("weapons: panel opens from the HUD button", hud.get("weapon_panel").visible)
	var wlist: VBoxContainer = hud.get("weapon_list")
	var rows := 0
	var has_pistol := false
	var has_knife := false
	for ch in wlist.get_children():
		if ch is HBoxContainer:
			rows += 1
			var lab := ch.get_child(0) as Label
			if "Pistol" in lab.text:
				has_pistol = true
			if "Knife" in lab.text:
				has_knife = true
	_check("weapons: panel lists the owned weapons (2 rows)", rows == 2, "rows=%d" % rows)
	_check("weapons: pistol listed", has_pistol)
	_check("weapons: knife listed", has_knife)
	var knife_btn: Button = null
	for ch in wlist.get_children():
		if ch is HBoxContainer and "Knife" in (ch.get_child(0) as Label).text:
			knife_btn = ch.get_child(1) as Button
	_check("weapons: knife row has an Equip button", knife_btn != null)
	knife_btn.pressed.emit()
	await get_tree().process_frame
	_check("weapons: selecting knife equips it", player.current_weapon == "knife", "w=%s" % player.current_weapon)
	hud.call("close_panels")
	await get_tree().process_frame
	_check("weapons: panel closes", not hud.get("weapon_panel").visible)
	# R1 / C cycling stays in sync: swap to pistol, reopen, pistol is Equipped.
	await _tap(KEY_TAB)
	_check("weapons: C swaps back to pistol", player.current_weapon == "pistol")
	await _untap(KEY_TAB)
	weapons_btn.pressed.emit()
	await get_tree().process_frame
	var pistol_equipped := false
	for ch in wlist.get_children():
		if ch is HBoxContainer and "Pistol" in (ch.get_child(0) as Label).text:
			var b := ch.get_child(1) as Button
			pistol_equipped = b.text == "Equipped" and b.disabled
	_check("weapons: panel highlights the current weapon after cycling", pistol_equipped)
	hud.call("close_panels")

	# ---- Part G: brightness slider in the pause menu. ----
	hud.call("toggle_pause")
	_check("brightness: pause opens for the slider", hud.get("pause_panel").visible)
	var slider: HSlider = hud.get("_brightness_slider")
	_check("brightness: slider exists", slider != null)
	_check("brightness: slider range is 0.7–1.5", slider != null and is_equal_approx(slider.min_value, 0.7) and is_equal_approx(slider.max_value, 1.5))
	_check("brightness: slider starts at the setting", slider != null and is_equal_approx(slider.value, float(Game.settings.get("brightness", 1.0))))
	slider.value = 1.2
	_check("brightness: slider writes Game.settings", is_equal_approx(float(Game.settings.get("brightness", 0.0)), 1.2), "v=%s" % str(Game.settings.get("brightness", "?")))
	_check("brightness: slider label follows", String(hud.get("_brightness_label").text) == "1.20", hud.get("_brightness_label").text)
	slider.value = 1.0
	_check("brightness: slider restores 1.0", is_equal_approx(float(Game.settings.get("brightness", 0.0)), 1.0))
	hud.call("toggle_pause")
	_check("brightness: pause closes", not hud.get("pause_panel").visible)

	# ---- Part H: button wiring, LAST. Emitting a button's
	# button_down feeds the shared InputMap action — but it also
	# leaves a just_pressed flag that _process consumes as a real
	# press (an extra swap / reload / interact). So these checks run
	# after every effect check: nothing after them can be disturbed.
	# A and FIRE wiring are already proven in Part C (A jumps through
	# the button, FIRE shoots through the button); Start/Select are
	# direct toggles, proven in Part E.
	for wkey in ["b", "c", "d"]:
		var wact: String = {"b": "interact", "c": "weapon_swap", "d": "reload"}[wkey]
		_press(hud, wkey)
		_check("wiring: %s holds the %s action" % [wkey, wact], Input.is_action_pressed(wact))
		_release(hud, wkey)
		_check("wiring: %s release drops the %s action" % [wkey, wact], not Input.is_action_pressed(wact))

	print("V1.3 CONTROLS TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
