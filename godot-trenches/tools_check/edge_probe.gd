extends SceneTree
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _physics_process(_d):
	f += 1
	if f == 3: main.hud_node._on_new_game()
	if f > 20 and main._world_ready:
		# pin all districts so collisions are on
		for id in main._world_manager.district_ids(): main._world_manager.pin_district(id)
		main._world_manager.update_streaming()
		if f < 40: return false
		var space = main.get_world_3d().direct_space_state
		var minx=1e9; var maxx=-1e9; var minz=1e9; var maxz=-1e9
		var rows := []
		for zi in range(-32, 33):
			var line := ""
			for xi in range(-45, 50):
				var x = xi*10.0; var z = zi*10.0
				var q = PhysicsRayQueryParameters3D.create(Vector3(x, 50, z), Vector3(x, -5, z))
				q.collision_mask = 1
				var r = space.intersect_ray(q)
				if r.is_empty(): line += "."
				else:
					line += "#"
					minx=min(minx,x); maxx=max(maxx,x); minz=min(minz,z); maxz=max(maxz,z)
			rows.append(line)
		for l in rows: print(l)
		print("BOUNDS x ", minx, "..", maxx, " z ", minz, "..", maxz)
		print("player ", main.player_node.global_position, " camfar ", main.get_viewport().get_camera_3d().far if main.get_viewport().get_camera_3d() else -1)
		quit(0)
	return false
