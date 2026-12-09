extends SceneTree
# v1.2 visual check: renders several views to /tmp/v12final/*.png
var main
var f := 0
var views := []
var vi := 0
var wait := 0
func _initialize():
	DirAccess.make_dir_recursive_absolute("/tmp/v12final")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _set_view(pos: Vector3, yaw_deg: float, pitch_deg: float, third: bool):
	var p = main.player_node
	p.global_position = pos
	p.yaw = deg_to_rad(yaw_deg)
	p.rotation.y = p.yaw
	p.pitch = deg_to_rad(pitch_deg)
	p.head.rotation.x = p.pitch
	root.get_node("Game").settings["camera"] = "third" if third else "first"
	p._apply_camera_mode()
func _process(_d):
	f += 1
	if f == 5:
		main.hud_node._on_new_game()
	if f < 40 or not main._world_ready:
		return false
	if views.is_empty():
		views = [
			["street", Vector3(-60, 0, 0.0), -90.0, -6.0, true],
			["street_fp", Vector3(-70, 0, 5.8), -75.0, 4.0, false],
			["storefront", Vector3(-84, 0, 2.0), 175.0, 10.0, false],
			["storefront2", Vector3(48, 0, 0.5), 0.0, 8.0, false],
			["car", Vector3(-58, 0, -0.5), 150.0, -8.0, false],
			["npc", Vector3(-81.5, 0, -3.0), 180.0, -4.0, false],
			["south", Vector3(5, 0, -1.0), 10.0, 6.0, false],
			["night_street", Vector3(-60, 0, 0.0), -90.0, -6.0, true],
			["night_storefront", Vector3(-84, 0, 2.0), 175.0, 10.0, false],
		]
		_set_view(views[0][1], views[0][2], views[0][3], views[0][4])
		wait = 0
	wait += 1
	if wait == 14:
		var v = views[vi]
		root.get_viewport().get_texture().get_image().save_png("/tmp/v12final/%s.png" % v[0])
		print("CHECK shot ", v[0])
		vi += 1
		if vi >= views.size():
			quit(0)
			return false
		if String(views[vi][0]).begins_with("night"):
			main._sky_controller.set_game_time(22.5, true)
		_set_view(views[vi][1], views[vi][2], views[vi][3], views[vi][4])
		wait = 0
	return false
