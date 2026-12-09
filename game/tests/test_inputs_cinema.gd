extends Node
## v1.2.0 regression probe: PlayStation controller input map, gamepad menu
## focus, touch joystick, and the cinema presentation overlay.
## Run: godot --headless --path <project> res://tests/test_inputs_cinema.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.
## HONEST LIMIT: no physical DualShock 4 / DualSense and no phone exist in
## this VM, so this verifies the input MAP, the focus mechanism, and the
## touch handler — not a live Bluetooth pairing or a live playtest. The
## pad-family detection (Sony/DualShock/DualSense names) and the PS button
## labels are verified by the same map the runtime safety net builds.

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _has_joypad(action: String) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			return true
	return false

func _joy_buttons(action: String) -> Array:
	var out: Array = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			out.append(int(ev.button_index))
	return out

func _joy_axes(action: String) -> Array:
	var out: Array = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			out.append(int(ev.axis))
	return out

func _no_button_anywhere(btn: int) -> bool:
	for a in InputMap.get_actions():
		if _joy_buttons(String(a)).has(btn):
			return false
	return true

func _find_button(panel: PanelContainer, text: String) -> Button:
	if panel == null:
		return null
	for ch in panel.get_node("VBox").get_children():
		if ch is Button and ch.text == text:
			return ch
	return null

func _ready() -> void:
	# ---- Part A: the input map (project.godot values, pre-boot). ----
	# Godot 4 button numbers, proven against the engine's own
	# JOY_BUTTON_* constants (d-pad 11-14, LB/RB 9/10, Back 4,
	# Start 6, L3/R3 7/8; triggers are axes 4/5 only). The old map
	# carried Godot 3 numbers and every pad button was mis-mapped.
	_check("enum: d-pad is 11-14 in Godot 4", JOY_BUTTON_DPAD_UP == 11 and JOY_BUTTON_DPAD_DOWN == 12 and JOY_BUTTON_DPAD_LEFT == 13 and JOY_BUTTON_DPAD_RIGHT == 14)
	_check("enum: shoulders are 9/10, Back 4, Start 6, sticks 7/8", JOY_BUTTON_LEFT_SHOULDER == 9 and JOY_BUTTON_RIGHT_SHOULDER == 10 and JOY_BUTTON_BACK == 4 and JOY_BUTTON_START == 6 and JOY_BUTTON_LEFT_STICK == 7 and JOY_BUTTON_RIGHT_STICK == 8)
	var pad_actions := ["move_left", "move_right", "move_up", "move_down",
		"interact", "jump", "sprint", "crouch", "switch_character", "phone",
		"camera_toggle", "pause_game", "weapon_swap", "reload", "fire",
		"handbrake", "aim"]
	for a in pad_actions:
		_check("pad: %s has a joypad event" % a, _has_joypad(a))
	# Exact Godot 4 bindings (PS labels in brackets).
	_check("pad: d-pad up is 11", _joy_buttons("move_up") == [11])
	_check("pad: d-pad down is 12", _joy_buttons("move_down") == [12])
	_check("pad: d-pad left is 13", _joy_buttons("move_left") == [13])
	_check("pad: d-pad right is 14", _joy_buttons("move_right") == [14])
	_check("pad: crouch is L1 (button 9)", _joy_buttons("crouch") == [9])
	_check("pad: reload is Circle (button 1) only", _joy_buttons("reload") == [1])
	_check("pad: switch keeps Triangle (button 3)", _joy_buttons("switch_character") == [3])
	_check("pad: phone is Share (button 4)", _joy_buttons("phone") == [4])
	_check("pad: pause is Options (button 6)", _joy_buttons("pause_game") == [6])
	_check("pad: sprint is L3 (button 7)", _joy_buttons("sprint") == [7])
	_check("pad: camera is R3 (button 8)", _joy_buttons("camera_toggle") == [8])
	_check("pad: weapon swap is R1 (button 10)", _joy_buttons("weapon_swap") == [10])
	# Triggers are axes, not buttons, in Godot 4 — fire/aim must have
	# NO joypad button (the old 7/6 were L3-click/Start) and the right axis.
	_check("pad: fire has no joypad button (RT is axis 5)", _joy_buttons("fire").is_empty())
	_check("pad: fire is trigger axis 5", _joy_axes("fire") == [5])
	_check("pad: aim has no joypad button (LT is axis 4)", _joy_buttons("aim").is_empty())
	_check("pad: aim is trigger axis 4", _joy_axes("aim") == [4])
	_check("pad: no action uses MISC1 (button 15)", _no_button_anywhere(15))
	# By design, no free standard pad button exists for these: they are
	# reached from the pause menu (Save, Inventory) or stay keyboard
	# (Pistol/Knife — R1 cycles weapons on pad). Guard that nobody
	# silently double-binds them onto a button another action owns.
	_check("pad: save_game has no joypad event (pause menu path)", not _has_joypad("save_game"))
	_check("pad: inventory has no joypad event (pause menu path)", not _has_joypad("inventory"))
	_check("pad: weapon_1 has no joypad event (R1 cycles)", not _has_joypad("weapon_1"))
	_check("pad: weapon_2 has no joypad event (R1 cycles)", not _has_joypad("weapon_2"))
	# Built-in ui_* actions are what move focus and press a focused
	# button on a pad (Cross = ui_accept, d-pad/stick = ui_*). They are
	# checked AFTER boot: the runtime safety net in main.gd adds the pad
	# buttons to ui_accept/ui_cancel, which ship keyboard-only.
	_check("pad: ui_up has a joypad event", _has_joypad("ui_up"))
	_check("pad: ui_down has a joypad event", _has_joypad("ui_down"))
	_check("pad: ui_left has a joypad event", _has_joypad("ui_left"))
	_check("pad: ui_right has a joypad event", _has_joypad("ui_right"))

	# ---- Part B: the real main scene (menu, cinema, touch, pause). ----
	var packed := load("res://main.tscn") as PackedScene
	var main_inst := packed.instantiate()
	add_child(main_inst)
	var hud: CanvasLayer = main_inst.get("hud_node")
	var hud_script := load("res://scripts/hud.gd")
	# The runtime safety net in main.gd must not duplicate bindings, and
	# it supplies the ui_accept/ui_cancel pad buttons (Cross/Circle).
	_check("runtime: crouch still exactly one L1 after boot", _joy_buttons("crouch") == [9])
	_check("runtime: reload still Circle only after boot", _joy_buttons("reload") == [1])
	_check("runtime: ui_accept gains Cross (button 0)", _joy_buttons("ui_accept") == [0])
	_check("runtime: ui_cancel gains Circle (button 1)", _joy_buttons("ui_cancel") == [1])
	_check("runtime: ui_up still d-pad up (11)", _joy_buttons("ui_up").has(11))
	# The on-screen prompts name the right PS buttons for the new map.
	_check("labels: PS crouch is L1", hud_script.pad_button_label("playstation", "crouch") == "L1")
	_check("labels: PS reload is Circle", hud_script.pad_button_label("playstation", "reload") == "Circle")
	_check("labels: PS fire is R2", hud_script.pad_button_label("playstation", "fire") == "R2")
	_check("labels: PS aim is L2", hud_script.pad_button_label("playstation", "aim") == "L2")
	_check("labels: PS swap is R1", hud_script.pad_button_label("playstation", "swap") == "R1")
	_check("labels: PS phone is Share", hud_script.pad_button_label("playstation", "phone") == "Share")
	_check("labels: PS pause is Options", hud_script.pad_button_label("playstation", "pause") == "Options")
	_check("labels: PS sprint is L3", hud_script.pad_button_label("playstation", "sprint") == "L3")
	_check("labels: PS camera is R3", hud_script.pad_button_label("playstation", "camera") == "R3")

	# Cinema overlay: exists, on by default, never eats input.
	_check("cinema: vignette node exists", hud.get("_cinema_vignette") != null)
	_check("cinema: grain node exists", hud.get("_cinema_grain") != null)
	_check("cinema: top bar exists", hud.get("_cinema_top") != null)
	_check("cinema: bottom bar exists", hud.get("_cinema_bottom") != null)
	_check("cinema: on by default", Game.cinema_enabled())
	var vig: Control = hud.get("_cinema_vignette")
	var grain: Control = hud.get("_cinema_grain")
	var top: Control = hud.get("_cinema_top")
	var bot: Control = hud.get("_cinema_bottom")
	_check("cinema: vignette visible by default", vig.visible)
	_check("cinema: grain visible by default", grain.visible)
	_check("cinema: letterbox visible by default", top.visible and bot.visible)
	_check("cinema: letterbox bars have height", top.size.y > 0.0 and bot.size.y > 0.0)
	_check("cinema: letterbox bars equal height", top.size.y == bot.size.y)
	_check("cinema: vignette ignores mouse", vig.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_check("cinema: grain ignores mouse", grain.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_check("cinema: top bar ignores mouse", top.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_check("cinema: bottom bar ignores mouse", bot.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_check("cinema: grain shader loaded", grain.material != null and grain.material.shader != null)

	# Start-menu buttons are gamepad-focusable, and one grabs focus.
	var cont_btn: Button = hud.get("_start_continue_btn")
	var new_btn: Button = hud.get("_start_new_btn")
	_check("focus: Continue is focusable", cont_btn != null and cont_btn.focus_mode == Control.FOCUS_ALL)
	_check("focus: New game is focusable", new_btn != null and new_btn.focus_mode == Control.FOCUS_ALL)
	_check("focus: Cinema toggle exists on start menu", hud.get("_cinema_start_btn") != null)
	_check("focus: Cinema toggle is focusable", hud.get("_cinema_start_btn") != null and hud.get("_cinema_start_btn").focus_mode == Control.FOCUS_ALL)
	var vb: VBoxContainer = hud.get("start_panel").get_node("VBox")
	var all_mode_focusable := true
	for ch in vb.get_children():
		if ch is Button and ch.focus_mode != Control.FOCUS_ALL:
			all_mode_focusable = false
	_check("focus: every start-menu button is focusable", all_mode_focusable)
	await get_tree().process_frame
	var focused := get_viewport().gui_get_focus_owner()
	_check("focus: a start-menu button holds focus", focused is Button and (focused == cont_btn or focused == new_btn))
	# Cinema toggle round-trips the setting and both toggle buttons.
	Game.set_cinema(false)
	hud.set_cinema_enabled(false)
	_check("cinema: off hides vignette+grain+letterbox", not vig.visible and not grain.visible and not top.visible and not bot.visible)
	_check("cinema: start toggle reads OFF", String(hud.get("_cinema_start_btn").text) == "Cinema: OFF")
	Game.set_cinema(true)
	hud.set_cinema_enabled(true)
	_check("cinema: on restores vignette+grain+letterbox", vig.visible and grain.visible and top.visible and bot.visible)
	_check("cinema: start toggle reads ON", String(hud.get("_cinema_start_btn").text) == "Cinema: ON")

	# Boot the game first: v1.2.3 removed the start poster (start_bg)
	# and scrim entirely — no picture anywhere on the start screen.
	# The touch check runs after boot, when the menu is gone.
	main_inst.call("start_new_game")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check("boot: world booted", bool(main_inst.get("_world_booted")))
	_check("boot: start poster removed (v1.2.3)", hud.get("start_bg") == null)
	_check("boot: start scrim removed (v1.2.3)", hud.get("start_scrim") == null)

	# Touch joystick: press, drag right, release — through the overlay.
	# HONEST LIMIT: in headless runs the viewport never delivers
	# injected input to _gui_input at all — not even push_input, and
	# gui_get_hovered_control() stays null. Routing from the OS to the
	# stick is therefore NOT verifiable in this VM; it is proven by the
	# on-device playtests (v1.0/v1.1 touch drove the game on the A17).
	# What IS verifiable here, and what this checks: the stick's handler
	# logic for real touch and mouse events, and that nothing in the new
	# overlay can sit on top of the stick — every cinema node is
	# MOUSE_FILTER_IGNORE (checked above) and the start poster was
	# removed entirely in v1.2.3 (checked above), so the stick stays
	# reachable.
	var stick: Control = hud.get("joystick")
	_check("touch: joystick exists", stick != null)
	_check("touch: joystick takes input (STOP)", stick != null and stick.mouse_filter == Control.MOUSE_FILTER_STOP)
	_check("touch: joystick visible after boot", stick != null and stick.visible)
	var center: Vector2 = stick.get_global_rect().get_center()
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = true
	touch.position = center
	stick._gui_input(touch)
	_check("touch: screen-touch press activates joystick", bool(stick.get("active")))
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = center + Vector2(60, 0)
	drag.relative = Vector2(60, 0)
	stick._gui_input(drag)
	_check("touch: screen-drag right moves the stick", Vector2(stick.get("value")).x > 0.0)
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = center + Vector2(60, 0)
	stick._gui_input(release)
	_check("touch: screen-touch release deactivates joystick", not bool(stick.get("active")))
	_check("touch: screen-touch release zeroes the stick", Vector2(stick.get("value")) == Vector2.ZERO)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = center
	stick._gui_input(mb)
	_check("touch: mouse press activates joystick (same handler)", bool(stick.get("active")))
	var mm := InputEventMouseMotion.new()
	mm.position = center + Vector2(-60, 0)
	mm.relative = Vector2(-60, 0)
	stick._gui_input(mm)
	_check("touch: mouse drag left moves the stick", Vector2(stick.get("value")).x < 0.0)

	# Pause menu: focusable buttons, gamepad paths to Inventory and
	# Save, focus grabs on open.
	hud.toggle_pause()
	_check("pause: panel opens", hud.get("pause_panel").visible)
	await get_tree().process_frame
	_check("pause: Resume holds focus", hud.get("_pause_resume_btn") != null and hud.get("_pause_resume_btn").has_focus())
	var pause_vb: VBoxContainer = hud.get("pause_panel").get_node("VBox")
	var pause_all_focusable := true
	for ch in pause_vb.get_children():
		if ch is Button and ch.focus_mode != Control.FOCUS_ALL:
			pause_all_focusable = false
	_check("pause: every pause button is focusable", pause_all_focusable)
	var inv_btn := _find_button(hud.get("pause_panel"), "Inventory")
	_check("pause: Inventory button exists (gamepad path)", inv_btn != null)
	_check("pause: Inventory button is focusable", inv_btn != null and inv_btn.focus_mode == Control.FOCUS_ALL)
	var save_btn := _find_button(hud.get("pause_panel"), "Save game")
	_check("pause: Save button exists (gamepad path)", save_btn != null)
	var cinema_btn := _find_button(hud.get("pause_panel"), "Cinema: ON")
	_check("pause: Cinema toggle exists", cinema_btn != null)
	if inv_btn != null:
		inv_btn.pressed.emit()
	_check("inventory: opens from pause menu", hud.get("inventory_panel").visible)
	await get_tree().process_frame
	_check("inventory: Close holds focus", hud.get("_inventory_close_btn") != null and hud.get("_inventory_close_btn").has_focus())
	hud.close_panels()
	_check("inventory: closes", not hud.get("inventory_panel").visible)

	# ---- v1.2.1 controls tuning ----
	# InputMap dead zones: 0.2 on sticks and triggers, project.godot
	# and the runtime safety net agree — a resting pad never drifts.
	_check("controls: move deadzone is 0.2", is_equal_approx(InputMap.action_get_deadzone("move_left"), 0.2))
	_check("controls: fire deadzone is 0.2", is_equal_approx(InputMap.action_get_deadzone("fire"), 0.2))
	_check("controls: aim deadzone is 0.2", is_equal_approx(InputMap.action_get_deadzone("aim"), 0.2))
	# Right-stick look: one dead zone + sensitivity, in consts both
	# the on-foot and the driving look read.
	_check("controls: look deadzone const is 0.2", is_equal_approx(TrenchPlayer.PAD_LOOK_DEADZONE, 0.2))
	_check("controls: look sensitivity const is 2.6", is_equal_approx(TrenchPlayer.PAD_LOOK_SENSITIVITY, 2.6))
	# Touch stick: bigger hit area (240 px, was 220) and a real
	# dead zone — a 6 px nudge stays at zero, a 60 px drag moves.
	# NOTE: _gui_input takes LOCAL coordinates (the stick's own
	# space), so the nudge is measured from size*0.5, not the
	# global rect center the earlier touch checks use.
	_check("controls: touch stick is 240 px", stick != null and stick.custom_minimum_size == Vector2(240, 240))
	var local_center: Vector2 = stick.size * 0.5
	var touch2 := InputEventScreenTouch.new()
	touch2.index = 0
	touch2.pressed = true
	touch2.position = local_center
	stick._gui_input(touch2)
	var nudge := InputEventScreenDrag.new()
	nudge.index = 0
	nudge.position = local_center + Vector2(6, 0)
	nudge.relative = Vector2(6, 0)
	stick._gui_input(nudge)
	_check("controls: 6 px nudge stays in the dead zone", Vector2(stick.get("value")) == Vector2.ZERO)
	var release2 := InputEventScreenTouch.new()
	release2.index = 0
	release2.pressed = false
	release2.position = local_center + Vector2(6, 0)
	stick._gui_input(release2)
	# PS button prompts on the start menu: the hints follow the pad.
	hud.call("_refresh_start_help", "playstation")
	var help_lab: Label = hud.get("_start_help_label")
	_check("controls: PS help line shows Cross", help_lab != null and String(help_lab.text).contains("Cross"))
	_check("controls: PS help line shows R2 fire", help_lab != null and String(help_lab.text).contains("R2 fire"))
	hud.call("_refresh_start_help", "none")
	_check("controls: no-pad help line shows keyboard", help_lab != null and String(help_lab.text).contains("WASD"))

	# ---- v1.2.1 UE5-look (GL Compatibility only — no Lumen, no
	# Nanite, no depth of field, no SSR; none of that is claimed) ----
	var asphalt_mat := Textures.wet_asphalt_mat()
	_check("ue5: wet asphalt roughness is 0.18", is_equal_approx(asphalt_mat.roughness, 0.18))
	_check("ue5: wet asphalt clearcoat is 0.55", is_equal_approx(asphalt_mat.clearcoat, 0.55))
	var paint_mat := Textures.car_paint_mat(Color(0.8, 0.1, 0.1))
	_check("ue5: car paint metallic is 0.85", is_equal_approx(paint_mat.metallic, 0.85))
	_check("ue5: car paint roughness is 0.15", is_equal_approx(paint_mat.roughness, 0.15))
	_check("ue5: glass roughness is 0.05", is_equal_approx(Textures.glass_mat().roughness, 0.05))
	_check("ue5: metal roughness is 0.25", is_equal_approx(Textures.metal_mat().roughness, 0.25))
	_check("ue5: factory asphalt matches live asphalt", is_equal_approx(GtaMaterialFactory.create_wet_asphalt_material().roughness, 0.18))
	_check("ue5: anisotropic filtering is 8x", int(ProjectSettings.get_setting("rendering/textures/default_filters/anisotropic_filtering_level")) == 8)
	# MSAA 3D is OFF (0) on purpose — v1.2.2. v1.2.1 turned it on for
	# the first time and the A17 build stopped opening: Godot 4.3's
	# Compatibility backend final blit breaks with MSAA on Android
	# (upstream #106253; the PR #106267 fix is not in 4.3-stable).
	# msaa_2d stays 1 — it was live in v1.2.0 and the game opened.
	_check("ue5: MSAA 3D stays OFF for the A17 (v1.2.2)", int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) == 0)
	_check("ue5: MSAA 2D stays 1x for the A17", int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_2d")) == 1)
	var we: WorldEnvironment = main_inst.get_node("WorldEnvironment")
	var scene_env := we.environment
	_check("ue5: tonemap is ACES", scene_env.tonemap_mode == Environment.TONE_MAPPER_ACES)
	# v1.4.0 cinema push: the grade is 1.06 contrast / 1.12 saturation
	# now (was 1.12 / 1.10 in v1.3.0) — set for real by the graphics
	# controllers.
	_check("ue5: filmic contrast is 1.06", is_equal_approx(scene_env.adjustment_contrast, 1.06))
	_check("ue5: filmic saturation is 1.12", is_equal_approx(scene_env.adjustment_saturation, 1.12))
	# Mobile adapter, forced headless: the A17 branch keeps the
	# desktop-only passes OFF and the filmic bloom ON.
	var adapter := GtaMobileGraphicsAdapter.new()
	var tmp_we := WorldEnvironment.new()
	tmp_we.environment = Environment.new()
	var tmp_sun := DirectionalLight3D.new()
	adapter.environment_node = tmp_we
	adapter.sun_light = tmp_sun
	adapter.force_mobile = true
	add_child(adapter)
	_check("ue5: mobile adapter disables SSAO", not tmp_we.environment.ssao_enabled)
	_check("ue5: mobile adapter disables SSR", not tmp_we.environment.ssr_enabled)
	_check("ue5: mobile adapter disables volumetric fog", not tmp_we.environment.volumetric_fog_enabled)
	# v1.4.0 cinema push: mobile glow is 0.38 now (was 0.32).
	_check("ue5: mobile glow is 0.38", is_equal_approx(tmp_we.environment.glow_intensity, 0.38))
	_check("ue5: mobile shadows stay 2-split", tmp_sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	adapter.queue_free()
	tmp_we.queue_free()
	tmp_sun.queue_free()
	# Sky controller: lifted ambient floor, still COLOR ambient.
	_check("ue5: ambient night floor is 0.85", is_equal_approx(GtaSkyController.AMBIENT_ENERGY_NIGHT, 0.85))
	_check("ue5: ambient day is 0.9", is_equal_approx(GtaSkyController.AMBIENT_ENERGY_DAY, 0.9))
	# Cinema post chain: stronger corner falloff, slightly more grain.
	# v1.4.0 cinema push: falloff is 0.62 now (was 0.55).
	_check("ue5: vignette corner falloff is 0.62", is_equal_approx(vig.texture.gradient.colors[2].a, 0.62))
	_check("ue5: grain strength is 0.05", is_equal_approx(float(grain.material.get_shader_parameter("strength")), 0.05))
	print("INPUTS+CINEMA TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
