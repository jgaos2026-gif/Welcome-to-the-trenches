extends SceneTree
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 3: main.hud_node._on_new_game()
	if f > 10 and main._world_ready:
		var counts := {}
		var vis := 0
		for ch in main.world_node.get_children():
			var k: String = ch.get_class() + ("(vis)" if (ch is Node3D and ch.visible) else "(hid)")
			counts[k] = counts.get(k, 0) + 1
		print(counts)
		var names := []
		for ch in main.world_node.get_children():
			if String(ch.name).begins_with("Bldg"): names.append(ch.name)
		print("bldg count ", names.size(), " first ", names.slice(0, 3))
		var near := 0
		for ch in main.world_node.get_children():
			if ch is MeshInstance3D and ch.visible and ch.position.x < 290: near += 1
		print("visible street meshinstances ", near)
		quit(0)
	return false
