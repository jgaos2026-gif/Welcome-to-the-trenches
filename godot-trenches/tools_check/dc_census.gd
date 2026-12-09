extends SceneTree
var main
var f := 0
func _initialize():
	root.msaa_3d = Viewport.MSAA_DISABLED
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _all(n: Node, out: Array):
	out.append(n)
	for c in n.get_children(): _all(c, out)
func _process(_d):
	f += 1
	if f == 3: main.hud_node._on_new_game()
	if not main._world_ready or f < 20: return false
	if f == 40:
		root.get_node("Game").settings["camera"] = "third"
		main.player_node._apply_camera_mode()
		main.player_node.global_position = Vector3(-40, 0, 5.8)
		main.player_node.yaw = -PI * 0.5
		main.player_node.rotation.y = main.player_node.yaw
	if f == 60:
		var cam := root.get_viewport().get_camera_3d()
		var nodes: Array = []; _all(main, nodes)
		var groups := {}
		var lights := 0; var lights_shadow := 0
		for n in nodes:
			if n is Light3D and n.visible and n.is_visible_in_tree():
				lights += 1
				if n.shadow_enabled: lights_shadow += 1
			if n is GeometryInstance3D and n.is_visible_in_tree():
				var g: GeometryInstance3D = n
				var pos: Vector3 = g.global_position
				var d := cam.global_position.distance_to(pos)
				if g.visibility_range_end > 0 and d > g.visibility_range_end: continue
				var aabb: AABB = g.global_transform * g.get_aabb()
				if not cam.is_position_in_frustum(aabb.get_center()) and d > 20: continue
				var surf := 1
				if g is MeshInstance3D and g.mesh: surf = g.mesh.get_surface_count()
				if g is MultiMeshInstance3D: surf = 1
				# top 2 levels below main
				var p: Node = g; var chain: Array = []
				while p and p != main: chain.push_front(String(p.name)); p = p.get_parent()
				var key := "/".join(chain.slice(0, 2)) + " [" + g.get_class() + "]"
				if not groups.has(key): groups[key] = [0, 0]
				groups[key][0] += 1; groups[key][1] += surf
		var keys := groups.keys(); keys.sort_custom(func(a, b): return groups[a][1] > groups[b][1])
		print("LIGHTS visible=", lights, " shadowed=", lights_shadow)
		for k in keys.slice(0, 40): print("G ", groups[k][1], " surf  ", groups[k][0], " inst  ", k)
		print("DC ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		quit(0)
	return false
