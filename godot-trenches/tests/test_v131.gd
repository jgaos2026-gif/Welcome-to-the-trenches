extends Node
# v1.3.1 tests: world bounds, shop interiors, street graph / A* routing, GPS, city
# expansion, car camera views, driving input map, deadzones, touch driving layout.
# Unit blocks run first; then main.tscn is booted for in-game integration checks.
var _passed: = 0
var _failed: = 0
var main: Node = null

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	_t_bounds_math()
	_t_graph_basic()
	_t_graph_city()
	_t_turns()
	_t_city_expansion()
	_t_drive_views()
	_t_deadzones()
	_t_input_map()
	_t_touch_driving_layout()
	_t_pursuit_logic()
	await _t_integration()
	print("V131 TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _t_bounds_math() -> void:
	var B: = TrenchesWorldBounds
	_check("bounds: LV origin inside", B.inside(Vector3.ZERO))
	_check("bounds: far west outside", not B.inside(Vector3(-500, 0, 0)))
	_check("bounds: clamp pulls inside", B.inside(B.clamp_inside(Vector3(900, 0, -900))))
	_check("bounds: lake is water, no floor", B.in_water(Vector3(330, 0, 0)) and not B.has_floor_at(330, 0))
	_check("bounds: canal is water", B.in_water(Vector3(0, 0, 112)))
	_check("bounds: west expansion has floor", B.has_floor_at(-300, 40))
	_check("bounds: highway + airport have floor", B.has_floor_at(0, -130) and B.has_floor_at(0, -190))
	# every floor box lies inside the rect
	var ok: = true
	for b in B.FLOOR_BOXES:
		if not B.inside(Vector3(b[0], 0, b[1])) or not B.inside(Vector3(b[2], 0, b[3])):
			ok = false
	_check("bounds: floor boxes within rect", ok)
	# grid: every non-water point inside the rect has floor
	var holes: = 0
	for xi in range(-35, 40):
		for zi in range(-21, 15):
			var x: = xi * 10.0
			var z: = zi * 10.0
			if B.inside(Vector3(x, 0, z), 0.5) and not B.in_water(Vector3(x, 0, z)) and not B.has_floor_at(x, z):
				holes += 1
	_check("bounds: no floor holes on 10 m grid", holes == 0, "holes=%d" % holes)

func _t_graph_basic() -> void:
	var g: = StreetGraph.new()
	# a 2x2 grid of blocks
	g.build([[0.0, 0.0, 200.0, 0.0, "A"], [0.0, 100.0, 200.0, 100.0, "B"], [0.0, 0.0, 0.0, 100.0, "C"], [100.0, 0.0, 100.0, 100.0, "D"], [200.0, 0.0, 200.0, 100.0, "E"]])
	_check("graph: 6 intersections", g.nodes.size() == 6, "n=%d" % g.nodes.size())
	var a: = g.nearest_node(Vector2(0, 0))
	var b: = g.nearest_node(Vector2(200, 100))
	var path: = g.astar(a, b)
	_check("astar: finds a path", path.size() >= 3)
	var pts: = PackedVector2Array()
	for n in path:
		pts.append(g.nodes[n])
	_check("astar: shortest = 300 m (manhattan)", absf(StreetGraph.route_length(pts) - 300.0) < 0.5, "len=%.1f" % StreetGraph.route_length(pts))
	var ok_axis: = true
	for i in range(1, pts.size()):
		if absf(pts[i].x - pts[i - 1].x) > 0.1 and absf(pts[i].y - pts[i - 1].y) > 0.1:
			ok_axis = false
	_check("astar: route follows streets (no diagonals)", ok_axis)
	_check("snap: off-street point snaps to street", g.snap_to_street(Vector2(50, 7)).distance_to(Vector2(50, 0)) < 0.01)
	var g2: = StreetGraph.new()
	g2.build([[0.0, 0.0, 50.0, 0.0, "X"], [500.0, 500.0, 600.0, 500.0, "Y"]])
	_check("astar: unreachable -> []", g2.astar(0, g2.nearest_node(Vector2(600, 500))).is_empty())
	var r: = g2.route(Vector2(0, 0), Vector2(600, 500))
	_check("route: unreachable falls back to straight line", r.size() == 2)

func _t_graph_city() -> void:
	var g: = StreetGraph.build_default()
	_check("city graph: > 40 nodes", g.nodes.size() > 40, "n=%d" % g.nodes.size())
	# LV (Kedzie & 26th) to the far west expansion (Lawndale & 28th)
	var r: = g.route(Vector2(-20, 0), Vector2(-342.6, 90.1))
	_check("route LV -> Lawndale/28th reachable", r.size() > 3)
	var l: = StreetGraph.route_length(r)
	_check("route length sane (>= straight line, < 2x)", l >= Vector2(-20, 0).distance_to(Vector2(-342.6, 90.1)) - 1.0 and l < 2.0 * Vector2(-20, 0).distance_to(Vector2(-342.6, 90.1)), "len=%.1f" % l)
	var r2: = g.route(Vector2(0, 0), Vector2(0, -175))
	_check("route LV -> airport reachable", r2.size() > 2 and StreetGraph.route_length(r2) < 260.0)
	var r3: = g.route(Vector2(0, 0), Vector2(270, -50))
	_check("route LV -> Lake Shore Drive reachable", r3.size() > 3)

func _t_turns() -> void:
	var pts: = PackedVector2Array([Vector2(0, 0), Vector2(0, -100), Vector2(100, -100)])   # north then east
	_check("turn: north->east is right", StreetGraph.turn_at(pts, 1) == "right")
	var pts2: = PackedVector2Array([Vector2(0, 0), Vector2(0, -100), Vector2(-100, -100)])
	_check("turn: north->west is left", StreetGraph.turn_at(pts2, 1) == "left")
	var pts3: = PackedVector2Array([Vector2(0, 0), Vector2(0, -50), Vector2(0, -100)])
	_check("turn: straight", StreetGraph.turn_at(pts3, 1) == "straight")
	var nt: = StreetGraph.next_turn(pts, Vector2(0, -20))
	_check("next_turn: right in ~80 m", String(nt["turn"]) == "right" and absf(float(nt["dist"]) - 80.0) < 1.0)

func _t_city_expansion() -> void:
	var root: = CityExpansion.build()
	var mmi: = root.find_children("*", "MultiMeshInstance3D", true, false)
	_check("expansion: props are MultiMesh (>= 10 instances)", mmi.size() >= 10)
	var bc: = int(root.get_meta("building_count", 0))
	_check("expansion: >= 60 buildings", bc >= 60, "n=%d" % bc)
	var meshes: = root.find_children("*", "MeshInstance3D", true, false)
	_check("expansion: no per-prop MeshInstance3D", meshes.size() == 0, "n=%d" % meshes.size())
	_check("expansion: 5 OSM N-S + 7 E-W streets", CityExpansion.NS_STREETS.size() == 5 and CityExpansion.EW_STREETS.size() == 7)
	var inside: = true
	for s in CityExpansion.street_segments():
		if not TrenchesWorldBounds.inside(Vector3(s[0], 0, s[1])) or not TrenchesWorldBounds.inside(Vector3(s[2], 0, s[3])):
			inside = false
	_check("expansion: all streets inside the world bounds", inside)
	CityExpansion.set_night(true)
	_check("expansion: windows lit at night", CityExpansion.window_mat.emission_energy_multiplier > 1.0)
	CityExpansion.set_night(false)
	_check("expansion: windows off by day", CityExpansion.window_mat.emission_energy_multiplier == 0.0)
	root.free()

func _t_drive_views() -> void:
	_check("view cycle chase->hood", DriveControls.next_view("chase") == "hood")
	_check("view cycle hood->cockpit", DriveControls.next_view("hood") == "cockpit")
	_check("view cycle cockpit->chase", DriveControls.next_view("cockpit") == "chase")
	_check("view: bad setting falls back to chase", DriveControls.view_from_settings({"car_view": "drone"}) == "chase")
	_check("view: saved setting restored", DriveControls.view_from_settings({"car_view": "cockpit"}) == "cockpit")
	_check("view: cockpit camera inside the car", DriveControls.view_offset("cockpit").length() < 1.5)
	_check("view: chase camera behind (+z) and above", DriveControls.view_offset("chase").z > 3.0 and DriveControls.view_offset("chase").y > 2.0)
	var car: = Node3D.new()
	var ck: = DriveControls.build_cockpit(car)
	_check("cockpit: steering wheel exists", ck.get_node_or_null("WheelPivot/SteeringWheel") != null)
	DriveControls.update_cockpit(ck, 0.3)
	var w: = ck.get_node("WheelPivot/SteeringWheel") as Node3D
	_check("cockpit: wheel turns with steer (left steer -> negative)", w.rotation.y < -0.5)
	DriveControls.update_cockpit(ck, 0.0)
	_check("cockpit: wheel centres", absf(w.rotation.y) < 0.001)
	car.free()

func _t_deadzones() -> void:
	_check("deadzone: inside -> 0", DriveControls.apply_deadzone(0.1, 0.15) == 0.0)
	_check("deadzone: full stays full", is_equal_approx(DriveControls.apply_deadzone(1.0, 0.15), 1.0))
	_check("deadzone: rescaled just past edge is small", DriveControls.apply_deadzone(0.2, 0.15) < 0.1)
	_check("deadzone: sign kept", DriveControls.apply_deadzone(-0.8, 0.15) < 0.0)
	_check("stick deadzone: radial", DriveControls.stick_deadzone(Vector2(0.1, 0.1), 0.15) == Vector2.ZERO)
	_check("pedals: gas only", DriveControls.combine_pedals(0.7, 0.0) == 0.7)
	_check("pedals: brake reverses", DriveControls.combine_pedals(0.0, 1.0) == -1.0)
	_check("tilt: level phone -> 0", DriveControls.tilt_steer(Vector3(0, 0.2, -9.8)) == 0.0)
	_check("tilt: tilted right -> positive", DriveControls.tilt_steer(Vector3(0, 4.0, -9.0)) > 0.3)

func _t_input_map() -> void:
	GamepadInput.ensure()
	DriveControls.ensure_actions()
	var trig: = {}
	for a in ["gas", "brake"]:
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadMotion:
				trig[a] = (ev as InputEventJoypadMotion).axis
	_check("input: R2 = gas (analog trigger)", trig.get("gas", -1) == JOY_AXIS_TRIGGER_RIGHT)
	_check("input: L2 = brake/reverse", trig.get("brake", -1) == JOY_AXIS_TRIGGER_LEFT)
	var hb: = []
	for ev in InputMap.action_get_events("handbrake"):
		if ev is InputEventJoypadButton:
			hb.append((ev as InputEventJoypadButton).button_index)
	_check("input: handbrake on bottom face + X", hb.has(JOY_BUTTON_A) and hb.has(JOY_BUTTON_X))
	_check("input: R1 = look back", DriveControls.pad_button_for("look_back") == JOY_BUTTON_RIGHT_SHOULDER)
	_check("input: L1 = horn", DriveControls.pad_button_for("horn") == JOY_BUTTON_LEFT_SHOULDER)
	_check("input: VIEW on R3", DriveControls.pad_button_for("car_view") == JOY_BUTTON_RIGHT_STICK)
	var steer: = false
	for ev in InputMap.action_get_events("move_right"):
		if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis == JOY_AXIS_LEFT_X:
			steer = true
	_check("input: left stick steers", steer)
	DriveControls.ensure_actions()
	var n: = 0
	for ev in InputMap.action_get_events("horn"):
		if ev is InputEventJoypadButton:
			n += 1
	_check("input: ensure_actions idempotent", n == 1)
	_check("input: trigger deadzone small (analog)", InputMap.action_get_deadzone("gas") <= 0.06)

func _t_touch_driving_layout() -> void:
	var pad: = TouchGamepad.new()
	pad.size = Vector2(2340, 1080)
	add_child(pad)
	pad.set_driving(true)
	var ids: = []
	for b in pad._buttons:
		ids.append(String(b["id"]))
	_check("touch drive: GAS + BRAKE pedals", ids.has("gas") and ids.has("brake"))
	_check("touch drive: HBRK, VIEW, HORN, LOOK", ids.has("handbrake") and ids.has("car_view") and ids.has("horn") and ids.has("look_back"))
	var gas_r: Rect2 = Rect2()
	var overlap: = false
	for b in pad._buttons:
		if String(b["id"]) == "gas":
			gas_r = b["rect"]
	for b in pad._buttons:
		for c in pad._buttons:
			if b != c and (b["rect"] as Rect2).intersects(c["rect"]):
				overlap = true
	_check("touch drive: pedals on the right half", gas_r.position.x > pad._safe().get_center().x, str(gas_r))
	_check("touch drive: no overlapping buttons", not overlap)
	pad.set_driving(false)
	ids.clear()
	for b in pad._buttons:
		ids.append(String(b["id"]))
	_check("touch: foot layout restored", ids.has("jump") and not ids.has("gas"))
	# multitouch: a second finger on the stick area must not steal the stick
	var t1: = InputEventScreenTouch.new()
	t1.index = 0
	t1.pressed = true
	t1.position = pad._l_center + Vector2(30, 0)
	pad.handle_touch(t1)
	var t2: = InputEventScreenTouch.new()
	t2.index = 1
	t2.pressed = true
	t2.position = pad._l_center + Vector2(-40, 10)
	pad.handle_touch(t2)
	_check("touch: 2nd finger does not take the stick", pad._owner_of("lstick") == 0)
	var t2u: = InputEventScreenTouch.new()
	t2u.index = 1
	t2u.pressed = false
	t2u.position = t2.position
	pad.handle_touch(t2u)
	_check("touch: 2nd finger lift keeps 1st finger's stick", pad._owner_of("lstick") == 0)
	pad.release_all()
	pad.queue_free()

func _t_pursuit_logic() -> void:
	_check("pursuit: below crimson no chase", not PolicePursuit.should_pursue(50.0))
	_check("pursuit: crimson (>50) chases", PolicePursuit.should_pursue(51.0))
	var r: Array = PolicePursuit.step_lose(0.0, true, 30.0, 1.0)
	_check("pursuit: LOS resets lose timer", float(r[0]) == 0.0 and not bool(r[1]))
	var t: = 0.0
	var lost: = false
	for i in 7:
		var rr: Array = PolicePursuit.step_lose(t, false, 40.0, 1.0)
		t = rr[0]
		lost = rr[1]
	_check("pursuit: 6 s without LOS = lost", lost)
	_check("pursuit: far away = lost", bool(PolicePursuit.step_lose(0.0, true, 200.0, 0.1)[1]))
	var c: Array = PolicePursuit.step_catch(0.0, 3.0, 3.0)
	_check("pursuit: boxed in 3 s = caught", bool(c[1]))
	_check("pursuit: distance resets catch", float(PolicePursuit.step_catch(2.0, 20.0, 0.5)[0]) == 0.0)

# ---------------------------------------------------------------- in-game
func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _t_integration() -> void:
	main = load("res://main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _frames(4)
	main.hud_node._on_new_game()
	var guard: = 0
	while not main._world_ready and guard < 400:
		await _frames(1)
		guard += 1
	_check("game: world ready", main._world_ready)
	if not main._world_ready:
		return
	await _frames(5)
	_check("game: world bounds node", main.world_bounds != null and main.world_bounds.is_inside_tree())
	_check("game: GPS node", main.gps != null and main.gps.graph != null)
	_check("game: city expansion in tree", main.city_ext != null and main.city_ext.is_inside_tree())
	var p: CharacterBody3D = main.player_node
	# floor beyond the old LV slab (was: fall to the void)
	p.global_position = Vector3(-280, 1.0, 46.2)
	p.velocity = Vector3.ZERO
	await _frames(40)
	_check("edge: standing in the west expansion (no fall)", p.global_position.y > -0.5, str(p.global_position))
	p.global_position = Vector3(0, 1.0, -150)
	await _frames(40)
	_check("edge: standing between highway and airport (no fall)", p.global_position.y > -0.5, str(p.global_position))
	# outside the rect -> respawned inside
	p.global_position = Vector3(-600, 1.0, 0)
	await _frames(3)
	_check("edge: outside player put back inside", TrenchesWorldBounds.inside(p.global_position), str(p.global_position))
	p.global_position = Vector3(10, -30, 0)
	await _frames(3)
	_check("edge: fallen player recovered", p.global_position.y > -5.0, str(p.global_position))
	# walking into the west wall stops at the wall
	p.global_position = Vector3(-350, 0.5, 0)
	p.yaw = PI * 0.5   # facing -x (west)
	p.rotation.y = p.yaw
	Input.action_press("move_up")
	await _frames(120)
	Input.action_release("move_up")
	_check("edge: wall stops the walk at x >= -361", p.global_position.x >= -361.0 and p.global_position.y > -0.5, str(p.global_position))
	# shop interior: enter / exit
	var bid: = "taqueria"
	p.global_position = Vector3(-30, 0.2, 6.5)
	await _frames(2)
	var before: = p.global_position
	main._enter_interior(bid)
	await _frames(10)
	var origin: Vector3 = main.world_node.interior_origin(bid)
	_check("shop: interior far from the lake (x > 2000)", origin.x > 2000.0)
	_check("shop: player inside the room", p.global_position.distance_to(origin) < 8.0, str(p.global_position))
	_check("shop: interior mode camera (short arm)", p.interior_mode)
	var arm: = p.tp_pivot.get_node("SpringArm3D") as SpringArm3D
	_check("shop: spring arm <= 2.5 m inside", arm.spring_length <= 2.5)
	await _frames(20)
	if main.cinematic != null and main.cinematic.has_method("end_intro"):
		main.cinematic.end_intro()
	await _frames(10)
	var cam: Camera3D = main.get_viewport().get_camera_3d()
	print("INFO cam=", cam.name if cam else "none")
	if cam != null:
		var cp: = cam.global_position - origin
		_check("shop: camera stays inside the room walls", absf(cp.x) < 6.0 and absf(cp.z) < 5.0 and cp.y < 4.05 and cp.y > 0.0, str(cp))
	_check("shop: stays on the floor", p.global_position.y > -0.3)
	main._exit_interior()
	await _frames(5)
	_check("shop: exit lands near the door", p.global_position.distance_to(before) < 3.0, "%s vs %s" % [p.global_position, before])
	_check("shop: interior mode off after exit", not p.interior_mode and arm.spring_length > 4.0)
	# GPS waypoint + route
	p.global_position = Vector3(-20, 0.2, 2.6)
	await _frames(2)
	main.gps.set_waypoint(Vector3(-300, 0, 90))
	_check("gps: waypoint set + route along streets", main.gps.has_waypoint and main.gps.route.size() > 3)
	main.gps.toggle_full()
	_check("gps: full map opens", main.gps.full_open)
	var sp: Vector2 = main.gps.world_to_full(Vector2(-245.6, 0))
	var back: Vector3 = main.gps.full_to_world(sp)
	_check("gps: map tap <-> world round trip", Vector2(back.x, back.z).distance_to(Vector2(-245.6, 0)) < 0.5)
	main.gps.toggle_full()
	main.gps.clear_waypoint()
	_check("gps: waypoint cleared", not main.gps.has_waypoint)
	# car camera views
	var g = get_tree().root.get_node("Game")
	var c = g.active_char()
	c["stored_cars"].append({"car_id": "tired_sedan", "name": "Tired Sedan", "color": "7a2020", "damage": 0.0, "fuel": 10.0, "garage": "garage_home", "rims": "stock", "hydraulics": false, "upgrades": {"engine": 0, "brakes": 0, "handling": 0}})
	main.spawn_retrieved_car("tired_sedan")
	await _frames(3)
	_check("car: entered", main.current_car != null)
	if main.current_car != null:
		main.drive_view = "chase"
		main.cycle_drive_view()
		_check("car view: chase -> hood saved", g.settings.get("car_view", "") == "hood")
		main.cycle_drive_view()
		await get_tree().process_frame
		await get_tree().process_frame
		_check("car view: cockpit built + visible", main._cockpit != null and main._cockpit.visible)
		var cpos: Vector3 = main._drive_camera.global_position
		_check("car view: cockpit cam inside car", cpos.distance_to(main.current_car.global_position) < 2.0, str(cpos.distance_to(main.current_car.global_position)))
		main.cycle_drive_view()
		await get_tree().process_frame
		await get_tree().process_frame
		_check("car view: back to chase hides cockpit", not main._cockpit.visible)
		# drive out past the east... the car must never leave the rectangle
		main.current_car.global_position = Vector3(-355, 0.6, 0)
		main.current_car.rotation.y = PI * 0.5
		Input.action_press("gas")
		await _frames(90)
		Input.action_release("gas")
		_check("car: stays inside at the west wall", TrenchesWorldBounds.inside(main.current_car.global_position, -1.5) and main.current_car.global_position.y > -1.0, str(main.current_car.global_position))
		main.current_car.global_position = Vector3(0, -20, 0)
		await _frames(3)
		_check("car: fallen car recovered", main.current_car.global_position.y > -1.0)
		main._exit_car()
	# pursuit in game: crimson heat dispatches units; hiding behind a building loses them
	await _frames(2)
	var gc = get_tree().root.get_node("Game")
	p.global_position = Vector3(-20, 0.2, 2.6)
	OutfitHeat.add(gc.active_char(), 80.0, "test")
	main.pursuit._cooldown = 0.0
	await _frames(3)
	_check("pursuit: units dispatched at crimson", main.pursuit.active and main.pursuit.units.size() >= 1, "units=%d" % main.pursuit.units.size())
	var u0: Node3D = main.pursuit.units[0]["node"] if main.pursuit.units.size() > 0 else null
	var d0: = u0.global_position.distance_to(p.global_position) if u0 else 0.0
	await _frames(30)
	var d1: = u0.global_position.distance_to(p.global_position) if is_instance_valid(u0) else 0.0
	_check("pursuit: unit closes in", d1 < d0, "%.1f -> %.1f" % [d0, d1])
	var cash0: = float(gc.active_char()["cash"])
	for i in 900:
		await get_tree().physics_frame
		if not main.pursuit.active:
			break
	print("INFO pursuit active=", main.pursuit.active, " units=", main.pursuit.units.size(), " near_t=", main.pursuit.near_t, " nolos=", main.pursuit.no_los_t, " d=", (main.pursuit.units[0]["node"].global_position.distance_to(p.global_position) if main.pursuit.units.size() > 0 else -1.0), " ppos=", p.global_position, " heat=", OutfitHeat.value(gc.active_char()))
	_check("pursuit: standing still in the open gets you stopped (fine)", not main.pursuit.active and float(gc.active_char()["cash"]) < cash0, "cash %s -> %s" % [cash0, gc.active_char()["cash"]])
	_check("pursuit: heat drops after the stop", OutfitHeat.value(gc.active_char()) <= 50.0)
