extends SceneTree
# v1.2 play check: menu shot -> New game -> 360 frames walking (move_up held, player turns),
# a car spawned near the player, then street shot. Prints CHECK lines; errors show in the log.
var main
var f := 0
var phase := 0
var t0 := 0
var start_f := 0
var start_pos := Vector3.ZERO
var out_dir := "/tmp/v12play"
func _initialize():
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.msaa_3d = Viewport.MSAA_DISABLED  # speed only: llvmpipe is slow with MSAA
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	t0 = Time.get_ticks_msec()
func _process(_d):
	f += 1
	if phase == 0 and f == 12:
		root.get_viewport().get_texture().get_image().save_png(out_dir + "/menu.png")
		print("CHECK menu shot, start_panel_visible=", main.hud_node.start_panel.visible, " version=", ProjectSettings.get_setting("application/config/version"))
		main.hud_node._on_new_game()
		phase = 1
	elif phase == 1 and main._world_ready:
		var g = root.get_node("Game")
		g.settings["camera"] = "third"
		main.player_node._apply_camera_mode()
		main.player_node.global_position = Vector3(-40, 0, 5.8)
		main.player_node.yaw = -PI * 0.5
		main.player_node.rotation.y = main.player_node.yaw
		start_pos = main.player_node.global_position
		print("CHECK world ready ms=", Time.get_ticks_msec() - t0, " cars=", main.cars.size(), " npcs=", main.npcs.size(), " interactables=", main.player_node.interactables.size())
		Input.action_press("move_up")
		start_f = f
		phase = 2
	elif phase == 2:
		var i := f - start_f
		if i == 5:
			print("CHECK render_info_start draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " objects=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		if i == 160:
			Input.action_press("sprint")
		if i == 220:
			Input.action_release("sprint")
			var g = root.get_node("Game")
			# spawn a car next to the player through the game's own garage path
			if main.has_method("spawn_retrieved_car"):
				var c = g.active_char()
				c["stored_cars"].append({"car_id": "tired_sedan", "name": "Tired Sedan", "color": "7a2020", "damage": 0.0, "fuel": 10.0, "garage": "garage_home", "rims": "stock", "hydraulics": false, "upgrades": {"engine": 0, "brakes": 0, "handling": 0}})
				main.player_node.global_position = Vector3(-20, 0, 2.6)
				main.spawn_retrieved_car("tired_sedan")
				if main.current_car != null:
					main.current_car.rotation.y = - PI * 0.5
			print("CHECK car spawned+entered current_car=", main.current_car != null, " pos_before_drive=", main.player_node.global_position)
		if i == 340:
			Input.action_release("move_up")
		if i == 360:
			var p: Vector3 = main.player_node.global_position
			print("CHECK played_frames=360 moved_m=%.1f player_pos=%s car_pos=%s menu_open=%s" % [p.distance_to(start_pos), str(p), str(main.current_car.global_position if main.current_car else Vector3.ZERO), str(main.menu_open)])
			print("CHECK render_info draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " objects=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), " vram_tex_MB=%.1f" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0))
			root.get_viewport().get_texture().get_image().save_png(out_dir + "/street.png")
			# v1.3: exit the car, change outfit, save, scramble cash, load
			if main.current_car != null:
				main._exit_car()
			var g2 = root.get_node("Game")
			var oc = g2.change_outfit("worker", "store")
			print("CHECK outfit changed ok=", oc["ok"], " outfit=", g2.active_char()["outfit"], " cine_cam=", main.player_node.cine_cam != null and main.player_node.cine_cam.current, " gov=", main.governor.tier if main.governor else "-")
			var cash_before = float(g2.active_char()["cash"])
			var sv = g2.save_game()
			g2.active_char()["cash"] = 1.0
			var ld = g2.load_game()
			print("CHECK save ok=", sv["ok"], " load ok=", ld["ok"], " cash_restored=", float(g2.active_char()["cash"]) == cash_before, " outfit_after_load=", g2.active_char()["outfit"])
			print("CHECK gov_report ", main.governor.report() if main.governor else {})
			quit(0)
	return false
