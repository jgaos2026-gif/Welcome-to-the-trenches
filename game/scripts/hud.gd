extends CanvasLayer
## HUD for Welcome to the Trenches: money, rank, time, Heat, mission, prompts,
## toasts, touch controls (joystick, buttons), and every panel (dialogue, shop,
## job, travel, sleep, gym, gas, car lot, phone, jail, pause, start, ending,
## VR). The HUD only presents state — Game decides what is true.

class JoyStick:
	extends Control
	var value := Vector2.ZERO
	var active := false
	var _touch_id := -1
	var hud_ref: CanvasLayer = null

	func _ready() -> void:
		# v1.2.1: bigger stick, bigger hit area (240px, was 220) — the
		# thumb stick is the primary touch control on the A17.
		custom_minimum_size = Vector2(240, 240)
		mouse_filter = MOUSE_FILTER_STOP

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 100, Color(1, 1, 1, 0.12))
		draw_arc(c, 100, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
		draw_circle(c + value * 55.0, 42, Color(1, 1, 1, 0.35))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed:
				_touch_id = event.index
				active = true
				_update(event.position)
			elif event.index == _touch_id:
				_touch_id = -1
				active = false
				value = Vector2.ZERO
				queue_redraw()
		elif event is InputEventScreenDrag and event.index == _touch_id:
			_update(event.position)
		elif event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				active = event.pressed
				if active:
					_update(event.position)
				else:
					value = Vector2.ZERO
					queue_redraw()
		elif event is InputEventMouseMotion and active:
			_update(event.position)

	func _update(pos: Vector2) -> void:
		var c := size * 0.5
		# v1.2.1: divisor 80 matches the 240px stick (was 70 for 220).
		var d := (pos - c) / 80.0
		if d.length() > 1.0:
			d = d.normalized()
		# One deadzone in one place (research: 0.12 touch). Below it the
		# stick reads zero; above it the output is rescaled so full tilt
		# still means full speed.
		if d.length() < 0.12:
			d = Vector2.ZERO
		elif d.length() > 0.0:
			d = d.normalized() * ((d.length() - 0.12) / (1.0 - 0.12))
		value = d
		queue_redraw()

class CityMap:
	extends Control
	# Drawn city map (v1.3.0): street grid + district blocks + labels
	# from the real district layout, and a LIVE player marker — GPS is
	# the player's world position mapped to map coordinates, refreshed
	# every frame while the map is open.
	var player_pos := Vector3.ZERO
	var districts: Array = []
	const MAP_MIN := Vector2(-320, -200)
	const MAP_MAX := Vector2(320, 140)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(640, 400)
		clip_contents = true

	func world_to_map(p: Vector3) -> Vector2:
		var fx := clampf((p.x - MAP_MIN.x) / (MAP_MAX.x - MAP_MIN.x), 0.0, 1.0)
		var fz := clampf((p.z - MAP_MIN.y) / (MAP_MAX.y - MAP_MIN.y), 0.0, 1.0)
		return Vector2(fx * size.x, fz * size.y)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.09, 0.08))
		# Street grid, one line every 40 world units.
		var step := 40.0
		var x := MAP_MIN.x
		while x <= MAP_MAX.x:
			draw_line(world_to_map(Vector3(x, 0, MAP_MIN.y)), world_to_map(Vector3(x, 0, MAP_MAX.y)), Color(1, 1, 1, 0.08), 1.0)
			x += step
		var z := MAP_MIN.y
		while z <= MAP_MAX.y:
			draw_line(world_to_map(Vector3(MAP_MIN.x, 0, z)), world_to_map(Vector3(MAP_MAX.x, 0, z)), Color(1, 1, 1, 0.08), 1.0)
			z += step
		# 26th St, the arterial the game opens on (z = 0).
		draw_line(world_to_map(Vector3(MAP_MIN.x, 0, 0)), world_to_map(Vector3(MAP_MAX.x, 0, 0)), Color(1, 0.85, 0.4, 0.5), 2.0)
		# District blocks + labels.
		var font := ThemeDB.fallback_font
		for d in districts:
			var c: Vector3 = d["center"]
			var r := float(d.get("radius", 70.0))
			var tl := world_to_map(Vector3(c.x - r, 0, c.z - r)).clamp(Vector2.ZERO, size)
			var br := world_to_map(Vector3(c.x + r, 0, c.z + r)).clamp(Vector2.ZERO, size)
			var rect := Rect2(tl, br - tl)
			draw_rect(rect, Color(0.25, 0.35, 0.55, 0.35))
			draw_rect(rect, Color(0.6, 0.75, 1.0, 0.5), false, 1.0)
			draw_string(font, world_to_map(c) + Vector2(4, -4), String(d["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.9, 0.9))
		# Player marker (GPS): red dot + white ring.
		var mp := world_to_map(player_pos)
		draw_circle(mp, 9, Color(1, 0.2, 0.2, 0.9))
		draw_arc(mp, 13, 0, TAU, 24, Color(1, 1, 1, 0.9), 2.0)

var main: Node = null
var pointer_over_ui := false
var jail_open := false

var _toast_timer := 0.0
var _current_npc: TrenchNPC = null
var _shift_job := ""
var _shift_done := 0
var _shift_total := 0

var root: Control
var joystick: JoyStick
var top_marcus: Label
var top_renee: Label
var top_rank: Label
var top_date: Label
var top_heat: Label
var top_weapon: Label
var mission_label: Label
var hint_label: Label
var prompt_label: Label
var toast_label: Label
var predict_label: Label
var weapon_label: Label
var drift_button: Button
var atm_panel: PanelContainer
var atm_title: Label
var atm_list: VBoxContainer
var mode_note: Label
var _mode_flat_btn: Button
var _mode_cardboard_btn: Button
var _mode_vr_btn: Button
var _start_continue_btn: Button = null  # v1.1.1: Continue button by reference
var _start_new_btn: Button = null  # v1.2.0: New game button by reference (gamepad focus)
var _pause_resume_btn: Button = null  # v1.2.0: Resume button by reference (gamepad focus)
var _inventory_close_btn: Button = null  # v1.2.0: Inventory Close button by reference (gamepad focus)
var _start_help_label: Label = null  # v1.2.1: start-menu hints, follows the connected pad
var _loading_label: Label = null  # v1.1.1: "Loading..." during the lazy boot
# v1.2.0 cinema presentation: vignette + film grain + letterbox, all
# under root (first children, so above the 3D view and below every HUD
# control). All ignore mouse input: the overlay never eats a tap.
var _cinema_vignette: TextureRect = null
var _cinema_grain: ColorRect = null
var _cinema_top: ColorRect = null
var _cinema_bottom: ColorRect = null
var _cinema_btn: Button = null  # pause-menu Cinema toggle
var _cinema_start_btn: Button = null  # start-menu Cinema toggle

var dialogue_panel: PanelContainer
var dialogue_title: Label
var dialogue_text: Label
var dialogue_opts: VBoxContainer
var shop_panel: PanelContainer
var shop_title: Label
var shop_list: VBoxContainer
var job_panel: PanelContainer
var job_title: Label
var job_list: VBoxContainer
var travel_panel: PanelContainer
var travel_list: VBoxContainer
var sleep_panel: PanelContainer
var gym_panel: PanelContainer
var gas_panel: PanelContainer
var carlot_panel: PanelContainer
var phone_panel: PanelContainer
var phone_tabs: HBoxContainer
var phone_content: VBoxContainer
var jail_panel: PanelContainer
var jail_info: Label
var jail_choices: VBoxContainer
var inventory_panel: PanelContainer
var inventory_list: VBoxContainer
var pause_panel: PanelContainer
var start_panel: PanelContainer
var start_echoes: Label
var ending_panel: PanelContainer
var ending_text: Label
var generic_panel: PanelContainer  # one reusable panel for the v1.1
var generic_list: VBoxContainer  # garage / customize / car shop / gun
# shop / tattoo / letters / impound / heist board / upgrades / stash
var _music_manager: TrenchesMusicManager = null
var _dj_label: Label = null
var _radio_label: Label = null
var _crosshair: Label = null
var _red_vignette: ColorRect = null
var _photo_mode := false
var vr_root: Control
var vr_cam_l: Camera3D
var vr_cam_r: Camera3D
var vr_vp_l: SubViewport
var vr_vp_r: SubViewport
var _pad_btns: Dictionary = {}
var pad_status_label: Label
# v1.3.0 touch gamepad cluster (A/B/C/D diamond + FIRE + Start/Select),
# map with live GPS, weapon select, camera button, brightness slider.
var _gamepad_root: Control = null
var _gamepad_btns: Dictionary = {}
var _touch_fire_held := false
var _action_col: VBoxContainer = null
var _camera_btn: Button = null
var map_panel: PanelContainer
var map_blocker: ColorRect
var city_map: CityMap
var map_info_label: Label
var _map_open := false
var weapon_panel: PanelContainer
var weapon_list: VBoxContainer
var _brightness_slider: HSlider = null
var _brightness_label: Label = null

func _ready() -> void:
	main = get_parent()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_cinema()
	_build_top_bar()
	_build_labels()
	_build_buttons()
	_build_joystick()
	_build_gamepad()
	_build_map()
	_build_weapons()
	_layout_touch_controls()
	get_viewport().size_changed.connect(_layout_touch_controls)
	_build_dialogue()
	_build_shop()
	_build_atm()
	_build_job()
	_build_travel()
	_build_sleep()
	_build_gym()
	_build_gas()
	_build_carlot()
	_build_phone()
	_build_jail()
	_build_inventory()
	_build_pause()
	_build_start()
	_build_loading()
	_build_ending()
	_build_vr()
	_build_generic()
	_build_crosshair()
	_build_red_vignette()
	Game.connect("toast", Callable(self, "_on_toast"))
	Game.connect("state_changed", Callable(self, "_refresh"))
	Game.connect("time_advanced", Callable(self, "_refresh"))
	Input.joy_connection_changed.connect(Callable(self, "_on_joy_connection_changed"))
	refresh_pad_labels()
	_refresh()

func _btn(text: String, focusable := false) -> Button:
	var b := Button.new()
	b.text = text
	# Touch buttons stay FOCUS_NONE (a tap is a tap). Menu buttons get
	# FOCUS_ALL so a PlayStation/Xbox pad can drive them: with nothing
	# focusable, ui_accept + d-pad have nowhere to go and the menus are
	# mouse/touch-only. Focusable buttons grab focus when their menu opens.
	b.focus_mode = Control.FOCUS_ALL if focusable else Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(120, 44)
	return b

func _panel(title: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(520, 0)
	p.visible = false
	var vb := VBoxContainer.new()
	vb.name = "VBox"
	p.add_child(vb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 22)
	vb.add_child(t)
	root.add_child(p)
	return p

func _panel_vbox(p: PanelContainer) -> VBoxContainer:
	return p.get_node("VBox") as VBoxContainer

func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.add_theme_constant_override("separation", 16)
	bar.position = Vector2(8, 6)
	root.add_child(bar)
	top_marcus = Label.new()
	top_renee = Label.new()
	top_rank = Label.new()
	top_date = Label.new()
	top_heat = Label.new()
	top_weapon = Label.new()
	for l in [top_marcus, top_renee, top_rank, top_date, top_heat, top_weapon]:
		l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		bar.add_child(l)

func _build_labels() -> void:
	mission_label = Label.new()
	mission_label.position = Vector2(8, 36)
	mission_label.add_theme_font_size_override("font_size", 18)
	mission_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	root.add_child(mission_label)
	hint_label = Label.new()
	hint_label.position = Vector2(8, 60)
	hint_label.add_theme_font_size_override("font_size", 15)
	hint_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	root.add_child(hint_label)
	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.position = Vector2(0, -150)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 19)
	prompt_label.add_theme_color_override("font_color", Color(1, 1, 1))
	prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	prompt_label.add_theme_constant_override("shadow_offset_x", 1)
	prompt_label.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(prompt_label)
	predict_label = Label.new()
	predict_label.position = Vector2(8, 84)
	predict_label.add_theme_font_size_override("font_size", 15)
	predict_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	predict_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	predict_label.add_theme_constant_override("shadow_offset_x", 1)
	predict_label.add_theme_constant_override("shadow_offset_y", 1)
	predict_label.visible = false
	root.add_child(predict_label)
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER)
	toast_label.position = Vector2(0, -40)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.custom_minimum_size = Vector2(700, 0)
	toast_label.add_theme_font_size_override("font_size", 19)
	toast_label.add_theme_color_override("font_color", Color(1, 0.95, 0.6))
	toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	toast_label.add_theme_constant_override("shadow_offset_x", 1)
	toast_label.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(toast_label)

func _style_col_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _flat_btn_style(Color(0.12, 0.12, 0.14, 0.6)))
	b.add_theme_stylebox_override("hover", _flat_btn_style(Color(0.2, 0.2, 0.24, 0.7)))
	b.add_theme_stylebox_override("pressed", _flat_btn_style(Color(0.35, 0.28, 0.12, 0.85)))
	b.add_theme_stylebox_override("disabled", _flat_btn_style(Color(0.1, 0.1, 0.1, 0.4)))

func _build_buttons() -> void:
	# v1.3.0: TRIMMED column. Interact / Switch / Camera / Fire /
	# Reload / Pistol / Knife / Pause left this column — their
	# functions live on the touch gamepad cluster now (A/B/C/D/FIRE/
	# Start) and on the pad. What stays: Save / Phone / Weapons /
	# Camera / Inventory / Radio (+ Drift, shown only while driving).
	# Column buttons use the slim flat style (~40 px tall measured,
	# was 44) so the column + the cluster together still fit the P3
	# 720-high budget — see _layout_touch_controls, which pins both
	# from the viewport size.
	var col := VBoxContainer.new()
	_action_col = col
	col.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# P3: no hard-coded position here — offsets are pinned from the
	# column's own minimum size in _layout_touch_controls, after all
	# children exist (and again on every viewport resize, because the
	# pin depends on the letterbox height, which is 9% of the
	# viewport). The column must fit a 720-high desktop canvas.
	col.add_theme_constant_override("separation", 2)
	root.add_child(col)
	var defs := [
		["Save [F]", "_on_btn_save"],
		["Phone [Q]", "_on_btn_phone"],
		["Weapons", "_on_btn_weapons"],
		["Inventory [I]", "_on_btn_inventory"],
	]
	# Which HUD buttons have a pad binding (their prompts follow the
	# connected pad — see refresh_pad_labels). Save / Inventory /
	# Weapons have no free standard pad button and stay keyboard/touch.
	var pad_actions := {"_on_btn_phone": "phone"}
	for d in defs:
		var b := _btn(d[0])
		b.custom_minimum_size = Vector2(120, 30)
		_style_col_button(b)
		b.add_theme_font_size_override("font_size", 12)  # P3: 12 px keeps the column inside a 720-high canvas.
		b.pressed.connect(Callable(self, d[1]))
		col.add_child(b)
		if pad_actions.has(d[1]):
			_pad_btns[String(pad_actions[d[1]])] = b
	# Camera: explicit visible control showing the current mode
	# ("Camera: 1st/3rd") — toggles on foot AND while driving, via
	# main.toggle_camera(). Its text is owned by
	# refresh_camera_button(), not refresh_pad_labels().
	_camera_btn = _btn("Camera: 1st")
	_camera_btn.custom_minimum_size = Vector2(120, 30)
	_style_col_button(_camera_btn)
	_camera_btn.add_theme_font_size_override("font_size", 12)
	_camera_btn.pressed.connect(Callable(self, "_on_btn_camera"))
	col.add_child(_camera_btn)
	drift_button = _btn("Drift")
	drift_button.custom_minimum_size = Vector2(120, 30)
	_style_col_button(drift_button)
	drift_button.add_theme_font_size_override("font_size", 12)  # P3: same 720-high budget as the rest of the column
	drift_button.button_down.connect(func() -> void: if main != null: main.set_handbrake(true))
	drift_button.button_up.connect(func() -> void: if main != null: main.set_handbrake(false))
	drift_button.visible = false
	col.add_child(drift_button)
	_pad_btns["drift"] = drift_button
	# Radio control (Spotify, free tier = shuffle): station name +
	# play/stop. The deep link opens Spotify; playback itself is the
	# Spotify app's job — never show "Connected" unless it responds.
	_radio_label = Label.new()
	_radio_label.text = "Radio: off — Free plays shuffle"
	_radio_label.add_theme_font_size_override("font_size", 12)  # P3: 12 px keeps the label (and the column) narrow + short
	_radio_label.custom_minimum_size = Vector2(160, 18)
	col.add_child(_radio_label)
	var radio_btn := _btn("Radio ▸")
	radio_btn.custom_minimum_size = Vector2(120, 30)
	_style_col_button(radio_btn)
	radio_btn.add_theme_font_size_override("font_size", 12)  # P3
	radio_btn.pressed.connect(Callable(self, "_on_btn_radio"))
	col.add_child(radio_btn)
	var radio_play := _btn("Radio play/stop")
	radio_play.custom_minimum_size = Vector2(120, 30)
	_style_col_button(radio_play)
	radio_play.add_theme_font_size_override("font_size", 12)  # P3
	radio_play.pressed.connect(Callable(self, "_on_btn_radio_play"))
	col.add_child(radio_play)
	# Pinning lives in _layout_touch_controls (viewport-sized).

func _on_btn_radio() -> void:
	if _music_manager != null:
		_music_manager.next_station()
		_refresh_radio()

func _on_btn_radio_play() -> void:
	if _music_manager != null:
		_music_manager.toggle_play()
		_refresh_radio()

func _build_joystick() -> void:
	joystick = JoyStick.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.position = Vector2(16, -256)
	joystick.hud_ref = self
	root.add_child(joystick)

# ---------------------------------------------------------------- v1.3.0 touch gamepad
func _flat_btn_style(bg: Color) -> StyleBoxFlat:
	# Slim flat button style (v1.3.0): 2 px vertical content margins
	# instead of the default theme's ~14 px, so a 12 px single-line
	# button measures ~40 px tall instead of 44 — the P3 720-high
	# budget needs every pixel once the gamepad cluster sits below
	# the column. Only the trimmed action column uses it.
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = 4
	s.corner_radius_top_right = 4
	s.corner_radius_bottom_left = 4
	s.corner_radius_bottom_right = 4
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s

func _mk_pad_button(text: String, pos: Vector2, sz: Vector2, font_size: int) -> Button:
	# NOTE: size is set AFTER add_child — a Button whose size is set
	# below its combined minimum gets clamped to that minimum on
	# entering the tree, so the size must be applied once it is a
	# child (and must stay >= the combined minimum, which for a
	# single-line button is ~3x the font size + 8 headless).
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	_gamepad_root.add_child(b)
	b.custom_minimum_size = sz
	b.size = sz
	b.position = pos
	return b

func _build_gamepad() -> void:
	# Touch gamepad cluster (v1.3.0), bottom-right, above the cinema
	# letterbox: A/B/C/D diamond + FIRE + Start/Select. A/B/C/D/FIRE
	# feed the SAME InputMap actions the pad uses (jump / interact /
	# weapon_swap / reload / fire), so one press can never double-fire
	# with the pad — the pad and the touch button converge in
	# main._process / player._physics_process. C is switch-WEAPON
	# (cycle, same as R1); the old "Switch [C]" text button was
	# switch-CHARACTER and is gone with the trimmed column.
	# Start/Select call their toggles directly: main._process
	# early-returns while paused, so the action route alone could not
	# resume from pause (the same reason the old Pause text button
	# called toggle_pause() directly).
	# Layout (316x248, all single-line labels — a two-line button
	# measures ~88 px tall headless and would blow the P3 budget):
	# Start/Select on top, FIRE to the LEFT of the diamond (not
	# above it — above would make the cluster 320 tall and the column
	# would run off the top of a 720 canvas).
	_gamepad_root = Control.new()
	_gamepad_root.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_gamepad_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_gamepad_root)
	var start_b := _mk_pad_button("START", Vector2(76, 0), Vector2(76, 56), 12)
	start_b.pressed.connect(Callable(self, "toggle_pause"))
	_gamepad_btns["start"] = start_b
	var sel_b := _mk_pad_button("MAP", Vector2(160, 0), Vector2(76, 56), 12)
	sel_b.pressed.connect(Callable(self, "toggle_map"))
	_gamepad_btns["select"] = sel_b
	var fire_b := _mk_pad_button("FIRE", Vector2(0, 124), Vector2(64, 64), 16)
	fire_b.button_down.connect(Callable(self, "_on_pad_hold").bind("fire", true))
	fire_b.button_up.connect(Callable(self, "_on_pad_hold").bind("fire", false))
	_gamepad_btns["fire"] = fire_b
	var diamond := {
		"b": ["B · Use", Vector2(154, 64)],
		"a": ["A · Jump", Vector2(70, 128)],
		"d": ["D · Reload", Vector2(238, 128)],
		"c": ["C · Swap", Vector2(154, 192)],
	}
	var actions := {"a": "jump", "b": "interact", "c": "weapon_swap", "d": "reload"}
	for key in diamond:
		var spec: Array = diamond[key]
		var b := _mk_pad_button(String(spec[0]), spec[1] as Vector2, Vector2(76, 56), 14)
		var act: String = actions[key]
		b.button_down.connect(Callable(self, "_on_pad_hold").bind(act, true))
		b.button_up.connect(Callable(self, "_on_pad_hold").bind(act, false))
		_gamepad_btns[key] = b

func _on_pad_hold(action: String, down: bool) -> void:
	# One path per press: hold the shared InputMap action while the
	# touch button is down, release it on button-up.
	if down:
		Input.action_press(action)
		if action == "fire":
			_touch_fire_held = true
	else:
		Input.action_release(action)
		if action == "fire":
			_touch_fire_held = false

func is_touch_fire_held() -> bool:
	return _touch_fire_held

func _layout_touch_controls() -> void:
	# Pins the gamepad cluster AND the action column from the live
	# viewport size, so both survive a resize / a different phone.
	# Cluster: fixed 184x320, right edge 8 px in, bottom edge 8 px
	# above the bottom cinema letterbox (9% of viewport height).
	# Column: same right margin, bottom edge 8 px above the cluster.
	# Measure the column with Drift visible: it is hidden until
	# driving, and get_combined_minimum_size() skips hidden children,
	# so measuring hidden would under-size it by one button and it
	# would grow past the cluster when Drift appears.
	if _action_col == null or _gamepad_root == null or drift_button == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var lb := vp.y * 0.09
	var cluster_w := 316.0
	var cluster_h := 248.0
	_gamepad_root.offset_left = -cluster_w - 8.0
	_gamepad_root.offset_right = -8.0
	_gamepad_root.offset_top = -(lb + 8.0 + cluster_h)
	_gamepad_root.offset_bottom = -(lb + 8.0)
	drift_button.visible = true
	var col_size := _action_col.get_combined_minimum_size()
	drift_button.visible = false
	var col_bottom := -(lb + 8.0 + cluster_h + 8.0)
	_action_col.offset_left = -col_size.x - 8.0
	_action_col.offset_right = -8.0
	_action_col.offset_top = col_bottom - col_size.y
	_action_col.offset_bottom = col_bottom

# ---------------------------------------------------------------- v1.3.0 map with GPS
func _map_districts() -> Array:
	# The real district layout: Little Village (the 26th St world) at
	# the center, plus every expanded district from the builder.
	var defs := [{"id": "little_village", "center": Vector3(0, 0, 0), "name": "Little Village · 26th St", "radius": 95.0}]
	for d in TrenchesExpandedWorldBuilder.district_defs():
		defs.append(d)
	return defs

func _build_map() -> void:
	# Full-screen dim that swallows taps while the map is open, so
	# nothing leaks through to the joystick or the gamepad buttons.
	map_blocker = ColorRect.new()
	map_blocker.color = Color(0, 0, 0, 0.45)
	map_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	map_blocker.visible = false
	root.add_child(map_blocker)
	map_panel = PanelContainer.new()
	map_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	map_panel.offset_left = -340
	map_panel.offset_right = 340
	map_panel.offset_top = -560
	map_panel.offset_bottom = -40
	map_panel.visible = false
	root.add_child(map_panel)
	var vb := VBoxContainer.new()
	map_panel.add_child(vb)
	var title := Label.new()
	title.text = "MAP — Chicago Barrios (GPS live)"
	title.add_theme_font_size_override("font_size", 20)
	vb.add_child(title)
	city_map = CityMap.new()
	city_map.districts = _map_districts()
	vb.add_child(city_map)
	map_info_label = Label.new()
	map_info_label.add_theme_font_size_override("font_size", 15)
	vb.add_child(map_info_label)
	var close := _btn("Close map [M]")
	close.pressed.connect(Callable(self, "toggle_map"))
	vb.add_child(close)

func toggle_map() -> void:
	if _map_open:
		close_map()
		return
	if main != null and main.menu_open:
		return
	close_panels()
	_map_open = true
	map_blocker.visible = true
	map_panel.visible = true
	map_panel.offset_top = -560.0
	_update_map_gps()
	# Drop-in: slides down from above the screen, then sits.
	var tw := create_tween()
	tw.tween_property(map_panel, "offset_top", 64.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func close_map() -> void:
	if not _map_open:
		return
	_map_open = false
	var tw := create_tween()
	tw.tween_property(map_panel, "offset_top", -560.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		map_panel.visible = false
		map_blocker.visible = false)

func _update_map_gps() -> void:
	if city_map == null or main == null:
		return
	var pos := Vector3.ZERO
	if main.current_car != null:
		pos = main.current_car.global_position
	elif main.player_node != null:
		pos = main.player_node.global_position
	city_map.player_pos = pos
	city_map.queue_redraw()
	if map_info_label != null:
		map_info_label.text = "You are in %s — (%.0f, %.0f)" % [GameData.DISTRICTS[String(Game.world["district"])]["name"], pos.x, pos.z]

# ---------------------------------------------------------------- v1.3.0 weapon select
func _build_weapons() -> void:
	weapon_panel = _panel("Weapons")
	var vb := _panel_vbox(weapon_panel)
	weapon_list = VBoxContainer.new()
	vb.add_child(weapon_list)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_weapons() -> void:
	close_panels()
	weapon_panel.visible = true
	_refresh_weapon_panel()
	Game.paused = true

func owned_weapons() -> Array:
	# Same ownership rules as TrenchPlayer.select_weapon: the weapons
	# dict, plus throwables carried in the inventory stack.
	var owned: Array = []
	var c := Game.active_char()
	var wdict: Dictionary = c.get("weapons", {})
	for wid in TrenchPlayer.WEAPON_ORDER:
		var w: Dictionary = wdict.get(wid, {})
		if not w.is_empty() and bool(w.get("owned", false)):
			owned.append(wid)
		elif GameData.WEAPONS.has(wid) and String(GameData.WEAPONS[wid].get("kind", "")) == "throwable":
			var inv: Array = c.get("inventory", [])
			if inv.has(wid + "_item") or inv.has(wid):
				owned.append(wid)
	return owned

func _refresh_weapon_panel() -> void:
	if weapon_panel == null or weapon_list == null:
		return
	for ch in weapon_list.get_children():
		ch.queue_free()
	var cur := ""
	if main != null and main.player_node != null:
		cur = main.player_node.current_weapon
	var owned := owned_weapons()
	if owned.is_empty():
		var none := Label.new()
		none.text = "No weapons yet — buy one at the gun shop or the pawn."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size = Vector2(480, 0)
		weapon_list.add_child(none)
		return
	for wid in owned:
		var wdef: Dictionary = GameData.WEAPONS.get(wid, {})
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = "%s — %s" % [String(wdef.get("name", wid)), String(wdef.get("kind", "?"))]
		lab.custom_minimum_size = Vector2(320, 0)
		if wid == cur:
			lab.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
		row.add_child(lab)
		var b := _btn("Equipped" if wid == cur else "Equip")
		b.disabled = wid == cur
		b.pressed.connect(Callable(self, "_on_equip_weapon_panel").bind(wid))
		row.add_child(b)
		weapon_list.add_child(row)

func _on_equip_weapon_panel(wid: String) -> void:
	if main != null:
		main._do_weapon(wid)
	_refresh_weapon_panel()

func _on_toast(msg: String) -> void:
	toast_label.text = msg
	_toast_timer = 4.0

func show_prediction(text: String) -> void:
	if predict_label == null:
		return
	if text == "":
		predict_label.visible = false
		return
	predict_label.text = text
	predict_label.visible = true

func set_prompt(text: String) -> void:
	# The prompt label (bottom-center). Main bakes "[E]" into its
	# strings; when a pad is connected the prompt shows the pad's own
	# interact button instead (A on Xbox / Cross on PlayStation).
	if prompt_label == null:
		return
	var t := text
	var fam := connected_pad_family()
	if fam != "none" and "[E]" in t:
		t = t.replace("[E]", "[%s]" % pad_button_label(fam, "interact"))
	prompt_label.text = t

func set_drift_visible(v: bool) -> void:
	if drift_button != null:
		drift_button.visible = v

# ---------------------------------------------------------------- controllers
# Bluetooth + USB pads (Xbox One/Series, DualShock/DualSense, 8BitDo,
# wired Xbox 360 via USB OTG) all arrive as standard Godot joypads —
# the SDL mapping database in the engine already knows the 360 pad
# (verified in the binary: "Microsoft X-Box 360 pad"). The game reads
# them through the SAME InputMap actions as touch + keyboard, with the
# same 0.2 dead zones. Button prompts follow the connected pad where
# the mapping is known, and fall back to the keyboard labels otherwise.
static func pad_family(joy_name: String) -> String:
	var n := joy_name.to_lower()
	if "xbox" in n or "360" in n or "8bitdo" in n or "xinput" in n:
		return "xbox"
	if "sony" in n or "dualshock" in n or "dualsense" in n or "playstation" in n or "wireless controller" in n:
		return "playstation"
	return "generic"

static func pad_button_label(family: String, action: String) -> String:
	# Button names per pad family, keyed to the research gamepad mapping
	# (PS labels, Godot 4 numbers): Cross(0)=jump, Square(2)=interact/
	# enter, Triangle(3)=switch weapon/protagonist (hold), Circle(1)=
	# reload, R2=fire (trigger axis 5), L2=aim (trigger axis 4),
	# R1(10)=melee/next weapon, L1(9)=crouch, Share(4)=phone,
	# Options(6)=pause, L3(7)=sprint, R3(8)=camera, d-pad 11-14=move.
	# Driving: R2 accel, L2 brake, Cross handbrake, Square exit.
	# Xbox equivalents in the same slots.
	var xbox := {"interact": "X", "jump": "A", "switch": "Y", "swap": "RB", "reload": "B", "fire": "RT", "aim": "LT", "handbrake": "A", "phone": "View", "pause": "Start", "sprint": "LS", "camera": "RS", "drift": "A", "crouch": "LB"}
	var ps := {"interact": "Square", "jump": "Cross", "switch": "Triangle", "swap": "R1", "reload": "Circle", "fire": "R2", "aim": "L2", "handbrake": "Cross", "phone": "Share", "pause": "Options", "sprint": "L3", "camera": "R3", "drift": "Cross", "crouch": "L1"}
	var kb := {"interact": "E", "jump": "Space", "switch": "C", "swap": "Tab", "reload": "R", "fire": "Click", "aim": "R-Click", "handbrake": "Space", "phone": "Q", "pause": "Esc", "sprint": "Shift", "camera": "V", "drift": "Space", "crouch": "Ctrl"}
	match family:
		"xbox":
			return String(xbox.get(action, kb.get(action, "?")))
		"playstation":
			return String(ps.get(action, kb.get(action, "?")))
		_:
			return String(kb.get(action, "?"))

static func connected_pad_family() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "none"
	return pad_family(Input.get_joy_name(int(pads[0])))

static func connected_pad_name() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return ""
	return Input.get_joy_name(int(pads[0]))

func refresh_pad_labels() -> void:
	# Button prompts follow the connected pad (Xbox / PlayStation /
	# generic keyboard labels when no pad is attached).
	var fam := connected_pad_family()
	var names := {"interact": "Interact", "switch": "Switch", "phone": "Phone", "camera": "Camera", "fire": "Fire", "reload": "Reload", "pause": "Pause", "drift": "Drift"}
	for action in _pad_btns:
		var b: Button = _pad_btns[action]
		if b == null:
			continue
		var lab := pad_button_label("generic" if fam == "none" else fam, action)
		b.text = "%s [%s]" % [String(names.get(action, action)), lab]
	if pad_status_label != null:
		pad_status_label.text = "Controller: %s" % ("none — touch + keyboard" if fam == "none" else connected_pad_name())
	_refresh_start_help(fam)

func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	refresh_pad_labels()
	if connected:
		Game.emit_signal("toast", "Controller connected: %s" % connected_pad_name())
	else:
		Game.emit_signal("toast", "Controller disconnected — touch + keyboard.")

func _process(delta: float) -> void:
	# Toast fade.
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.text = ""
	# Pointer over UI? (so a click on a button doesn't fire the pistol)
	var hovered := get_viewport().gui_get_hovered_control()
	pointer_over_ui = hovered != null and hovered != root and hovered != joystick
	# Joystick -> input actions.
	_apply_joystick()
	# Map GPS: live player marker while the map is open.
	if _map_open:
		_update_map_gps()
	# VR cameras follow the main camera (first person, third person, or
	# the drive camera while driving/flying) — so the stereo split view
	# stays live in Cardboard mode whatever the player is doing.
	if bool(Game.settings.get("vr", false)) and main != null and main.player_node != null:
		var cam: Camera3D = main.active_camera()
		if cam != null and cam.current:
			vr_cam_l.global_transform = cam.global_transform * Transform3D(Basis(), Vector3(-0.032, 0, 0))
			vr_cam_r.global_transform = cam.global_transform * Transform3D(Basis(), Vector3(0.032, 0, 0))

func _apply_joystick() -> void:
	if joystick == null:
		return
	var v := joystick.value if joystick.active else Vector2.ZERO
	_set_action_strength("move_up", clampf(-v.y, 0.0, 1.0))
	_set_action_strength("move_down", clampf(v.y, 0.0, 1.0))
	_set_action_strength("move_left", clampf(-v.x, 0.0, 1.0))
	_set_action_strength("move_right", clampf(v.x, 0.0, 1.0))

func _set_action_strength(action: String, strength: float) -> void:
	if strength > 0.05:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)

func _refresh() -> void:
	if main == null:
		return
	var m: Dictionary = Game.characters["marcus"]
	var r: Dictionary = Game.characters["renee"]
	top_marcus.text = "Marcus $%.0f" % float(m["cash"])
	top_renee.text = "Renee $%.0f" % float(r["cash"])
	top_marcus.add_theme_color_override("font_color", Color(1, 0.9, 0.4) if Game.active == "marcus" else Color(0.85, 0.85, 0.85))
	top_renee.add_theme_color_override("font_color", Color(1, 0.9, 0.4) if Game.active == "renee" else Color(0.85, 0.85, 0.85))
	top_rank.text = "Rank: %s" % Game.rank_name(Game.active)
	top_date.text = "%s · Ch%d %s" % [Game.date_string(), Game.chapter(), Game.chapter_name()]
	var heat := int(Game.active_char()["heat"])
	top_heat.text = "Heat: " + ("★".repeat(Game.wanted_stars()) + "☆".repeat(6 - Game.wanted_stars()) if heat > 0 else "—")
	top_heat.add_theme_color_override("font_color", Color(1, 0.3, 0.2) if heat >= 3 else (Color(1, 0.7, 0.2) if heat > 0 else Color(0.9, 0.9, 0.9)))
	var c := Game.active_char()
	top_weapon.text = Weapons.weapon_label(c, main.player_node.current_weapon if main.player_node != null else "none")
	var stage := int(c["mission_stage"])
	var info := Missions.stage_info(stage)
	mission_label.text = "Mission: %s" % info["title"]
	hint_label.text = Missions.onboarding_hint(c) if stage < 6 else String(info["hint"])
	# Crosshair shows when a gun is drawn; the red vignette shows when
	# the player is hurt (health < 50) — the blood-on-the-screen edge.
	if _crosshair != null:
		_crosshair.visible = main.player_node != null and main.player_node.current_weapon in ["pistol", "desert_eagle", "shotgun", "sawn_shotgun", "rifle", "ak47", "ak74", "sniper", "smg", "uzi", "bazooka"]
	if _red_vignette != null:
		_red_vignette.visible = float(c.get("health", 100)) < 50.0
	if _dj_label != null and main != null:
		_dj_label.text = ""
	# v1.3.0: the weapon panel stays in sync with R1 / C cycling, and
	# the Camera button shows the current mode.
	if weapon_panel != null and weapon_panel.visible:
		_refresh_weapon_panel()
	refresh_camera_button()
	_refresh_radio()

# ---------------------------------------------------------------- buttons
# v1.3.0: Interact / Switch / Fire / Reload / Pistol / Knife / Pause
# have no text buttons anymore — they live on the touch gamepad
# cluster (which feeds the shared InputMap actions) and on the pad.
# What stays here: Save / Phone / Camera / Weapons / Inventory.
func _on_btn_save() -> void:
	if main != null:
		main._do_save()

func _on_btn_phone() -> void:
	toggle_phone()

func _on_btn_camera() -> void:
	# One toggle for on-foot and in-car — main routes it to the
	# fp/tp cameras or the hood/chase drive cameras.
	if main != null:
		main.toggle_camera()

func _on_btn_weapons() -> void:
	open_weapons()

func _on_btn_inventory() -> void:
	toggle_inventory()

func refresh_camera_button() -> void:
	if _camera_btn == null:
		return
	_camera_btn.text = "Camera: %s" % ("3rd" if String(Game.settings.get("camera", "first")) == "third" else "1st")

# ---------------------------------------------------------------- dialogue
func _build_dialogue() -> void:
	dialogue_panel = _panel("Talk")
	var vb := _panel_vbox(dialogue_panel)
	dialogue_text = Label.new()
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.custom_minimum_size = Vector2(480, 60)
	vb.add_child(dialogue_text)
	dialogue_opts = VBoxContainer.new()
	vb.add_child(dialogue_opts)

func show_dialogue(title: String, text: String, options: Array, npc: TrenchNPC = null) -> void:
	close_panels()
	_current_npc = npc
	dialogue_panel.visible = true
	_panel_vbox(dialogue_panel).get_child(0).text = title
	dialogue_text.text = text
	for ch in dialogue_opts.get_children():
		ch.queue_free()
	for opt in options:
		var b := _btn(String(opt["text"]))
		b.pressed.connect(Callable(self, "_on_dialogue_opt").bind(String(opt["action"])))
		dialogue_opts.add_child(b)
	Game.paused = true

func _on_dialogue_opt(action: String) -> void:
	close_panels()
	if main != null:
		main.dialogue_action(action, _current_npc)
	_current_npc = null

func close_panels() -> void:
	for p in [dialogue_panel, shop_panel, job_panel, travel_panel, sleep_panel, gym_panel, gas_panel, carlot_panel, phone_panel, jail_panel, pause_panel, inventory_panel, atm_panel, generic_panel, weapon_panel, map_panel]:
		if p != null:
			p.visible = false
	if _map_open:
		_map_open = false
	if map_blocker != null:
		map_blocker.visible = false
	jail_open = false
	if main != null and not main.menu_open:
		Game.paused = false

# ---------------------------------------------------------------- shop
func _build_shop() -> void:
	shop_panel = _panel("Shop")
	var vb := _panel_vbox(shop_panel)
	shop_title = Label.new()
	vb.add_child(shop_title)
	shop_list = VBoxContainer.new()
	vb.add_child(shop_list)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_shop(business_id: String) -> void:
	close_panels()
	var b := GameData.business_by_id(business_id)
	shop_panel.visible = true
	shop_title.text = "%s — your cash: $%.2f" % [b["name"], float(Game.active_char()["cash"])]
	for ch in shop_list.get_children():
		ch.queue_free()
	var shop: Dictionary = Game.shops.get(business_id, {"cash": 0.0, "stock": {}})
	if not Game.shop_is_open(business_id):
		var closed := Label.new()
		closed.text = "CLOSED — taped up. Reopens %s." % Game.date_string_for(Game.shop_closed_until(business_id))
		closed.add_theme_color_override("font_color", Color(1, 0.4, 0.3))
		closed.custom_minimum_size = Vector2(480, 0)
		closed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		shop_list.add_child(closed)
		Game.paused = true
		return
	for it in GameData.items_for_business(business_id):
		var stock: int = int((shop["stock"] as Dictionary).get(it["id"], 0))
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = "%s — $%.2f (%d left)" % [it["name"], float(it["price"]), stock]
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var buy := _btn("Buy")
		buy.pressed.connect(Callable(self, "_on_buy_item").bind(business_id, String(it["id"])))
		row.add_child(buy)
		shop_list.add_child(row)
	# Fence: unfenced loot becomes clean cash here (Pulaski Pawn only).
	if business_id == "pawn":
		var loot := float(Game.active_char().get("loot", 0.0))
		if loot > 0.0:
			var cut := Game.fence_cut()
			var clean := loot * (1.0 - cut)
			var frow := HBoxContainer.new()
			var flab := Label.new()
			flab.text = "Fence loot: $%.0f unfenced → $%.0f clean after %.0f%% cut." % [loot, clean, cut * 100.0]
			flab.custom_minimum_size = Vector2(320, 0)
			frow.add_child(flab)
			var fence := _btn("Fence loot")
			fence.pressed.connect(Callable(self, "_on_fence_loot"))
			frow.add_child(fence)
			shop_list.add_child(frow)
	# Robbery: stealth (quiet, half the till) or loud (all of it, alarm).
	var till := float(shop.get("cash", 0.0))
	if till > 0.0:
		var rrow := HBoxContainer.new()
		var rlab := Label.new()
		rlab.text = "Till: $%.0f — the take goes to unfenced loot, not your pocket." % till
		rlab.custom_minimum_size = Vector2(320, 0)
		rrow.add_child(rlab)
		var rob_quiet := _btn("Rob quiet (stealth)")
		rob_quiet.pressed.connect(Callable(self, "_on_rob_shop").bind(business_id, "stealth"))
		rrow.add_child(rob_quiet)
		var rob_loud := _btn("Rob loud")
		rob_loud.pressed.connect(Callable(self, "_on_rob_shop").bind(business_id, "loud"))
		rrow.add_child(rob_loud)
		shop_list.add_child(rrow)
	Game.paused = true

func _on_rob_shop(business_id: String, style: String) -> void:
	var witnessed := false
	if main != null and main.player_node != null:
		witnessed = Weapons.witnesses_present(main.player_node.global_position, main.npcs, 25.0)
	var use_car := main != null and main.current_car != null
	var res := Game.rob_shop(business_id, witnessed, style, use_car)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()
	_refresh()

func _on_fence_loot() -> void:
	var res := Game.fence_loot()
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_shop("pawn")

func _build_atm() -> void:
	atm_panel = _panel("ATM — La Tiendita")
	var vb := _panel_vbox(atm_panel)
	atm_title = Label.new()
	vb.add_child(atm_title)
	atm_list = VBoxContainer.new()
	vb.add_child(atm_list)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_atm() -> void:
	close_panels()
	atm_panel.visible = true
	_refresh_atm()
	Game.paused = true

func _refresh_atm() -> void:
	var c := Game.active_char()
	atm_title.text = "Pocket: $%.2f · Banked: $%.2f" % [float(c["cash"]), float(c.get("banked", 0.0))]
	for ch in atm_list.get_children():
		ch.queue_free()
	for amt in [20.0, 50.0, -1.0]:
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = "Deposit %s" % ("ALL" if amt < 0.0 else "$%.0f" % amt)
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var dep := _btn("Deposit")
		dep.pressed.connect(Callable(self, "_on_atm_deposit").bind(amt))
		row.add_child(dep)
		atm_list.add_child(row)
	for amt in [20.0, 50.0, -1.0]:
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = "Withdraw %s" % ("ALL" if amt < 0.0 else "$%.0f" % amt)
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var wd := _btn("Withdraw")
		wd.pressed.connect(Callable(self, "_on_atm_withdraw").bind(amt))
		row.add_child(wd)
		atm_list.add_child(row)

func _on_atm_deposit(amt: float) -> void:
	var c := Game.active_char()
	var amount := float(c["cash"]) if amt < 0.0 else amt
	var res := Game.deposit(amount)
	Game.emit_signal("toast", String(res.get("msg", "")))
	_refresh_atm()

func _on_atm_withdraw(amt: float) -> void:
	var c := Game.active_char()
	var amount := float(c.get("banked", 0.0)) if amt < 0.0 else amt
	var res := Game.withdraw(amount)
	Game.emit_signal("toast", String(res.get("msg", "")))
	_refresh_atm()

func _on_buy_item(business_id: String, item_id: String) -> void:
	var res := Game.buy_item(business_id, item_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	var c := Game.active_char()
	if item_id == "work_boots" and int(c["mission_stage"]) == 4:
		c["mission_stage"] = 5
		c["onboarding"]["spent"] = true
		Game.ledger_append("MISSION_ADVANCE", {"character": Game.active, "mission": "M01_BOOTS"})
		Game.emit_signal("toast", "Work Boots bought. Now save your game (F).")
	open_shop(business_id)

# ---------------------------------------------------------------- jobs
func _build_job() -> void:
	job_panel = _panel("Work")
	var vb := _panel_vbox(job_panel)
	job_title = Label.new()
	vb.add_child(job_title)
	job_list = VBoxContainer.new()
	vb.add_child(job_list)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_job(business_id: String) -> void:
	close_panels()
	var b := GameData.business_by_id(business_id)
	job_panel.visible = true
	job_title.text = "Jobs at %s" % b["name"]
	for ch in job_list.get_children():
		ch.queue_free()
	for job in GameData.jobs_for_business(business_id):
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = "%s — $%.2f/hr, %d hr shifts" % [job["title"], float(job["wage"]), int(job["shift_hours"])]
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var c := Game.active_char()
		if String(c["job"]) == String(job["id"]):
			var shift := _btn("Start shift")
			shift.pressed.connect(Callable(self, "_on_start_shift").bind(String(job["id"])))
			row.add_child(shift)
		else:
			var take := _btn("Take job")
			take.pressed.connect(Callable(self, "_on_take_job").bind(String(job["id"])))
			row.add_child(take)
		job_list.add_child(row)
	# Hustles (side work) live here too.
	var htitle := Label.new()
	htitle.text = "Hustles — quick cash, no boss:"
	job_list.add_child(htitle)
	for h in Missions.hustles_available():
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = "%s — %s" % [h["title"], h["desc"]]
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var do := _btn("Do it")
		do.pressed.connect(Callable(self, "_on_hustle").bind(String(h["id"])))
		row.add_child(do)
		job_list.add_child(row)
	Game.paused = true

func _on_take_job(job_id: String) -> void:
	var res := Game.take_job(job_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	_refresh()

func _on_start_shift(job_id: String) -> void:
	_shift_job = job_id
	_shift_done = 0
	var job := GameData.job_by_id(job_id)
	_shift_total = (job["tasks"] as Array).size()
	close_panels()
	# Shift = played tasks, one at a time. No dice roll behind a menu.
	var vb := _panel_vbox(job_panel)
	job_panel.visible = true
	job_title.text = "Shift: %s" % job["title"]
	for ch in job_list.get_children():
		ch.queue_free()
	_show_next_shift_task()
	Game.paused = true

func _show_next_shift_task() -> void:
	var job := GameData.job_by_id(_shift_job)
	var tasks: Array = job["tasks"]
	if _shift_done >= tasks.size():
		var res := Game.finish_shift(_shift_job, _shift_done, _shift_total)
		Game.emit_signal("toast", String(res.get("msg", "")))
		close_panels()
		return
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = "Task %d/%d: %s" % [_shift_done + 1, tasks.size(), tasks[_shift_done]]
	lab.custom_minimum_size = Vector2(320, 0)
	row.add_child(lab)
	var done := _btn("Do it")
	done.pressed.connect(Callable(self, "_on_shift_task_done"))
	row.add_child(done)
	var leave := _btn("Leave early")
	leave.pressed.connect(Callable(self, "_on_shift_leave"))
	row.add_child(leave)
	job_list.add_child(row)

func _on_shift_task_done() -> void:
	_shift_done += 1
	for ch in job_list.get_children():
		ch.queue_free()
	_show_next_shift_task()

func _on_shift_leave() -> void:
	Game.miss_shift()
	Game.emit_signal("toast", "You walked out mid-shift. That's a no-show.")
	close_panels()

func _on_hustle(hustle_id: String) -> void:
	var res := Missions.do_hustle(hustle_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()

# ---------------------------------------------------------------- travel
func _build_travel() -> void:
	travel_panel = _panel("Pink Line — Travel")
	var vb := _panel_vbox(travel_panel)
	var lab := Label.new()
	lab.text = "Fare $%.2f per ride. Districts open as the chapters open." % GameData.CTA_FARE
	vb.add_child(lab)
	travel_list = VBoxContainer.new()
	vb.add_child(travel_list)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_travel() -> void:
	close_panels()
	travel_panel.visible = true
	for ch in travel_list.get_children():
		ch.queue_free()
	for d in PhoneSystem.districts_list():
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = "%s — %s%s" % [d["name"], d["sub"], " (you are here)" if bool(d["current"]) else ""]
		lab.custom_minimum_size = Vector2(340, 0)
		row.add_child(lab)
		if not bool(d["current"]):
			var go := _btn("Ride $%.2f" % GameData.CTA_FARE)
			go.pressed.connect(Callable(self, "_on_travel_to").bind(String(d["id"])))
			row.add_child(go)
		travel_list.add_child(row)
	Game.paused = true

func _on_travel_to(district_id: String) -> void:
	var res := PhoneSystem.travel_to(district_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()
	if bool(res.get("ok", false)) and main != null:
		main._rebuild_world()

# ---------------------------------------------------------------- sleep / gym / gas / car lot
func _build_sleep() -> void:
	sleep_panel = _panel("Home")
	var vb := _panel_vbox(sleep_panel)
	var lab := Label.new()
	lab.text = "Couch-surfing is free but fragile. A room is $100/week, a flat $187.50/week."
	vb.add_child(lab)
	for hrs in [6.0, 8.0]:
		var b := _btn("Sleep %.0f hours" % hrs)
		b.pressed.connect(Callable(self, "_on_sleep").bind(hrs))
		vb.add_child(b)
	var shower := _btn("Shower (hygiene +)")
	shower.pressed.connect(Callable(self, "_on_shower"))
	vb.add_child(shower)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_sleep() -> void:
	close_panels()
	sleep_panel.visible = true
	Game.paused = true

func _on_sleep(hours: float) -> void:
	var res := Game.sleep(hours)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()

func _on_shower() -> void:
	var c := Game.active_char()
	c["needs"]["hygiene"] = 100.0
	Game.advance_time(20.0)
	Game.emit_signal("toast", "Clean. The street notices how you look.")
	close_panels()

func _build_gym() -> void:
	gym_panel = _panel("Ellis Boxing Club")
	var vb := _panel_vbox(gym_panel)
	var lab := Label.new()
	lab.text = "Train fed and rested and you grow. Overtrain and you pull something."
	vb.add_child(lab)
	for mins in [30.0, 45.0]:
		var b := _btn("Train %.0f min" % mins)
		b.pressed.connect(Callable(self, "_on_train").bind(mins))
		vb.add_child(b)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_gym() -> void:
	close_panels()
	gym_panel.visible = true
	Game.paused = true

func _on_train(minutes: float) -> void:
	var res := Game.train_gym(minutes)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()

func _build_gas() -> void:
	gas_panel = _panel("Gas — Tony's Auto")
	var vb := _panel_vbox(gas_panel)
	var lab := Label.new()
	lab.text = "Gas $%.2f/gal. A full tank is still a decision on minimum wage." % GameData.GAS_PRICE
	vb.add_child(lab)
	for gals in [5.0, 10.0]:
		var b := _btn("Buy %.0f gal ($%.2f)" % [gals, gals * GameData.GAS_PRICE])
		b.pressed.connect(Callable(self, "_on_gas").bind(gals))
		vb.add_child(b)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_gas() -> void:
	close_panels()
	gas_panel.visible = true
	Game.paused = true

func _on_gas(gallons: float) -> void:
	if main == null or main.current_car == null:
		Game.emit_signal("toast", "Bring a car here first.")
		close_panels()
		return
	var res: Dictionary = main.current_car.refuel(gallons)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()

func _build_carlot() -> void:
	carlot_panel = _panel("Used Cars — Pulaski Lot")
	var vb := _panel_vbox(carlot_panel)
	var lab := Label.new()
	lab.text = "Title and plates in your name — legal, insurable, traceable to you."
	vb.add_child(lab)
	for cd in GameData.CARS:
		var b := _btn("%s — $%.2f" % [cd["name"], float(cd["price"])])
		b.pressed.connect(Callable(self, "_on_buy_car").bind(String(cd["id"])))
		vb.add_child(b)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_car_lot() -> void:
	close_panels()
	carlot_panel.visible = true
	Game.paused = true

func _on_buy_car(car_id: String) -> void:
	if main == null:
		return
	var res: Dictionary = main.buy_car(car_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()

# ---------------------------------------------------------------- phone
func _build_phone() -> void:
	phone_panel = _panel("Phone")
	var vb := _panel_vbox(phone_panel)
	phone_tabs = HBoxContainer.new()
	vb.add_child(phone_tabs)
	for tab in ["Texts", "Contacts", "Map", "Money", "Camera"]:
		var b := _btn(tab)
		b.pressed.connect(Callable(self, "_on_phone_tab").bind(tab))
		phone_tabs.add_child(b)
	phone_content = VBoxContainer.new()
	vb.add_child(phone_content)
	var close := _btn("Close phone")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func toggle_phone() -> void:
	if phone_panel.visible:
		close_panels()
		return
	var res := PhoneSystem.open_phone()
	if not bool(res.get("ok", false)):
		Game.emit_signal("toast", String(res.get("msg", "")))
		return
	open_phone_tab("Texts")

func open_phone_tab(tab: String) -> void:
	close_panels()
	phone_panel.visible = true
	_on_phone_tab(tab)
	Game.paused = true

func _on_phone_tab(tab: String) -> void:
	for ch in phone_content.get_children():
		ch.queue_free()
	var c := Game.active_char()
	match tab:
		"Texts":
			var texts: Array = c["phone"]["texts"]
			if texts.is_empty():
				phone_content.add_child(_ptext("No texts yet. People will text you when the story moves."))
			for t in texts:
				phone_content.add_child(_ptext("%s [%s]: %s" % [t["from"], t["time"], t["text"]]))
		"Contacts":
			for contact in c["phone"]["contacts"]:
				var b := _btn("Call %s" % contact)
				b.pressed.connect(Callable(self, "_on_call").bind(String(contact)))
				phone_content.add_child(b)
			phone_content.add_child(_ptext("Contacts are earned — meet people first."))
		"Map":
			phone_content.add_child(_ptext("You are in %s. Battery %.0f%%." % [GameData.DISTRICTS[String(Game.world["district"])]["name"], float(c["phone"]["battery"])]))
			for d in PhoneSystem.districts_list():
				var b := _btn("Ride to %s ($%.2f)" % [d["name"], GameData.CTA_FARE])
				b.pressed.connect(Callable(self, "_on_travel_to").bind(String(d["id"])))
				phone_content.add_child(b)
		"Money":
			phone_content.add_child(_ptext("Cash: $%.2f" % float(c["cash"])))
			phone_content.add_child(_ptext("Rent: %s — due in %d days" % [c["home"], int(Game.world["rent_due_in_days"])]))
			phone_content.add_child(_ptext("Job: %s" % (GameData.job_by_id(String(c["job"]))["title"] if String(c["job"]) != "" else "none")))
			phone_content.add_child(_ptext("Rank: %s · Reputation %d · Respect %d · Fear %d" % [Game.rank_name(Game.active), int(c["rep"]), int(c["respect"]), int(c["fear"])]))
		"Camera":
			var b := _btn("Take photo here")
			b.pressed.connect(Callable(self, "_on_photo"))
			phone_content.add_child(b)
			for ph in c["phone"]["photos"]:
				phone_content.add_child(_ptext("%s — %s" % [ph["label"], ph["time"]]))
			phone_content.add_child(_ptext("Photos have times and places attached. So does everything you shoot."))

func _ptext(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(480, 0)
	return l

func _on_call(contact_name: String) -> void:
	var res := PhoneSystem.call_contact(contact_name)
	Game.emit_signal("toast", String(res.get("msg", "")))
	_on_phone_tab("Texts")

func _on_photo() -> void:
	var label := "26th St — %s" % GameData.DISTRICTS[String(Game.world["district"])]["name"]
	Game.phone_take_photo(label)
	Game.emit_signal("toast", "Photo taken: %s" % label)
	_on_phone_tab("Camera")

# ---------------------------------------------------------------- jail
func _build_jail() -> void:
	jail_panel = _panel("Cook County Jail")
	var vb := _panel_vbox(jail_panel)
	jail_info = Label.new()
	jail_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	jail_info.custom_minimum_size = Vector2(480, 60)
	vb.add_child(jail_info)
	jail_choices = VBoxContainer.new()
	vb.add_child(jail_choices)

func open_jail_panel() -> void:
	close_panels()
	jail_panel.visible = true
	jail_open = true
	jail_info.text = "Charge: %s · Bond: $%.2f (10%% = $%.2f) · Days left: %d\nServing time is playable: work, yard, reading, or plan." % [
		Game.jail.get("charge", ""), float(Game.jail.get("bond", 0.0)), float(Game.jail.get("bond", 0.0)) * 0.10, int(Game.jail.get("days_left", 0))]
	for ch in jail_choices.get_children():
		ch.queue_free()
	var bond := _btn("Pay bond (10%%)")
	bond.pressed.connect(Callable(self, "_on_jail_bond"))
	jail_choices.add_child(bond)
	for choice in [["Work assignment", "work"], ["Yard", "yard"], ["Read", "read"], ["Plan an escape", "plan"]]:
		var b := _btn("Serve a day: %s" % choice[0])
		b.pressed.connect(Callable(self, "_on_jail_day").bind(String(choice[1])))
		jail_choices.add_child(b)
	var brk := _btn("Attempt breakout (risky)")
	brk.pressed.connect(Callable(self, "_on_jail_breakout"))
	jail_choices.add_child(brk)
	Game.paused = true

func _on_jail_bond() -> void:
	var res := JailSystem.pay_bond()
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(res.get("ok", false)):
		close_panels()
	else:
		open_jail_panel()

func _on_jail_day(choice: String) -> void:
	var res := JailSystem.serve_day(choice)
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(Game.jail["in_jail"]):
		open_jail_panel()
	else:
		close_panels()

func _on_jail_breakout() -> void:
	var res := JailSystem.breakout_attempt()
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(Game.jail["in_jail"]):
		open_jail_panel()
	else:
		close_panels()

# ---------------------------------------------------------------- pause / start / ending
func _build_pause() -> void:
	pause_panel = _panel("Paused")
	var vb := _panel_vbox(pause_panel)
	# v1.2.0: menu buttons are focusable so a gamepad can drive them
	# (Start opens this menu, d-pad moves, Cross presses). Resume grabs
	# focus on open. Inventory lives here on purpose: it has no free
	# standard pad button, so the pause menu is the gamepad path to it
	# (and to Save, same reason).
	var resume := _btn("Resume", true)
	_pause_resume_btn = resume
	resume.pressed.connect(toggle_pause)
	vb.add_child(resume)
	var inv := _btn("Inventory", true)
	inv.pressed.connect(Callable(self, "_on_btn_inventory"))
	vb.add_child(inv)
	var save := _btn("Save game", true)
	save.pressed.connect(Callable(self, "_on_btn_save"))
	vb.add_child(save)
	var gyro := _btn("Gyro look: OFF", true)
	gyro.pressed.connect(Callable(self, "_on_toggle_gyro").bind(gyro))
	vb.add_child(gyro)
	var vr := _btn("Cardboard split view: OFF", true)
	vr.pressed.connect(Callable(self, "_on_toggle_vr").bind(vr))
	vb.add_child(vr)
	var cinema := _btn("Cinema: ON", true)
	_cinema_btn = cinema
	cinema.pressed.connect(Callable(self, "_on_toggle_cinema").bind(cinema))
	vb.add_child(cinema)
	# v1.3.0: brightness slider — writes Game.settings["brightness"]
	# (range 0.7–1.5, default 1.0; the key itself is added by the
	# settings builder). The sky controller applies it live; the
	# value rides in the game save with the rest of settings.
	var bright_row := HBoxContainer.new()
	var bright_lab := Label.new()
	bright_lab.text = "Brightness"
	bright_lab.custom_minimum_size = Vector2(140, 0)
	bright_row.add_child(bright_lab)
	var slider := HSlider.new()
	slider.min_value = 0.7
	slider.max_value = 1.5
	slider.step = 0.05
	slider.value = float(Game.settings.get("brightness", 1.0))
	slider.custom_minimum_size = Vector2(280, 0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_NONE
	_brightness_slider = slider
	slider.value_changed.connect(Callable(self, "_on_brightness_changed"))
	bright_row.add_child(slider)
	_brightness_label = Label.new()
	_brightness_label.custom_minimum_size = Vector2(48, 0)
	bright_row.add_child(_brightness_label)
	vb.add_child(bright_row)
	_update_brightness_label()
	var menu := _btn("Main menu", true)
	menu.pressed.connect(Callable(self, "_on_main_menu"))
	vb.add_child(menu)
	var quit := _btn("Quit", true)
	quit.pressed.connect(func() -> void: get_tree().quit())
	vb.add_child(quit)

func toggle_pause() -> void:
	if main != null and main.menu_open:
		return
	if pause_panel.visible:
		close_panels()
	else:
		close_panels()
		pause_panel.visible = true
		Game.paused = true
		if _brightness_slider != null:
			_brightness_slider.value = float(Game.settings.get("brightness", 1.0))
		if _pause_resume_btn != null:
			_pause_resume_btn.call_deferred("grab_focus")

func _on_brightness_changed(v: float) -> void:
	# v1.3.0 integration: route through Game.set_brightness so the
	# value is clamped AND persisted to user://trenches_settings.cfg
	# (writing the dict directly would lose it on the next launch).
	Game.set_brightness(v)
	_update_brightness_label()

func _update_brightness_label() -> void:
	if _brightness_label != null:
		_brightness_label.text = "%.2f" % float(Game.settings.get("brightness", 1.0))

func _on_toggle_gyro(b: Button) -> void:
	Game.settings["gyro"] = not bool(Game.settings.get("gyro", false))
	b.text = "Gyro look: %s" % ("ON" if bool(Game.settings["gyro"]) else "OFF")
	Game.emit_signal("toast", "Gyro look %s." % ("on — tilt the phone to look" if bool(Game.settings["gyro"]) else "off"))

func _on_toggle_vr(b: Button) -> void:
	Game.settings["vr"] = not bool(Game.settings.get("vr", false))
	b.text = "Cardboard split view: %s" % ("ON" if bool(Game.settings["vr"]) else "OFF")
	vr_root.visible = bool(Game.settings["vr"])
	Game.emit_signal("toast", "Cardboard split view %s. Seated play, instant exit with the same button." % ("on" if bool(Game.settings["vr"]) else "off"))

func _on_main_menu() -> void:
	close_panels()
	show_start_menu()

func _build_start() -> void:
	# v1.2.3: the start poster (start_bg) and its scrim are GONE —
	# John's order Dec 8, 20:21 CST: "just take out the picture from
	# the start, I cant get passed it." The v1.2.1 layering fix put the
	# menu above the picture and passed headless probes, but on his
	# phone the picture still blocked him, so the picture is deleted
	# outright: no texture loaded, no node added, nothing behind or
	# over the menu. The start screen is now a clean menu only.
	# (The texture file res://textures/start_screen.jpg still exists
	# on disk, unused; nothing loads it anymore.)
	start_panel = _panel("Welcome to the Trenches")
	start_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	start_panel.position = Vector2(0, -24)
	var vb := _panel_vbox(start_panel)
	# John's exact words (JGA Enterprises, 23:51 CST — the opening
	# screen carries them verbatim, over the poster art).
	var opening := Label.new()
	opening.text = "From the mind of John Arenz of JGA Enterprises brings Elegance with Consequences — Welcome to the Trenches: Chicago Barrios."
	opening.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	opening.custom_minimum_size = Vector2(480, 60)
	opening.add_theme_font_size_override("font_size", 18)
	opening.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
	vb.add_child(opening)
	var sub := Label.new()
	sub.text = "Chicago Barrios — summer 2015. Little Village, 26th Street.\nMarcus + Renee. $500 each. One summer. The city remembers."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(480, 60)
	vb.add_child(sub)
	# Headline differentiator (John, 23:00 CST): GTA 6 is NOT in VR —
	# this is. The three ways to play stay on the menu, never buried
	# in settings.
	var headline := Label.new()
	headline.text = "GTA 6 isn't in VR. This is."
	headline.add_theme_font_size_override("font_size", 20)
	headline.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	vb.add_child(headline)
	var cont := _btn("Continue", true)
	_start_continue_btn = cont
	cont.pressed.connect(Callable(self, "_on_continue"))
	vb.add_child(cont)
	var newg := _btn("New game", true)
	_start_new_btn = newg
	newg.pressed.connect(Callable(self, "_on_new_game"))
	vb.add_child(newg)
	var ver := Label.new()
	ver.text = "Version 1.2.0"
	ver.add_theme_font_size_override("font_size", 16)
	vb.add_child(ver)
	var mode_lab := Label.new()
	mode_lab.text = "HOW DO YOU PLAY? — pick one:"
	mode_lab.add_theme_font_size_override("font_size", 18)
	vb.add_child(mode_lab)
	var mode_row := HBoxContainer.new()
	_mode_flat_btn = _btn("FLAT (phone)", true)
	_mode_flat_btn.custom_minimum_size = Vector2(160, 64)
	_mode_flat_btn.pressed.connect(Callable(self, "_on_mode_flat"))
	mode_row.add_child(_mode_flat_btn)
	_mode_cardboard_btn = _btn("CARDBOARD ($5 viewer)", true)
	_mode_cardboard_btn.custom_minimum_size = Vector2(200, 64)
	_mode_cardboard_btn.pressed.connect(Callable(self, "_on_mode_cardboard"))
	mode_row.add_child(_mode_cardboard_btn)
	_mode_vr_btn = _btn("HEADSET (OpenXR)", true)
	_mode_vr_btn.custom_minimum_size = Vector2(180, 64)
	_mode_vr_btn.pressed.connect(Callable(self, "_on_mode_headset"))
	mode_row.add_child(_mode_vr_btn)
	vb.add_child(mode_row)
	# v1.2.0: cinema presentation toggle (vignette + film grain +
	# letterbox), default ON. The same switch lives on the pause menu.
	var cinema := _btn("Cinema: ON", true)
	_cinema_start_btn = cinema
	cinema.pressed.connect(Callable(self, "_on_toggle_cinema").bind(cinema))
	vb.add_child(cinema)
	mode_note = Label.new()
	mode_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_note.custom_minimum_size = Vector2(480, 30)
	vb.add_child(mode_note)
	start_echoes = Label.new()
	start_echoes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_echoes.custom_minimum_size = Vector2(480, 40)
	vb.add_child(start_echoes)
	var help := Label.new()
	_start_help_label = help
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(480, 60)
	vb.add_child(help)
	_refresh_start_help(connected_pad_family())
	_refresh_mode_buttons()

func _refresh_start_help(fam: String) -> void:
	# v1.2.1: the start-menu hints follow the connected pad, so a
	# PlayStation player sees PS prompts instead of keyboard keys.
	# Same words pad_button_label uses (Cross/Square/Triangle/Circle).
	if _start_help_label == null:
		return
	match fam:
		"playstation":
			_start_help_label.text = "PS pad: left stick move · right stick look · Cross jump · Square interact · Triangle switch · Circle reload · R1 swap weapon · L2 aim · R2 fire · Share phone · Options pause. Touch + keyboard still work."
		"xbox":
			_start_help_label.text = "Xbox pad: left stick move · right stick look · A jump · X interact · Y switch · B reload · RB swap weapon · LT aim · RT fire · View phone · Start pause. Touch + keyboard still work."
		_:
			_start_help_label.text = "Move: WASD / arrows / left stick · Look: mouse / right-side drag / gyro · Interact: E · Switch: C · Save: F · Phone: Q · Camera: V · Pistol: 1 · Knife: 2 · Reload: R · Fire: click / Fire button"

func _refresh_mode_buttons() -> void:
	var mode := Game.play_mode()
	if _mode_flat_btn != null:
		_mode_flat_btn.modulate = Color(1, 1, 1) if mode == "flat" else Color(0.6, 0.6, 0.6)
	if _mode_cardboard_btn != null:
		_mode_cardboard_btn.modulate = Color(1, 1, 1) if mode == "cardboard" else Color(0.6, 0.6, 0.6)
	if _mode_vr_btn != null:
		_mode_vr_btn.modulate = Color(1, 1, 1) if mode == "vr" else Color(0.6, 0.6, 0.6)

func _on_mode_flat() -> void:
	Game.set_play_mode("flat")
	_refresh_mode_buttons()
	if mode_note != null:
		mode_note.text = "Flat mode — the game as it stands, on the phone."

func _on_mode_cardboard() -> void:
	# CARDBOARD ($5 viewer): stereo split-screen + gyro head look.
	# No XR runtime, no headset store — any cheap phone viewer works.
	Game.set_play_mode("cardboard")
	_refresh_mode_buttons()
	if mode_note != null:
		mode_note.text = "Cardboard — slip the phone into a $5 viewer. Stereo split-screen + gyro look. 3DOF head turns; move and act with the controller."

func _on_mode_headset() -> void:
	Game.set_play_mode("vr")
	_refresh_mode_buttons()
	if mode_note != null:
		mode_note.text = "Headset — needs a real OpenXR headset; plays flat if none is found."

func _on_mode_vr() -> void:
	# Old name for the headset button — kept so nothing that called it breaks.
	_on_mode_headset()

func show_mode_note(text: String) -> void:
	if mode_note != null:
		mode_note.text = text

func enable_cardboard(v: bool) -> void:
	# Cardboard stereo: the split view (two eye cameras) on or off.
	# This is the same split view the in-game Cardboard toggle uses.
	Game.settings["vr"] = v
	if vr_root != null:
		vr_root.visible = v

func show_start_menu() -> void:
	close_panels()
	hide_loading()
	if main != null:
		main.menu_open = true
	# The menu is flat, always: the opaque stereo viewports would
	# cover the poster and the buttons in Cardboard mode. Stereo
	# comes back on Continue / New game via _maybe_start_vr.
	if vr_root != null:
		vr_root.visible = false
	start_panel.visible = true
	# v1.2.1: the menu must draw above every backdrop/overlay node in
	# root, no matter what else was added since _ready(). Raising it
	# here makes the layering hold at runtime, not just at build.
	root.move_child(start_panel, root.get_child_count() - 1)
	# v1.2.3: no poster/scrim anymore — nothing to show here.
	if Game.legacy_echoes.is_empty():
		start_echoes.text = ""
	else:
		var lines := ["The city remembers past lives:"]
		for e in Game.legacy_echoes:
			lines.append("- %s: %s, %s, $%.0f" % [e["name"], e["ending"], e["rank"], float(e["cash"])])
		start_echoes.text = "\n".join(lines)
	# v1.1.1: the old code did _panel_vbox(start_panel).get_child(1)
	# to hide the Continue button, but child 1 is the opening-words
	# label (child 0 is the panel title added by _panel(); Continue is
	# child 4) — so it hid the subtitle whenever there was no save and
	# never hid Continue. Target the button by reference instead.
	if _start_continue_btn != null:
		_start_continue_btn.visible = Game.save_exists
	_refresh_mode_buttons()
	# v1.2.0: a gamepad has nowhere to go without a focused button —
	# focus Continue when there is a save, New game otherwise.
	if _start_continue_btn != null and _start_continue_btn.visible:
		_start_continue_btn.call_deferred("grab_focus")
	elif _start_new_btn != null:
		_start_new_btn.call_deferred("grab_focus")
	if mode_note != null:
		match Game.play_mode():
			"cardboard":
				mode_note.text = "Cardboard — slip the phone into a $5 viewer. Stereo split-screen + gyro look."
			"vr":
				mode_note.text = "Headset — needs a real OpenXR headset; plays flat if none is found."

func hide_start_menu() -> void:
	start_panel.visible = false
	# v1.2.3: no poster/scrim anymore — nothing to hide here.

func _build_loading() -> void:
	# v1.1.1: shown while the world boots behind Continue / New game.
	# The menu itself appears on the first frame; this only covers the
	# one-time loading hitch after the player picks. Lives on root
	# (mouse-filter IGNORE) so it never swallows a tap.
	_loading_label = Label.new()
	_loading_label.text = "Loading Little Village…"
	_loading_label.add_theme_font_size_override("font_size", 28)
	_loading_label.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
	_loading_label.set_anchors_preset(Control.PRESET_CENTER)
	_loading_label.visible = false
	root.add_child(_loading_label)

func show_loading() -> void:
	if _loading_label != null:
		_loading_label.visible = true

func hide_loading() -> void:
	if _loading_label != null:
		_loading_label.visible = false

func _on_continue() -> void:
	if main == null:
		return
	# v1.1.1: continue_game() returns void now (it awaits two frames
	# for the loading label to paint; a non-awaiting caller would get
	# a GDScriptFunctionState, not the result). The failure toast is
	# emitted inside continue_game().
	main.continue_game()

func _on_new_game() -> void:
	if main == null:
		return
	main.start_new_game()

func _build_ending() -> void:
	ending_panel = _panel("New Year's Day, 2016")
	var vb := _panel_vbox(ending_panel)
	ending_text = Label.new()
	ending_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_text.custom_minimum_size = Vector2(480, 200)
	vb.add_child(ending_text)
	var again := _btn("New game+ (the city remembers)")
	again.pressed.connect(Callable(self, "_on_new_game"))
	vb.add_child(again)
	var menu := _btn("Main menu")
	menu.pressed.connect(Callable(self, "_on_main_menu"))
	vb.add_child(menu)

func show_ending() -> void:
	close_panels()
	ending_panel.visible = true
	var lines := ["The year turns. The Ledger reads your life back to you.\n"]
	for cid in ["marcus", "renee"]:
		var c: Dictionary = Game.characters[cid]
		lines.append("%s — %s · Rank %s · $%.0f · %d shifts · %d arrests · %d days in jail" % [
			c["name"], Game.compute_ending(cid), Game.rank_name(cid), float(c["cash"]),
			int(c["shifts_worked"]), int(c["record"]["arrests"]), int(c["record"]["jail_days"])])
	lines.append("\nLegacy: the next run carries echoes — a mural, a shop name, a reputation that arrives before you do. Never money. Only memory.")
	ending_text.text = "\n".join(lines)
	Game.paused = true

# ---------------------------------------------------------------- VR
func _build_vr() -> void:
	vr_root = Control.new()
	vr_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr_root.visible = false
	add_child(vr_root)
	var split := HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr_root.add_child(split)
	var vp_size := Vector2(640, 720)
	vr_vp_l = SubViewport.new()
	vr_vp_l.size = vp_size
	vr_vp_l.world_3d = get_viewport().world_3d
	vr_cam_l = Camera3D.new()
	vr_cam_l.fov = 70.0
	vr_cam_l.near = 0.05
	vr_cam_l.far = 400.0
	vr_cam_l.current = true
	vr_vp_l.add_child(vr_cam_l)
	var cont_l := SubViewportContainer.new()
	cont_l.add_child(vr_vp_l)
	cont_l.stretch = true
	split.add_child(cont_l)
	vr_vp_r = SubViewport.new()
	vr_vp_r.size = vp_size
	vr_vp_r.world_3d = get_viewport().world_3d
	vr_cam_r = Camera3D.new()
	vr_cam_r.fov = 70.0
	vr_cam_r.near = 0.05
	vr_cam_r.far = 400.0
	vr_cam_r.current = true
	vr_vp_r.add_child(vr_cam_r)
	var cont_r := SubViewportContainer.new()
	cont_r.add_child(vr_vp_r)
	cont_r.stretch = true
	split.add_child(cont_r)
	var exit_b := _btn("Exit VR")
	exit_b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	exit_b.pressed.connect(Callable(self, "_on_exit_vr"))
	vr_root.add_child(exit_b)
	move_child(vr_root, 0)
	# Stereo renders BEHIND the HUD (index 0): with the split view on
	# top, every panel (dialogue, shop, pause) would be invisible in
	# Cardboard and the game unplayable. Behind the HUD the world is
	# still stereo (two eye viewports) and the flat UI stays readable
	# and tappable over it — the same fixed-overlay pattern Cardboard
	# apps use. The Exit VR button sits bottom-center, clear of the
	# joystick (left) and button column (right).

func _on_exit_vr() -> void:
	Game.settings["vr"] = false
	vr_root.visible = false

# ---------------------------------------------------------------- inventory
func _build_inventory() -> void:
	inventory_panel = _panel("Inventory")
	var vb := _panel_vbox(inventory_panel)
	inventory_list = VBoxContainer.new()
	vb.add_child(inventory_list)
	var close := _btn("Close", true)
	_inventory_close_btn = close
	close.pressed.connect(close_panels)
	vb.add_child(close)

func toggle_inventory() -> void:
	if inventory_panel.visible:
		close_panels()
		return
	open_inventory()

func open_inventory() -> void:
	close_panels()
	inventory_panel.visible = true
	for ch in inventory_list.get_children():
		ch.queue_free()
	var c := Game.active_char()
	inventory_list.add_child(_ptext("Cash: $%.2f · Banked: $%.2f · Unfenced loot: $%.2f · Rank: %s · Lifestyle: %s · Home: %s · Car: %s" % [
		float(c["cash"]), float(c.get("banked", 0.0)), float(c.get("loot", 0.0)),
		Game.rank_name(Game.active), Game.lifestyle_tier(), String(c["home"]),
		String(c["car"]) if String(c["car"]) != "" else "none"]))
	inventory_list.add_child(_ptext("Energy %.0f · Hunger %.0f · Hygiene %.0f · Health %d" % [
		float(c["needs"]["energy"]), float(c["needs"]["hunger"]), float(c["needs"]["hygiene"]), int(c["skills"]["health"])]))
	var clues: Array = c.get("clues", [])
	var heat_line := "Heat: %d stars — clues: %s" % [Game.wanted_stars(), ", ".join(clues) if not clues.is_empty() else "none"]
	if String(c.get("search_zone", "")) != "":
		heat_line += " · Search in %s" % String(c["search_zone"])
	if bool(c.get("masked", false)):
		heat_line += " · Masked"
	inventory_list.add_child(_ptext(heat_line))
	if not clues.is_empty() or bool(c.get("masked", false)):
		var hrow := HBoxContainer.new()
		if clues.has("face") or not bool(c.get("masked", false)):
			var mask := _btn("Mask up")
			mask.pressed.connect(Callable(self, "_on_mask_up"))
			hrow.add_child(mask)
		if clues.has("outfit"):
			var outfit := _btn("Change outfit")
			outfit.pressed.connect(Callable(self, "_on_change_outfit"))
			hrow.add_child(outfit)
		if clues.has("plate"):
			var swap := _btn("Swap car")
			swap.pressed.connect(Callable(self, "_on_swap_vehicle"))
			hrow.add_child(swap)
		if hrow.get_child_count() > 0:
			inventory_list.add_child(hrow)
	# Weapons.
	inventory_list.add_child(_ptext("— Weapons —"))
	for wid in ["pistol", "knife"]:
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = Weapons.weapon_label(c, wid)
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var owned := false
		if wid == "pistol":
			owned = bool(c["weapons"]["pistol"]["owned"])
		else:
			owned = bool(c["weapons"]["knife"]["owned"])
		if owned:
			var eq := _btn("Equip")
			eq.pressed.connect(Callable(self, "_on_equip_weapon").bind(wid))
			row.add_child(eq)
		inventory_list.add_child(row)
	# Items.
	inventory_list.add_child(_ptext("— Items —"))
	var inv: Array = c["inventory"]
	if inv.is_empty():
		inventory_list.add_child(_ptext("Nothing carried. Buy food, clothes and gear at the shops."))
	for iid in inv:
		var item := GameData.item_by_id(String(iid))
		if item.is_empty():
			continue
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.text = String(item["name"])
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		if String(item.get("kind", "")) == "food":
			var eat := _btn("Eat")
			eat.pressed.connect(Callable(self, "_on_eat_item").bind(String(iid)))
			row.add_child(eat)
		inventory_list.add_child(row)
	Game.paused = true
	# v1.2.0: gamepad path out of the inventory (opened from the pause
	# menu, which is how a pad reaches Inventory at all).
	if _inventory_close_btn != null:
		_inventory_close_btn.call_deferred("grab_focus")

func _on_mask_up() -> void:
	Game.mask_up()
	Game.emit_signal("toast", "Mask up. They can't make your face now.")
	open_inventory()

func _on_change_outfit() -> void:
	Game.change_outfit()
	Game.emit_signal("toast", "Changed outfit. The fit is gone.")
	open_inventory()

func _on_swap_vehicle() -> void:
	Game.swap_vehicle()
	Game.emit_signal("toast", "Swapped the car. The plate is gone.")
	open_inventory()

func _on_equip_weapon(wid: String) -> void:
	if main != null:
		main._do_weapon(wid)
	open_inventory()

func _on_eat_item(item_id: String) -> void:
	var c := Game.active_char()
	var item := GameData.item_by_id(item_id)
	if item.is_empty():
		return
	c["inventory"].erase(item_id)
	c["needs"]["hunger"] = clampf(float(c["needs"]["hunger"]) + float(item.get("hunger", 0)), 0.0, 100.0)
	Game.ledger_append("ITEM_USED", {"character": Game.active, "item": item_id})
	Game.emit_signal("toast", "Ate %s. Hunger %.0f." % [item["name"], float(c["needs"]["hunger"])])
	open_inventory()

# ---------------------------------------------------------------- v1.1 panels
func _build_generic() -> void:
	generic_panel = _panel("Panel")
	var vb := _panel_vbox(generic_panel)
	generic_list = VBoxContainer.new()
	vb.add_child(generic_list)
	var close := _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func _open_generic(title: String) -> VBoxContainer:
	close_panels()
	_panel_vbox(generic_panel).get_child(0).text = title
	generic_panel.visible = true
	for ch in generic_list.get_children():
		ch.queue_free()
	Game.paused = true
	return generic_list

func _generic_row(list: VBoxContainer, text: String, btn_text: String, cb: Callable) -> void:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = text
	lab.custom_minimum_size = Vector2(320, 0)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lab)
	if btn_text != "":
		var b := _btn(btn_text)
		b.pressed.connect(cb)
		row.add_child(b)
	list.add_child(row)

func open_garage(garage_id: String) -> void:
	var list := _open_generic("Garage — %s" % garage_id)
	var stored: Array = Game.garage_cars(garage_id)
	if stored.is_empty():
		_generic_row(list, "No cars stored here yet. Drive one to the door and use Store.", "", Callable())
	else:
		for e in stored:
			var ed: Dictionary = e
			var car_e: Dictionary = ed.get("car", {})
			_generic_row(list, "%s — %s, damage %.0f%%" % [String(car_e.get("car_name", car_e.get("car_id", "?"))), String(car_e.get("paint_color", "stock")), float(car_e.get("damage", 0.0))], "Retrieve", Callable(self, "_on_retrieve_car").bind(garage_id, int(ed.get("index", 0))))
	if main != null and main._garage_arrival_car != null:
		_generic_row(list, "Car at the door: %s" % main._garage_arrival_car.car_name, "Store it", Callable(self, "_on_store_arrival_car").bind(garage_id))

func _on_retrieve_car(garage_id: String, idx: int) -> void:
	var res := Game.retrieve_car(idx)
	Game.emit_signal("toast", String(res.get("msg", "Car retrieved.")))
	if bool(res.get("ok", false)) and main != null:
		var entry: Dictionary = res.get("car", {})
		main.spawn_retrieved_car(String(entry.get("car_id", "tired_sedan")))
	open_garage(garage_id)

func _on_store_arrival_car(garage_id: String) -> void:
	if main == null or main._garage_arrival_car == null:
		return
	var res := Game.store_car(main._garage_arrival_car.to_stored(garage_id), garage_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	main._garage_arrival_car.queue_free()
	main._garage_arrival_car = null
	open_garage(garage_id)

func open_customize() -> void:
	var list := _open_generic("Customize — garage")
	var stored: Array = Game.garage_cars("garage_home")
	if stored.is_empty():
		_generic_row(list, "No stored car to customize. Buy one at the car shop first.", "", Callable())
		return
	for e in stored:
		var ed: Dictionary = e
		var idx := int(ed.get("index", 0))
		var car_e: Dictionary = ed.get("car", {})
		var label := "%s — %s" % [String(car_e.get("car_name", car_e.get("car_id", "?"))), String(car_e.get("paint_color", "stock"))]
		_generic_row(list, label + " — paint $150", "Paint", Callable(self, "_on_customize_car").bind(idx, "paint", "red", 150.0))
		_generic_row(list, label + " — rims $200", "Rims", Callable(self, "_on_customize_car").bind(idx, "rims", "chrome", 200.0))
		_generic_row(list, label + " — hydraulics $300", "Hydraulics", Callable(self, "_on_customize_car").bind(idx, "hydraulics", "", 300.0))
		_generic_row(list, label + " — engine upgrade $500", "Engine", Callable(self, "_on_customize_car").bind(idx, "upgrade", "engine", 500.0))
		_generic_row(list, label + " — repair $%.0f" % (float(car_e.get("damage", 0.0)) * 1.5), "Repair", Callable(self, "_on_repair_stored_car").bind(idx))

func _on_customize_car(idx: int, kind: String, opt: String, price: float) -> void:
	var res := Game.customize_car(idx, kind, opt, price)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_customize()

func _on_repair_stored_car(idx: int) -> void:
	var res := Game.repair_stored_car(idx)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_customize()

func open_car_shop() -> void:
	var list := _open_generic("Car shop — buy with clean cash")
	for cd in GameData.CARS:
		var price := float(cd["price"]) * Game.price_modifier("carshop")
		_generic_row(list, "%s — $%.0f (top %d)" % [String(cd["name"]), price, int(cd["top_speed"])], "Buy", Callable(self, "_on_buy_car_shop").bind(String(cd["id"])))

func _on_buy_car_shop(car_id: String) -> void:
	var res := Game.buy_car_shop(car_id, "garage_home")
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_car_shop()

func open_outfit() -> void:
	var list := _open_generic("Outfits — changing sheds the outfit/face clue")
	for o in GameData.OUTFITS:
		var oid := String(o["id"])
		var owned := (Game.active_char().get("owned_outfits", []) as Array).has(oid)
		var worn := String(Game.active_char().get("outfit", "street")) == oid
		var label := "%s — %s" % [String(o["name"]), String(o.get("desc", ""))]
		if worn:
			label += " (wearing)"
		elif owned:
			label += " (owned)"
		else:
			label += " — $%.0f" % float(o.get("price", 0.0))
		_generic_row(list, label, "Wear" if owned or worn else "Buy", Callable(self, "_on_outfit").bind(oid))

func _on_outfit(oid: String) -> void:
	var res := Game.buy_outfit(oid)
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(res.get("ok", false)) and main != null:
		main._apply_character_look()
	open_outfit()

func open_stash() -> void:
	var list := _open_generic("Stash — pocket / banked / unfenced")
	var c := Game.active_char()
	_generic_row(list, "Pocket: $%.2f · Banked: $%.2f · Unfenced loot: $%.2f" % [float(c["cash"]), float(c.get("banked", 0.0)), float(c.get("loot", 0.0))], "", Callable())
	_generic_row(list, "Deposit $100 to the stash", "Deposit", Callable(self, "_on_stash").bind(100.0))
	_generic_row(list, "Withdraw $100 from the stash", "Withdraw", Callable(self, "_on_stash").bind(-100.0))

func _on_stash(amount: float) -> void:
	var res: Dictionary
	if amount > 0.0:
		res = Game.stash_deposit("safehouse", amount)
	else:
		res = Game.stash_withdraw("safehouse", -amount)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_stash()

func open_gun_shop() -> void:
	var list := _open_generic("Gun shop — licensed + black market")
	for shop_id in GameData.GUN_SHOPS:
		var gs: Dictionary = GameData.GUN_SHOPS[shop_id]
		_generic_row(list, "%s — %s (markup %.0f%%, heat risk %d)" % [String(gs.get("name", shop_id)), String(gs.get("desc", "")), float(gs.get("markup", 1.0)) * 100.0 - 100.0, int(gs.get("heat_risk", 0))], "", Callable())
		for wid in gs.get("stock", []):
			var w: Dictionary = GameData.WEAPONS.get(String(wid), {})
			if w.is_empty():
				continue
			var price := float(w.get("price", 0.0)) * float(gs.get("markup", 1.0))
			_generic_row(list, "%s — $%.0f (dmg %d, mag %d)" % [String(w.get("name", wid)), price, int(w.get("damage", 0)), int(w.get("mag", 0))], "Buy", Callable(self, "_on_buy_weapon").bind(String(wid), shop_id))
	# Attachments + upgrades for the current weapon.
	var cur := ""
	if main != null:
		cur = main.player_node.current_weapon
	if cur != "" and cur != "none":
		_generic_row(list, "Attachments for %s:" % cur, "", Callable())
		for aid in GameData.ATTACHMENTS:
			var a: Dictionary = GameData.ATTACHMENTS[aid]
			_generic_row(list, "%s — $%.0f (%s)" % [String(a.get("name", aid)), float(a.get("price", 0.0)), String(a.get("effect", ""))], "Buy", Callable(self, "_on_buy_attachment").bind(cur, aid))
		_generic_row(list, "Upgrade damage (tiered, $150/$300/$600)", "Upgrade", Callable(self, "_on_upgrade_weapon").bind(cur, "damage"))

func _on_buy_weapon(wid: String, shop_id: String) -> void:
	var res := Game.buy_weapon(wid, shop_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_gun_shop()

func _on_buy_attachment(wid: String, aid: String) -> void:
	var res := Game.buy_attachment(wid, aid)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_gun_shop()

func _on_upgrade_weapon(wid: String, path: String) -> void:
	var res := Game.upgrade_weapon(wid, path)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_gun_shop()

func open_tattoo() -> void:
	var list := _open_generic("Ink & Soul — every mark means something")
	for design in ["26th", "rose", "skull"]:
		var desc: String = {"26th": "+5 rep", "rose": "+5 friend (Rosa)", "skull": "+5 fear"}.get(design, "")
		_generic_row(list, "Tattoo: %s — $80 (%s)" % [design, desc], "Get ink", Callable(self, "_on_tattoo").bind(design))

func _on_tattoo(design: String) -> void:
	var res := Game.get_tattoo(design)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_tattoo()

func open_letters() -> void:
	var list := _open_generic("Safehouse mailbox — letters persist, re-read them")
	var letters: Array = Game.world.get("letters", [])
	if letters.is_empty():
		_generic_row(list, "No letters yet. The block writes when it has something to say.", "", Callable())
	else:
		for l in letters:
			var d: Dictionary = l
			_generic_row(list, "[%s] %s" % [String(d.get("kind", "?")), String(d.get("text", ""))], "", Callable())

func open_history_wall() -> void:
	var list := _open_generic("History Wall — Rosa's, photos of the block through the years")
	var deeds := 0
	for e in Game.ledger:
		if String((e as Dictionary).get("type", "")) in ["MISSION_COMPLETE", "BOSS_BEATEN", "BRANCH_COMPLETE", "BOOTSTRAP_COMPLETE", "BUSINESS_BOUGHT"]:
			deeds += 1
			_generic_row(list, "%s — %s" % [String(e.get("type", "")), String((e.get("data", {}) as Dictionary).get("character", ""))], "", Callable())
	if deeds == 0:
		_generic_row(list, "No deeds on the wall yet. Make some.", "", Callable())

func open_impound() -> void:
	var list := _open_generic("Impound lot — pay the fee or steal it back")
	var imp: Array = Game.world.get("impound", [])
	if imp.is_empty():
		_generic_row(list, "Nothing impounded. Keep it that way.", "", Callable())
	else:
		for i in range(imp.size()):
			var e: Dictionary = imp[i]
			_generic_row(list, "%s — retrieve $200" % String(e.get("car_name", e.get("car_id", "?"))), "Retrieve $200", Callable(self, "_on_retrieve_impound").bind(i))
			_generic_row(list, "%s — steal it back (30%% caught, +2 heat)" % String(e.get("car_name", e.get("car_id", "?"))), "Steal back", Callable(self, "_on_steal_back").bind(i))

func _on_retrieve_impound(idx: int) -> void:
	var res := Game.retrieve_impound(idx)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_impound()

func _on_steal_back(idx: int) -> void:
	var res := Game.steal_back_car(idx)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_impound()

func open_heist_board() -> void:
	var list := _open_generic("Heist planning board — pick crew / approach / driver")
	var plan: Dictionary = Game.world.get("heist_plan", {})
	if not plan.is_empty():
		_generic_row(list, "Active plan: %s (%s) — crew takes 40%%" % [String(plan.get("business", "?")), String(plan.get("style", "?"))], "", Callable())
	for bid in Game.shops:
		var shop: Dictionary = Game.shops[bid]
		if float(shop.get("cash", 0.0)) >= 100.0:
			_generic_row(list, "%s — till $%.0f" % [GameData.business_by_id(bid)["name"], float(shop.get("cash", 0.0))], "Plan loud ($100)", Callable(self, "_on_plan_heist").bind(bid, "loud"))
			_generic_row(list, "%s — till $%.0f" % [GameData.business_by_id(bid)["name"], float(shop.get("cash", 0.0))], "Plan quiet ($100)", Callable(self, "_on_plan_heist").bind(bid, "stealth"))

func _on_plan_heist(bid: String, style: String) -> void:
	var res := Game.plan_heist(bid, style)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_heist_board()

func open_safehouse_upgrades() -> void:
	var list := _open_generic("Safehouse upgrades — spend cash, protect the stash")
	var levels := {"security": "Stash security (raid protection)", "furniture": "Furniture (rest bonus)", "lookout": "Lookout (early warning)"}
	var prices := {"security": [500.0, 1000.0], "furniture": [200.0, 400.0], "lookout": [300.0, 600.0]}
	for kind in levels:
		var lvl := Game.safehouse_upgrade_level("safehouse", kind)
		var label := "%s — level %d/2" % [String(levels[kind]), lvl]
		if lvl >= 2:
			_generic_row(list, label + " (maxed)", "", Callable())
		else:
			_generic_row(list, label + " — next $%.0f" % float((prices[kind] as Array)[lvl]), "Upgrade", Callable(self, "_on_safehouse_upgrade").bind(kind))

func _on_safehouse_upgrade(kind: String) -> void:
	var res := Game.safehouse_upgrade("safehouse", kind)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_safehouse_upgrades()

func show_incoming_call(from_name: String, text: String) -> void:
	# An incoming call: Answer / Decline on the touch HUD. A call is a
	# real game event with a real effect — never a decorative popup.
	close_panels()
	_panel_vbox(generic_panel).get_child(0).text = "Incoming call"
	generic_panel.visible = true
	for ch in generic_list.get_children():
		ch.queue_free()
	var lab := Label.new()
	lab.text = "%s: %s" % [from_name, text]
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size = Vector2(480, 60)
	generic_list.add_child(lab)
	var ans := _btn("Answer")
	ans.pressed.connect(Callable(self, "_on_call_answer_btn"))
	generic_list.add_child(ans)
	var dec := _btn("Decline")
	dec.pressed.connect(Callable(self, "_on_call_decline_btn"))
	generic_list.add_child(dec)
	Game.paused = true

func _on_call_answer_btn() -> void:
	close_panels()
	if main != null:
		main._on_call_answer(String(Game.active_char()["flags"].get("incoming_call_from", "")))

func _on_call_decline_btn() -> void:
	close_panels()
	if main != null:
		main._on_call_decline(String(Game.active_char()["flags"].get("incoming_call_from", "")))

func set_music_manager(m: TrenchesMusicManager) -> void:
	_music_manager = m
	_refresh_radio()

func show_dj_line(line: String) -> void:
	if _dj_label != null:
		_dj_label.text = "DJ: %s" % line

func _refresh_radio() -> void:
	if _music_manager == null or _radio_label == null:
		return
	_radio_label.text = "%s — %s" % [_music_manager.station_name(), _music_manager.status_line()]

func show_glimpse(kind: String) -> void:
	# The braid as a playable mechanic: a glimpse of likely
	# consequences, clearly marked as a prediction, NEVER as fact.
	var list := _open_generic("GLIMPSE — a prediction, not a fact")
	var c := Game.active_char()
	var heat := int(c["heat"])
	var stars := Game.wanted_stars()
	if kind == "rob":
		_generic_row(list, "If you rob loud: +2 heat, the till is yours, the alarm brings cops in ~30 s.", "", Callable())
		_generic_row(list, "If you rob quiet: half the till, +0 heat if nobody sees you.", "", Callable())
		_generic_row(list, "Your heat now: %d (%d stars). A loud hit puts you at %d stars." % [heat, stars, mini(6, stars + 2)], "", Callable())
	else:
		_generic_row(list, "If you settle it: the beef ends, rep +5, no heat.", "", Callable())
		_generic_row(list, "If you spare them: they owe you — a favor later, maybe a tip.", "", Callable())
		_generic_row(list, "Your rep now: %d. The block is watching." % int(c["rep"]), "", Callable())

func toggle_photo_mode() -> void:
	# Photo mode: hide the HUD, free camera orbit around the player, a
	# few dusk filters, save the shot to the device gallery (for TikTok).
	_photo_mode = not _photo_mode
	root.visible = not _photo_mode
	if _photo_mode:
		Game.emit_signal("toast", "Photo mode — drag to orbit, tap again to exit. The shot saves to your gallery.")
	else:
		Game.phone_take_photo("26th St — dusk")
		Game.emit_signal("toast", "Shot saved to your gallery.")

func _build_crosshair() -> void:
	_crosshair = Label.new()
	_crosshair.text = "+"
	_crosshair.add_theme_font_size_override("font_size", 28)
	_crosshair.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.visible = false
	add_child(_crosshair)

func _build_red_vignette() -> void:
	_red_vignette = ColorRect.new()
	_red_vignette.color = Color(0.6, 0.0, 0.0, 0.25)
	_red_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_red_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_red_vignette.visible = false
	add_child(_red_vignette)

# ---------------------------------------------------------------- cinema (v1.2.0)
func _build_cinema() -> void:
	# Cinematic presentation within GL Compatibility limits: vignette
	# (radial gradient), film grain (blend-add noise shader, no screen
	# read), letterbox bars (~9% each, ~2.39:1 crop). Color grade lives
	# in the Environment adjustments (contrast 1.06 + saturation 1.12
	# + ACES tonemap, set for real by the graphics controllers in
	# v1.4.0).
	# No depth of field: it is not available in the Compatibility
	# renderer, so it is not claimed or faked. The whole presentation
	# is one "Cinema" switch, default ON, on the start and pause menus.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	# v1.4.0 cinema push: corner falloff 0.55 -> 0.62, a touch more filmic.
	grad.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.62)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 512
	gtex.height = 288
	_cinema_vignette = TextureRect.new()
	_cinema_vignette.texture = gtex
	_cinema_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinema_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_cinema_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cinema_vignette)
	var grain_shader := load("res://scripts/cinema_grain.gdshader") as Shader
	_cinema_grain = ColorRect.new()
	_cinema_grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinema_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = grain_shader
	# v1.2.1: set explicitly (0.05, was the shader default 0.045).
	# A parameter never set reads back null from
	# get_shader_parameter, so the value lives here in the open.
	mat.set_shader_parameter("strength", 0.05)
	_cinema_grain.material = mat
	root.add_child(_cinema_grain)
	_cinema_top = ColorRect.new()
	_cinema_top.color = Color(0, 0, 0, 1)
	_cinema_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cinema_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cinema_top)
	_cinema_bottom = ColorRect.new()
	_cinema_bottom.color = Color(0, 0, 0, 1)
	_cinema_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cinema_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cinema_bottom)
	get_viewport().size_changed.connect(_apply_cinema_size)
	_apply_cinema_size()
	set_cinema_enabled(Game.cinema_enabled())

func _apply_cinema_size() -> void:
	# Offsets, not size: both bars are *_WIDE (left anchor 0, right
	# anchor 1), so setting size gets overridden by the anchor layout
	# and logs a warning. Top bar: height via offset_bottom; bottom
	# bar: height via offset_top.
	var h := int(get_viewport().get_visible_rect().size.y * 0.09)
	if _cinema_top != null:
		_cinema_top.offset_bottom = h
	if _cinema_bottom != null:
		_cinema_bottom.offset_top = -h

func set_cinema_enabled(enabled: bool) -> void:
	for n in [_cinema_vignette, _cinema_grain, _cinema_top, _cinema_bottom]:
		if n != null:
			n.visible = enabled
	_refresh_cinema_buttons()

func _refresh_cinema_buttons() -> void:
	var label := "Cinema: %s" % ("ON" if Game.cinema_enabled() else "OFF")
	if _cinema_btn != null:
		_cinema_btn.text = label
	if _cinema_start_btn != null:
		_cinema_start_btn.text = label

func _on_toggle_cinema(_b: Button) -> void:
	Game.set_cinema(not Game.cinema_enabled())
	set_cinema_enabled(Game.cinema_enabled())
	Game.emit_signal("toast", "Cinema %s." % ("on — vignette, grain and letterbox" if Game.cinema_enabled() else "off"))

func show_toast(text: String, severity: String = "INFO") -> void:
	# Owner Pager severity (AVA governance): INFO white, ACTION amber,
	# URGENT orange, CRITICAL red.
	if toast_label == null:
		return
	toast_label.text = text
	match severity:
		"ACTION":
			toast_label.add_theme_color_override("font_color", Color(1, 0.8, 0.3))
		"URGENT":
			toast_label.add_theme_color_override("font_color", Color(1, 0.55, 0.15))
		"CRITICAL":
			toast_label.add_theme_color_override("font_color", Color(1, 0.25, 0.2))
		_:
			toast_label.add_theme_color_override("font_color", Color(1, 1, 1))
