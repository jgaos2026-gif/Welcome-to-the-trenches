class_name TrenchTouchHud
extends Control
# v1.3 phone-first controls (field report from John's Galaxy A17: v1.2 controls felt wrong).
# - Floating joystick: put the left thumb down anywhere in the left 42% of the screen;
#   push past 90% to sprint. A faint ring shows where it rests.
# - Camera: drag anywhere on the right side that is not a button (player.gd handles it).
# - One big context button that says what it will do (TALK / ENTER CAR / ENTER / EXIT),
#   hidden when there is nothing to do. Sprint (hold) and Jump next to it.
# - Top-right: Phone and Menu only. Everything else lives in the Menu.
# - Objective card top-left: what to do next and how far, from TrenchObjective.
# All sizes are in canvas units (720 high). At 2340x1080 that is x1.5 -> the context
# button is ~200 px (~13 mm) across, sprint ~138 px.

signal context_pressed
signal menu_pressed
signal phone_pressed

const JOY_ZONE: = 0.42
const JOY_R: = 95.0
const KNOB_R: = 42.0
const SPRINT_PUSH: = 0.9

var hud: CanvasLayer = null
var joy_value: = Vector2.ZERO
var joy_active: = false
var _joy_id: = -1
var _joy_center: = Vector2.ZERO
var _joy_rest: = Vector2.ZERO
var _sprint_held: = false
var _stick_sprint: = false

var ctx_btn: Button
var sprint_btn: Button
var jump_btn: Button
var fire_btn: Button
var phone_btn: Button
var menu_btn: Button
var objective_card: PanelContainer
var objective_label: Label
var objective_dist: Label
var status_label: Label
var edge_arrow: Label
var heat_chip: Label
var _pulse: = 0.0
var safe_left: = 0.0
var safe_right: = 0.0
var context_kind: = ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	apply_safe_area()
	get_viewport().size_changed.connect(apply_safe_area)

static func round_box(col: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb

func _round_button(text: String, d: float, col: Color, border: Color, font: int) -> Button:
	var b: = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(d, d)
	b.size = Vector2(d, d)
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_stylebox_override("normal", round_box(col, border, int(d / 2)))
	b.add_theme_stylebox_override("hover", round_box(col, border, int(d / 2)))
	b.add_theme_stylebox_override("pressed", round_box(col.lightened(0.25), Color(0.918, 0.702, 0.031), int(d / 2)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	b.add_theme_color_override("font_hover_color", Color(0.96, 0.97, 0.99))
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(b)
	return b

func _build() -> void:
	var glass: = Color(0.05, 0.08, 0.15, 0.62)
	var line: = Color(1, 1, 1, 0.28)
	ctx_btn = _round_button("TALK", 132, Color(0.1, 0.12, 0.2, 0.78), Color(0.918, 0.702, 0.031), 22)
	ctx_btn.pressed.connect(func() -> void: context_pressed.emit())
	sprint_btn = _round_button("RUN", 92, glass, line, 18)
	sprint_btn.button_down.connect(func() -> void: _sprint_held = true; Input.action_press("sprint"))
	sprint_btn.button_up.connect(func() -> void: _sprint_held = false; if not _stick_sprint: Input.action_release("sprint"))
	jump_btn = _round_button("JUMP", 76, glass, line, 15)
	jump_btn.button_down.connect(func() -> void: Input.action_press("jump"))
	jump_btn.button_up.connect(func() -> void: Input.action_release("jump"))
	fire_btn = _round_button("FIRE", 92, Color(0.35, 0.06, 0.05, 0.7), Color(0.95, 0.35, 0.3), 18)
	fire_btn.button_down.connect(func() -> void: Input.action_press("fire"))
	fire_btn.button_up.connect(func() -> void: Input.action_release("fire"))
	fire_btn.visible = false
	phone_btn = _round_button("PHONE", 68, glass, line, 13)
	phone_btn.pressed.connect(func() -> void: phone_pressed.emit())
	menu_btn = _round_button("MENU", 68, glass, line, 13)
	menu_btn.pressed.connect(func() -> void: menu_pressed.emit())

	objective_card = PanelContainer.new()
	var sb: = round_box(Color(0.05, 0.08, 0.15, 0.72), Color(0.918, 0.702, 0.031, 0.8), 14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	objective_card.add_theme_stylebox_override("panel", sb)
	objective_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb: = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_card.add_child(vb)
	objective_label = Label.new()
	objective_label.add_theme_font_size_override("font_size", 21)
	objective_label.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.custom_minimum_size = Vector2(430, 0)
	vb.add_child(objective_label)
	objective_dist = Label.new()
	objective_dist.add_theme_font_size_override("font_size", 16)
	objective_dist.add_theme_color_override("font_color", Color(0.8, 0.86, 0.95))
	vb.add_child(objective_dist)
	add_child(objective_card)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 19)
	status_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	status_label.add_theme_constant_override("shadow_offset_x", 1)
	status_label.add_theme_constant_override("shadow_offset_y", 1)
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_label)

	heat_chip = Label.new()
	heat_chip.add_theme_font_size_override("font_size", 18)
	heat_chip.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	heat_chip.add_theme_constant_override("shadow_offset_x", 1)
	heat_chip.add_theme_constant_override("shadow_offset_y", 1)
	heat_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heat_chip.visible = false
	add_child(heat_chip)

	edge_arrow = Label.new()
	edge_arrow.text = "▲"
	edge_arrow.add_theme_font_size_override("font_size", 40)
	edge_arrow.add_theme_color_override("font_color", Color(0.918, 0.702, 0.031))
	edge_arrow.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	edge_arrow.pivot_offset = Vector2(14, 24)
	edge_arrow.visible = false
	edge_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(edge_arrow)

func apply_safe_area() -> void:
	var vp: = get_viewport_rect().size
	var win: = DisplayServer.window_get_size()
	var safe: = DisplayServer.get_display_safe_area()
	safe_left = 0.0
	safe_right = 0.0
	if win.x > 0 and safe.size.x > 0 and safe.size.x < win.x:
		safe_left = float(safe.position.x) * vp.x / float(win.x)
		safe_right = float(win.x - safe.end.x) * vp.x / float(win.x)
	var m: = 26.0
	var r: = vp.x - m - safe_right
	var b: = vp.y - m
	ctx_btn.position = Vector2(r - 132, b - 132 - 30)
	sprint_btn.position = Vector2(r - 132 - 18 - 92, b - 92)
	jump_btn.position = Vector2(r - 76 - 20, b - 132 - 30 - 18 - 76)
	fire_btn.position = Vector2(r - 132 - 18 - 92, b - 92 - 18 - 92 - 20)
	menu_btn.position = Vector2(r - 68, m - 6)
	phone_btn.position = Vector2(r - 68 - 14 - 68, m - 6)
	objective_card.position = Vector2(m + safe_left + left_inset, m + 34)
	status_label.position = Vector2(m + safe_left + left_inset + 2, m - 10)
	heat_chip.position = Vector2(m + safe_left + left_inset + 330, m - 10)
	_joy_rest = Vector2(m + safe_left + 140, vp.y - 170)
	queue_redraw()

var left_inset: = 0.0   # v1.3.1: room for the GPS minimap in the top-left corner
var pad_mode: = false   # v1.3: console pad owns the controls; this layer keeps objective/status only

func _draw() -> void:
	if pad_mode:
		return
	var c: = _joy_center if joy_active else _joy_rest
	var a: = 0.55 if joy_active else 0.22
	draw_circle(c, JOY_R, Color(0.05, 0.08, 0.15, 0.35 * a / 0.55 + 0.05))
	draw_arc(c, JOY_R, 0, TAU, 56, Color(1, 1, 1, a), 3.0, true)
	var kc: = c + joy_value * JOY_R * 0.85
	draw_circle(kc, KNOB_R, Color(1, 1, 1, a * 0.8))
	if _stick_sprint:
		draw_arc(c, JOY_R + 8, 0, TAU, 56, Color(0.918, 0.702, 0.031, 0.8), 4.0, true)

func _over_button(pos: Vector2) -> bool:
	for b in [ctx_btn, sprint_btn, jump_btn, fire_btn, phone_btn, menu_btn]:
		if b.visible and Rect2(b.position, b.size).grow(8).has_point(pos):
			return true
	return false

# Called by hud.gd from _input so the joystick works even though this Control ignores
# the mouse (camera drags must reach player._unhandled_input).
func handle_touch(event: InputEvent) -> bool:
	var vp: = get_viewport_rect().size
	if event is InputEventScreenTouch:
		if event.pressed and _joy_id < 0 and event.position.x < vp.x * JOY_ZONE and event.position.y > vp.y * 0.22 and not _over_button(event.position):
			_joy_id = event.index
			joy_active = true
			_joy_center = Vector2(clampf(event.position.x, JOY_R + 10 + safe_left, vp.x * JOY_ZONE), clampf(event.position.y, vp.y * 0.3, vp.y - JOY_R - 10))
			_update_joy(event.position)
			return true
		elif not event.pressed and event.index == _joy_id:
			release_joy()
			return true
	elif event is InputEventScreenDrag and event.index == _joy_id:
		_update_joy(event.position)
		return true
	return false

func release_joy() -> void:
	_joy_id = -1
	joy_active = false
	joy_value = Vector2.ZERO
	if _stick_sprint and not _sprint_held:
		Input.action_release("sprint")
	_stick_sprint = false
	queue_redraw()

func _update_joy(pos: Vector2) -> void:
	var d: = (pos - _joy_center) / JOY_R
	var l: = d.length()
	if l > 1.0:
		d = d / l
		l = 1.0
	# dead zone 12%, rescaled so walking speed is proportional to the push
	if l < 0.12:
		d = Vector2.ZERO
	else:
		d = d.normalized() * ((l - 0.12) / 0.88)
	joy_value = d
	var want_sprint: = l >= SPRINT_PUSH
	if want_sprint != _stick_sprint:
		_stick_sprint = want_sprint
		if want_sprint:
			Input.action_press("sprint")
		elif not _sprint_held:
			Input.action_release("sprint")
	queue_redraw()

func set_context(kind: String, label: String) -> void:
	context_kind = kind
	ctx_btn.visible = kind != "" and not pad_mode
	ctx_btn.text = label

func set_driving(driving: bool) -> void:
	jump_btn.visible = not driving and not pad_mode
	sprint_btn.text = "BRAKE" if driving else "RUN"

func set_objective(text: String, dist_m: float) -> void:
	objective_card.visible = text != ""
	objective_label.text = "▶ " + text
	objective_dist.text = ("%d m" % int(dist_m)) if dist_m >= 0.0 else ""

func set_status(text: String) -> void:
	status_label.text = text

# Outfit Heat chip: hidden when Clean, amber "OUTFIT LOGGED" 1-50, pulsing crimson 51-100
func set_outfit_heat(v: float, delta: float) -> void:
	var st: = OutfitHeat.state_for(v)
	heat_chip.visible = st != "clean"
	if st == "clean":
		return
	heat_chip.text = "● %s  %d" % [OutfitHeat.label_for(v), int(v)]
	if st == "match":
		_pulse += delta * 5.0
		heat_chip.add_theme_color_override("font_color", Color(0.95, 0.15, 0.15).lerp(Color(1, 0.55, 0.5), 0.5 + 0.5 * sin(_pulse)))
	else:
		heat_chip.add_theme_color_override("font_color", Color(1.0, 0.72, 0.15))

# screen-edge arrow toward an off-screen objective (angle in radians, 0 = up)
func set_edge_arrow(visible_now: bool, pos: Vector2 = Vector2.ZERO, angle: float = 0.0) -> void:
	edge_arrow.visible = visible_now
	if visible_now:
		edge_arrow.position = pos - Vector2(14, 24)
		edge_arrow.rotation = angle
