extends CanvasLayer





class JoyStick:
	extends Control
	var value: = Vector2.ZERO
	var active: = false
	var _touch_id: = -1
	var hud_ref: CanvasLayer = null

	func _ready() -> void :
		custom_minimum_size = Vector2(220, 220)
		mouse_filter = MOUSE_FILTER_STOP

	func _draw() -> void :
		var c: = size * 0.5
		draw_circle(c, 90, Color(1, 1, 1, 0.12))
		draw_arc(c, 90, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0)
		draw_circle(c + value * 55.0, 38, Color(1, 1, 1, 0.35))

	func _gui_input(event: InputEvent) -> void :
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

	func _update(pos: Vector2) -> void :
		var c: = size * 0.5
		var d: = (pos - c) / 70.0
		if d.length() > 1.0:
			d = d.normalized()



		if d.length() < 0.12:
			d = Vector2.ZERO
		elif d.length() > 0.0:
			d = d.normalized() * ((d.length() - 0.12) / (1.0 - 0.12))
		value = d
		queue_redraw()

var main: Node = null
var pointer_over_ui: = false
var jail_open: = false

var _toast_timer: = 0.0
var _current_npc: TrenchNPC = null
var _shift_job: = ""
var _shift_done: = 0
var _shift_total: = 0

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
var _cont_btn: Button = null
var start_layer: Control = null
var _loading_label: Label = null
var _start_buttons: Array = []
var ending_panel: PanelContainer
var ending_text: Label
var generic_panel: PanelContainer
var generic_list: VBoxContainer

var _music_manager: TrenchesMusicManager = null
var _dj_label: Label = null
var _radio_label: Label = null
var _crosshair: Label = null
var _red_vignette: ColorRect = null
var _photo_mode: = false
var vr_root: Control
var vr_cam_l: Camera3D
var vr_cam_r: Camera3D
var vr_vp_l: SubViewport
var vr_vp_r: SubViewport
var _pad_btns: Dictionary = {}
var pad_status_label: Label

func _ready() -> void :
	main = get_parent()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _glass_theme()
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
	_build_ending()
	_build_vr()
	_build_generic()
	_build_crosshair()
	_build_red_vignette()
	_build_touch()
	if start_layer != null:
		root.move_child(start_layer, root.get_child_count() - 1)
	Game.connect("toast", Callable(self, "_on_toast"))
	Game.connect("state_changed", Callable(self, "_refresh"))
	Game.connect("time_advanced", Callable(self, "_refresh"))
	Input.joy_connection_changed.connect(Callable(self, "_on_joy_connection_changed"))
	refresh_pad_labels()
	_refresh()

# v1.2 HUD look (borrowed from John's Relay City reference): dark glass boxes,
# 1px slate border, 12px corners, gold / cyan accents.
const UI_PANEL: = Color(0.051, 0.082, 0.149, 0.9)
const UI_LINE: = Color(0.157, 0.22, 0.337, 1.0)
const UI_INK: = Color(0.953, 0.965, 0.988)
const UI_MUTED: = Color(0.624, 0.69, 0.8)
const UI_GOLD: = Color(0.918, 0.702, 0.031)
const UI_CYAN: = Color(0.133, 0.827, 0.933)

static func glass_box(radius: int = 12, border: Color = UI_LINE, bg: Color = UI_PANEL, pad: int = 10) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.anti_aliasing = true
	return sb

func _glass_theme() -> Theme:
	var t: = Theme.new()
	t.set_stylebox("panel", "PanelContainer", glass_box(14, UI_LINE, UI_PANEL, 14))
	t.set_stylebox("normal", "Button", glass_box(10, UI_LINE, Color(0.07, 0.1, 0.17, 0.82), 8))
	t.set_stylebox("hover", "Button", glass_box(10, UI_CYAN, Color(0.09, 0.14, 0.24, 0.9), 8))
	t.set_stylebox("pressed", "Button", glass_box(10, UI_GOLD, Color(0.16, 0.14, 0.06, 0.95), 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", glass_box(10, UI_LINE, Color(0.05, 0.06, 0.09, 0.6), 8))
	t.set_color("font_color", "Button", UI_INK)
	t.set_color("font_hover_color", "Button", UI_CYAN)
	t.set_color("font_pressed_color", "Button", UI_GOLD)
	t.set_color("font_color", "Label", UI_INK)
	t.set_font_size("font_size", "Button", 16)
	return t

func _btn(text: String) -> Button:
	var b: = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(120, 44)
	# v1.3: thumb-sized on phones (64 canvas px = ~9 mm on a 20:9 1080p screen)
	if touch_mode():
		b.custom_minimum_size = Vector2(160, 64)
		b.add_theme_font_size_override("font_size", 20)
	return b

func _panel(title: String) -> PanelContainer:
	var p: = PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(520, 0)
	p.visible = false
	var vb: = VBoxContainer.new()
	vb.name = "VBox"
	p.add_child(vb)
	var t: = Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 22)
	vb.add_child(t)
	root.add_child(p)
	return p

func _panel_vbox(p: PanelContainer) -> VBoxContainer:
	return p.get_node("VBox") as VBoxContainer

func _build_top_bar() -> void :
	var bar: = HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.add_theme_constant_override("separation", 8)
	bar.position = Vector2(10, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)
	top_marcus = Label.new()
	top_renee = Label.new()
	top_rank = Label.new()
	top_date = Label.new()
	top_heat = Label.new()
	top_weapon = Label.new()
	for l in [top_marcus, top_renee, top_rank, top_date, top_heat, top_weapon]:
		var box: = PanelContainer.new()
		box.add_theme_stylebox_override("panel", glass_box(12, UI_LINE, UI_PANEL, 10))
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 16)
		box.add_child(l)
		bar.add_child(box)
	top_heat.add_theme_font_size_override("font_size", 17)

func _build_labels() -> void :
	mission_label = Label.new()
	mission_label.position = Vector2(12, 50)
	mission_label.add_theme_font_size_override("font_size", 18)
	mission_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	root.add_child(mission_label)
	hint_label = Label.new()
	hint_label.position = Vector2(12, 74)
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
	predict_label.position = Vector2(12, 98)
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

func _build_buttons() -> void :
	# v1.2: fixed the right-side column that ran off the screen edge (it was 140 px wide but
	# its radio label made it ~260 px, and 15 rows were taller than the screen). Now a
	# compact grid that grows LEFT and UP from the bottom-right corner, inside the safe area.
	var dock: = VBoxContainer.new()
	dock.name = "ButtonDock"
	dock.add_theme_constant_override("separation", 8)
	dock.anchor_left = 1.0
	dock.anchor_right = 1.0
	dock.anchor_top = 1.0
	dock.anchor_bottom = 1.0
	dock.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dock.offset_right = -14
	dock.offset_bottom = -14
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dock)
	_button_dock = dock
	var grid: = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	dock.add_child(grid)
	var defs: = [
		["Phone", "_on_btn_phone"], ["Camera", "_on_btn_camera"], ["Pause", "_on_btn_pause"], 
		["Save", "_on_btn_save"], ["Inventory", "_on_btn_inventory"], ["Switch", "_on_btn_switch"], 
		["Pistol", "_on_btn_w1"], ["Knife", "_on_btn_w2"], ["Reload", "_on_btn_reload"], 
	]
	var pad_actions: = {"_on_btn_interact": "interact", "_on_btn_switch": "switch", "_on_btn_phone": "phone", "_on_btn_camera": "camera", "_on_btn_fire": "fire", "_on_btn_reload": "reload", "_on_btn_pause": "pause"}
	for d in defs:
		var b: = _btn(d[0])
		b.custom_minimum_size = Vector2(98, 46)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(Callable(self, d[1]))
		grid.add_child(b)
		if pad_actions.has(d[1]):
			_pad_btns[String(pad_actions[d[1]])] = b
	var big: = HBoxContainer.new()
	big.add_theme_constant_override("separation", 6)
	big.alignment = BoxContainer.ALIGNMENT_END
	dock.add_child(big)
	drift_button = _btn("Drift")
	drift_button.custom_minimum_size = Vector2(98, 64)
	drift_button.button_down.connect( func() -> void : if main != null: main.set_handbrake(true))
	drift_button.button_up.connect( func() -> void : if main != null: main.set_handbrake(false))
	drift_button.visible = false
	big.add_child(drift_button)
	_pad_btns["drift"] = drift_button
	for d in [["Interact", "_on_btn_interact"], ["Fire", "_on_btn_fire"]]:
		var b: = _btn(d[0])
		b.custom_minimum_size = Vector2(150, 64)
		b.add_theme_font_size_override("font_size", 19)
		b.add_theme_stylebox_override("normal", glass_box(14, UI_GOLD if d[0] == "Interact" else Color(0.9, 0.3, 0.25), Color(0.07, 0.1, 0.17, 0.85), 8))
		b.pressed.connect(Callable(self, d[1]))
		big.add_child(b)
		_pad_btns[String(pad_actions[d[1]])] = b
	# radio: small strip at the top-right instead of inside the button column
	var radio_box: = HBoxContainer.new()
	radio_box.anchor_left = 1.0
	radio_box.anchor_right = 1.0
	radio_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	radio_box.offset_right = -14
	radio_box.offset_top = 52
	radio_box.add_theme_constant_override("separation", 6)
	root.add_child(radio_box)
	_radio_label = Label.new()
	_radio_label.text = "Radio: off"
	_radio_label.clip_text = true
	_radio_label.custom_minimum_size = Vector2(220, 0)
	_radio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_radio_label.add_theme_font_size_override("font_size", 14)
	_radio_label.add_theme_color_override("font_color", UI_MUTED)
	radio_box.add_child(_radio_label)
	var radio_btn: = _btn("Radio ▸")
	radio_btn.custom_minimum_size = Vector2(84, 34)
	radio_btn.add_theme_font_size_override("font_size", 14)
	radio_btn.pressed.connect(Callable(self, "_on_btn_radio"))
	radio_box.add_child(radio_btn)
	var radio_play: = _btn("⏯")
	radio_play.custom_minimum_size = Vector2(44, 34)
	radio_play.pressed.connect(Callable(self, "_on_btn_radio_play"))
	radio_box.add_child(radio_play)
	_apply_safe_area()

var _button_dock: Control = null

# keep the dock inside the phone's safe area (camera cut-out / rounded corners on 20:9 phones)
func _apply_safe_area() -> void :
	if _button_dock == null:
		return
	var win: = DisplayServer.window_get_size()
	var safe: = DisplayServer.get_display_safe_area()
	var vp: = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	var right_inset: = 0.0
	if win.x > 0 and safe.size.x > 0:
		right_inset = maxf(0.0, float(win.x - safe.end.x)) * vp.x / float(win.x)
	_button_dock.offset_right = -14.0 - right_inset

func _on_btn_radio() -> void :
	if _music_manager != null:
		_music_manager.next_station()
		_refresh_radio()

func _on_btn_radio_play() -> void :
	if _music_manager != null:
		_music_manager.toggle_play()
		_refresh_radio()

# ------------------------------------------------------------- v1.3 phone controls
var touch: TrenchTouchHud = null
var pad: TouchGamepad = null

static func touch_mode() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.get_environment("TRENCHES_TOUCH") == "1"

func _build_touch() -> void :
	if not touch_mode():
		return
	touch = TrenchTouchHud.new()
	touch.name = "TouchHud"
	touch.hud = self
	root.add_child(touch)
	touch.context_pressed.connect(_on_btn_interact)
	touch.menu_pressed.connect(toggle_pause)
	touch.phone_pressed.connect(toggle_phone)
	# v1.3 console-style pad (default). The older floating-stick buttons step aside.
	pad = TouchGamepad.new()
	pad.name = "TouchGamepad"
	root.add_child(pad)
	pad.interact_pressed.connect(_on_btn_interact)
	pad.menu_pressed.connect(toggle_pause)
	pad.phone_pressed.connect(toggle_phone)
	pad.map_pressed.connect(_open_map)
	touch.pad_mode = true
	touch.queue_redraw()
	for bt in [touch.ctx_btn, touch.sprint_btn, touch.jump_btn, touch.fire_btn, touch.phone_btn, touch.menu_btn]:
		if bt != null:
			bt.visible = false
	# the desktop dock, keyboard prompts, old stick and top bar give way to the touch layout
	if _button_dock != null:
		_button_dock.visible = false
	if joystick != null:
		joystick.visible = false
		joystick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if top_marcus != null and top_marcus.get_parent() != null and top_marcus.get_parent().get_parent() != null:
		top_marcus.get_parent().get_parent().visible = false
	mission_label.visible = false
	hint_label.visible = false
	prompt_label.visible = false
	if _radio_label != null and _radio_label.get_parent() != null:
		_radio_label.get_parent().visible = false

# v1.3.1: SELECT / D-pad map buttons open the GPS full map (phone Map tab stays in the phone)
func _open_map() -> void:
	if main != null and main.get("gps") != null:
		if pad != null:
			pad.release_all()
		main.gps.toggle_full()
	else:
		open_phone_tab("Map")

func _gps_full_open() -> bool:
	return main != null and main.get("gps") != null and main.gps.full_open

func _input(event: InputEvent) -> void :
	if _gps_full_open():
		return   # the full map takes every tap
	if event is InputEventScreenTouch and event.pressed and main != null and main.get("gps") != null and main.gps.visible:
		if main.gps.handle_tap(event.position):
			get_viewport().set_input_as_handled()
			return
	if touch == null or not touch.visible:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if pad != null and pad.visible:
			if pad.handle_touch(event):
				get_viewport().set_input_as_handled()
			return
		if touch.handle_touch(event):
			get_viewport().set_input_as_handled()

func set_context(kind: String, label: String) -> void :
	if touch != null:
		touch.set_context(kind, label)
		touch.set_driving(kind == "exit")
	if pad != null:
		pad.set_driving(kind == "exit")
		pad.set_use_label(label if kind != "" else "USE")

func flashback(target_seq: int) -> void :
	# opens the Year tab (the Ledger reader) at that entry
	open_phone_tab("Ledger:Year")

func _update_touch_hud() -> void :
	if touch == null or main == null:
		return
	var blocking: bool = bool(main.menu_open) or Game.paused or (start_layer != null and start_layer.visible)
	touch.visible = not blocking
	if pad != null:
		var want: = not blocking and not TouchGamepad.should_hide(Input.get_connected_joypads().size())
		if pad.visible and not want:
			pad.release_all()
		pad.visible = want
	if blocking:
		touch.release_joy()
		return
	var c: = Game.active_char()
	var d: = Game.date_parts()
	var heat: = int(c["heat"])
	var stars: = "  " + "★".repeat(clampi(Game.wanted_stars(), 0, 6)) if heat > 0 else ""
	touch.set_status("%s  $%.0f   %02d:%02d%s" % [String(c["name"]), float(c["cash"]), int(d["hour"]), int(d["minute"]), stars])
	touch.set_outfit_heat(OutfitHeat.value(c), get_process_delta_time())
	touch.fire_btn.visible = pad == null and main.player_node != null and main.player_node.current_weapon != "none"
	var ob = main.get("objective")
	if ob == null:
		return
	touch.set_objective(ob.text, ob.distance if ob.has_target else -1.0)
	# edge arrow when the objective is off screen
	var cam: Camera3D = get_viewport().get_camera_3d()
	if ob.has_target and cam != null and ob.distance > 6.0:
		var tp: Vector3 = ob.target_pos + Vector3(0, 1.5, 0)
		var vp: = get_viewport().get_visible_rect().size
		var behind: = cam.is_position_behind(tp)
		var sp: = cam.unproject_position(tp)
		var on: = not behind and Rect2(Vector2.ZERO, vp).grow(-40).has_point(sp)
		if on:
			touch.set_edge_arrow(false)
		else:
			var center: = vp * 0.5
			var dir: = (sp - center)
			if behind:
				dir = -dir
			if dir.length() < 1.0:
				dir = Vector2(0, 1)
			dir = dir.normalized()
			var edge: = center + dir * Vector2(vp.x * 0.5 - 70, vp.y * 0.5 - 70)
			touch.set_edge_arrow(true, edge, atan2(dir.x, -dir.y))
	else:
		touch.set_edge_arrow(false)

func _build_joystick() -> void :
	joystick = JoyStick.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.position = Vector2(16, -240)
	joystick.hud_ref = self
	root.add_child(joystick)

func _on_toast(msg: String) -> void :
	toast_label.text = msg
	_toast_timer = 4.0

func show_prediction(text: String) -> void :
	if predict_label == null:
		return
	if text == "":
		predict_label.visible = false
		return
	predict_label.text = text
	predict_label.visible = true

func set_prompt(text: String) -> void :



	if prompt_label == null:
		return
	var t: = text
	var fam: = connected_pad_family()
	if fam != "none" and "[E]" in t:
		t = t.replace("[E]", "[%s]" % pad_button_label(fam, "interact"))
	prompt_label.text = t

func set_drift_visible(v: bool) -> void :
	if drift_button != null:
		drift_button.visible = v









static func pad_family(joy_name: String) -> String:
	var n: = joy_name.to_lower()
	if "xbox" in n or "360" in n or "8bitdo" in n or "xinput" in n:
		return "xbox"
	if "sony" in n or "dualshock" in n or "dualsense" in n or "playstation" in n or "wireless controller" in n:
		return "playstation"
	return "generic"

static func pad_button_label(family: String, action: String) -> String:





	var xbox: = {"interact": "X", "jump": "A", "switch": "Y", "swap": "RB", "reload": "B", "fire": "RT", "aim": "LT", "handbrake": "A", "phone": "View", "pause": "Start", "sprint": "LS", "camera": "RS", "drift": "A"}
	var ps: = {"interact": "Square", "jump": "Cross", "switch": "Triangle", "swap": "R1", "reload": "Circle", "fire": "R2", "aim": "L2", "handbrake": "Cross", "phone": "Share", "pause": "Options", "sprint": "L3", "camera": "R3", "drift": "Cross"}
	var kb: = {"interact": "E", "jump": "Space", "switch": "C", "swap": "Tab", "reload": "R", "fire": "Click", "aim": "R-Click", "handbrake": "Space", "phone": "Q", "pause": "Esc", "sprint": "Shift", "camera": "V", "drift": "Space"}
	match family:
		"xbox":
			return String(xbox.get(action, kb.get(action, "?")))
		"playstation":
			return String(ps.get(action, kb.get(action, "?")))
		_:
			return String(kb.get(action, "?"))

static func connected_pad_family() -> String:
	var pads: = Input.get_connected_joypads()
	if pads.is_empty():
		return "none"
	return pad_family(Input.get_joy_name(int(pads[0])))

static func connected_pad_name() -> String:
	var pads: = Input.get_connected_joypads()
	if pads.is_empty():
		return ""
	return Input.get_joy_name(int(pads[0]))

func refresh_pad_labels() -> void :


	var fam: = connected_pad_family()
	var names: = {"interact": "Interact", "switch": "Switch", "phone": "Phone", "camera": "Camera", "fire": "Fire", "reload": "Reload", "pause": "Pause", "drift": "Drift"}
	for action in _pad_btns:
		var b: Button = _pad_btns[action]
		if b == null:
			continue
		var lab: = pad_button_label("generic" if fam == "none" else fam, action)
		b.text = "%s [%s]" % [String(names.get(action, action)), lab]
	if pad_status_label != null:
		pad_status_label.text = "Controller: %s" % ("none — touch + keyboard" if fam == "none" else connected_pad_name())

func _on_joy_connection_changed(_device: int, connected: bool) -> void :
	refresh_pad_labels()
	if connected:
		Game.emit_signal("toast", "Controller connected: %s" % connected_pad_name())
	else:
		Game.emit_signal("toast", "Controller disconnected — touch + keyboard.")

func _process(delta: float) -> void :

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.text = ""

	var hovered: = get_viewport().gui_get_hovered_control()
	pointer_over_ui = hovered != null and hovered != root and hovered != joystick

	_apply_joystick()
	_update_touch_hud()



	if bool(Game.settings.get("vr", false)) and main != null and main.player_node != null:
		var cam: Camera3D = main.active_camera()
		if cam != null and cam.current:
			vr_cam_l.global_transform = cam.global_transform * Transform3D(Basis(), Vector3(-0.032, 0, 0))
			vr_cam_r.global_transform = cam.global_transform * Transform3D(Basis(), Vector3(0.032, 0, 0))

var _joy_driving: = false
func _apply_joystick() -> void :
	if joystick == null:
		return
	# v1.2: only touch the move actions while the on-screen stick is (or just was) in use;
	# v1.1 released them every frame, which cancelled keyboard / gamepad movement.
	if not joystick.active and not _joy_driving:
		return
	_joy_driving = joystick.active
	var v: = joystick.value if joystick.active else Vector2.ZERO
	_set_action_strength("move_up", clampf( - v.y, 0.0, 1.0))
	_set_action_strength("move_down", clampf(v.y, 0.0, 1.0))
	_set_action_strength("move_left", clampf( - v.x, 0.0, 1.0))
	_set_action_strength("move_right", clampf(v.x, 0.0, 1.0))

func _set_action_strength(action: String, strength: float) -> void :
	if strength > 0.05:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)

func _refresh() -> void :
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
	var heat: = int(Game.active_char()["heat"])
	# v1.2: GTA-style wanted stars, always shown (empty stars when clean)
	var stars: = clampi(Game.wanted_stars(), 0, 6) if heat > 0 else 0
	top_heat.text = "WANTED " + "★".repeat(stars) + "☆".repeat(6 - stars)
	var ohl: = OutfitHeat.label_for(OutfitHeat.value(Game.active_char()))
	if ohl != "":
		top_heat.text += "  · " + ohl
	top_heat.add_theme_color_override("font_color", Color(1, 0.3, 0.2) if heat >= 3 else (UI_GOLD if heat > 0 else UI_MUTED))
	var c: = Game.active_char()
	top_weapon.text = Weapons.weapon_label(c, main.player_node.current_weapon if main.player_node != null else "none")
	var stage: = int(c["mission_stage"])
	var info: = Missions.stage_info(stage)
	mission_label.text = "Mission: %s" % info["title"]
	hint_label.text = Missions.onboarding_hint(c) if stage < 6 else String(info["hint"])


	if _crosshair != null:
		_crosshair.visible = main.player_node != null and main.player_node.current_weapon in ["pistol", "desert_eagle", "shotgun", "sawn_shotgun", "rifle", "ak47", "ak74", "sniper", "smg", "uzi", "bazooka"]
	if _red_vignette != null:
		_red_vignette.visible = float(c.get("health", 100)) < 50.0
	if _dj_label != null and main != null:
		_dj_label.text = ""
	_refresh_radio()


func _on_btn_interact() -> void :
	if main != null:
		main._do_interact()

func _on_btn_switch() -> void :
	if main != null:
		main._do_switch()

func _on_btn_save() -> void :
	if main != null:
		main._do_save()

func _on_btn_phone() -> void :
	toggle_phone()

func _on_btn_camera() -> void :
	if main != null and main.player_node != null:
		main.player_node.toggle_camera()

func _on_btn_fire() -> void :
	if main != null and main.player_node != null:
		main.player_node.fire()

func _on_btn_reload() -> void :
	if main != null and main.player_node != null:
		main.player_node.reload()

func _on_btn_w1() -> void :
	if main != null:
		main._do_weapon("pistol")

func _on_btn_w2() -> void :
	if main != null:
		main._do_weapon("knife")

func _on_btn_inventory() -> void :
	toggle_inventory()

func _on_btn_pause() -> void :
	toggle_pause()


func _build_dialogue() -> void :
	dialogue_panel = _panel("Talk")
	var vb: = _panel_vbox(dialogue_panel)
	dialogue_text = Label.new()
	dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_text.custom_minimum_size = Vector2(480, 60)
	vb.add_child(dialogue_text)
	dialogue_opts = VBoxContainer.new()
	vb.add_child(dialogue_opts)

func show_dialogue(title: String, text: String, options: Array, npc: TrenchNPC = null) -> void :
	close_panels()
	_current_npc = npc
	dialogue_panel.visible = true
	_panel_vbox(dialogue_panel).get_child(0).text = title
	dialogue_text.text = text
	for ch in dialogue_opts.get_children():
		ch.queue_free()
	for opt in options:
		var b: = _btn(String(opt["text"]))
		b.pressed.connect(Callable(self, "_on_dialogue_opt").bind(String(opt["action"])))
		dialogue_opts.add_child(b)
	Game.paused = true

func _on_dialogue_opt(action: String) -> void :
	close_panels()
	if main != null:
		main.dialogue_action(action, _current_npc)
	_current_npc = null

func close_panels() -> void :
	for p in [dialogue_panel, shop_panel, job_panel, travel_panel, sleep_panel, gym_panel, gas_panel, carlot_panel, phone_panel, jail_panel, pause_panel, inventory_panel, atm_panel, generic_panel]:
		if p != null:
			p.visible = false
	jail_open = false
	if main != null and not main.menu_open:
		Game.paused = false


func _build_shop() -> void :
	shop_panel = _panel("Shop")
	var vb: = _panel_vbox(shop_panel)
	shop_title = Label.new()
	vb.add_child(shop_title)
	shop_list = VBoxContainer.new()
	vb.add_child(shop_list)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_shop(business_id: String) -> void :
	close_panels()
	var b: = GameData.business_by_id(business_id)
	shop_panel.visible = true
	shop_title.text = "%s — your cash: $%.2f" % [b["name"], float(Game.active_char()["cash"])]
	for ch in shop_list.get_children():
		ch.queue_free()
	var shop: Dictionary = Game.shops.get(business_id, {"cash": 0.0, "stock": {}})
	if not Game.shop_is_open(business_id):
		var closed: = Label.new()
		closed.text = "CLOSED — taped up. Reopens %s." % Game.date_string_for(Game.shop_closed_until(business_id))
		closed.add_theme_color_override("font_color", Color(1, 0.4, 0.3))
		closed.custom_minimum_size = Vector2(480, 0)
		closed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		shop_list.add_child(closed)
		Game.paused = true
		return
	for it in GameData.items_for_business(business_id):
		var stock: int = int((shop["stock"] as Dictionary).get(it["id"], 0))
		var row: = HBoxContainer.new()
		var lab: = Label.new()
		lab.text = "%s — $%.2f (%d left)" % [it["name"], float(it["price"]), stock]
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var buy: = _btn("Buy")
		buy.pressed.connect(Callable(self, "_on_buy_item").bind(business_id, String(it["id"])))
		row.add_child(buy)
		shop_list.add_child(row)

	if business_id == "pawn":
		var loot: = float(Game.active_char().get("loot", 0.0))
		if loot > 0.0:
			var cut: = Game.fence_cut()
			var clean: = loot * (1.0 - cut)
			var frow: = HBoxContainer.new()
			var flab: = Label.new()
			flab.text = "Fence loot: $%.0f unfenced → $%.0f clean after %.0f%% cut." % [loot, clean, cut * 100.0]
			flab.custom_minimum_size = Vector2(320, 0)
			frow.add_child(flab)
			var fence: = _btn("Fence loot")
			fence.pressed.connect(Callable(self, "_on_fence_loot"))
			frow.add_child(fence)
			shop_list.add_child(frow)

	var till: = float(shop.get("cash", 0.0))
	if till > 0.0:
		var rrow: = HBoxContainer.new()
		var rlab: = Label.new()
		rlab.text = "Till: $%.0f — the take goes to unfenced loot, not your pocket." % till
		rlab.custom_minimum_size = Vector2(320, 0)
		rrow.add_child(rlab)
		var rob_quiet: = _btn("Rob quiet (stealth)")
		rob_quiet.pressed.connect(Callable(self, "_on_rob_shop").bind(business_id, "stealth"))
		rrow.add_child(rob_quiet)
		var rob_loud: = _btn("Rob loud")
		rob_loud.pressed.connect(Callable(self, "_on_rob_shop").bind(business_id, "loud"))
		rrow.add_child(rob_loud)
		shop_list.add_child(rrow)
	Game.paused = true

func _on_rob_shop(business_id: String, style: String) -> void :
	var witnessed: = false
	if main != null and main.player_node != null:
		witnessed = Weapons.witnesses_present(main.player_node.global_position, main.npcs, 25.0)
	var use_car: = main != null and main.current_car != null
	var res: = Game.rob_shop(business_id, witnessed, style, use_car)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()
	_refresh()

func _on_fence_loot() -> void :
	var res: = Game.fence_loot()
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_shop("pawn")

func _build_atm() -> void :
	atm_panel = _panel("ATM — La Tiendita")
	var vb: = _panel_vbox(atm_panel)
	atm_title = Label.new()
	vb.add_child(atm_title)
	atm_list = VBoxContainer.new()
	vb.add_child(atm_list)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_atm() -> void :
	close_panels()
	atm_panel.visible = true
	_refresh_atm()
	Game.paused = true

func _refresh_atm() -> void :
	var c: = Game.active_char()
	atm_title.text = "Pocket: $%.2f · Banked: $%.2f" % [float(c["cash"]), float(c.get("banked", 0.0))]
	for ch in atm_list.get_children():
		ch.queue_free()
	for amt in [20.0, 50.0, -1.0]:
		var row: = HBoxContainer.new()
		var lab: = Label.new()
		lab.text = "Deposit %s" % ("ALL" if amt < 0.0 else "$%.0f" % amt)
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var dep: = _btn("Deposit")
		dep.pressed.connect(Callable(self, "_on_atm_deposit").bind(amt))
		row.add_child(dep)
		atm_list.add_child(row)
	for amt in [20.0, 50.0, -1.0]:
		var row: = HBoxContainer.new()
		var lab: = Label.new()
		lab.text = "Withdraw %s" % ("ALL" if amt < 0.0 else "$%.0f" % amt)
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var wd: = _btn("Withdraw")
		wd.pressed.connect(Callable(self, "_on_atm_withdraw").bind(amt))
		row.add_child(wd)
		atm_list.add_child(row)

func _on_atm_deposit(amt: float) -> void :
	var c: = Game.active_char()
	var amount: = float(c["cash"]) if amt < 0.0 else amt
	var res: = Game.deposit(amount)
	Game.emit_signal("toast", String(res.get("msg", "")))
	_refresh_atm()

func _on_atm_withdraw(amt: float) -> void :
	var c: = Game.active_char()
	var amount: = float(c.get("banked", 0.0)) if amt < 0.0 else amt
	var res: = Game.withdraw(amount)
	Game.emit_signal("toast", String(res.get("msg", "")))
	_refresh_atm()

func _on_buy_item(business_id: String, item_id: String) -> void :
	var res: = Game.buy_item(business_id, item_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	var c: = Game.active_char()
	if item_id == "work_boots" and int(c["mission_stage"]) == 4:
		c["mission_stage"] = 5
		c["onboarding"]["spent"] = true
		Game.ledger_append("MISSION_ADVANCE", {"character": Game.active, "mission": "M01_BOOTS"})
		Game.emit_signal("toast", "Work Boots bought. Now save your game (F).")
	open_shop(business_id)


func _build_job() -> void :
	job_panel = _panel("Work")
	var vb: = _panel_vbox(job_panel)
	job_title = Label.new()
	vb.add_child(job_title)
	job_list = VBoxContainer.new()
	vb.add_child(job_list)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_job(business_id: String) -> void :
	close_panels()
	var b: = GameData.business_by_id(business_id)
	job_panel.visible = true
	job_title.text = "Jobs at %s" % b["name"]
	for ch in job_list.get_children():
		ch.queue_free()
	for job in GameData.jobs_for_business(business_id):
		var row: = HBoxContainer.new()
		var lab: = Label.new()
		lab.text = "%s — $%.2f/hr, %d hr shifts" % [job["title"], float(job["wage"]), int(job["shift_hours"])]
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var c: = Game.active_char()
		if String(c["job"]) == String(job["id"]):
			var shift: = _btn("Start shift")
			shift.pressed.connect(Callable(self, "_on_start_shift").bind(String(job["id"])))
			row.add_child(shift)
		else:
			var take: = _btn("Take job")
			take.pressed.connect(Callable(self, "_on_take_job").bind(String(job["id"])))
			row.add_child(take)
		job_list.add_child(row)

	var htitle: = Label.new()
	htitle.text = "Hustles — quick cash, no boss:"
	job_list.add_child(htitle)
	for h in Missions.hustles_available():
		var row: = HBoxContainer.new()
		var lab: = Label.new()
		lab.text = "%s — %s" % [h["title"], h["desc"]]
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var do: = _btn("Do it")
		do.pressed.connect(Callable(self, "_on_hustle").bind(String(h["id"])))
		row.add_child(do)
		job_list.add_child(row)
	Game.paused = true

func _on_take_job(job_id: String) -> void :
	var res: = Game.take_job(job_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	_refresh()

func _on_start_shift(job_id: String) -> void :
	_shift_job = job_id
	_shift_done = 0
	var job: = GameData.job_by_id(job_id)
	_shift_total = (job["tasks"] as Array).size()
	close_panels()

	var vb: = _panel_vbox(job_panel)
	job_panel.visible = true
	job_title.text = "Shift: %s" % job["title"]
	for ch in job_list.get_children():
		ch.queue_free()
	_show_next_shift_task()
	Game.paused = true

func _show_next_shift_task() -> void :
	var job: = GameData.job_by_id(_shift_job)
	var tasks: Array = job["tasks"]
	if _shift_done >= tasks.size():
		var res: = Game.finish_shift(_shift_job, _shift_done, _shift_total)
		Game.emit_signal("toast", String(res.get("msg", "")))
		close_panels()
		return
	var row: = HBoxContainer.new()
	var lab: = Label.new()
	lab.text = "Task %d/%d: %s" % [_shift_done + 1, tasks.size(), tasks[_shift_done]]
	lab.custom_minimum_size = Vector2(320, 0)
	row.add_child(lab)
	var done: = _btn("Do it")
	done.pressed.connect(Callable(self, "_on_shift_task_done"))
	row.add_child(done)
	var leave: = _btn("Leave early")
	leave.pressed.connect(Callable(self, "_on_shift_leave"))
	row.add_child(leave)
	job_list.add_child(row)

func _on_shift_task_done() -> void :
	_shift_done += 1
	for ch in job_list.get_children():
		ch.queue_free()
	_show_next_shift_task()

func _on_shift_leave() -> void :
	Game.miss_shift()
	Game.emit_signal("toast", "You walked out mid-shift. That's a no-show.")
	close_panels()

func _on_hustle(hustle_id: String) -> void :
	var res: = Missions.do_hustle(hustle_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()


func _build_travel() -> void :
	travel_panel = _panel("Pink Line — Travel")
	var vb: = _panel_vbox(travel_panel)
	var lab: = Label.new()
	lab.text = "Fare $%.2f per ride. Districts open as the chapters open." % GameData.CTA_FARE
	vb.add_child(lab)
	travel_list = VBoxContainer.new()
	vb.add_child(travel_list)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_travel() -> void :
	close_panels()
	travel_panel.visible = true
	for ch in travel_list.get_children():
		ch.queue_free()
	for d in PhoneSystem.districts_list():
		var row: = HBoxContainer.new()
		var lab: = Label.new()
		lab.text = "%s — %s%s" % [d["name"], d["sub"], " (you are here)" if bool(d["current"]) else ""]
		lab.custom_minimum_size = Vector2(340, 0)
		row.add_child(lab)
		if not bool(d["current"]):
			var go: = _btn("Ride $%.2f" % GameData.CTA_FARE)
			go.pressed.connect(Callable(self, "_on_travel_to").bind(String(d["id"])))
			row.add_child(go)
		travel_list.add_child(row)
	Game.paused = true

func _on_travel_to(district_id: String) -> void :
	var res: = PhoneSystem.travel_to(district_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()
	if bool(res.get("ok", false)) and main != null:
		main._rebuild_world()


func _build_sleep() -> void :
	sleep_panel = _panel("Home")
	var vb: = _panel_vbox(sleep_panel)
	var lab: = Label.new()
	lab.text = "Couch-surfing is free but fragile. A room is $100/week, a flat $187.50/week."
	vb.add_child(lab)
	for hrs in [6.0, 8.0]:
		var b: = _btn("Sleep %.0f hours" % hrs)
		b.pressed.connect(Callable(self, "_on_sleep").bind(hrs))
		vb.add_child(b)
	var shower: = _btn("Shower (hygiene +)")
	shower.pressed.connect(Callable(self, "_on_shower"))
	vb.add_child(shower)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_sleep() -> void :
	close_panels()
	sleep_panel.visible = true
	Game.paused = true

func _on_sleep(hours: float) -> void :
	var res: = Game.sleep(hours)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()

func _on_shower() -> void :
	var c: = Game.active_char()
	c["needs"]["hygiene"] = 100.0
	Game.advance_time(20.0)
	Game.emit_signal("toast", "Clean. The street notices how you look.")
	close_panels()

func _build_gym() -> void :
	gym_panel = _panel("Ellis Boxing Club")
	var vb: = _panel_vbox(gym_panel)
	var lab: = Label.new()
	lab.text = "Train fed and rested and you grow. Overtrain and you pull something."
	vb.add_child(lab)
	for mins in [30.0, 45.0]:
		var b: = _btn("Train %.0f min" % mins)
		b.pressed.connect(Callable(self, "_on_train").bind(mins))
		vb.add_child(b)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_gym() -> void :
	close_panels()
	gym_panel.visible = true
	Game.paused = true

func _on_train(minutes: float) -> void :
	var res: = Game.train_gym(minutes)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()

func _build_gas() -> void :
	gas_panel = _panel("Gas — Tony's Auto")
	var vb: = _panel_vbox(gas_panel)
	var lab: = Label.new()
	lab.text = "Gas $%.2f/gal. A full tank is still a decision on minimum wage." % GameData.GAS_PRICE
	vb.add_child(lab)
	for gals in [5.0, 10.0]:
		var b: = _btn("Buy %.0f gal ($%.2f)" % [gals, gals * GameData.GAS_PRICE])
		b.pressed.connect(Callable(self, "_on_gas").bind(gals))
		vb.add_child(b)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_gas() -> void :
	close_panels()
	gas_panel.visible = true
	Game.paused = true

func _on_gas(gallons: float) -> void :
	if main == null or main.current_car == null:
		Game.emit_signal("toast", "Bring a car here first.")
		close_panels()
		return
	var res: Dictionary = main.current_car.refuel(gallons)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()

func _build_carlot() -> void :
	carlot_panel = _panel("Used Cars — Pulaski Lot")
	var vb: = _panel_vbox(carlot_panel)
	var lab: = Label.new()
	lab.text = "Title and plates in your name — legal, insurable, traceable to you."
	vb.add_child(lab)
	for cd in GameData.CARS:
		var b: = _btn("%s — $%.2f" % [cd["name"], float(cd["price"])])
		b.pressed.connect(Callable(self, "_on_buy_car").bind(String(cd["id"])))
		vb.add_child(b)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func open_car_lot() -> void :
	close_panels()
	carlot_panel.visible = true
	Game.paused = true

func _on_buy_car(car_id: String) -> void :
	if main == null:
		return
	var res: Dictionary = main.buy_car(car_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	close_panels()


func _build_phone() -> void :
	phone_panel = _panel("Phone")
	var vb: = _panel_vbox(phone_panel)
	phone_tabs = HBoxContainer.new()
	vb.add_child(phone_tabs)
	for tab in ["Texts", "Ledger", "Contacts", "Map", "Money", "Camera"]:
		var b: = _btn(tab)
		b.pressed.connect(Callable(self, "_on_phone_tab").bind(tab))
		phone_tabs.add_child(b)
	phone_content = VBoxContainer.new()
	vb.add_child(phone_content)
	var close: = _btn("Close phone")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func toggle_phone() -> void :
	if phone_panel.visible:
		close_panels()
		return
	var res: = PhoneSystem.open_phone()
	if not bool(res.get("ok", false)):
		Game.emit_signal("toast", String(res.get("msg", "")))
		return
	open_phone_tab("Texts")

func open_phone_tab(tab: String) -> void :
	close_panels()
	phone_panel.visible = true
	_on_phone_tab(tab)
	Game.paused = true

func _on_phone_tab(tab: String) -> void :
	for ch in phone_content.get_children():
		ch.queue_free()
	var c: = Game.active_char()
	match tab:
		"Ledger", "Ledger:Open", "Ledger:Word", "Ledger:Year":
			var sub: = "Open" if tab == "Ledger" else tab.get_slice(":", 1)
			var row: = HBoxContainer.new()
			for st in ["Open", "Word", "Year"]:
				var sb: = _btn(("● " if st == sub else "") + st)
				sb.pressed.connect(Callable(self, "_on_phone_tab").bind("Ledger:" + st))
				row.add_child(sb)
			phone_content.add_child(row)
			var sc: = ScrollContainer.new()
			sc.custom_minimum_size = Vector2(640, 330)
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			var list: = VBoxContainer.new()
			list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sc.add_child(list)
			phone_content.add_child(sc)
			LedgerApp.fill(list, sub, Game.active)
		"Texts":
			var texts: Array = c["phone"]["texts"]
			if texts.is_empty():
				phone_content.add_child(_ptext("No texts yet. People will text you when the story moves."))
			for t in texts:
				phone_content.add_child(_ptext("%s [%s]: %s" % [t["from"], t["time"], t["text"]]))
		"Contacts":
			for contact in c["phone"]["contacts"]:
				var b: = _btn("Call %s" % contact)
				b.pressed.connect(Callable(self, "_on_call").bind(String(contact)))
				phone_content.add_child(b)
			phone_content.add_child(_ptext("Contacts are earned — meet people first."))
		"Map":
			phone_content.add_child(_ptext("You are in %s. Battery %.0f%%." % [GameData.DISTRICTS[String(Game.world["district"])]["name"], float(c["phone"]["battery"])]))
			for d in PhoneSystem.districts_list():
				var b: = _btn("Ride to %s ($%.2f)" % [d["name"], GameData.CTA_FARE])
				b.pressed.connect(Callable(self, "_on_travel_to").bind(String(d["id"])))
				phone_content.add_child(b)
		"Money":
			phone_content.add_child(_ptext("Cash: $%.2f" % float(c["cash"])))
			phone_content.add_child(_ptext("Rent: %s — due in %d days" % [c["home"], int(Game.world["rent_due_in_days"])]))
			phone_content.add_child(_ptext("Job: %s" % (GameData.job_by_id(String(c["job"]))["title"] if String(c["job"]) != "" else "none")))
			phone_content.add_child(_ptext("Rank: %s · Reputation %d · Respect %d · Fear %d" % [Game.rank_name(Game.active), int(c["rep"]), int(c["respect"]), int(c["fear"])]))
		"Camera":
			var b: = _btn("Take photo here")
			b.pressed.connect(Callable(self, "_on_photo"))
			phone_content.add_child(b)
			for ph in c["phone"]["photos"]:
				phone_content.add_child(_ptext("%s — %s" % [ph["label"], ph["time"]]))
			phone_content.add_child(_ptext("Photos have times and places attached. So does everything you shoot."))

func _ptext(t: String) -> Label:
	var l: = Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(480, 0)
	return l

func _on_call(contact_name: String) -> void :
	var res: = PhoneSystem.call_contact(contact_name)
	Game.emit_signal("toast", String(res.get("msg", "")))
	_on_phone_tab("Texts")

func _on_photo() -> void :
	var label: = "26th St — %s" % GameData.DISTRICTS[String(Game.world["district"])]["name"]
	Game.phone_take_photo(label)
	Game.emit_signal("toast", "Photo taken: %s" % label)
	_on_phone_tab("Camera")


func _build_jail() -> void :
	jail_panel = _panel("Cook County Jail")
	var vb: = _panel_vbox(jail_panel)
	jail_info = Label.new()
	jail_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	jail_info.custom_minimum_size = Vector2(480, 60)
	vb.add_child(jail_info)
	jail_choices = VBoxContainer.new()
	vb.add_child(jail_choices)

func open_jail_panel() -> void :
	close_panels()
	jail_panel.visible = true
	jail_open = true
	jail_info.text = "Charge: %s · Bond: $%.2f (10%% = $%.2f) · Days left: %d\nServing time is playable: work, yard, reading, or plan." % [
		Game.jail.get("charge", ""), float(Game.jail.get("bond", 0.0)), float(Game.jail.get("bond", 0.0)) * 0.1, int(Game.jail.get("days_left", 0))]
	for ch in jail_choices.get_children():
		ch.queue_free()
	var bond: = _btn("Pay bond (10%%)")
	bond.pressed.connect(Callable(self, "_on_jail_bond"))
	jail_choices.add_child(bond)
	for choice in [["Work assignment", "work"], ["Yard", "yard"], ["Read", "read"], ["Plan an escape", "plan"]]:
		var b: = _btn("Serve a day: %s" % choice[0])
		b.pressed.connect(Callable(self, "_on_jail_day").bind(String(choice[1])))
		jail_choices.add_child(b)
	var brk: = _btn("Attempt breakout (risky)")
	brk.pressed.connect(Callable(self, "_on_jail_breakout"))
	jail_choices.add_child(brk)
	Game.paused = true

func _on_jail_bond() -> void :
	var res: = JailSystem.pay_bond()
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(res.get("ok", false)):
		close_panels()
	else:
		open_jail_panel()

func _on_jail_day(choice: String) -> void :
	var res: = JailSystem.serve_day(choice)
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(Game.jail["in_jail"]):
		open_jail_panel()
	else:
		close_panels()

func _on_jail_breakout() -> void :
	var res: = JailSystem.breakout_attempt()
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(Game.jail["in_jail"]):
		open_jail_panel()
	else:
		close_panels()


func _build_pause() -> void :
	pause_panel = _panel("Paused")
	var vb: = _panel_vbox(pause_panel)
	var resume: = _btn("Resume")
	resume.pressed.connect(toggle_pause)
	vb.add_child(resume)
	var save: = _btn("Save game")
	save.pressed.connect(Callable(self, "_on_btn_save"))
	vb.add_child(save)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	for d in [["Phone", "_on_btn_phone"], ["Bag", "_on_btn_inventory"], ["Switch", "_on_btn_switch"], ["Camera", "_on_btn_camera"]]:
		var rb: = _btn(d[0])
		rb.custom_minimum_size = Vector2(118, 56)
		rb.pressed.connect(func() -> void: close_panels(); call(d[1]))
		row.add_child(rb)
	var cine: = _btn("Cinematic mode: %s" % ("ON" if bool(Game.settings.get("cinematic", true)) else "OFF"))
	cine.pressed.connect(Callable(self, "_on_toggle_cinematic").bind(cine))
	vb.add_child(cine)
	var gfx: = _btn("Graphics: Auto")
	gfx.pressed.connect(Callable(self, "_on_cycle_gfx").bind(gfx))
	vb.add_child(gfx)
	# v1.3.1 controls: car view, tilt steering, sensitivity + deadzone sliders
	var cv: = _btn("Car camera: %s" % String(Game.settings.get("car_view", "chase")).capitalize())
	cv.pressed.connect(func() -> void:
		if main != null:
			if main.current_car != null:
				main.cycle_drive_view()
			else:
				main.drive_view = DriveControls.next_view(main.drive_view)
				Game.settings["car_view"] = main.drive_view
		cv.text = "Car camera: %s" % String(Game.settings.get("car_view", "chase")).capitalize())
	vb.add_child(cv)
	var tilt: = _btn("Tilt steering: %s" % ("ON" if bool(Game.settings.get("tilt_steer", false)) else "OFF"))
	tilt.pressed.connect(func() -> void:
		Game.settings["tilt_steer"] = not bool(Game.settings.get("tilt_steer", false))
		tilt.text = "Tilt steering: %s" % ("ON" if bool(Game.settings["tilt_steer"]) else "OFF"))
	vb.add_child(tilt)
	for sd in [["cam_sens", "Camera sensitivity", 0.3, 2.5, 1.0], ["stick_sens", "Joystick / tilt sensitivity", 0.3, 2.5, 1.0], ["stick_deadzone", "Stick deadzone", 0.02, 0.4, 0.15]]:
		vb.add_child(_setting_slider(String(sd[0]), String(sd[1]), float(sd[2]), float(sd[3]), float(sd[4])))
	var gyro: = _btn("Gyro look: OFF")
	gyro.pressed.connect(Callable(self, "_on_toggle_gyro").bind(gyro))
	vb.add_child(gyro)
	var vr: = _btn("Cardboard split view: OFF")
	vr.pressed.connect(Callable(self, "_on_toggle_vr").bind(vr))
	vb.add_child(vr)
	var menu: = _btn("Main menu")
	menu.pressed.connect(Callable(self, "_on_main_menu"))
	vb.add_child(menu)
	var quit: = _btn("Quit")
	quit.pressed.connect( func() -> void : get_tree().quit())
	vb.add_child(quit)

func _setting_slider(key: String, title: String, lo: float, hi: float, dflt: float) -> Control:
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lab: = Label.new()
	lab.custom_minimum_size = Vector2(250, 0)
	lab.add_theme_font_size_override("font_size", 20)
	var sl: = HSlider.new()
	sl.name = "Slider_" + key
	sl.min_value = lo
	sl.max_value = hi
	sl.step = 0.01
	sl.custom_minimum_size = Vector2(260, 48)
	sl.value = float(Game.settings.get(key, dflt))
	lab.text = "%s  %.2f" % [title, sl.value]
	sl.value_changed.connect(func(v: float) -> void:
		Game.settings[key] = v
		lab.text = "%s  %.2f" % [title, v]
		if key == "stick_deadzone":
			DriveControls.apply_move_deadzone(v))
	row.add_child(lab)
	row.add_child(sl)
	return row

func toggle_pause() -> void :
	if main != null and main.menu_open:
		return
	if pause_panel.visible:
		close_panels()
	else:
		close_panels()
		pause_panel.visible = true
		Game.paused = true

func _on_toggle_cinematic(b: Button) -> void :
	Game.settings["cinematic"] = not bool(Game.settings.get("cinematic", true))
	b.text = "Cinematic mode: %s" % ("ON" if bool(Game.settings["cinematic"]) else "OFF")
	if main != null and main.cinematic != null:
		main.cinematic._refresh_post()

const GFX_CYCLE: = ["auto", "survival", "balanced", "high", "ultra"]
func _on_cycle_gfx(b: Button) -> void :
	var cur: = String(Game.settings.get("gfx_tier", "auto"))
	var nxt: String = GFX_CYCLE[(GFX_CYCLE.find(cur) + 1) % GFX_CYCLE.size()]
	if main != null and main.governor != null:
		main.governor.set_manual(nxt)
	else:
		Game.settings["gfx_tier"] = nxt
	b.text = "Graphics: %s" % nxt.capitalize()

func _on_toggle_gyro(b: Button) -> void :
	Game.settings["gyro"] = not bool(Game.settings.get("gyro", false))
	b.text = "Gyro look: %s" % ("ON" if bool(Game.settings["gyro"]) else "OFF")
	Game.emit_signal("toast", "Gyro look %s." % ("on — tilt the phone to look" if bool(Game.settings["gyro"]) else "off"))

func _on_toggle_vr(b: Button) -> void :
	Game.settings["vr"] = not bool(Game.settings.get("vr", false))
	b.text = "Cardboard split view: %s" % ("ON" if bool(Game.settings["vr"]) else "OFF")
	vr_root.visible = bool(Game.settings["vr"])
	Game.emit_signal("toast", "Cardboard split view %s. Seated play, instant exit with the same button." % ("on" if bool(Game.settings["vr"]) else "off"))

func _on_main_menu() -> void :
	close_panels()
	show_start_menu()

func _build_start() -> void :
	# v1.1.1: the start screen is its own full-screen layer (poster, scrim, panel) drawn above the game HUD.
	start_layer = Control.new()
	start_layer.name = "StartLayer"
	start_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_layer.visible = false
	root.add_child(start_layer)




	if ResourceLoader.exists("res://textures/start_screen.jpg"):
		start_bg = TextureRect.new()
		start_bg.texture = load("res://textures/start_screen.jpg")
		start_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		start_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		start_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		start_bg.visible = false
		start_bg.mouse_filter = Control.MOUSE_FILTER_STOP
		start_layer.add_child(start_bg)
		start_scrim = ColorRect.new()
		start_scrim.color = Color(0, 0, 0, 0.55)
		start_scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		start_scrim.custom_minimum_size = Vector2(0, 460)
		start_scrim.visible = false
		start_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		start_layer.add_child(start_scrim)
	start_panel = _panel("Welcome to the Trenches")
	root.remove_child(start_panel)
	start_layer.add_child(start_panel)
	var vb: = _panel_vbox(start_panel)


	var opening: = Label.new()
	opening.text = "From the mind of John Arenz of JGA Enterprises brings Elegance with Consequences — Welcome to the Trenches: Chicago Barrios."
	opening.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	opening.custom_minimum_size = Vector2(480, 60)
	opening.add_theme_font_size_override("font_size", 18)
	opening.add_theme_color_override("font_color", Color(1, 0.9, 0.55))
	vb.add_child(opening)
	var sub: = Label.new()
	sub.text = "Chicago Barrios — summer 2015. Little Village, 26th Street.\nMarcus + Renee. $500 each. One summer. The city remembers."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(480, 60)
	vb.add_child(sub)



	var headline: = Label.new()
	headline.text = "Your block. Now in VR."
	headline.add_theme_font_size_override("font_size", 20)
	headline.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	vb.add_child(headline)
	var cont: = _btn("Continue")
	cont.pressed.connect(Callable(self, "_on_continue"))
	vb.add_child(cont)
	_cont_btn = cont
	_start_buttons.append(cont)
	var newg: = _btn("New game")
	newg.pressed.connect(Callable(self, "_on_new_game"))
	vb.add_child(newg)
	_start_buttons.append(newg)
	_loading_label = Label.new()
	_loading_label.text = "Loading the neighborhood..."
	_loading_label.add_theme_font_size_override("font_size", 20)
	_loading_label.visible = false
	vb.add_child(_loading_label)
	var ver: = Label.new()
	ver.text = "Version 1.3.1"
	ver.add_theme_font_size_override("font_size", 16)
	vb.add_child(ver)
	var mode_lab: = Label.new()
	mode_lab.text = "HOW DO YOU PLAY? — pick one:"
	mode_lab.add_theme_font_size_override("font_size", 18)
	vb.add_child(mode_lab)
	var mode_row: = HBoxContainer.new()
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
	var help: = Label.new()
	help.text = "Move: WASD / arrows / left stick · Look: mouse / right-side drag / gyro · Interact: E · Switch: C · Save: F · Phone: Q · Camera: V · Pistol: 1 · Knife: 2 · Reload: R · Fire: click / Fire button"
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(480, 60)
	vb.add_child(help)
	_refresh_mode_buttons()

func _refresh_mode_buttons() -> void :
	var mode: = Game.play_mode()
	if _mode_flat_btn != null:
		_mode_flat_btn.modulate = Color(1, 1, 1) if mode == "flat" else Color(0.6, 0.6, 0.6)
	if _mode_cardboard_btn != null:
		_mode_cardboard_btn.modulate = Color(1, 1, 1) if mode == "cardboard" else Color(0.6, 0.6, 0.6)
	if _mode_vr_btn != null:
		_mode_vr_btn.modulate = Color(1, 1, 1) if mode == "vr" else Color(0.6, 0.6, 0.6)

func _on_mode_flat() -> void :
	Game.set_play_mode("flat")
	_refresh_mode_buttons()
	if mode_note != null:
		mode_note.text = "Flat mode — the game as it stands, on the phone."

func _on_mode_cardboard() -> void :


	Game.set_play_mode("cardboard")
	_refresh_mode_buttons()
	if mode_note != null:
		mode_note.text = "Cardboard — slip the phone into a $5 viewer. Stereo split-screen + gyro look. 3DOF head turns; move and act with the controller."

func _on_mode_headset() -> void :
	Game.set_play_mode("vr")
	_refresh_mode_buttons()
	if mode_note != null:
		mode_note.text = "Headset — needs a real OpenXR headset; plays flat if none is found."

func _on_mode_vr() -> void :

	_on_mode_headset()

func show_mode_note(text: String) -> void :
	if mode_note != null:
		mode_note.text = text

func enable_cardboard(v: bool) -> void :


	Game.settings["vr"] = v
	if vr_root != null:
		vr_root.visible = v

func show_start_menu() -> void :
	close_panels()
	if main != null:
		main.menu_open = true



	if vr_root != null:
		vr_root.visible = false
	start_panel.visible = true
	if start_layer != null:
		start_layer.visible = true
	start_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	if start_bg != null:
		start_bg.visible = true
	if start_scrim != null:
		start_scrim.visible = true
	if Game.legacy_echoes.is_empty():
		start_echoes.text = ""
	else:
		var lines: = ["The city remembers past lives:"]
		for e in Game.legacy_echoes:
			lines.append("- %s: %s, %s, $%.0f" % [e["name"], e["ending"], e["rank"], float(e["cash"])])
		start_echoes.text = "\n".join(lines)
	if _cont_btn != null:
		_cont_btn.visible = Game.save_exists
	_refresh_mode_buttons()
	if mode_note != null:
		match Game.play_mode():
			"cardboard":
				mode_note.text = "Cardboard — slip the phone into a $5 viewer. Stereo split-screen + gyro look."
			"vr":
				mode_note.text = "Headset — needs a real OpenXR headset; plays flat if none is found."

func hide_start_menu() -> void :
	start_panel.visible = false
	if start_layer != null:
		start_layer.visible = false
	if start_bg != null:
		start_bg.visible = false
	if start_scrim != null:
		start_scrim.visible = false

func show_loading(on: bool) -> void :
	if _loading_label != null:
		_loading_label.visible = on
	for b in _start_buttons:
		if is_instance_valid(b):
			b.disabled = on

func _on_continue() -> void :
	if main == null:
		return
	await main.ensure_world()
	var res: Dictionary = main.continue_game()
	Game.emit_signal("toast", String(res.get("msg", "")))

func _on_new_game() -> void :
	if main == null:
		return
	await main.ensure_world()
	main.start_new_game()

func _build_ending() -> void :
	ending_panel = _panel("New Year's Day, 2016")
	var vb: = _panel_vbox(ending_panel)
	ending_text = Label.new()
	ending_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_text.custom_minimum_size = Vector2(480, 200)
	vb.add_child(ending_text)
	var again: = _btn("New game+ (the city remembers)")
	again.pressed.connect(Callable(self, "_on_new_game"))
	vb.add_child(again)
	var menu: = _btn("Main menu")
	menu.pressed.connect(Callable(self, "_on_main_menu"))
	vb.add_child(menu)

func show_ending() -> void :
	close_panels()
	ending_panel.visible = true
	var lines: = ["The year turns. The Ledger reads your life back to you.\n"]
	for cid in ["marcus", "renee"]:
		var c: Dictionary = Game.characters[cid]
		lines.append("%s — %s · Rank %s · $%.0f · %d shifts · %d arrests · %d days in jail" % [
			c["name"], Game.compute_ending(cid), Game.rank_name(cid), float(c["cash"]), 
			int(c["shifts_worked"]), int(c["record"]["arrests"]), int(c["record"]["jail_days"])])
	lines.append("\nLegacy: the next run carries echoes — a mural, a shop name, a reputation that arrives before you do. Never money. Only memory.")
	ending_text.text = "\n".join(lines)
	Game.paused = true


func _build_vr() -> void :
	vr_root = Control.new()
	vr_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr_root.visible = false
	add_child(vr_root)
	var split: = HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr_root.add_child(split)
	var vp_size: = Vector2(640, 720)
	vr_vp_l = SubViewport.new()
	vr_vp_l.size = vp_size
	vr_vp_l.world_3d = get_viewport().world_3d
	vr_cam_l = Camera3D.new()
	vr_cam_l.fov = 70.0
	vr_cam_l.near = 0.05
	vr_cam_l.far = 400.0
	vr_cam_l.current = true
	vr_vp_l.add_child(vr_cam_l)
	var cont_l: = SubViewportContainer.new()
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
	var cont_r: = SubViewportContainer.new()
	cont_r.add_child(vr_vp_r)
	cont_r.stretch = true
	split.add_child(cont_r)
	var exit_b: = _btn("Exit VR")
	exit_b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	exit_b.pressed.connect(Callable(self, "_on_exit_vr"))
	vr_root.add_child(exit_b)
	move_child(vr_root, 0)








func _on_exit_vr() -> void :
	Game.settings["vr"] = false
	vr_root.visible = false


func _build_inventory() -> void :
	inventory_panel = _panel("Inventory")
	var vb: = _panel_vbox(inventory_panel)
	inventory_list = VBoxContainer.new()
	vb.add_child(inventory_list)
	var close: = _btn("Close")
	close.pressed.connect(close_panels)
	vb.add_child(close)

func toggle_inventory() -> void :
	if inventory_panel.visible:
		close_panels()
		return
	open_inventory()

func open_inventory() -> void :
	close_panels()
	inventory_panel.visible = true
	for ch in inventory_list.get_children():
		ch.queue_free()
	var c: = Game.active_char()
	inventory_list.add_child(_ptext("Cash: $%.2f · Banked: $%.2f · Unfenced loot: $%.2f · Rank: %s · Lifestyle: %s · Home: %s · Car: %s" % [
		float(c["cash"]), float(c.get("banked", 0.0)), float(c.get("loot", 0.0)), 
		Game.rank_name(Game.active), Game.lifestyle_tier(), String(c["home"]), 
		String(c["car"]) if String(c["car"]) != "" else "none"]))
	inventory_list.add_child(_ptext("Energy %.0f · Hunger %.0f · Hygiene %.0f · Health %d" % [
		float(c["needs"]["energy"]), float(c["needs"]["hunger"]), float(c["needs"]["hygiene"]), int(c["skills"]["health"])]))
	var clues: Array = c.get("clues", [])
	var heat_line: = "Heat: %d stars — clues: %s" % [Game.wanted_stars(), ", ".join(clues) if not clues.is_empty() else "none"]
	if String(c.get("search_zone", "")) != "":
		heat_line += " · Search in %s" % String(c["search_zone"])
	if bool(c.get("masked", false)):
		heat_line += " · Masked"
	inventory_list.add_child(_ptext(heat_line))
	if not clues.is_empty() or bool(c.get("masked", false)):
		var hrow: = HBoxContainer.new()
		if clues.has("face") or not bool(c.get("masked", false)):
			var mask: = _btn("Mask up")
			mask.pressed.connect(Callable(self, "_on_mask_up"))
			hrow.add_child(mask)
		if clues.has("outfit"):
			var outfit: = _btn("Change outfit")
			outfit.pressed.connect(Callable(self, "_on_change_outfit"))
			hrow.add_child(outfit)
		if clues.has("plate"):
			var swap: = _btn("Swap car")
			swap.pressed.connect(Callable(self, "_on_swap_vehicle"))
			hrow.add_child(swap)
		if hrow.get_child_count() > 0:
			inventory_list.add_child(hrow)

	inventory_list.add_child(_ptext("— Weapons —"))
	for wid in ["pistol", "knife"]:
		var row: = HBoxContainer.new()
		var lab: = Label.new()
		lab.text = Weapons.weapon_label(c, wid)
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		var owned: = false
		if wid == "pistol":
			owned = bool(c["weapons"]["pistol"]["owned"])
		else:
			owned = bool(c["weapons"]["knife"]["owned"])
		if owned:
			var eq: = _btn("Equip")
			eq.pressed.connect(Callable(self, "_on_equip_weapon").bind(wid))
			row.add_child(eq)
		inventory_list.add_child(row)

	inventory_list.add_child(_ptext("— Items —"))
	var inv: Array = c["inventory"]
	if inv.is_empty():
		inventory_list.add_child(_ptext("Nothing carried. Buy food, clothes and gear at the shops."))
	for iid in inv:
		var item: = GameData.item_by_id(String(iid))
		if item.is_empty():
			continue
		var row: = HBoxContainer.new()
		var lab: = Label.new()
		lab.text = String(item["name"])
		lab.custom_minimum_size = Vector2(320, 0)
		row.add_child(lab)
		if String(item.get("kind", "")) == "food":
			var eat: = _btn("Eat")
			eat.pressed.connect(Callable(self, "_on_eat_item").bind(String(iid)))
			row.add_child(eat)
		inventory_list.add_child(row)
	Game.paused = true

func _on_mask_up() -> void :
	Game.mask_up()
	Game.emit_signal("toast", "Mask up. They can't make your face now.")
	open_inventory()

func _on_change_outfit() -> void :
	Game.change_outfit()
	Game.emit_signal("toast", "Changed outfit. The fit is gone.")
	open_inventory()

func _on_swap_vehicle() -> void :
	Game.swap_vehicle()
	Game.emit_signal("toast", "Swapped the car. The plate is gone.")
	open_inventory()

func _on_equip_weapon(wid: String) -> void :
	if main != null:
		main._do_weapon(wid)
	open_inventory()

func _on_eat_item(item_id: String) -> void :
	var c: = Game.active_char()
	var item: = GameData.item_by_id(item_id)
	if item.is_empty():
		return
	c["inventory"].erase(item_id)
	c["needs"]["hunger"] = clampf(float(c["needs"]["hunger"]) + float(item.get("hunger", 0)), 0.0, 100.0)
	Game.ledger_append("ITEM_USED", {"character": Game.active, "item": item_id})
	Game.emit_signal("toast", "Ate %s. Hunger %.0f." % [item["name"], float(c["needs"]["hunger"])])
	open_inventory()


func _build_generic() -> void :
	generic_panel = _panel("Panel")
	var vb: = _panel_vbox(generic_panel)
	generic_list = VBoxContainer.new()
	vb.add_child(generic_list)
	var close: = _btn("Close")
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

func _generic_row(list: VBoxContainer, text: String, btn_text: String, cb: Callable) -> void :
	var row: = HBoxContainer.new()
	var lab: = Label.new()
	lab.text = text
	lab.custom_minimum_size = Vector2(320, 0)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(lab)
	if btn_text != "":
		var b: = _btn(btn_text)
		b.pressed.connect(cb)
		row.add_child(b)
	list.add_child(row)

func open_garage(garage_id: String) -> void :
	var list: = _open_generic("Garage — %s" % garage_id)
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

func _on_retrieve_car(garage_id: String, idx: int) -> void :
	var res: = Game.retrieve_car(idx)
	Game.emit_signal("toast", String(res.get("msg", "Car retrieved.")))
	if bool(res.get("ok", false)) and main != null:
		var entry: Dictionary = res.get("car", {})
		main.spawn_retrieved_car(String(entry.get("car_id", "tired_sedan")))
	open_garage(garage_id)

func _on_store_arrival_car(garage_id: String) -> void :
	if main == null or main._garage_arrival_car == null:
		return
	var res: = Game.store_car(main._garage_arrival_car.to_stored(garage_id), garage_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	main._garage_arrival_car.queue_free()
	main._garage_arrival_car = null
	open_garage(garage_id)

func open_customize() -> void :
	var list: = _open_generic("Customize — garage")
	var stored: Array = Game.garage_cars("garage_home")
	if stored.is_empty():
		_generic_row(list, "No stored car to customize. Buy one at the car shop first.", "", Callable())
		return
	for e in stored:
		var ed: Dictionary = e
		var idx: = int(ed.get("index", 0))
		var car_e: Dictionary = ed.get("car", {})
		var label: = "%s — %s" % [String(car_e.get("car_name", car_e.get("car_id", "?"))), String(car_e.get("paint_color", "stock"))]
		_generic_row(list, label + " — paint $150", "Paint", Callable(self, "_on_customize_car").bind(idx, "paint", "red", 150.0))
		_generic_row(list, label + " — rims $200", "Rims", Callable(self, "_on_customize_car").bind(idx, "rims", "chrome", 200.0))
		_generic_row(list, label + " — hydraulics $300", "Hydraulics", Callable(self, "_on_customize_car").bind(idx, "hydraulics", "", 300.0))
		_generic_row(list, label + " — engine upgrade $500", "Engine", Callable(self, "_on_customize_car").bind(idx, "upgrade", "engine", 500.0))
		_generic_row(list, label + " — repair $%.0f" % (float(car_e.get("damage", 0.0)) * 1.5), "Repair", Callable(self, "_on_repair_stored_car").bind(idx))

func _on_customize_car(idx: int, kind: String, opt: String, price: float) -> void :
	var res: = Game.customize_car(idx, kind, opt, price)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_customize()

func _on_repair_stored_car(idx: int) -> void :
	var res: = Game.repair_stored_car(idx)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_customize()

func open_car_shop() -> void :
	var list: = _open_generic("Car shop — buy with clean cash")
	for cd in GameData.CARS:
		var price: = float(cd["price"]) * Game.price_modifier("carshop")
		_generic_row(list, "%s — $%.0f (top %d)" % [String(cd["name"]), price, int(cd["top_speed"])], "Buy", Callable(self, "_on_buy_car_shop").bind(String(cd["id"])))

func _on_buy_car_shop(car_id: String) -> void :
	var res: = Game.buy_car_shop(car_id, "garage_home")
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_car_shop()

func open_outfit() -> void :
	var list: = _open_generic("Outfits — changing sheds the outfit/face clue")
	for o in GameData.OUTFITS:
		var oid: = String(o["id"])
		var owned: = (Game.active_char().get("owned_outfits", []) as Array).has(oid)
		var worn: = String(Game.active_char().get("outfit", "street")) == oid
		var label: = "%s — %s" % [String(o["name"]), String(o.get("desc", ""))]
		if worn:
			label += " (wearing)"
		elif owned:
			label += " (owned)"
		else:
			label += " — $%.0f" % float(o.get("price", 0.0))
		_generic_row(list, label, "Wear" if owned or worn else "Buy", Callable(self, "_on_outfit").bind(oid))

func _on_outfit(oid: String) -> void :
	var res: = Game.buy_outfit(oid)
	Game.emit_signal("toast", String(res.get("msg", "")))
	if bool(res.get("ok", false)) and main != null:
		main._apply_character_look()
	open_outfit()

func open_stash() -> void :
	var list: = _open_generic("Stash — pocket / banked / unfenced")
	var c: = Game.active_char()
	_generic_row(list, "Pocket: $%.2f · Banked: $%.2f · Unfenced loot: $%.2f" % [float(c["cash"]), float(c.get("banked", 0.0)), float(c.get("loot", 0.0))], "", Callable())
	_generic_row(list, "Deposit $100 to the stash", "Deposit", Callable(self, "_on_stash").bind(100.0))
	_generic_row(list, "Withdraw $100 from the stash", "Withdraw", Callable(self, "_on_stash").bind(-100.0))

func _on_stash(amount: float) -> void :
	var res: Dictionary
	if amount > 0.0:
		res = Game.stash_deposit("safehouse", amount)
	else:
		res = Game.stash_withdraw("safehouse", - amount)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_stash()

func open_gun_shop() -> void :
	var list: = _open_generic("Gun shop — licensed + black market")
	for shop_id in GameData.GUN_SHOPS:
		var gs: Dictionary = GameData.GUN_SHOPS[shop_id]
		_generic_row(list, "%s — %s (markup %.0f%%, heat risk %d)" % [String(gs.get("name", shop_id)), String(gs.get("desc", "")), float(gs.get("markup", 1.0)) * 100.0 - 100.0, int(gs.get("heat_risk", 0))], "", Callable())
		for wid in gs.get("stock", []):
			var w: Dictionary = GameData.WEAPONS.get(String(wid), {})
			if w.is_empty():
				continue
			var price: = float(w.get("price", 0.0)) * float(gs.get("markup", 1.0))
			_generic_row(list, "%s — $%.0f (dmg %d, mag %d)" % [String(w.get("name", wid)), price, int(w.get("damage", 0)), int(w.get("mag", 0))], "Buy", Callable(self, "_on_buy_weapon").bind(String(wid), shop_id))

	var cur: = ""
	if main != null:
		cur = main.player_node.current_weapon
	if cur != "" and cur != "none":
		_generic_row(list, "Attachments for %s:" % cur, "", Callable())
		for aid in GameData.ATTACHMENTS:
			var a: Dictionary = GameData.ATTACHMENTS[aid]
			_generic_row(list, "%s — $%.0f (%s)" % [String(a.get("name", aid)), float(a.get("price", 0.0)), String(a.get("effect", ""))], "Buy", Callable(self, "_on_buy_attachment").bind(cur, aid))
		_generic_row(list, "Upgrade damage (tiered, $150/$300/$600)", "Upgrade", Callable(self, "_on_upgrade_weapon").bind(cur, "damage"))

func _on_buy_weapon(wid: String, shop_id: String) -> void :
	var res: = Game.buy_weapon(wid, shop_id)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_gun_shop()

func _on_buy_attachment(wid: String, aid: String) -> void :
	var res: = Game.buy_attachment(wid, aid)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_gun_shop()

func _on_upgrade_weapon(wid: String, path: String) -> void :
	var res: = Game.upgrade_weapon(wid, path)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_gun_shop()

func open_tattoo() -> void :
	var list: = _open_generic("Ink & Soul — every mark means something")
	for design in ["26th", "rose", "skull"]:
		var desc: String = {"26th": "+5 rep", "rose": "+5 friend (Rosa)", "skull": "+5 fear"}.get(design, "")
		_generic_row(list, "Tattoo: %s — $80 (%s)" % [design, desc], "Get ink", Callable(self, "_on_tattoo").bind(design))

func _on_tattoo(design: String) -> void :
	var res: = Game.get_tattoo(design)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_tattoo()

func open_letters() -> void :
	var list: = _open_generic("Safehouse mailbox — letters persist, re-read them")
	var letters: Array = Game.world.get("letters", [])
	if letters.is_empty():
		_generic_row(list, "No letters yet. The block writes when it has something to say.", "", Callable())
	else:
		for l in letters:
			var d: Dictionary = l
			_generic_row(list, "[%s] %s" % [String(d.get("kind", "?")), String(d.get("text", ""))], "", Callable())

func open_history_wall() -> void :
	var list: = _open_generic("History Wall — Rosa's, photos of the block through the years")
	var deeds: = 0
	for e in Game.ledger:
		if String((e as Dictionary).get("type", "")) in ["MISSION_COMPLETE", "BOSS_BEATEN", "BRANCH_COMPLETE", "BOOTSTRAP_COMPLETE", "BUSINESS_BOUGHT"]:
			deeds += 1
			_generic_row(list, "%s — %s" % [String(e.get("type", "")), String((e.get("data", {}) as Dictionary).get("character", ""))], "", Callable())
	if deeds == 0:
		_generic_row(list, "No deeds on the wall yet. Make some.", "", Callable())

func open_impound() -> void :
	var list: = _open_generic("Impound lot — pay the fee or steal it back")
	var imp: Array = Game.world.get("impound", [])
	if imp.is_empty():
		_generic_row(list, "Nothing impounded. Keep it that way.", "", Callable())
	else:
		for i in range(imp.size()):
			var e: Dictionary = imp[i]
			_generic_row(list, "%s — retrieve $200" % String(e.get("car_name", e.get("car_id", "?"))), "Retrieve $200", Callable(self, "_on_retrieve_impound").bind(i))
			_generic_row(list, "%s — steal it back (30%% caught, +2 heat)" % String(e.get("car_name", e.get("car_id", "?"))), "Steal back", Callable(self, "_on_steal_back").bind(i))

func _on_retrieve_impound(idx: int) -> void :
	var res: = Game.retrieve_impound(idx)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_impound()

func _on_steal_back(idx: int) -> void :
	var res: = Game.steal_back_car(idx)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_impound()

func open_heist_board() -> void :
	var list: = _open_generic("Heist planning board — pick crew / approach / driver")
	var plan: Dictionary = Game.world.get("heist_plan", {})
	if not plan.is_empty():
		_generic_row(list, "Active plan: %s (%s) — crew takes 40%%" % [String(plan.get("business", "?")), String(plan.get("style", "?"))], "", Callable())
	for bid in Game.shops:
		var shop: Dictionary = Game.shops[bid]
		if float(shop.get("cash", 0.0)) >= 100.0:
			_generic_row(list, "%s — till $%.0f" % [GameData.business_by_id(bid)["name"], float(shop.get("cash", 0.0))], "Plan loud ($100)", Callable(self, "_on_plan_heist").bind(bid, "loud"))
			_generic_row(list, "%s — till $%.0f" % [GameData.business_by_id(bid)["name"], float(shop.get("cash", 0.0))], "Plan quiet ($100)", Callable(self, "_on_plan_heist").bind(bid, "stealth"))

func _on_plan_heist(bid: String, style: String) -> void :
	var res: = Game.plan_heist(bid, style)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_heist_board()

func open_safehouse_upgrades() -> void :
	var list: = _open_generic("Safehouse upgrades — spend cash, protect the stash")
	var levels: = {"security": "Stash security (raid protection)", "furniture": "Furniture (rest bonus)", "lookout": "Lookout (early warning)"}
	var prices: = {"security": [500.0, 1000.0], "furniture": [200.0, 400.0], "lookout": [300.0, 600.0]}
	for kind in levels:
		var lvl: = Game.safehouse_upgrade_level("safehouse", kind)
		var label: = "%s — level %d/2" % [String(levels[kind]), lvl]
		if lvl >= 2:
			_generic_row(list, label + " (maxed)", "", Callable())
		else:
			_generic_row(list, label + " — next $%.0f" % float((prices[kind] as Array)[lvl]), "Upgrade", Callable(self, "_on_safehouse_upgrade").bind(kind))

func _on_safehouse_upgrade(kind: String) -> void :
	var res: = Game.safehouse_upgrade("safehouse", kind)
	Game.emit_signal("toast", String(res.get("msg", "")))
	open_safehouse_upgrades()

func show_incoming_call(from_name: String, text: String) -> void :


	close_panels()
	_panel_vbox(generic_panel).get_child(0).text = "Incoming call"
	generic_panel.visible = true
	for ch in generic_list.get_children():
		ch.queue_free()
	var lab: = Label.new()
	lab.text = "%s: %s" % [from_name, text]
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size = Vector2(480, 60)
	generic_list.add_child(lab)
	var ans: = _btn("Answer")
	ans.pressed.connect(Callable(self, "_on_call_answer_btn"))
	generic_list.add_child(ans)
	var dec: = _btn("Decline")
	dec.pressed.connect(Callable(self, "_on_call_decline_btn"))
	generic_list.add_child(dec)
	Game.paused = true

func _on_call_answer_btn() -> void :
	close_panels()
	if main != null:
		main._on_call_answer(String(Game.active_char()["flags"].get("incoming_call_from", "")))

func _on_call_decline_btn() -> void :
	close_panels()
	if main != null:
		main._on_call_decline(String(Game.active_char()["flags"].get("incoming_call_from", "")))

func set_music_manager(m: TrenchesMusicManager) -> void :
	_music_manager = m
	_refresh_radio()

func show_dj_line(line: String) -> void :
	if _dj_label != null:
		_dj_label.text = "DJ: %s" % line

func _refresh_radio() -> void :
	if _music_manager == null or _radio_label == null:
		return
	_radio_label.text = "%s — %s" % [_music_manager.station_name(), _music_manager.status_line()]

func show_glimpse(kind: String) -> void :


	var list: = _open_generic("GLIMPSE — a prediction, not a fact")
	var c: = Game.active_char()
	var heat: = int(c["heat"])
	var stars: = Game.wanted_stars()
	if kind == "rob":
		_generic_row(list, "If you rob loud: +2 heat, the till is yours, the alarm brings cops in ~30 s.", "", Callable())
		_generic_row(list, "If you rob quiet: half the till, +0 heat if nobody sees you.", "", Callable())
		_generic_row(list, "Your heat now: %d (%d stars). A loud hit puts you at %d stars." % [heat, stars, mini(6, stars + 2)], "", Callable())
	else:
		_generic_row(list, "If you settle it: the beef ends, rep +5, no heat.", "", Callable())
		_generic_row(list, "If you spare them: they owe you — a favor later, maybe a tip.", "", Callable())
		_generic_row(list, "Your rep now: %d. The block is watching." % int(c["rep"]), "", Callable())

func toggle_photo_mode() -> void :


	_photo_mode = not _photo_mode
	root.visible = not _photo_mode
	if _photo_mode:
		Game.emit_signal("toast", "Photo mode — drag to orbit, tap again to exit. The shot saves to your gallery.")
	else:
		Game.phone_take_photo("26th St — dusk")
		Game.emit_signal("toast", "Shot saved to your gallery.")

func _build_crosshair() -> void :
	_crosshair = Label.new()
	_crosshair.text = "+"
	_crosshair.add_theme_font_size_override("font_size", 28)
	_crosshair.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.visible = false
	add_child(_crosshair)

func _build_red_vignette() -> void :
	_red_vignette = ColorRect.new()
	_red_vignette.color = Color(0.6, 0.0, 0.0, 0.25)
	_red_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_red_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_red_vignette.visible = false
	add_child(_red_vignette)

func show_toast(text: String, severity: String = "INFO") -> void :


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

# v1.3 controller-only actions (real Bluetooth pad and the on-screen pad's D-pad / SELECT)
func _unhandled_input(event: InputEvent) -> void :
	if event is InputEventKey:
		return
	if event.is_action_pressed("map_open") or event.is_action_pressed("map_quick"):
		_open_map()
	elif event.is_action_pressed("dpad_phone"):
		toggle_phone()
	elif (event.is_action_pressed("cycle_next") or event.is_action_pressed("cycle_prev")) and not (main != null and main.current_car != null):
		Input.action_press("weapon_swap")
		Input.action_release.call_deferred("weapon_swap")
