class_name TrenchesStreetKit
extends RefCounted

# v1.2 street kit: builds 26th Street storefronts, sidewalks, curbs, roads and lamps
# out of BATCHED meshes (one MeshInstance per building, one surface per shared
# material) with real-world-scaled UVs, so the CC0 Poly Haven PBR textures tile at
# their true size (no moire from stretched BoxMesh atlas UVs) and draw calls stay low.
#
# Distance tiers (the simple, honest version of John's HOT/WARM/COLD idea):
#   HOT  (< 45 m)  : sign text labels, small props, NPC name tags
#   WARM (< 170 m) : building shells + storefront detail
#   COLD (beyond)  : culled (fog covers it)
# It is plain visibility_range culling, nothing more.

const TEX: = "res://textures/"
const HOT_RANGE: = 45.0
const WARM_RANGE: = 170.0

static var _mats: = {}
static var _tex_cache: = {}
static var night_mats: Array = []
static var _night: = -1.0

# ---------------------------------------------------------------- materials
static func tex(name: String, kind: String = "diffuse") -> Texture2D:
	var p: = TEX + name + "_" + kind + "_1k.jpg"
	if _tex_cache.has(p):
		return _tex_cache[p]
	var t: Texture2D = null
	if ResourceLoader.exists(p):
		t = load(p) as Texture2D
	_tex_cache[p] = t
	return t

static func pbr(name: String, tile_m: float, tint: Color = Color.WHITE, use_normal: bool = false, rough: float = 1.0) -> StandardMaterial3D:
	var key: = "pbr_%s_%s_%s_%s_%s" % [name, tile_m, tint, use_normal, rough]
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	var t: = tex(name)
	if t != null:
		m.albedo_texture = t
	m.albedo_color = tint
	var r: = tex(name, "rough")
	if r != null:
		m.roughness_texture = r
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = rough
	if use_normal:
		var n: = tex(name, "nor_gl")
		if n != null:
			m.normal_enabled = true
			m.normal_texture = n
			m.normal_scale = 0.8
	m.uv1_scale = Vector3(1.0 / tile_m, 1.0 / tile_m, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m

static func flat(c: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var key: = "flat_%s_%s_%s" % [c, rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m

# emissive material whose brightness follows the time of day (set_night)
static func glow(c: Color, day_e: float, night_e: float, tex_name: String = "", tile_m: float = 1.0) -> StandardMaterial3D:
	var key: = "glow_%s_%s_%s_%s_%s" % [c, day_e, night_e, tex_name, tile_m]
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.3)
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = c
	if tex_name != "":
		var t: = tex(tex_name)
		if t != null:
			m.albedo_texture = t
			m.emission_texture = t
			m.uv1_scale = Vector3(1.0 / tile_m, 1.0 / tile_m, 1.0)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.emission_energy_multiplier = day_e
	night_mats.append([m, day_e, night_e])
	_mats[key] = m
	if _night >= 0.0:
		m.emission_energy_multiplier = lerpf(day_e, night_e, _night)
	return m

static func set_night(f: float) -> void :
	_night = clampf(f, 0.0, 1.0)
	for e in night_mats:
		var m: StandardMaterial3D = e[0]
		if is_instance_valid(m):
			m.emission_energy_multiplier = lerpf(float(e[1]), float(e[2]), _night)

static var _stripe_cache: = {}
static func awning_mat(a: Color, b: Color, striped: bool) -> StandardMaterial3D:
	var key: = "awn_%s_%s_%s" % [a, b, striped]
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if striped:
		var img: = Image.create(64, 8, false, Image.FORMAT_RGB8)
		for x in range(64):
			var c: = a if (x / 8) % 2 == 0 else b
			for y in range(8):
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.uv1_scale = Vector3(1.0 / 1.6, 1.0, 1.0)  # one stripe pair = 0.4 m... 4 pairs per 1.6 m
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	else:
		m.albedo_color = a
	_mats[key] = m
	return m

# ---------------------------------------------------------------- mesh batching
class Batch:
	var groups: = {}
	var xf: = Transform3D.IDENTITY  # applied to positions/normals (UVs stay in local space)
	const FACES: = [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)], 
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)], 
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], 
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], 
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, -1, 0)], 
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, -1, 0)], 
	]

	func _g(mat: Material) -> Dictionary:
		if not groups.has(mat):
			groups[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array()}
		return groups[mat]

	func _tri(g: Dictionary, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, n: Vector3, tan: Vector3, w: float) -> void :
		# Godot 4 front faces are clockwise: geometric normal (b-a)x(c-a) must point away from n
		if (b - a).cross(c - a).dot(n) > 0.0:
			var tmp: = b
			b = c
			c = tmp
			var tu: = ub
			ub = uc
			uc = tu
		var nw: = (xf.basis * n).normalized()
		var tw: = (xf.basis * tan).normalized()
		for p in [[a, ua], [b, ub], [c, uc]]:
			g["v"].append(xf * (p[0] as Vector3))
			g["uv"].append(p[1])
			g["n"].append(nw)
			g["t"].append_array(PackedFloat32Array([tw.x, tw.y, tw.z, w]))

	# triangle with smooth per-vertex normals (foliage)
	func _tri_n(g: Dictionary, ps: Array, ns: Array, uvs: Array, face_n: Vector3, tan: Vector3) -> void :
		var order: = [0, 1, 2]
		if ((ps[1] as Vector3) - (ps[0] as Vector3)).cross((ps[2] as Vector3) - (ps[0] as Vector3)).dot(face_n) > 0.0:
			order = [0, 2, 1]
		var tw: = (xf.basis * tan).normalized()
		for k in order:
			g["v"].append(xf * (ps[k] as Vector3))
			g["uv"].append(uvs[k])
			g["n"].append((xf.basis * (ns[k] as Vector3)).normalized())
			g["t"].append_array(PackedFloat32Array([tw.x, tw.y, tw.z, 1.0]))

	func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, uaxis: Vector3, vaxis: Vector3, mat: Material) -> void :
		var g: = _g(mat)
		var w: = 1.0 if n.cross(uaxis).dot(vaxis) >= 0.0 else -1.0
		var uv0: = Vector2(p0.dot(uaxis), p0.dot(vaxis))
		var uv1: = Vector2(p1.dot(uaxis), p1.dot(vaxis))
		var uv2: = Vector2(p2.dot(uaxis), p2.dot(vaxis))
		var uv3: = Vector2(p3.dot(uaxis), p3.dot(vaxis))
		_tri(g, p0, p1, p2, uv0, uv1, uv2, n, uaxis, w)
		_tri(g, p0, p2, p3, uv0, uv2, uv3, n, uaxis, w)

	func box(c: Vector3, s: Vector3, mat: Material, rot: Basis = Basis(), skip_bottom: bool = true) -> void :
		var h: = s * 0.5
		for f in FACES:
			var n: Vector3 = f[0]
			if skip_bottom and n.y < -0.5:
				continue
			var u: Vector3 = f[1]
			var v: Vector3 = f[2]
			var hn: = absf(n.dot(h))
			var hu: = absf(u.dot(h))
			var hv: = absf(v.dot(h))
			var nw: = (rot * n).normalized()
			var uw: = (rot * u).normalized()
			var vw: = (rot * v).normalized()
			var base: = c + rot * (n * hn)
			var p0: = base + rot * (- u * hu - v * hv)
			var p1: = base + rot * (u * hu - v * hv)
			var p2: = base + rot * (u * hu + v * hv)
			var p3: = base + rot * (- u * hu + v * hv)
			quad(p0, p1, p2, p3, nw, uw, vw, mat)

	func cylinder(c: Vector3, r0: float, r1: float, h: float, segs: int, mat: Material) -> void :
		var g: = _g(mat)
		for i in range(segs):
			var a0: = TAU * float(i) / float(segs)
			var a1: = TAU * float(i + 1) / float(segs)
			var d0: = Vector3(cos(a0), 0, sin(a0))
			var d1: = Vector3(cos(a1), 0, sin(a1))
			var b0: = c + d0 * r0
			var b1: = c + d1 * r0
			var t0: = c + Vector3(0, h, 0) + d0 * r1
			var t1: = c + Vector3(0, h, 0) + d1 * r1
			var n: = ((d0 + d1) * 0.5).normalized()
			var tan: = Vector3(- n.z, 0, n.x)
			var u0: = a0 * r0
			var u1: = a1 * r0
			_tri(g, b0, b1, t1, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, - h), n, tan, 1.0)
			_tri(g, b0, t1, t0, Vector2(u0, 0), Vector2(u1, - h), Vector2(u0, - h), n, tan, 1.0)

	func sphere(c: Vector3, r: Vector3, rings: int, segs: int, mat: Material) -> void :
		var g: = _g(mat)
		for j in range(rings):
			var t0: = PI * float(j) / float(rings)
			var t1: = PI * float(j + 1) / float(rings)
			for i in range(segs):
				var a0: = TAU * float(i) / float(segs)
				var a1: = TAU * float(i + 1) / float(segs)
				var d00: = Vector3(sin(t0) * cos(a0), cos(t0), sin(t0) * sin(a0))
				var d01: = Vector3(sin(t0) * cos(a1), cos(t0), sin(t0) * sin(a1))
				var d10: = Vector3(sin(t1) * cos(a0), cos(t1), sin(t1) * sin(a0))
				var d11: = Vector3(sin(t1) * cos(a1), cos(t1), sin(t1) * sin(a1))
				var n: = (d00 + d01 + d10 + d11).normalized()
				var tan: = Vector3(- sin((a0 + a1) * 0.5), 0, cos((a0 + a1) * 0.5))
				var p00: = c + d00 * r
				var p01: = c + d01 * r
				var p10: = c + d10 * r
				var p11: = c + d11 * r
				if j > 0:
					_tri_n(g, [p00, p01, p11], [d00, d01, d11], [Vector2(a0, t0), Vector2(a1, t0), Vector2(a1, t1)], n, tan)
				if j < rings - 1:
					_tri_n(g, [p00, p11, p10], [d00, d11, d10], [Vector2(a0, t0), Vector2(a1, t1), Vector2(a0, t1)], n, tan)

	func _entries_of(am: ArrayMesh) -> Array:
		var out: Array = []
		for si in range(am.get_surface_count()):
			out.append([am, si, am.surface_get_material(si)])
		return out

	func commit(parent: Node, node_name: String, shadows: bool = true, vis_end: float = 0.0) -> MeshInstance3D:
		if groups.is_empty():
			return null
		var am: = ArrayMesh.new()
		for mat in groups:
			var g: Dictionary = groups[mat]
			if (g["v"] as PackedVector3Array).is_empty():
				continue
			var arr: = []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = g["v"]
			arr[Mesh.ARRAY_NORMAL] = g["n"]
			arr[Mesh.ARRAY_TANGENT] = g["t"]
			arr[Mesh.ARRAY_TEX_UV] = g["uv"]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, mat)
		var merged: = TrenchesPerfLOD.merge_entries(_entries_of(am))
		if merged != null:
			am = merged
		var mi: = MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = am
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_end > 0.0:
			mi.visibility_range_end = vis_end
			mi.visibility_range_end_margin = 8.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(mi)
		groups.clear()
		return mi

# ---------------------------------------------------------------- labels
static func sign_text(parent: Node3D, text: String, pos: Vector3, max_w: float, max_h: float, color: Color, outline: Color = Color(0, 0, 0, 0.85), font_px: int = 64, vis: float = HOT_RANGE) -> Label3D:
	var l: = Label3D.new()
	l.text = text
	l.font_size = font_px
	l.outline_size = maxi(4, font_px / 8)
	l.outline_modulate = outline
	l.modulate = color
	# fit text to the board: Label3D glyphs are ~0.55 em wide on average
	var em_w: = 0.58 * float(maxi(text.length(), 1)) * float(font_px)
	var ps: = minf(max_w / em_w, max_h / (float(font_px) * 1.05))
	l.pixel_size = clampf(ps, 0.0015, 0.02)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.double_sided = false
	l.shaded = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	l.position = pos
	if vis > 0.0:
		l.visibility_range_end = vis
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(l)
	return l

# ---------------------------------------------------------------- buildings
# Builds one building whose street face points +Z in local space (front plane z = D/2).
# Returns the world-space door point (on the sidewalk in front of the door).
static func build_building(parent: Node3D, spec: Dictionary) -> Vector3:
	var W: float = float(spec.get("w", 13.0))
	var D: = 8.0
	var kind: String = String(spec.get("kind", "shop"))
	var floors: int = int(spec.get("floors", 2))
	var seed_v: int = int(spec.get("seed", 1))
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_v * 7919 + 13
	var GF: = 4.2  # ground floor height
	var FH: = 3.2  # upper floor height
	var H: = GF + FH * float(maxi(floors - 1, 0)) + 0.6
	if kind == "church":
		H = 12.0
	var node: = Node3D.new()
	node.name = "Bldg_" + String(spec.get("id", spec.get("name", "x"))).replace(" ", "_")
	node.position = spec["origin"]
	node.rotation.y = float(spec.get("rot_y", 0.0))
	parent.add_child(node)

	var wall_name: String = String(spec.get("wall", "red_brick"))
	var wall_tile: float = float(spec.get("wall_tile", 1.6))
	var wall_tint: Color = spec.get("wall_tint", Color.WHITE)
	var wall: = pbr(wall_name, wall_tile, wall_tint, wall_name.find("brick") >= 0)
	var stone: = pbr("concrete_wall_001", 1.5, Color(0.86, 0.83, 0.78))
	var metal: = flat(Color(0.12, 0.12, 0.13), 0.45, 0.6)
	var dark_glass: = glow(Color(1.0, 0.78, 0.5), 0.0, 0.0)  # placeholder registration (kept dark)
	dark_glass.albedo_color = Color(0.09, 0.11, 0.15)
	dark_glass.roughness = 0.12
	dark_glass.metallic = 0.3
	var lit_glass: = glow(Color(1.0, 0.78, 0.48), 0.0, 1.1)
	lit_glass.albedo_color = Color(0.14, 0.15, 0.19)
	lit_glass.roughness = 0.15
	var shop_glass: = glow(Color(1.0, 0.92, 0.78), 0.55, 1.35, "shop_interior", 3.0)

	# shared street-wide batches (one draw call per material for the whole row) when given
	var shared: = spec.has("batch_shell") and spec.has("batch_detail")
	var shell: Batch = spec["batch_shell"] if shared else Batch.new()
	var det: Batch = spec["batch_detail"] if shared else Batch.new()
	shell.xf = node.transform if shared else Transform3D.IDENTITY
	det.xf = node.transform if shared else Transform3D.IDENTITY
	var F: = D * 0.5

	# shell + roof parapet + cornice
	shell.box(Vector3(0, H * 0.5, 0), Vector3(W, H, D), wall)
	shell.box(Vector3(0, H + 0.02, 0), Vector3(W - 0.6, 0.04, D - 0.6), flat(Color(0.18, 0.18, 0.2), 0.9))
	det.box(Vector3(0, H - 0.2, F + 0.12), Vector3(W + 0.1, 0.45, 0.28), stone)
	det.box(Vector3(0, H - 0.55, F + 0.05), Vector3(W, 0.18, 0.14), stone)

	var door_x: = 0.0
	var sign_col: Color = spec.get("sign", Color(0.9, 0.8, 0.4))
	var awn_col: Color = spec.get("awn", Color(0.7, 0.2, 0.2))
	var title: String = String(spec.get("name", ""))
	var sub: String = String(spec.get("subtitle", ""))

	if kind == "church":
		door_x = 0.0
		# steps, big door, tall arched-look windows, bell gable with cross
		det.box(Vector3(0, 0.1, F + 0.9), Vector3(5.0, 0.2, 1.8), stone)
		det.box(Vector3(0, 0.25, F + 0.45), Vector3(4.2, 0.2, 0.9), stone)
		det.box(Vector3(0, 2.0, F + 0.12), Vector3(2.8, 4.0, 0.24), stone)
		det.box(Vector3(0, 1.8, F + 0.26), Vector3(2.2, 3.4, 0.06), pbr("dark_wooden_planks", 1.2))
		for wx in [-W * 0.32, W * 0.32]:
			det.box(Vector3(wx, 4.8, F + 0.08), Vector3(1.6, 5.0, 0.12), stone)
			det.box(Vector3(wx, 4.8, F + 0.16), Vector3(1.2, 4.6, 0.05), glow(Color(0.85, 0.55, 0.9), 0.25, 1.0))
		det.box(Vector3(0, 7.6, F + 0.1), Vector3(2.2, 2.2, 0.14), glow(Color(0.95, 0.85, 0.6), 0.2, 1.0))
		shell.box(Vector3(0, H + 1.6, F - 1.2), Vector3(3.6, 3.2, 2.0), wall)
		det.box(Vector3(0, H + 3.9, F - 0.3), Vector3(0.22, 1.6, 0.22), flat(Color(0.85, 0.75, 0.4), 0.4, 0.6))
		det.box(Vector3(0, H + 4.2, F - 0.3), Vector3(0.9, 0.2, 0.22), flat(Color(0.85, 0.75, 0.4), 0.4, 0.6))
		sign_text(node, title, Vector3(0, 10.0, F + 0.2), W - 2.0, 0.9, Color(0.98, 0.95, 0.85), Color(0.1, 0.08, 0.05, 0.9), 64, WARM_RANGE * 0.5)
		if sub != "":
			sign_text(node, sub, Vector3(0, 4.35, F + 0.26), 4.0, 0.3, Color(0.95, 0.92, 0.85), Color(0, 0, 0, 0.8), 40)
	elif kind == "mural":
		# blank painted side of a building: the mural wall itself
		det.box(Vector3(0, 0.35, F + 0.06), Vector3(W, 0.7, 0.12), stone)
	else:
		# -------- ground-floor storefront --------
		var sw: = W - 1.0
		door_x = clampf(float(spec.get("door_x", sw * 0.5 - 1.3)), - sw * 0.5 + 0.9, sw * 0.5 - 0.9)
		for px in [- W * 0.5 + 0.25, W * 0.5 - 0.25]:
			det.box(Vector3(px, GF * 0.5, F + 0.09), Vector3(0.5, GF, 0.18), stone)
		det.box(Vector3(0, GF + 0.12, F + 0.1), Vector3(W, 0.25, 0.2), stone)
		if kind == "auto":
			# two garage bays with roll-up shutters + office door
			var shutter: = pbr("painted_metal_shutter", 1.2, Color(0.85, 0.87, 0.9), false, 0.7)
			for bx in [- sw * 0.25 - 0.4, sw * 0.25 - 0.9]:
				det.box(Vector3(bx, 1.75, F + 0.04), Vector3(3.4, 3.5, 0.08), shutter)
				det.box(Vector3(bx, 3.6, F + 0.1), Vector3(3.6, 0.2, 0.2), metal)
			door_x = sw * 0.5 - 0.8
		else:
			det.box(Vector3(0, 0.32, F + 0.08), Vector3(sw, 0.64, 0.16), metal if rng.randf() < 0.5 else stone)
			det.box(Vector3(0, 1.8, F + 0.03), Vector3(sw, 2.35, 0.06), shop_glass)
			var n_m: = maxi(2, int(sw / 1.7))
			for i in range(n_m + 1):
				var mx: = - sw * 0.5 + sw * float(i) / float(n_m)
				det.box(Vector3(mx, 1.8, F + 0.09), Vector3(0.08, 2.4, 0.1), metal)
			det.box(Vector3(0, 3.02, F + 0.09), Vector3(sw, 0.1, 0.12), metal)
			det.box(Vector3(0, 0.64, F + 0.1), Vector3(sw, 0.06, 0.12), metal)
		# door (recessed look: frame proud, glass inset)
		det.box(Vector3(door_x, 1.25, F + 0.13), Vector3(1.35, 2.5, 0.1), metal)
		det.box(Vector3(door_x, 1.2, F + 0.19), Vector3(1.05, 2.25, 0.04), glow(Color(1.0, 0.85, 0.6), 0.3, 1.2))
		det.box(Vector3(door_x + 0.38, 1.1, F + 0.24), Vector3(0.05, 0.4, 0.06), flat(Color(0.8, 0.8, 0.75), 0.3, 0.9))
		# sign board (text is a Label3D on it)
		var board_mat: = flat(sign_col.darkened(0.78), 0.6)
		det.box(Vector3(0, 3.55, F + 0.14), Vector3(sw - 0.2, 0.85, 0.16), board_mat)
		det.box(Vector3(0, 3.55, F + 0.1), Vector3(sw, 1.0, 0.1), flat(sign_col.darkened(0.35), 0.5))
		var lit_sign: = kind == "bar" or bool(spec.get("neon", false))
		var sc: = sign_col.lightened(0.15)
		var lbl: = sign_text(node, title, Vector3(0, 3.55, F + 0.235), sw - 0.8, 0.62, sc, Color(0, 0, 0, 0.9), 72, 55.0)
		if lit_sign:
			lbl.outline_modulate = Color(sc.r, sc.g, sc.b, 0.35)
		# awning
		var style: String = String(spec.get("awning", "solid"))
		if style != "none" and kind != "auto":
			var striped: = style == "stripe"
			var amat: = awning_mat(awn_col, Color(0.95, 0.94, 0.9), striped)
			var depth: = 1.5
			var tilt: = deg_to_rad(20.0)
			var rot: = Basis(Vector3.RIGHT, tilt)
			var cz: = F + depth * 0.5 * cos(tilt)
			var cy: = 2.98 - depth * 0.5 * sin(tilt)
			shell.box(Vector3(0, cy, cz), Vector3(sw, 0.05, depth), amat, rot, false)
			var vz: = F + depth * cos(tilt)
			var vy: = 2.98 - depth * sin(tilt) - 0.17
			det.box(Vector3(0, vy, vz), Vector3(sw, 0.34, 0.03), amat, Basis(), false)
			if sub != "":
				sign_text(node, sub, Vector3(0, vy, vz + 0.03), sw * 0.8, 0.22, Color(0.98, 0.97, 0.93), Color(0, 0, 0, 0.75), 40, 28.0)
		elif sub != "":
			sign_text(node, sub, Vector3(0, 3.05, F + 0.16), sw * 0.6, 0.16, Color(0.95, 0.95, 0.9), Color(0, 0, 0, 0.75), 32, 28.0)
		# projecting blade sign for some shops (readable from down the street)
		if bool(spec.get("blade", false)):
			var bz: = F + 0.75
			var bx2: = - W * 0.5 + 0.9
			det.box(Vector3(bx2, 5.4, bz), Vector3(0.14, 1.7, 1.1), flat(sign_col.darkened(0.6), 0.5))
			det.box(Vector3(bx2, 6.35, F + 0.4), Vector3(0.06, 0.06, 0.8), metal)
			var short: String = String(spec.get("blade_text", title.split(" ")[0]))
			var l1: = sign_text(node, short, Vector3(bx2 + 0.08, 5.4, bz), 1.0, 0.5, sc, Color(0, 0, 0, 0.9), 56, 40.0)
			l1.rotation.y = PI * 0.5
			var l2: = sign_text(node, short, Vector3(bx2 - 0.08, 5.4, bz), 1.0, 0.5, sc, Color(0, 0, 0, 0.9), 56, 40.0)
			l2.rotation.y = - PI * 0.5

	# -------- upper floors: framed windows, some lit at night --------
	if kind != "church" and kind != "mural":
		var n_w: = maxi(2, int((W - 1.0) / 2.6))
		for fl in range(1, floors):
			var wy: = GF + FH * float(fl - 1) + 1.75
			for i in range(n_w):
				var wx: = - (W - 1.0) * 0.5 + (W - 1.0) * (float(i) + 0.5) / float(n_w)
				var gm: = lit_glass if rng.randf() < 0.45 else dark_glass
				det.box(Vector3(wx, wy, F + 0.015), Vector3(1.15, 1.7, 0.03), gm)
				det.box(Vector3(wx, wy + 0.95, F + 0.07), Vector3(1.55, 0.2, 0.14), stone)
				det.box(Vector3(wx, wy - 0.92, F + 0.1), Vector3(1.5, 0.12, 0.2), stone)
				det.box(Vector3(wx - 0.62, wy, F + 0.05), Vector3(0.1, 1.7, 0.1), metal)
				det.box(Vector3(wx + 0.62, wy, F + 0.05), Vector3(0.1, 1.7, 0.1), metal)
				det.box(Vector3(wx, wy + 0.1, F + 0.05), Vector3(1.15, 0.06, 0.08), metal)
				if rng.randf() < 0.12:
					det.box(Vector3(wx, wy - 0.62, F + 0.38), Vector3(0.75, 0.48, 0.55), flat(Color(0.78, 0.78, 0.76), 0.6, 0.2))
		# rear/side windows are skipped on purpose (never seen from the street)
	if not shared:
		shell.commit(node, "Shell", true, WARM_RANGE)
		det.commit(node, "Detail", false, WARM_RANGE * 0.75)
	else:
		shell.xf = Transform3D.IDENTITY
		det.xf = Transform3D.IDENTITY
	var door_local: = Vector3(door_x, 0, F + 1.2)
	return node.global_transform * door_local if node.is_inside_tree() else (node.position + door_local.rotated(Vector3.UP, node.rotation.y))

# ---------------------------------------------------------------- street furniture
static func build_lamp(b: Batch, pos: Vector3, toward_road: float) -> void :
	# Chicago "cobra head" style: tapered pole, curved arm, flat head
	var pole: = flat(Color(0.2, 0.21, 0.22), 0.5, 0.6)
	b.cylinder(pos, 0.13, 0.08, 7.0, 8, pole)
	b.box(pos + Vector3(0, 0.25, 0), Vector3(0.34, 0.5, 0.34), pole)
	var arm_len: = 1.9
	b.box(pos + Vector3(0, 7.05, toward_road * arm_len * 0.5), Vector3(0.09, 0.09, arm_len), pole)
	b.box(pos + Vector3(0, 6.85, toward_road * 0.35), Vector3(0.07, 0.4, 0.07), pole)
	var head_c: = pos + Vector3(0, 7.0, toward_road * (arm_len + 0.3))
	b.box(head_c, Vector3(0.42, 0.2, 0.85), flat(Color(0.32, 0.33, 0.35), 0.45, 0.5))
	b.box(head_c + Vector3(0, -0.12, 0), Vector3(0.32, 0.04, 0.6), glow(Color(1.0, 0.82, 0.55), 0.15, 3.0))

static func build_hydrant(b: Batch, pos: Vector3) -> void :
	var red: = flat(Color(0.72, 0.1, 0.08), 0.45, 0.3)
	b.cylinder(pos, 0.2, 0.2, 0.12, 10, red)
	b.cylinder(pos + Vector3(0, 0.12, 0), 0.15, 0.14, 0.55, 10, red)
	b.cylinder(pos + Vector3(0, 0.67, 0), 0.17, 0.06, 0.16, 10, red)
	b.box(pos + Vector3(0, 0.45, 0), Vector3(0.48, 0.1, 0.1), red)

static func build_trash_can(b: Batch, pos: Vector3) -> void :
	var g: = flat(Color(0.12, 0.25, 0.16), 0.55, 0.3)
	b.cylinder(pos, 0.3, 0.32, 0.95, 10, g)
	b.cylinder(pos + Vector3(0, 0.95, 0), 0.34, 0.2, 0.12, 10, flat(Color(0.1, 0.1, 0.1), 0.5, 0.4))

static func build_news_box(b: Batch, pos: Vector3, c: Color) -> void :
	var m: = flat(c, 0.5, 0.2)
	b.box(pos + Vector3(0, 0.55, 0), Vector3(0.5, 0.75, 0.45), m)
	b.box(pos + Vector3(0, 0.95, 0), Vector3(0.52, 0.06, 0.47), flat(c.darkened(0.3), 0.5))
	b.box(pos + Vector3(0, 0.08, 0), Vector3(0.08, 0.16, 0.08), flat(Color(0.2, 0.2, 0.2), 0.6))

static func build_tree(b: Batch, pos: Vector3, rng: RandomNumberGenerator) -> void :
	var bark: = flat(Color(0.3, 0.22, 0.16), 0.95)
	var grate: = flat(Color(0.08, 0.08, 0.08), 0.7, 0.5)
	b.box(pos + Vector3(0, 0.125, 0), Vector3(1.3, 0.01, 1.3), grate)
	var h: = rng.randf_range(2.6, 3.4)
	b.cylinder(pos, 0.16, 0.11, h, 7, bark)
	var leaf_cols: = [Color(0.27, 0.45, 0.18), Color(0.33, 0.52, 0.2), Color(0.23, 0.4, 0.16)]
	for i in range(5):
		var off: = Vector3(rng.randf_range(-0.9, 0.9), h + rng.randf_range(-0.3, 1.2), rng.randf_range(-0.9, 0.9))
		var s: = rng.randf_range(0.8, 1.25)
		var lm: = flat(leaf_cols[i % 3], 0.9)
		b.sphere(pos + off, Vector3(s, s * 0.85, s), 5, 8, lm)
