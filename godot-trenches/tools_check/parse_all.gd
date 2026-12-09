extends SceneTree
func _initialize():
	var d := DirAccess.open("res://scripts")
	for f in d.get_files():
		if f.ends_with(".gd"):
			var s = load("res://scripts/" + f)
			if s == null: print("PARSEFAIL ", f)
	print("PARSE DONE")
	quit(0)
