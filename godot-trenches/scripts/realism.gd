class_name TrenchRealism
extends RefCounted
# v1.3 realism pass, tier-controlled by the BCT governor.
# 1) Normal maps: any StandardMaterial3D that uses a Poly Haven (CC0) diffuse texture
#    gets that texture's normal map (sidewalks, roads, brick/plaster storefronts in every
#    district, not just 26th St). One shared material per texture, so no extra draws.
# 2) Faked ambient occlusion: dark contact gradients where building walls meet the
#    ground (ground strip + wall-base strip). Two MultiMesh draws per district.
# Survival tier turns both off.

const TEX_DIR: = "res://textures/"
const NORMAL_FOR: = {
	"asphalt_01": "asphalt_01", "road_26th": "asphalt_01", "road_cross": "asphalt_01",
	"concrete_pavement": "concrete_pavement", "brick_wall_001": "brick_wall_001",
	"brick_wall_02": "brick_wall_02", "painted_brick": "painted_brick",
	"concrete_wall_001": "concrete_wall_001", "beige_wall_001": "beige_wall_001",
	"red_brick": "red_brick", "yellow_brick": "yellow_brick", "white_plaster_rough_01": "beige_wall_001",
	"white_stucco": "beige_wall_001", "yellow_plaster": "beige_wall_001", "blue_plaster_wall": "beige_wall_001",
}
static var normals_on: = true
static var ao_on: = true
static var _mats: Array = []          # materials we upgraded (weak list)
static var _ao_nodes: Array = []
static var _tex_cache: = {}
static var _done: = {}

static func _normal_tex(key: String) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path: = TEX_DIR + key + "_nor_gl_1k.jpg"
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[key] = t
	return t

static func normal_key_for(tex: Texture2D) -> String:
	if tex == null:
		return ""
	var p: = tex.resource_path.get_file()
	for k in NORMAL_FOR:
		if p.begins_with(k + "_diffuse"):
			return String(NORMAL_FOR[k])
	return ""

static func upgrade_material(m: Material) -> bool:
	if not (m is StandardMaterial3D):
		return false
	var s: StandardMaterial3D = m
	var id: = s.get_instance_id()
	if _done.has(id):
		return bool(_done[id])
	var key: = normal_key_for(s.albedo_texture)
	var nt: = _normal_tex(key) if key != "" else null
	if nt == null or s.normal_texture != null and not s.has_meta("realism_normal"):
		_done[id] = false
		return false
	s.normal_texture = nt
	s.normal_scale = 0.85 if key.begins_with("asphalt") or key.begins_with("concrete_pav") else 1.0
	s.normal_enabled = normals_on
	s.set_meta("realism_normal", true)
	_mats.append(weakref(s))
	_done[id] = true
	return true

static func upgrade_instance(mi: MeshInstance3D) -> void:
	if mi.material_override != null:
		upgrade_material(mi.material_override)
	elif mi.mesh != null:
		for i in range(mi.mesh.get_surface_count()):
			var sm: = mi.mesh.surface_get_material(i)
			if sm != null:
				upgrade_material(sm)

static func set_normal_maps(on: bool) -> void:
	normals_on = on
	var keep: Array = []
	for w in _mats:
		var m: StandardMaterial3D = w.get_ref()
		if m != null:
			m.normal_enabled = on
			keep.append(w)
	_mats = keep

static func set_fake_ao(on: bool) -> void:
	ao_on = on
	var keep: Array = []
	for w in _ao_nodes:
		var n: Node3D = w.get_ref()
		if n != null:
			n.visible = on
			keep.append(w)
	_ao_nodes = keep

static func upgraded_count() -> int:
	var n: = 0
	for w in _mats:
		if w.get_ref() != null:
			n += 1
	return n

static var _ao_mat: StandardMaterial3D = null
static func _ao_material() -> StandardMaterial3D:
	if _ao_mat != null:
		return _ao_mat
	var img: = Image.create(4, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var a: = pow(1.0 - float(y) / 63.0, 2.2) * 0.55
		for x in 4:
			img.set_pixel(x, y, Color(0, 0, 0, a))
	var m: = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_ao_mat = m
	return m

# Scan a built district for building-sized box colliders and lay contact gradients.
# Returns the number of buildings treated.
static var _ao_root_inv: = Transform3D.IDENTITY
static func build_contact_ao(root: Node3D) -> int:
	if not root.is_inside_tree():
		return 0
	_ao_root_inv = root.global_transform.affine_inverse()
	var boxes: Array = []
	_collect_boxes(root, boxes)
	if boxes.is_empty():
		return 0
	var ground: = MultiMesh.new()
	ground.transform_format = MultiMesh.TRANSFORM_3D
	var wall: = MultiMesh.new()
	wall.transform_format = MultiMesh.TRANSFORM_3D
	var q: = QuadMesh.new()
	q.size = Vector2(1, 1)
	ground.mesh = q
	wall.mesh = q
	var gx: Array = []
	var wx: Array = []
	for b in boxes:
		var xf: Transform3D = b[0]
		var sz: Vector3 = b[1]
		var base_y: = xf.origin.y - sz.y * 0.5
		var c: = xf.origin
		var basis: = xf.basis.orthonormalized()
		for side in 4:
			var ang: = side * PI * 0.5
			var outward: = basis * Vector3(sin(ang), 0, cos(ang))
			var along_len: = sz.x if side % 2 == 0 else sz.z
			var half_depth: = (sz.z if side % 2 == 0 else sz.x) * 0.5
			var edge: = c + outward * half_depth
			edge.y = maxf(base_y, 0.0)
			var yaw: = atan2(outward.x, outward.z)
			# ground strip: lies flat, 0.9 m deep, dark at the wall
			var gb: = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5)
			gb = gb.scaled(Vector3(along_len, 0.9, 1.0))
			gx.append(Transform3D(gb, edge + outward * 0.47 + Vector3(0, 0.135, 0)))
			# wall strip: 0.9 m high, dark at the ground
			var wb: = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI)
			wb = wb.scaled(Vector3(along_len, 0.9, 1.0))
			wx.append(Transform3D(wb, edge + outward * 0.02 + Vector3(0, 0.12 + 0.45, 0)))
	ground.instance_count = gx.size()
	for i in gx.size():
		ground.set_instance_transform(i, gx[i])
	wall.instance_count = wx.size()
	for i in wx.size():
		wall.set_instance_transform(i, wx[i])
	for mm in [ground, wall]:
		var mmi: = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _ao_material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visible = ao_on
		mmi.name = "FakeAO"
		root.add_child(mmi)
		_ao_nodes.append(weakref(mmi))
	return boxes.size()

static func _collect_boxes(n: Node, out: Array) -> void:
	if n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D:
		var sz: Vector3 = ((n as CollisionShape3D).shape as BoxShape3D).size
		if sz.y >= 3.0 and sz.x >= 2.0 and sz.z >= 0.4 and n.get_parent() is StaticBody3D:
			var body: Node3D = n.get_parent()
			if not body.is_inside_tree():
				return
			var xf: Transform3D = _ao_root_inv * (n as Node3D).global_transform
			out.append([xf, sz])
	for c in n.get_children():
		_collect_boxes(c, out)
