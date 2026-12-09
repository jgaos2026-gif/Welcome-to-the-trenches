extends SceneTree
var main
var f := 0
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _process(_d):
	f += 1
	if f == 10:
		main.hud_node._on_new_game()
	if f == 150:
		root.get_viewport().get_texture().get_image().save_png("/tmp/shot_game.png")
		print("CHECK game shot menu_open=", main.menu_open)
		quit(0)
	return false
