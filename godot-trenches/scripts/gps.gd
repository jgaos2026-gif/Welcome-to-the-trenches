class_name TrenchGps
extends Control
# v1.3.1 GPS. Minimap top-left (rotates with the player, streets, player arrow at the
# centre, objective marker, waypoint, route line, next-turn arrow + distance).
# Full map: SELECT / D-pad right / M key (or tapping the minimap); tap a street to set a
# waypoint (route follows the street graph via A*), tap the waypoint again to clear it,
# BACK / close button to leave.

var main: Node = null
var graph: StreetGraph = null
var waypoint: = Vector3.ZERO
var has_waypoint: = false
var route: = PackedVector2Array()
var full_open: = false
var _reroute_t: = 0.0
var _last_route_from: = Vector2(INF, INF)
var mini_rect: = Rect2()
const MINI_RANGE: = 90.0      # metres from centre to minimap edge
const STREET_COL: = Color(0.82, 0.84, 0.9, 0.9)
const ROUTE_COL: = Color(0.25, 0.75, 1.0, 0.95)
const OBJ_COL: = Color(1.0, 0.82, 0.2)
const WP_COL: = Color(1.0, 0.35, 0.55)

func _ready() -> void:
	name = "Gps"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	graph = StreetGraph.build_default()
	if not InputMap.has_action("gps_map"):
		InputMap.add_action("gps_map")
		var k: = InputEventKey.new()
		k.physical_keycode = KEY_M
		InputMap.action_add_event("gps_map", k)
	_layout()
	get_viewport().size_changed.connect(_layout)

func _layout() -> void:
	var vp: = get_viewport_rect().size
	var s: = clampf(vp.y * 0.24, 130.0, 300.0)
	var left: = 14.0
	if DisplayServer.get_name() != "headless" and OS.has_feature("mobile"):
		var safe: = DisplayServer.get_display_safe_area()
		var win: = DisplayServer.window_get_size()
		if win.x > 0:
			left += float(safe.position.x) * vp.x / float(win.x)
	mini_rect = Rect2(left, 12.0, s, s)
	if main != null and main.get("hud_node") != null:
		var th = main.hud_node.get("touch")
		if th != null and th.get("left_inset") != null:
			th.left_inset = s + 12.0
			if th.has_method("apply_safe_area"):
				th.apply_safe_area()
	queue_redraw()

func set_waypoint(p: Vector3) -> void:
	var sp: Vector2 = graph.snap_to_street(Vector2(p.x, p.z))
	waypoint = Vector3(sp.x, 0.0, sp.y)
	has_waypoint = true
	_last_route_from = Vector2(INF, INF)
	_reroute()
	Game.emit_signal("toast", "Waypoint set — %d m by road." % int(StreetGraph.route_length(route)))

func clear_waypoint() -> void:
	has_waypoint = false
	route = PackedVector2Array()
	queue_redraw()

func _player_pos() -> Vector3:
	if main == null:
		return Vector3.ZERO
	var car = main.get("current_car")
	if car != null and is_instance_valid(car):
		return car.global_position
	var p = main.get("player_node")
	return p.global_position if p != null else Vector3.ZERO

func _player_yaw() -> float:
	var cam: = get_viewport().get_camera_3d()
	if cam != null:
		var f: = -cam.global_transform.basis.z
		return atan2(f.x, -f.z)   # 0 = facing north (-z), clockwise positive
	return 0.0

func _reroute() -> void:
	if not has_waypoint:
		return
	var pp: = _player_pos()
	var from: = Vector2(pp.x, pp.z)
	route = graph.route(from, Vector2(waypoint.x, waypoint.z))
	_last_route_from = from

func _process(delta: float) -> void:
	if main == null:
		return
	visible = not bool(main.get("menu_open")) and not bool(main.get("_in_interior"))
	if not visible:
		return
	_reroute_t -= delta
	if has_waypoint and _reroute_t <= 0.0:
		_reroute_t = 0.5
		var pp: = _player_pos()
		if Vector2(pp.x, pp.z).distance_to(waypoint_2d()) < 8.0:
			clear_waypoint()
			Game.emit_signal("toast", "You have arrived.")
		elif Vector2(pp.x, pp.z).distance_to(_last_route_from) > 12.0:
			_reroute()
	if Input.is_action_just_pressed("gps_map"):
		toggle_full()
	queue_redraw()

func waypoint_2d() -> Vector2:
	return Vector2(waypoint.x, waypoint.z)

func toggle_full() -> void:
	full_open = not full_open
	mouse_filter = Control.MOUSE_FILTER_STOP if full_open else Control.MOUSE_FILTER_IGNORE
	queue_redraw()

# ---------------------------------------------------------------- input
func _gui_input(event: InputEvent) -> void:
	if not full_open:
		return
	var pos: = Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	if pos == Vector2.INF:
		return
	accept_event()
	if _close_rect().has_point(pos):
		toggle_full()
		return
	var w: = full_to_world(pos)
	if has_waypoint and Vector2(w.x, w.z).distance_to(waypoint_2d()) < 15.0:
		clear_waypoint()
	else:
		set_waypoint(w)

func handle_tap(pos: Vector2) -> bool:
	# called by the HUD for taps that land on the minimap
	if not full_open and mini_rect.has_point(pos):
		toggle_full()
		return true
	return false

# ---------------------------------------------------------------- full map transform
const WORLD_RECT: = Rect2(-365.0, -220.0, 770.0, 375.0)
func _full_rect() -> Rect2:
	var vp: = get_viewport_rect().size
	var r: = Rect2(Vector2(40, 60), vp - Vector2(80, 100))
	var k: = minf(r.size.x / WORLD_RECT.size.x, r.size.y / WORLD_RECT.size.y)
	var sz: = WORLD_RECT.size * k
	return Rect2(r.position + (r.size - sz) * 0.5, sz)

func world_to_full(p: Vector2) -> Vector2:
	var fr: = _full_rect()
	return fr.position + (p - WORLD_RECT.position) / WORLD_RECT.size * fr.size

func full_to_world(s: Vector2) -> Vector3:
	var fr: = _full_rect()
	var p: = WORLD_RECT.position + (s - fr.position) / fr.size * WORLD_RECT.size
	return Vector3(p.x, 0.0, p.y)

func _close_rect() -> Rect2:
	var vp: = get_viewport_rect().size
	return Rect2(vp.x - 190, 10, 170, 44)

# minimap: player at the centre, map rotated so the player's heading points up
func world_to_mini(p: Vector2, center: Vector2, yaw: float) -> Vector2:
	var d: = (p - center).rotated(-yaw)
	return mini_rect.get_center() + d * (mini_rect.size.x * 0.5 / MINI_RANGE)

# ---------------------------------------------------------------- drawing
func _draw() -> void:
	if main == null:
		return
	if full_open:
		_draw_full()
	else:
		_draw_mini()

func _draw_mini() -> void:
	var c: = mini_rect.get_center()
	var rad: = mini_rect.size.x * 0.5
	draw_circle(c, rad + 3.0, Color(0, 0, 0, 0.55))
	draw_circle(c, rad, Color(0.08, 0.1, 0.14, 0.82))
	var pp: = _player_pos()
	var p2: = Vector2(pp.x, pp.z)
	var yaw: = _player_yaw()
	var w: = maxf(2.0, rad / 26.0)
	for s in graph.segs:
		var a: = world_to_mini(Vector2(s[0], s[1]), p2, yaw)
		var b: = world_to_mini(Vector2(s[2], s[3]), p2, yaw)
		var ca: = _clip_circle(a, b, c, rad - 2.0)
		if ca.size() == 2:
			draw_line(ca[0], ca[1], STREET_COL, w, true)
	if route.size() >= 2:
		var pts: = PackedVector2Array()
		for q in route:
			pts.append(world_to_mini(q, p2, yaw))
		for i in range(1, pts.size()):
			var cl: = _clip_circle(pts[i - 1], pts[i], c, rad - 2.0)
			if cl.size() == 2:
				draw_line(cl[0], cl[1], ROUTE_COL, w * 1.6, true)
	var obj = main.get("objective")
	if obj != null and bool(obj.has_target):
		_marker(world_to_mini(Vector2(obj.target_pos.x, obj.target_pos.z), p2, yaw), c, rad, OBJ_COL)
	if has_waypoint:
		_marker(world_to_mini(waypoint_2d(), p2, yaw), c, rad, WP_COL)
	# player arrow (always up = facing)
	var s2: = rad * 0.11
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s2 * 1.4), c + Vector2(s2, s2), c + Vector2(0, s2 * 0.4), c + Vector2(-s2, s2)]), Color(1, 1, 1))
	# north tick
	var n: = c + Vector2(0, -rad + 10).rotated(-yaw)
	draw_string(get_theme_default_font(), n - Vector2(5, -5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, int(rad * 0.13), Color(1, 0.5, 0.4))
	# next turn arrow
	if has_waypoint and route.size() >= 2:
		var nt: Dictionary = StreetGraph.next_turn(route, p2)
		var txt: String = {"left": "◀ turn left", "right": "turn right ▶", "straight": "▲ ahead"}[String(nt["turn"])]
		draw_string(get_theme_default_font(), Vector2(mini_rect.position.x, mini_rect.end.y + 22), "%s  %d m" % [txt, int(nt["dist"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1))

func _marker(p: Vector2, c: Vector2, rad: float, col: Color) -> void:
	var d: = p - c
	if d.length() > rad - 6.0:
		p = c + d.normalized() * (rad - 6.0)   # pinned to the rim when off-map
	draw_circle(p, rad * 0.07, Color(0, 0, 0, 0.7))
	draw_circle(p, rad * 0.05, col)

static func _clip_circle(a: Vector2, b: Vector2, c: Vector2, r: float) -> PackedVector2Array:
	# clip segment ab to the circle (c, r)
	var d: = b - a
	var f: = a - c
	var A: = d.dot(d)
	if A < 0.0001:
		return PackedVector2Array()
	var B: = 2.0 * f.dot(d)
	var C: = f.dot(f) - r * r
	var disc: = B * B - 4.0 * A * C
	if disc < 0.0:
		return PackedVector2Array()
	disc = sqrt(disc)
	var t1: = clampf((-B - disc) / (2.0 * A), 0.0, 1.0)
	var t2: = clampf((-B + disc) / (2.0 * A), 0.0, 1.0)
	if t2 - t1 <= 0.0001:
		return PackedVector2Array()
	return PackedVector2Array([a + d * t1, a + d * t2])

func _draw_full() -> void:
	var vp: = get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.04, 0.07, 0.9))
	var fr: = _full_rect()
	draw_rect(fr, Color(0.1, 0.12, 0.16), true)
	# water
	for wr in TrenchesWorldBounds.WATER_RECTS:
		var r: Rect2 = wr
		var a: = world_to_full(r.position)
		var b: = world_to_full(r.end)
		draw_rect(Rect2(a, b - a), Color(0.1, 0.25, 0.4), true)
	var lake_a: = world_to_full(Vector2(276, WORLD_RECT.position.y))
	draw_rect(Rect2(lake_a, Vector2(fr.end.x - lake_a.x, fr.size.y)), Color(0.1, 0.25, 0.4, 0.6), true)
	var font: = get_theme_default_font()
	for s in graph.segs:
		draw_line(world_to_full(Vector2(s[0], s[1])), world_to_full(Vector2(s[2], s[3])), STREET_COL, 3.0, true)
	if route.size() >= 2:
		var pts: = PackedVector2Array()
		for q in route:
			pts.append(world_to_full(q))
		draw_polyline(pts, ROUTE_COL, 5.0, true)
	# street names (once each, at the segment middle)
	var named: = {}
	for s in graph.segs:
		var nm: = String(s[4])
		if named.has(nm) or nm.ends_with("spur") or nm.ends_with("connector") or nm.ends_with("ramp"):
			continue
		named[nm] = true
		var vertical: = absf(float(s[0]) - float(s[2])) < 0.5
		var mid: = world_to_full(Vector2((float(s[0]) + float(s[2])) * 0.5, (float(s[1]) + float(s[3])) * 0.5))
		if vertical:
			# N-S names at the street's south end, alternating rows so neighbours don't collide
			mid = world_to_full(Vector2(float(s[0]), maxf(float(s[1]), float(s[3])))) + Vector2(-20, 16 + 14 * (named.size() % 2))
		draw_string(font, mid + Vector2(4, -4), nm.replace("S ", "").replace(" Ave", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.9, 0.95, 0.8))
	var obj = main.get("objective")
	if obj != null and bool(obj.has_target):
		draw_circle(world_to_full(Vector2(obj.target_pos.x, obj.target_pos.z)), 9.0, OBJ_COL)
	if has_waypoint:
		draw_circle(world_to_full(waypoint_2d()), 10.0, WP_COL)
	var pp: = _player_pos()
	var pc: = world_to_full(Vector2(pp.x, pp.z))
	var yaw: = _player_yaw()
	var s3: = 11.0
	var pts2: = PackedVector2Array()
	for v in [Vector2(0, -s3 * 1.4), Vector2(s3, s3), Vector2(0, s3 * 0.4), Vector2(-s3, s3)]:
		pts2.append(pc + (v as Vector2).rotated(yaw))
	draw_colored_polygon(pts2, Color(1, 1, 1))
	draw_string(font, Vector2(40, 40), "MAP — tap a street to set a waypoint, tap it again to clear", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
	var cr: = _close_rect()
	draw_rect(cr, Color(0.2, 0.25, 0.35, 0.9), true)
	draw_string(font, cr.position + Vector2(30, 30), "CLOSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
	draw_string(font, Vector2(40, vp.y - 14), "Map data © OpenStreetMap contributors (ODbL) — west blocks", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.7, 0.75))
