extends RefCounted
class_name TrenchesPerfLOD
# v1.2 draw-call trim for low-end Mali (Galaxy A17 target). Applied to every node as it
# enters the tree (main.gd connects SceneTree.node_added), so districts, NPCs and
# props built later are covered too. Visibility ranges are measured from the camera
# and also cull the shadow pass. No fading (alpha fade costs more in GL Compatibility);
# a hysteresis margin stops on/off chatter at the boundary.
const LABEL_END := 38.0
const CHARACTER_END := 62.0
const PROP_END := 70.0
const PROP_MAX_EXTENT := 1.6
const MARGIN := 3.0
# v1.3: the BCT governor scales every visibility range by tier (Ultra 1.25 .. Survival 0.6)
static var range_mult := 1.0

static func _set_range(g: GeometryInstance3D, base: float) -> void:
	g.set_meta("base_vis", base)
	g.visibility_range_end = base * range_mult
	g.visibility_range_end_margin = MARGIN

static func rescale_tree(n: Node) -> void:
	if n is GeometryInstance3D and n.has_meta("base_vis"):
		(n as GeometryInstance3D).visibility_range_end = float(n.get_meta("base_vis")) * range_mult
	for c in n.get_children():
		rescale_tree(c)

static func apply(n: Node) -> void:
	if n is Label3D:
		var l: Label3D = n
		if l.visibility_range_end <= 0.0:
			_set_range(l, LABEL_END)
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	if not (n is MeshInstance3D):
		return
	var m: MeshInstance3D = n
	if m.visibility_range_end > 0.0 or m.mesh == null:
		return
	TrenchRealism.upgrade_instance(m)
	if m.skin != null or String(m.skeleton) != "" and m.get_node_or_null(m.skeleton) is Skeleton3D:
		_set_range(m, CHARACTER_END)
		return
	var s: Vector3 = m.get_aabb().size * m.global_transform.basis.get_scale().abs()
	if maxf(s.x, maxf(s.y, s.z)) < PROP_MAX_EXTENT:
		_set_range(m, PROP_END)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ------------------------------------------------------------------ surface merging
# Flat-colour StandardMaterial3D surfaces (no textures, no emission, opaque) are merged
# into one surface per (roughness, metallic, cull, shading, 8-weight) group; the colour
# moves into vertex COLOR and one shared vertex-colour material draws them. Textured /
# emissive / transparent surfaces are copied through unchanged. One draw call per group
# instead of one per colour. Skinned data (BONES/WEIGHTS) is preserved.
static var _vc_mats: = {}
static var _merge_cache: = {}

static func is_flat(m: Material) -> bool:
	if not (m is StandardMaterial3D):
		return false
	var s: StandardMaterial3D = m
	return s.albedo_texture == null and not s.emission_enabled and not s.normal_enabled \
		and s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and s.albedo_color.a >= 0.99 \
		and not s.vertex_color_use_as_albedo and s.roughness_texture == null and s.metallic_texture == null \
		and s.uv1_triplanar == false and s.detail_enabled == false and s.rim_enabled == false \
		and s.clearcoat_enabled == false and s.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED

static func _vc_mat(src: StandardMaterial3D) -> StandardMaterial3D:
	var key: = "%d|%d|%d|%d" % [roundi(src.roughness * 20.0), roundi(src.metallic * 20.0), src.cull_mode, src.shading_mode]
	if _vc_mats.has(key):
		return _vc_mats[key]
	var m: = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color.WHITE
	m.roughness = roundi(src.roughness * 20.0) / 20.0
	m.metallic = roundi(src.metallic * 20.0) / 20.0
	m.cull_mode = src.cull_mode
	m.shading_mode = src.shading_mode
	_vc_mats[key] = m
	return m

# entries: Array of [Mesh, surface_index, Material]. Returns a new ArrayMesh, or null when
# merging would not reduce the surface count (or the input is unsupported).
static func merge_entries(entries: Array) -> ArrayMesh:
	var groups: = {}  # key -> {mat, v, n, uv, c, b, w, i, flags}
	var passthrough: Array = []
	var flat_count: = 0
	for e in entries:
		var mesh: Mesh = e[0]
		var si: int = e[1]
		var mat: Material = e[2]
		if not (mesh is ArrayMesh) or mesh.get_blend_shape_count() > 0:
			return null
		if mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			passthrough.append(e)
			continue
		if not is_flat(mat):
			passthrough.append(e)
			continue
		var fmt: int = mesh.surface_get_format(si)
		var w8: = (fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0
		var skinned: = (fmt & Mesh.ARRAY_FORMAT_BONES) != 0
		var vm: = _vc_mat(mat)
		var key: = "%d|%s|%s" % [vm.get_instance_id(), w8, skinned]
		if not groups.has(key):
			groups[key] = {"mat": vm, "v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array(), "w8": w8, "sk": skinned}
		var g: Dictionary = groups[key]
		var arr: = mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var base: = (g["v"] as PackedVector3Array).size()
		var nv: = v.size()
		g["v"].append_array(v)
		var n = arr[Mesh.ARRAY_NORMAL]
		if n == null or (n as PackedVector3Array).size() != nv:
			n = PackedVector3Array(); n.resize(nv); n.fill(Vector3.UP)
		g["n"].append_array(n)
		var uv = arr[Mesh.ARRAY_TEX_UV]
		if uv == null or (uv as PackedVector2Array).size() != nv:
			uv = PackedVector2Array(); uv.resize(nv)
		g["uv"].append_array(uv)
		var col: Color = (mat as StandardMaterial3D).albedo_color
		var cs: = PackedColorArray(); cs.resize(nv); cs.fill(col)
		g["c"].append_array(cs)
		if skinned:
			var bones = arr[Mesh.ARRAY_BONES]
			var wts = arr[Mesh.ARRAY_WEIGHTS]
			if bones == null or wts == null:
				return null
			g["b"].append_array(PackedInt32Array(bones))
			g["w"].append_array(PackedFloat32Array(wts))
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx == null or (idx as PackedInt32Array).is_empty():
			idx = PackedInt32Array(range(nv))
		var ii: PackedInt32Array = idx
		var shifted: = PackedInt32Array(); shifted.resize(ii.size())
		for k in range(ii.size()):
			shifted[k] = ii[k] + base
		g["i"].append_array(shifted)
		flat_count += 1
	if flat_count <= groups.size():
		return null  # nothing to gain
	var am: = ArrayMesh.new()
	for e in passthrough:
		var mesh: ArrayMesh = e[0]
		var si: int = e[1]
		var fl: int = mesh.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		am.add_surface_from_arrays(mesh.surface_get_primitive_type(si), mesh.surface_get_arrays(si), [], {}, fl)
		am.surface_set_material(am.get_surface_count() - 1, e[2])
	for key in groups:
		var g: Dictionary = groups[key]
		var arr: = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g["v"]
		arr[Mesh.ARRAY_NORMAL] = g["n"]
		arr[Mesh.ARRAY_TEX_UV] = g["uv"]
		arr[Mesh.ARRAY_COLOR] = g["c"]
		if g["sk"]:
			arr[Mesh.ARRAY_BONES] = g["b"]
			arr[Mesh.ARRAY_WEIGHTS] = g["w"]
		arr[Mesh.ARRAY_INDEX] = g["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if g["w8"] else 0)
		am.surface_set_material(am.get_surface_count() - 1, g["mat"])
	return am

static func _surface_mat(mi: MeshInstance3D, si: int) -> Material:
	var m: = mi.get_surface_override_material(si)
	return m if m != null else mi.mesh.surface_get_material(si)

# Merge the flat surfaces of one static MeshInstance3D in place.
static func merge_instance(mi: MeshInstance3D) -> void:
	if mi == null or mi.mesh == null or mi.material_override != null:
		return
	var entries: Array = []
	for si in range(mi.mesh.get_surface_count()):
		entries.append([mi.mesh, si, _surface_mat(mi, si)])
	var am: = merge_entries(entries)
	if am == null:
		return
	mi.mesh = am
	for si in range(am.get_surface_count()):
		mi.set_surface_override_material(si, null)

# Merge several skinned MeshInstance3D that share one Skin + skeleton (a glTF character)
# into the first one and hide the rest. `mats` maps instance -> Array of per-surface
# materials taken from the ORIGINAL meshes in `orig` (instance -> Mesh). Cached per
# combination so identical-looking characters share one mesh.
static func merge_character(insts: Array, orig: Dictionary, mats: Dictionary) -> Array:
	var by_skin: = {}
	for mi in insts:
		var m: MeshInstance3D = mi
		if orig.get(m) == null:
			continue
		var k: = "%s|%s|%s" % [m.skin.get_instance_id() if m.skin else 0, m.skeleton, m.transform]
		if not by_skin.has(k): by_skin[k] = []
		by_skin[k].append(m)
	var shown: Array = []
	for k in by_skin:
		var list: Array = by_skin[k]
		var entries: Array = []
		var ck: = ""
		for m in list:
			var om: Mesh = orig[m]
			var ml: Array = mats[m]
			ck += str(om.get_instance_id()) + ":"
			for si in range(om.get_surface_count()):
				entries.append([om, si, ml[si]])
				ck += str(ml[si].get_instance_id() if ml[si] else 0) + ","
		var am: ArrayMesh = _merge_cache.get(ck)
		if am == null:
			am = merge_entries(entries)
			if am == null:
				# restore originals with their materials
				for m in list:
					m.mesh = orig[m]
					for si in range(m.mesh.get_surface_count()):
						m.set_surface_override_material(si, mats[m][si])
					m.visible = true
					shown.append(m)
				continue
			_merge_cache[ck] = am
		var first: MeshInstance3D = list[0]
		first.mesh = am
		for si in range(am.get_surface_count()):
			first.set_surface_override_material(si, null)
		first.visible = true
		shown.append(first)
		for j in range(1, list.size()):
			(list[j] as MeshInstance3D).visible = false
	return shown
