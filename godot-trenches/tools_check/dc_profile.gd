extends SceneTree
var main
var f := 0
var step := 0
var wait := 0
func _initialize():
	root.msaa_3d = Viewport.MSAA_DISABLED
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _dc() -> String:
	return "dc=%d prim=%d obj=%d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)]
func _all(n: Node, cls: String, out: Array):
	if n.is_class(cls): out.append(n)
	for c in n.get_children(): _all(c, cls, out)
func _process(_d):
	f += 1
	if f == 3: main.hud_node._on_new_game()
	if not main._world_ready or f < 20: return false
	wait += 1
	if wait < 6: return false
	wait = 0
	match step:
		0:
			root.get_node("Game").settings["camera"] = "third"
			main.player_node._apply_camera_mode()
			main.player_node.global_position = Vector3(-40, 0, 5.8)
			main.player_node.yaw = -PI * 0.5
			main.player_node.rotation.y = main.player_node.yaw
		1: print("ALL ", _dc())
		2:
			main.get_node("Sun").shadow_enabled = false
		3:
			print("NO_SHADOW ", _dc())
			for n in main.npcs: if is_instance_valid(n): n.visible = false
		4:
			print("NO_SHADOW_NO_NPC ", _dc())
			var ls: Array = []; _all(main, "Label3D", ls)
			for l in ls: l.visible = false
			print("labels=", ls.size())
		5:
			print("..NO_LABELS ", _dc())
			for c in main.cars: if is_instance_valid(c): c.visible = false
		6:
			print("..NO_CARS ", _dc())
			for ch in main.world_node.get_children():
				if String(ch.name).begins_with("Bldg_"): ch.visible = false
		7:
			print("..NO_BLDGS ", _dc())
			for ch in main.get_children():
				if String(ch.name).begins_with("District_"): ch.visible = false
		8:
			print("..NO_DISTRICTS ", _dc())
			main.world_node.visible = false
		9:
			print("..NO_WORLD ", _dc())
			quit(0)
	step += 1
	return false
