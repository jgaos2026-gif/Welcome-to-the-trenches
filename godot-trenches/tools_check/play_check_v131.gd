extends SceneTree
# v1.3.1 Xvfb play check: new game -> walk to the west edge -> drive to the north + east
# edges -> enter/exit a shop -> GPS waypoint -> save/load. Prints CHECK lines and saves
# screenshots (minimap, shop interior, city edge) to OUT.
var main
var f := 0
var step := 0
var t := 0
var OUT := "/tmp/v131play"
var g
func _initialize():
	DirAccess.make_dir_recursive_absolute(OUT)
	root.msaa_3d = Viewport.MSAA_DISABLED
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func shot(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(OUT + "/" + n + ".png")
	print("CHECK shot ", n)
func p() -> CharacterBody3D:
	return main.player_node
func _process(_d):
	f += 1
	t += 1
	match step:
		0:
			if f == 10:
				shot("menu")
				g = root.get_node("Game")
				g.settings["cinematic"] = false
				g.settings["camera"] = "third"
				main.hud_node._on_new_game()
				step = 1; t = 0
		1:
			if main._world_ready and t > 20:
				if main.cinematic: main.cinematic.end_intro()
				main.player_node._apply_camera_mode()
				g.world["minutes"] = 13 * 60
				p().global_position = Vector3(-330, 0.3, 2.0)
				p().yaw = PI * 0.5; p().rotation.y = p().yaw
				Input.action_press("move_up"); Input.action_press("sprint")
				step = 2; t = 0
		2:
			if t == 90:
				Input.action_release("move_up"); Input.action_release("sprint")
				print("CHECK walk_west_edge pos=", p().global_position, " inside=", TrenchesWorldBounds.inside(p().global_position), " y_ok=", p().global_position.y > -0.5)
				# look back east over the expansion for the "city edge" shot: stand at the wall facing out
				p().global_position = Vector3(-300, 0.3, 46.2)
				p().yaw = PI * 0.5; p().rotation.y = p().yaw
				step = 3; t = 0
		3:
			if t == 25:
				shot("edge_west")
				# drive: car at the north edge heading north
				var c = g.active_char()
				c["stored_cars"].append({"car_id": "tired_sedan", "name": "Tired Sedan", "color": "7a2020", "damage": 0.0, "fuel": 10.0, "garage": "garage_home", "rims": "stock", "hydraulics": false, "upgrades": {"engine": 0, "brakes": 0, "handling": 0}})
				p().global_position = Vector3(-245.6, 0.3, -170)
				main.spawn_retrieved_car("tired_sedan")
				if main.current_car:
					main.current_car.global_position = Vector3(-245.6, 0.6, -170)
					main.current_car.rotation.y = 0.0   # faces -z (north)
				Input.action_press("gas")
				step = 4; t = 0
		4:
			if t == 120:
				Input.action_release("gas")
				var cp = main.current_car.global_position if main.current_car else Vector3.ZERO
				print("CHECK drive_north_edge car=", cp, " inside=", TrenchesWorldBounds.inside(cp, -1.5), " y_ok=", cp.y > -1.0, " respawns=", main.world_bounds.respawns)
				main.drive_view = "hood"
				main.cycle_drive_view()  # -> cockpit
				main.current_car.global_position = Vector3(-20, 0.6, 0)
				main.current_car.rotation.y = PI * 0.5
				step = 5; t = 0
		5:
			if t == 20:
				shot("cockpit")
				main.cycle_drive_view()  # -> chase
				main.current_car.global_position = Vector3(380, 0.6, 120)
				main.current_car.rotation.y = -PI * 0.5   # heading +x (east, into the lake wall)
				Input.action_press("gas")
				step = 6; t = 0
		6:
			if t == 80:
				Input.action_release("gas")
				var cp2 = main.current_car.global_position
				print("CHECK drive_east_edge car=", cp2, " inside=", TrenchesWorldBounds.inside(cp2, -1.5), " y_ok=", cp2.y > -1.0)
				main._exit_car()
				p().global_position = Vector3(-30, 0.2, 6.5)
				p().yaw = 0.0; p().rotation.y = 0.0
				step = 7; t = 0
		7:
			if t == 5:
				main._enter_interior("taqueria")
				step = 8; t = 0
		8:
			if t == 30:
				var cam = root.get_viewport().get_camera_3d()
				var o: Vector3 = main.world_node.interior_origin("taqueria")
				print("CHECK shop_enter in_interior=", main._in_interior, " dist=", p().global_position.distance_to(o), " cam_local=", cam.global_position - o if cam else "none")
				shot("shop_interior")
				main._exit_interior()
				step = 9; t = 0
		9:
			if t == 15:
				print("CHECK shop_exit pos=", p().global_position, " in_interior=", main._in_interior)
				p().global_position = Vector3(-20, 0.2, 2.6)
				p().yaw = PI * 0.5; p().rotation.y = p().yaw
				main.gps.set_waypoint(Vector3(-311.1, 0, 46.2))
				print("CHECK gps waypoint=", main.gps.has_waypoint, " route_pts=", main.gps.route.size(), " len=", int(StreetGraph.route_length(main.gps.route)))
				step = 10; t = 0
		10:
			if t == 20:
				shot("minimap")
				main.gps.toggle_full()
				step = 11; t = 0
		11:
			if t == 5:
				shot("fullmap")
				main.gps.toggle_full()
				var sv = g.save_game()
				var cash = float(g.active_char()["cash"])
				g.active_char()["cash"] = 1.0
				var ld = g.load_game()
				print("CHECK save ok=", sv["ok"], " load ok=", ld["ok"], " cash_restored=", float(g.active_char()["cash"]) == cash, " car_view_saved=", g.settings.get("car_view", "?"))
				print("CHECK render draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
				# night shot of the expansion (lit windows)
				g.world["minutes"] = 22 * 60
				main.world_node.update_lighting(22)
				p().global_position = Vector3(-262, 0.3, 46.2)
				p().yaw = -PI * 0.5; p().rotation.y = p().yaw
				step = 12; t = 0
		12:
			if t == 30:
				shot("night_expansion")
				print("CHECK DONE frames=", f)
				quit(0)
	return false
