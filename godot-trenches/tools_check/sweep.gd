extends Node
# v1.3 bug sweep: compile every script with autoloads present; report failures.
func _ready():
	var bad := 0
	for dir in ["res://scripts", "res://tests", "res://tools_check"]:
		var d := DirAccess.open(dir)
		for f in d.get_files():
			if f.ends_with(".gd"):
				var s: GDScript = load(dir + "/" + f)
				if s == null or not s.can_instantiate():
					print("SWEEPFAIL ", dir, "/", f)
					bad += 1
	print("SWEEP DONE bad=", bad)
	get_tree().quit(0)
