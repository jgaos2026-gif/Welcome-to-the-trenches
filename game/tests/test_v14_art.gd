extends Node
## AI in-game art tests (v1.4.0) — all four textures load at sane
## mobile sizes, bogus kinds return null, dress_street places the
## decals with valid materials and is idempotent.
## Run: godot --headless --path <project> res://tests/test_v14_art.tscn
## Exits 0 when all pass, 1 when any fail.

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	_test_textures()
	_test_bogus()
	_test_dress()
	print("V14 ART TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _test_textures() -> void:
	for kind in ["facade", "mural", "neon", "skyline"]:
		var tex := CinemaArt.ai_texture(kind)
		_check("ai texture loads: " + kind, tex != null)
		if tex != null:
			_check(kind + " width <= 1024 (A17 sane)", tex.get_width() <= 1024, "width %d" % tex.get_width())
			_check(kind + " has height", tex.get_height() > 0)

func _test_bogus() -> void:
	_check("ai_texture(bogus) returns null", CinemaArt.ai_texture("bogus") == null)

func _count_decals(holder: Node) -> int:
	var n := 0
	for ch in holder.get_children():
		if ch is MeshInstance3D:
			n += 1
	return n

func _test_dress() -> void:
	var root := Node3D.new()
	add_child(root)
	var res := CinemaArt.dress_street(root)
	_check("dress places >= 7 decals", int(res.get("placed", 0)) >= 7, "placed %d" % int(res.get("placed", 0)))
	_check("dress has no missing textures", (res.get("missing", []) as Array).is_empty(), str(res.get("missing", [])))
	var holder := root.get_node_or_null("CinemaArt")
	_check("CinemaArt holder exists", holder != null)
	if holder != null:
		_check("holder has >= 7 decal meshes", _count_decals(holder) >= 7, "decals %d" % _count_decals(holder))
		var all_valid := true
		for ch in holder.get_children():
			if ch is MeshInstance3D:
				if ch.material_override == null or ch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					all_valid = false
		_check("every decal has a material and no shadow casting", all_valid)
	# Idempotent: a second dress re-places the same set, nothing missing.
	var res2 := CinemaArt.dress_street(root)
	_check("second dress places the same set", int(res2.get("placed", 0)) == int(res.get("placed", 0)))
	_check("second dress has no missing textures", (res2.get("missing", []) as Array).is_empty())
	root.queue_free()
