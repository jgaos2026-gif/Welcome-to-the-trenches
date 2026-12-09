class_name TouchGamepad
extends Control
# v1.3 on-screen "console controller" layout for phones (2340x1080, safe-area aware):
# left stick = move, right stick = camera, face diamond on the right
# (JUMP / USE / RUN / PHONE), L1 R1 L2 R2 at the top corners, D-pad bottom-left
# (phone / map / items / weapon), SELECT = map, START = menu. Plain text labels only.
# Multitouch: every finger is tracked by index. Hidden while a real joypad is connected.
signal interact_pressed
signal menu_pressed
signal phone_pressed
signal map_pressed

const FACE: = [
	{"id": "jump", "label": "JUMP", "dir": Vector2(0, 1)},
	{"id": "interact", "label": "USE", "dir": Vector2(1, 0)},
	{"id": "sprint", "label": "RUN", "dir": Vector2(-1, 0)},
	{"id": "phone", "label": "PHONE", "dir": Vector2(0, -1)},
]
const SHOULDERS: = [
	{"id": "cycle_prev", "label": "L1", "side": -1, "row": 1},
	{"id": "aim", "label": "L2  AIM", "side": -1, "row": 0},
	{"id": "cycle_next", "label": "R1", "side": 1, "row": 1},
	{"id": "fire", "label": "R2  SHOOT", "side": 1, "row": 0},
]
const DPAD: = [
	{"id": "dpad_phone", "label": "PH", "dir": Vector2(0, -1)},
	{"id": "map_quick", "label": "MAP", "dir": Vector2(1, 0)},
	{"id": "inventory", "label": "ITM", "dir": Vector2(0, 1)},
	{"id": "weapon_swap", "label": "WPN", "dir": Vector2(-1, 0)},
]
static var cam_vec: = Vector2.ZERO   # read by player.gd each frame (right stick)
var driving: = false
var _buttons: Array = []      # {id,label,rect,round}
var _fingers: = {}            # touch index -> "lstick" | "rstick" | button id
var _l_center: = Vector2.ZERO
var _r_center: = Vector2.ZERO
var _l_knob: = Vector2.ZERO
var _r_knob: = Vector2.ZERO
const STICK_R: = 110.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout()
	get_viewport().size_changed.connect(layout)

static func should_hide(joypads: int) -> bool:
	return joypads > 0

func _safe() -> Rect2:
	var vp: = get_viewport_rect() if is_inside_tree() else Rect2(0, 0, 2340, 1080)
	var r: = vp.grow(-24)
	if is_inside_tree():
		var s: = DisplayServer.get_display_safe_area()
		var ws: = DisplayServer.window_get_size()
		if s.size.x > 0 and ws.x > 0:
			var k: = vp.size.x / float(ws.x)
			r = Rect2(Vector2(s.position) * k, Vector2(s.size) * k).intersection(vp).grow(-16)
	return r

func layout() -> void:
	var r: = _safe()
	var u: = clampf(r.size.y / 1080.0, 0.5, 1.6)
	_buttons.clear()
	_l_center = Vector2(r.position.x + 430 * u, r.end.y - 190 * u)
	_r_center = Vector2(r.end.x - 560 * u, r.end.y - 170 * u)
	var fc: = Vector2(r.end.x - 200 * u, r.end.y - 250 * u)
	for f in FACE:
		var c: Vector2 = fc + (f["dir"] as Vector2) * 105 * u
		_buttons.append({"id": f["id"], "label": f["label"], "rect": Rect2(c - Vector2(56, 56) * u, Vector2(112, 112) * u), "round": true})
	for s in SHOULDERS:
		var w: = 230 * u
		var h: = 74 * u
		var x: float = r.position.x if int(s["side"]) < 0 else r.end.x - w
		var y: float = r.position.y + 370 * u + float(s["row"]) * (h + 14 * u)   # v1.3.1: below the GPS minimap + turn line
		_buttons.append({"id": s["id"], "label": s["label"], "rect": Rect2(x, y, w, h), "round": false})
	var dc: = Vector2(r.position.x + 140 * u, r.end.y - 190 * u)
	for d in DPAD:
		var c2: Vector2 = dc + (d["dir"] as Vector2) * 74 * u
		_buttons.append({"id": d["id"], "label": d["label"], "rect": Rect2(c2 - Vector2(40, 40) * u, Vector2(80, 80) * u), "round": false})
	if driving:
		# v1.3.1 driving layout: pedals bottom-right (GAS tall, BRAKE beside it), HBRK /
		# VIEW / HORN / LOOK above them, USE (exit) kept; steer with the left stick.
		_buttons.clear()
		var gx: = r.end.x - 170 * u
		var by: = r.end.y - 20 * u
		_buttons.append({"id": "gas", "label": "GAS", "rect": Rect2(gx, by - 300 * u, 150 * u, 300 * u), "round": false})
		_buttons.append({"id": "brake", "label": "BRAKE", "rect": Rect2(gx - 180 * u, by - 200 * u, 160 * u, 200 * u), "round": false})
		_buttons.append({"id": "handbrake", "label": "HBRK", "rect": Rect2(gx - 360 * u, by - 150 * u, 160 * u, 150 * u), "round": false})
		_buttons.append({"id": "interact", "label": _use_label, "rect": Rect2(gx, by - 420 * u, 150 * u, 100 * u), "round": false})
		_buttons.append({"id": "car_view", "label": "VIEW", "rect": Rect2(gx - 180 * u, by - 320 * u, 160 * u, 100 * u), "round": false})
		_buttons.append({"id": "look_back", "label": "LOOK", "rect": Rect2(r.end.x - 230 * u, r.position.y + 370 * u, 230 * u, 74 * u), "round": false})
		_buttons.append({"id": "horn", "label": "HORN", "rect": Rect2(r.position.x, r.position.y + 370 * u, 230 * u, 74 * u), "round": false})
		_r_center = Vector2(r.end.x - 700 * u, r.end.y - 170 * u)
	var mid: = r.position.x + r.size.x * 0.5
	_buttons.append({"id": "map_open", "label": "SELECT", "rect": Rect2(mid - 190 * u, r.position.y + 8 * u, 150 * u, 56 * u), "round": false})
	_buttons.append({"id": "pause_game", "label": "START", "rect": Rect2(mid + 40 * u, r.position.y + 8 * u, 150 * u, 56 * u), "round": false})
	_l_knob = _l_center
	_r_knob = _r_center
	queue_redraw()

var _use_label: = "USE"
func set_driving(on: bool) -> void:
	if on == driving:
		return
	release_all()
	driving = on
	layout()

func set_use_label(text: String) -> void:
	var t: = text.substr(0, 6).to_upper()
	_use_label = t
	for b in _buttons:
		if String(b["id"]) == "interact" and String(b["label"]) != t:
			b["label"] = t
			queue_redraw()

func button_at(pos: Vector2) -> String:
	for b in _buttons:
		var rr: Rect2 = b["rect"]
		if rr.grow(10).has_point(pos):
			return String(b["id"])
	return ""

func handle_touch(event: InputEvent) -> bool:
	if not visible:
		return false
	var idx: int = event.index
	var pos: Vector2 = event.position
	if event is InputEventScreenTouch:
		if event.pressed:
			var b: = button_at(pos)
			if b != "":
				_fingers[idx] = b
				_press(b)
			elif pos.distance_to(_l_center) < STICK_R * 2.0 or (pos.x < size.x * 0.4 and pos.y > size.y * 0.45):
				if _owner_of("lstick") != -1:
					return true   # v1.3.1: a 2nd finger no longer steals / recentres the stick
				_fingers[idx] = "lstick"
				_stick(true, pos)
			elif pos.x > size.x * 0.5:
				if _owner_of("rstick") != -1:
					return true
				_fingers[idx] = "rstick"
				_stick(false, pos)
			else:
				return false
			return true
		if _fingers.has(idx):
			var what: String = _fingers[idx]
			_fingers.erase(idx)
			if what == "lstick":
				_stick(true, _l_center)
			elif what == "rstick":
				_stick(false, _r_center)
			else:
				_release(what)
			return true
		return false
	if event is InputEventScreenDrag and _fingers.has(idx):
		var w: String = _fingers[idx]
		if w == "lstick":
			_stick(true, pos)
		elif w == "rstick":
			_stick(false, pos)
		return true
	return false

func _owner_of(what: String) -> int:
	for k in _fingers.keys():
		if String(_fingers[k]) == what:
			return int(k)
	return -1

static func _dz() -> float:
	return float(Game.settings.get("stick_deadzone", 0.15)) if Game != null else 0.15

func _stick(left: bool, pos: Vector2) -> void:
	var c: = _l_center if left else _r_center
	var v: = (pos - c).limit_length(STICK_R) / STICK_R
	if left:
		_l_knob = c + v * STICK_R
		var dv: = DriveControls.stick_deadzone(v, _dz())   # v1.3.1 rescaled deadzone
		for pair in [["move_left", -dv.x], ["move_right", dv.x], ["move_up", -dv.y], ["move_down", dv.y]]:
			if float(pair[1]) > 0.0:
				Input.action_press(pair[0], clampf(float(pair[1]), 0.0, 1.0))
			else:
				Input.action_release(pair[0])
	else:
		_r_knob = c + v * STICK_R
		cam_vec = DriveControls.stick_deadzone(v, _dz() * 0.5)
	queue_redraw()

func _press(id: String) -> void:
	match id:
		"interact": interact_pressed.emit()
		"phone", "dpad_phone": phone_pressed.emit()
		"pause_game": menu_pressed.emit()
		"map_open", "map_quick": map_pressed.emit()
		_:
			var act: = id
			if driving and id == "fire":
				act = "gas"
			elif driving and id == "aim":
				act = "brake"
			if InputMap.has_action(act):
				Input.action_press(act)
	queue_redraw()

func _release(id: String) -> void:
	for act in [id, "gas" if id == "fire" else "", "brake" if id == "aim" else ""]:
		if act != "" and InputMap.has_action(act):
			Input.action_release(act)
	queue_redraw()

func release_all() -> void:
	for idx in _fingers.keys():
		var w: String = _fingers[idx]
		if w != "lstick" and w != "rstick":
			_release(w)
	_fingers.clear()
	_stick(true, _l_center)
	_stick(false, _r_center)

func _draw() -> void:
	var glass: = Color(0.05, 0.08, 0.15, 0.55)
	var line: = Color(1, 1, 1, 0.35)
	var held: = {}
	for k in _fingers.values():
		held[k] = true
	draw_circle(_l_center, STICK_R, glass)
	draw_arc(_l_center, STICK_R, 0, TAU, 48, line, 2.0)
	draw_circle(_l_knob, 46, Color(1, 1, 1, 0.4))
	draw_circle(_r_center, STICK_R, glass)
	draw_arc(_r_center, STICK_R, 0, TAU, 48, line, 2.0)
	draw_circle(_r_knob, 46, Color(1, 1, 1, 0.4))
	var font: = get_theme_default_font()
	for b in _buttons:
		var rr: Rect2 = b["rect"]
		var col: = Color(0.918, 0.702, 0.031, 0.75) if held.has(b["id"]) else glass
		if bool(b["round"]):
			draw_circle(rr.get_center(), rr.size.x * 0.5, col)
			draw_arc(rr.get_center(), rr.size.x * 0.5, 0, TAU, 40, line, 2.0)
		else:
			draw_rect(rr, col)
			draw_rect(rr, line, false, 2.0)
		var lab: String = b["label"]
		var fs: = 20 if lab.length() <= 4 else 17
		var ts: = font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(font, rr.get_center() + Vector2(-ts.x * 0.5, fs * 0.35), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.92))
