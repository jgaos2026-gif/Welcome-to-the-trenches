extends SceneTree
func _pt(n, d):
	var extra = ""
	if n is MeshInstance3D: extra = " mesh_aabb=" + str(n.get_aabb()) + " surf=" + str(n.mesh.get_surface_count() if n.mesh else 0)
	if n is Node3D: extra += " scale=" + str(n.scale)
	print("  ".repeat(d), n.name, " <", n.get_class(), ">", extra)
	for c in n.get_children(): _pt(c, d+1)
func _initialize():
	var ps = load("res://models/characters/m_casual_hoodie.gltf")
	var i = ps.instantiate()
	root.add_child(i)
	_pt(i, 0)
	var ap = i.find_child("AnimationPlayer", true, false)
	print(ap.get_animation_list() if ap else "no anim")
	var c = load("res://models/cars/sedan.glb").instantiate(); root.add_child(c); _pt(c,0)
	quit(0)
