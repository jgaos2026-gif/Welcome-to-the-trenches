extends SceneTree
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 20:
		var img = root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/shot_menu.png")
		print("CHECK shot saved")
		quit(0)
	return false
