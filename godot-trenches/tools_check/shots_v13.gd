extends SceneTree
# v1.3 before/after visual check: same views, fixed game time. SHOT_OUT env = output dir.
var main
var f := 0
var views := []
var vi := 0
var wait := 0
var out := "/tmp/v13shots"
func _initialize():
	var e := OS.get_environment("SHOT_OUT")
	if e != "":
		out = e
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _set_view(v: Array):
	var p = main.player_node
	p.global_position = v[1]
	p.yaw = deg_to_rad(v[2])
	p.rotation.y = p.yaw
	p.pitch = deg_to_rad(v[3])
	p.head.rotation.x = p.pitch
	root.get_node("Game").settings["camera"] = "third" if v[4] else "first"
	p._apply_camera_mode()
func _hold_time(h: float):
	var g = root.get_node("Game")
	g.world["minutes"] = int(h * 60.0)
	g.world["weather"] = "clear"
	g.world["weather_timer"] = 0
	if main._sky_controller != null:
		main._sky_controller.set_game_time(h, true)
		main._sky_controller.set_weather_darkness(0.0, true)
func _process(_d):
	f += 1
	if f == 5:
		main.hud_node._on_new_game()
	if f < 40 or not main._world_ready:
		return false
	if main.governor != null and main.governor.auto:
		var t := OS.get_environment("TIER")
		main.governor.set_manual(t if t != "" else "high")
	if views.is_empty():
		views = [
			["a_street26_day", Vector3(-60, 0, 0.0), -90.0, -6.0, true, 10.5],
			["b_northave_store", Vector3(-75, 0, -46.5), 0.0, 8.0, false, 10.5],
			["c_sidewalk_road", Vector3(-40, 0, 5.6), -80.0, -22.0, false, 10.5],
			["d_character", Vector3(-81.5, 0, -3.0), 180.0, -4.0, true, 10.5],
			["e_street26_dusk", Vector3(-60, 0, 0.0), -90.0, -6.0, true, 19.6],
		]
		_set_view(views[0])
		wait = 0
	var v = views[vi]
	_hold_time(float(v[5]))
	wait += 1
	if wait == 40:
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, v[0]])
		var dc = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print("CHECK shot ", v[0], " draw_calls=", dc)
		vi += 1
		if vi >= views.size():
			quit(0)
			return false
		_set_view(views[vi])
		wait = 0
	return false
