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
		custom_minimum_size = Vector2(220, 220)
		mouse_filter = MOUSE_FILTER_STOP

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 90, Color(1, 1, 1, 0.12))
		draw_arc(c, 90, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
		draw_circle(c + value * 55.0, 38, Color(1, 1, 1, 0.35))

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
		var d := (pos - c) / 70.0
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
var start_bg: TextureRect
var start_scrim: ColorRect
var mode_note: Label
var _mode_flat_btn: Button
var _mode_cardboard_btn: Button
var _mode_vr_btn: Button
var _start_continue_btn: Button = null  # v1.1.1: Continue button by reference
var _loading_label: Label = null  # v1.1.1: "Loading..." during the lazy boot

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

func _ready() -> void:
	main = get_parent()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_top_bar()
	_build_labels()
	_build_buttons()
	_build_joystick()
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

func _btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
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

func _build_buttons() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# P3: no hard-coded position here — the old (-140, -340) assumed a
	# 140 px wide, 340 px tall column, but the real column is wider
	# (the radio label forces 160+) and ~850 tall, so it ran past the
	# right AND bottom edges. Offsets are pinned from the column's own
	# minimum size at the end of this function, after all children exist.
	# The column must also fit a 720-high desktop canvas: 12 px button
	# text + 2 px separation keeps 14 buttons + radio label at ~680.
	col.add_theme_constant_override("separation", 2)
	root.add_child(col)
	var defs := [
		["Interact [E]", "_on_btn_interact"],
		["Switch [C]", "_on_btn_switch"],
		["Save [F]", "_on_btn_save"],
		["Phone [Q]", "_on_btn_phone"],
		["Camera [V]", "_on_btn_camera"],
		["Fire", "_on_btn_fire"],
		["Reload [R]", "_on_btn_reload"],
		["Pistol [1]", "_on_btn_w1"],
		["Knife [2]", "_on_btn_w2"],
		["Inventory [I]", "_on_btn_inventory"],
		["Pause [Esc]", "_on_btn_pause"],
	]
	# Which HUD buttons have a pad binding (their prompts follow the
	# connected pad — see refresh_pad_labels). Save / Inventory /
	# Pistol / Knife have no free standard pad button and stay keyboard.
	var pad_actions := {"_on_btn_interact": "interact", "_on_btn_switch": "switch", "_on_btn_phone": "phone", "_on_btn_camera": "camera", "_on_btn_fire": "fire", "_on_btn_reload": "reload", "_on_btn_pause": "pause"}
	for d in defs:
		var b := _btn(d[0])
		b.add_theme_font_size_override("font_size", 12)  # P3: 12 px keeps the column inside a 720-high canvas
		b.pressed.connect(Callable(self, d[1]))
		col.add_child(b)
		if pad_actions.has(d[1]):
			_pad_btns[String(pad_actions[d[1]])] = b
	drift_button = _btn("Drift")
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
	_radio_label.custom_minimum_size = Vector2(160, 24)
	col.add_child(_radio_label)
	var radio_btn := _btn("Radio ▸")
	radio_btn.add_theme_font_size_override("font_size", 12)  # P3
	radio_btn.pressed.connect(Callable(self, "_on_btn_radio"))
	col.add_child(radio_btn)
	var radio_play := _btn("Radio play/stop")
	radio_play.add_theme_font_size_override("font_size", 12)  # P3
	radio_play.pressed.connect(Callable(self, "_on_btn_radio_play"))
	col.add_child(radio_play)
	# P3: pin the whole column inside the viewport with an 8 px margin,
	# sized from its own content (covers desktop and mobile — no
	# hard-coded width/height to go stale). Measure with Drift visible:
	# it is hidden until driving, and get_combined_minimum_size()
	# skips hidden children, so measuring hidden would under-size the
	# column by one button and it would grow past the bottom edge
	# when Drift appears.
	drift_button.visible = true
	var col_size := col.get_combined_minimum_size()
	drift_button.visible = false
	col.offset_left = -col_size.x - 8.0
	col.offset_right = -8.0
	col.offset_top = -col_size.y - 8.0
	col.offset_bottom = -8.0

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
	joystick.position = Vector2(16, -240)
	joystick.hud_ref = self
	root.add_child(joystick)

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
	# (PS labels): Cross(0)=jump, Square(2)=interact/enter, Triangle(3)=
	# switch weapon/protagonist (hold), Circle(1)=reload, R2(7)=fire,
	# L2(6)=aim, R1(5)=melee/next weapon. Driving: R2 accel, L2 brake,
	# Cross handbrake, Square exit. Xbox equivalents in the same slots.
	var xbox := {"interact": "X", "jump": "A", "switch": "Y", "swap": "RB", "reload": "B", "fire": "RT", "aim": "LT", "handbrake": "A", "phone": "View", "pause": "Start", "sprint": "LS", "camera": "RS", "drift": "A"}
	var ps := {"interact": "Square", "jump": "Cross", "switch": "Triangle", "swap": "R1", "reload": "Circle", "fire": "R2", "aim": "L2", "handbrake": "Cross", "phone": "Share", "pause": "Options", "sprint": "L3", "camera": "R3", "drift": "Cross"}
	var kb := {"interact": "E", "jump": "Space", "switch": "C", "swap": "Tab", "reload": "R", "fire": "Click", "aim": "R-Click", "handbrake": "Space", "phone": "Q", "pause": "Esc", "sprint": "Shift", "camera": "V", "drift": "Space"}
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
	_refresh_radio()

# ---------------------------------------------------------------- buttons
func _on_btn_interact() -> void:
	if main != null:
		main._do_interact()

func _on_btn_switch() -> void:
	if main != null:
		main._do_switch()

func _on_btn_save() -> void:
	if main != null:
		main._do_save()

func _on_btn_phone() -> void:
	toggle_phone()

func _on_btn_camera() -> void:
	if main != null and main.player_node != null:
		main.player_node.toggle_camera()

func _on_btn_fire() -> void:
	if main != null and main.player_node != null:
		main.player_node.fire()

func _on_btn_reload() -> void:
	if main != null and main.player_node != null:
		main.player_node.reload()

func _on_btn_w1() -> void:
	if main != null:
		main._do_weapon("pistol")

func _on_btn_w2() -> void:
	if main != null:
		main._do_weapon("knife")

func _on_btn_inventory() -> void:
	toggle_inventory()

func _on_btn_pause() -> void:
	toggle_pause()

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
	for p in [dialogue_panel, shop_panel, job_panel, travel_panel, sleep_panel, gym_panel, gas_panel, carlot_panel, phone_panel, jail_panel, pause_panel, inventory_panel, atm_panel, generic_panel]:
		if p != null:
			p.visible = false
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
	var resume := _btn("Resume")
	resume.pressed.connect(toggle_pause)
	vb.add_child(resume)
	var save := _btn("Save game")
	save.pressed.connect(Callable(self, "_on_btn_save"))
	vb.add_child(save)
	var gyro := _btn("Gyro look: OFF")
	gyro.pressed.connect(Callable(self, "_on_toggle_gyro").bind(gyro))
	vb.add_child(gyro)
	var vr := _btn("Cardboard split view: OFF")
	vr.pressed.connect(Callable(self, "_on_toggle_vr").bind(vr))
	vb.add_child(vr)
	var menu := _btn("Main menu")
	menu.pressed.connect(Callable(self, "_on_main_menu"))
	vb.add_child(menu)
	var quit := _btn("Quit")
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
	# Poster background (cover-fit, centered) + bottom scrim, drawn
	# behind the start panel so the art stays visible and the buttons
	# stay readable. The panel sits bottom-center so the poster's
	# center title ("WELCOME TO THE TRENCHES") is never covered.
	if ResourceLoader.exists("res://textures/start_screen.jpg"):
		start_bg = TextureRect.new()
		start_bg.texture = load("res://textures/start_screen.jpg")
		start_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		start_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		start_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		start_bg.visible = false
		add_child(start_bg)
		start_scrim = ColorRect.new()
		start_scrim.color = Color(0, 0, 0, 0.55)
		start_scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		start_scrim.custom_minimum_size = Vector2(0, 460)
		start_scrim.visible = false
		add_child(start_scrim)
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
	var cont := _btn("Continue")
	_start_continue_btn = cont
	cont.pressed.connect(Callable(self, "_on_continue"))
	vb.add_child(cont)
	var newg := _btn("New game")
	newg.pressed.connect(Callable(self, "_on_new_game"))
	vb.add_child(newg)
	var ver := Label.new()
	ver.text = "Version 1.1.1"
	ver.add_theme_font_size_override("font_size", 16)
	vb.add_child(ver)
	var mode_lab := Label.new()
	mode_lab.text = "HOW DO YOU PLAY? — pick one:"
	mode_lab.add_theme_font_size_override("font_size", 18)
	vb.add_child(mode_lab)
	var mode_row := HBoxContainer.new()
	_mode_flat_btn = _btn("FLAT (phone)")
	_mode_flat_btn.custom_minimum_size = Vector2(160, 64)
	_mode_flat_btn.pressed.connect(Callable(self, "_on_mode_flat"))
	mode_row.add_child(_mode_flat_btn)
	_mode_cardboard_btn = _btn("CARDBOARD ($5 viewer)")
	_mode_cardboard_btn.custom_minimum_size = Vector2(200, 64)
	_mode_cardboard_btn.pressed.connect(Callable(self, "_on_mode_cardboard"))
	mode_row.add_child(_mode_cardboard_btn)
	_mode_vr_btn = _btn("HEADSET (OpenXR)")
	_mode_vr_btn.custom_minimum_size = Vector2(180, 64)
	_mode_vr_btn.pressed.connect(Callable(self, "_on_mode_headset"))
	mode_row.add_child(_mode_vr_btn)
	vb.add_child(mode_row)
	mode_note = Label.new()
	mode_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_note.custom_minimum_size = Vector2(480, 30)
	vb.add_child(mode_note)
	start_echoes = Label.new()
	start_echoes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_echoes.custom_minimum_size = Vector2(480, 40)
	vb.add_child(start_echoes)
	var help := Label.new()
	help.text = "Move: WASD / arrows / left stick · Look: mouse / right-side drag / gyro · Interact: E · Switch: C · Save: F · Phone: Q · Camera: V · Pistol: 1 · Knife: 2 · Reload: R · Fire: click / Fire button"
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(480, 60)
	vb.add_child(help)
	_refresh_mode_buttons()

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
	if start_bg != null:
		start_bg.visible = true
	if start_scrim != null:
		start_scrim.visible = true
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
	if mode_note != null:
		match Game.play_mode():
			"cardboard":
				mode_note.text = "Cardboard — slip the phone into a $5 viewer. Stereo split-screen + gyro look."
			"vr":
				mode_note.text = "Headset — needs a real OpenXR headset; plays flat if none is found."

func hide_start_menu() -> void:
	start_panel.visible = false
	if start_bg != null:
		start_bg.visible = false
	if start_scrim != null:
		start_scrim.visible = false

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
	var close := _btn("Close")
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
