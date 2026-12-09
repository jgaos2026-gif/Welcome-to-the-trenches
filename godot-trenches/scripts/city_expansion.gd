class_name CityExpansion
extends RefCounted
# v1.3.1 city expansion: the blocks WEST of the West Blocks district, laid out from
# OpenStreetMap data (c) OpenStreetMap contributors, ODbL 1.0 (see CREDITS.md).
# Street order and relative spacing come from OSM way geometry for South Lawndale /
# Little Village (bbox -87.735..-87.645, 41.835..41.855, fetched 2026-12-08 from the
# OSM API; the street grid here has not changed since 2015). Same compression as the
# rest of the game: x = -20 + dLon * 82950 m * 0.317 (Kedzie = x -20),
# z = -dLat * 111000 m * 0.22 (26th St = z 0, north = -z).
# Everything repeated is a MultiMesh: roads, sidewalks, building shells, windows,
# lamps, hydrants, trash cans, power poles + lines, sign posts, parked cars, awnings.

const NS_STREETS: = [
	[-342.6, "S Lawndale Ave"], [-311.1, "S Millard Ave"], [-280.1, "S Central Park Ave"],
	[-245.6, "S Drake Ave"], [-211.4, "S Saint Louis Ave"],
]
const EW_STREETS: = [
	[-182.4, "W Cermak Rd"], [-136.0, "W 23rd St"], [-89.1, "W 24th St"], [-45.2, "W 25th St"],
	[0.0, "W 26th St"], [46.2, "W 27th St"], [90.1, "W 28th St"],
]
const X_EAST: = -192.0   # meets the West Blocks district (26th St carries on east)
const X_WEST: = -352.0
const ROAD_W: = 8.0
const WALK_W: = 3.0

static var window_mat: StandardMaterial3D = null
static var lamp_mat: StandardMaterial3D = null

# street segments for the GPS graph: [x0, z0, x1, z1, name]
static func street_segments() -> Array:
	var out: = []
	var z0: float = EW_STREETS[0][0]
	var z1: float = EW_STREETS[EW_STREETS.size() - 1][0]
	for s in NS_STREETS:
		out.append([s[0], z0, s[0], z1, s[1]])
	for s in EW_STREETS:
		out.append([X_WEST + 4.0, s[0], X_EAST if float(s[0]) != 0.0 else -180.0, s[0], s[1]])
	return out

static func set_night(night: bool) -> void:
	if window_mat != null:
		window_mat.emission_energy_multiplier = 1.6 if night else 0.0
		window_mat.albedo_color = Color(0.95, 0.8, 0.5) if night else Color(0.18, 0.22, 0.27)
	if lamp_mat != null:
		lamp_mat.emission_energy_multiplier = 3.0 if night else 0.0

class MM:
	var xf: Array = []
	var cols: Array = []
	func add(pos: Vector3, size: Vector3, col: Color = Color.WHITE, rot_y: float = 0.0) -> void:
		xf.append(Transform3D(Basis(Vector3.UP, rot_y).scaled(size), pos))
		cols.append(col)
	func commit(root: Node3D, nm: String, mesh: Mesh, mat: Material, vis_end: float = 0.0, shadows: bool = true) -> MultiMeshInstance3D:
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
			mm.set_instance_color(i, cols[i])
		var mmi: = MultiMeshInstance3D.new()
		mmi.name = nm
		mmi.multimesh = mm
		mmi.material_override = mat
		if vis_end > 0.0:
			mmi.visibility_range_end = vis_end
			mmi.visibility_range_end_margin = 20.0
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		return mmi

static func _mat(col: Color, rough: float = 0.9, tex: Texture2D = null, tri_scale: float = 0.25) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	m.roughness = rough
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(tri_scale, tri_scale, tri_scale)
	return m

static func _box_mesh() -> BoxMesh:
	var b: = BoxMesh.new()
	b.size = Vector3.ONE
	return b

static func build() -> Node3D:
	var root: = Node3D.new()
	root.name = "CityExpansion_West"
	var rng: = RandomNumberGenerator.new()
	rng.seed = 26131
	var roads: = MM.new()
	var walks: = MM.new()
	var shells: = MM.new()
	var wins: = MM.new()
	var poles: = MM.new()
	var heads: = MM.new()
	var hyd: = MM.new()
	var cans: = MM.new()
	var wires: = MM.new()
	var cars: = MM.new()
	var cabins: = MM.new()
	var awn: = MM.new()
	var signs: = MM.new()
	var zmin: float = EW_STREETS[0][0]
	var zmax: float = EW_STREETS[EW_STREETS.size() - 1][0]
	# ---- roads + sidewalks
	for s in NS_STREETS:
		var x: float = s[0]
		roads.add(Vector3(x, 0.03, (zmin + zmax) * 0.5), Vector3(ROAD_W, 0.06, zmax - zmin + ROAD_W))
		for sd in [-1.0, 1.0]:
			walks.add(Vector3(x + sd * (ROAD_W + WALK_W) * 0.5, 0.07, (zmin + zmax) * 0.5), Vector3(WALK_W, 0.14, zmax - zmin + ROAD_W + WALK_W * 2.0))
	for s in EW_STREETS:
		var z: float = s[0]
		var xe: = X_EAST + 12.0
		roads.add(Vector3((X_WEST + xe) * 0.5, 0.035, z), Vector3(xe - X_WEST, 0.06, ROAD_W))
		for sd in [-1.0, 1.0]:
			walks.add(Vector3((X_WEST + xe) * 0.5, 0.075, z + sd * (ROAD_W + WALK_W) * 0.5), Vector3(xe - X_WEST, 0.14, WALK_W))
	# 26th St continues through the West Blocks gap to the LV slab
	roads.add(Vector3(-186.0, 0.03, 0.0), Vector3(12.0, 0.06, ROAD_W))
	# ---- blocks: rows of two-flats / storefronts facing the streets
	var xs: = []
	xs.append(X_WEST)
	for s in NS_STREETS:
		xs.append(float(s[0]))
	xs.append(X_EAST)
	var zs: = []
	for s in EW_STREETS:
		zs.append(float(s[0]))
	var bricks: = [Color(0.55, 0.3, 0.22), Color(0.62, 0.42, 0.3), Color(0.7, 0.62, 0.5), Color(0.45, 0.28, 0.22), Color(0.6, 0.58, 0.55), Color(0.5, 0.36, 0.3)]
	var colliders: = []
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var bx0: float = xs[i] + ROAD_W * 0.5 + WALK_W
			var bx1: float = xs[i + 1] - ROAD_W * 0.5 - WALK_W
			var bz0: float = zs[j] + ROAD_W * 0.5 + WALK_W
			var bz1: float = zs[j + 1] - ROAD_W * 0.5 - WALK_W
			if bx1 - bx0 < 8.0 or bz1 - bz0 < 8.0:
				continue
			# buildings line the E-W street fronts (north and south faces of the block)
			for face in [-1.0, 1.0]:
				var fz: float = bz0 if face < 0.0 else bz1
				var x: = bx0 + 0.5
				while x < bx1 - 5.0:
					var w: = rng.randf_range(6.5, 9.5)
					w = minf(w, bx1 - x - 0.5)
					var h: = rng.randf_range(6.5, 11.0)
					var depth: = minf(rng.randf_range(9.0, 13.0), (bz1 - bz0) * 0.5 - 0.5)
					var cz: float = fz - face * depth * 0.5
					var col: Color = bricks[rng.randi() % bricks.size()]
					shells.add(Vector3(x + w * 0.5, h * 0.5, cz), Vector3(w - 0.3, h, depth), col)
					colliders.append([Vector3(x + w * 0.5, h * 0.5, cz), Vector3(w - 0.3, h, depth)])
					# 2 rows x 2 windows on the street face
					for fl in [1, 2]:
						var wy: = 1.1 + 3.0 * float(fl) - 0.6
						if wy > h - 1.0:
							continue
						for k in [0.28, 0.72]:
							var lit: = 1.0 if rng.randf() < 0.55 else 0.25
							wins.add(Vector3(x + w * float(k), wy, fz + face * 0.03), Vector3(1.2, 1.5, 0.06), Color(lit, lit, lit))
					# corner store awning on some street-front buildings
					if rng.randf() < 0.25:
						awn.add(Vector3(x + w * 0.5, 2.9, fz + face * 0.7), Vector3(w * 0.8, 0.12, 1.4), Color.from_hsv(rng.randf(), 0.6, 0.7))
					x += w
	# ---- street furniture along every sidewalk
	for s in EW_STREETS:
		var z: float = s[0]
		var x2: = X_WEST + 10.0
		var n: = 0
		while x2 < X_EAST:
			for sd in [-1.0, 1.0]:
				var wz: float = z + sd * (ROAD_W * 0.5 + 0.6)
				if n % 2 == 0:
					poles.add(Vector3(x2, 3.0, wz), Vector3(0.16, 6.0, 0.16), Color(0.25, 0.27, 0.3))
					heads.add(Vector3(x2, 6.0, wz - sd * 0.6), Vector3(0.5, 0.18, 0.9), Color.WHITE)
				if n % 3 == 1:
					hyd.add(Vector3(x2 + 2.0, 0.45, wz), Vector3(0.32, 0.75, 0.32), Color(0.85, 0.75, 0.15))
				if n % 4 == 2:
					cans.add(Vector3(x2 - 2.0, 0.55, wz), Vector3(0.6, 1.0, 0.6), Color(0.15, 0.3, 0.18))
				if n % 2 == 1 and rng.randf() < 0.6:
					var pc: = [Color(0.12, 0.12, 0.13), Color(0.75, 0.75, 0.77), Color(0.45, 0.07, 0.08), Color(0.1, 0.17, 0.32), Color(0.9, 0.9, 0.88), Color(0.35, 0.36, 0.38)][rng.randi() % 6] as Color
					var cz2: float = z + sd * (ROAD_W * 0.5 - 1.1)
					cars.add(Vector3(x2, 0.6, cz2), Vector3(4.2, 0.75, 1.8), pc)
					cabins.add(Vector3(x2 - 0.2, 1.25, cz2), Vector3(2.3, 0.6, 1.6), pc.darkened(0.3))
			# alley power poles + wires (north side only, 1 per 2 slots)
			if n % 2 == 0:
				var pz: = z - ROAD_W * 0.5 - WALK_W - 0.3
				poles.add(Vector3(x2, 4.5, pz), Vector3(0.22, 9.0, 0.22), Color(0.32, 0.24, 0.16))
				wires.add(Vector3(x2 + 10.0, 8.6, pz), Vector3(20.0, 0.03, 0.03), Color(0.05, 0.05, 0.05))
				wires.add(Vector3(x2 + 10.0, 8.2, pz), Vector3(20.0, 0.03, 0.03), Color(0.05, 0.05, 0.05))
			x2 += 10.0
			n += 1
	# corner sign posts at every intersection
	for a in NS_STREETS:
		for b in EW_STREETS:
			signs.add(Vector3(float(a[0]) + 4.6, 1.4, float(b[0]) + 4.6), Vector3(0.08, 2.8, 0.08), Color(0.3, 0.32, 0.35))
			signs.add(Vector3(float(a[0]) + 4.6, 2.75, float(b[0]) + 4.6), Vector3(1.4, 0.22, 0.04), Color(0.1, 0.45, 0.2))
	# ---- commit (one draw call each)
	var box: = _box_mesh()
	var asphalt: = _mat(Color(0.38, 0.38, 0.4), 0.85, Textures.asphalt(), 0.12)
	var concrete: = _mat(Color(0.75, 0.74, 0.72), 0.9, Textures.concrete(), 0.3)
	var brick: = _mat(Color(1, 1, 1), 0.92, Textures.brick2(), 0.25)
	window_mat = StandardMaterial3D.new()
	window_mat.albedo_color = Color(0.18, 0.22, 0.27)
	window_mat.roughness = 0.15
	window_mat.metallic = 0.5
	window_mat.vertex_color_use_as_albedo = false
	window_mat.emission_enabled = true
	window_mat.emission = Color(1.0, 0.78, 0.45)
	window_mat.emission_energy_multiplier = 0.0
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.9, 0.88, 0.8)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.85, 0.6)
	lamp_mat.emission_energy_multiplier = 0.0
	var plain: = _mat(Color(1, 1, 1), 0.7)
	var paint: = _mat(Color(1, 1, 1), 0.35)
	paint.metallic = 0.4
	roads.commit(root, "Roads", box, asphalt, 0.0, false)
	walks.commit(root, "Sidewalks", box, concrete, 0.0, false)
	shells.commit(root, "Buildings", box, brick, 0.0, true)
	wins.commit(root, "Windows", box, window_mat, 220.0, false)
	poles.commit(root, "Poles", box, plain, 180.0, true)
	heads.commit(root, "LampHeads", box, lamp_mat, 180.0, false)
	hyd.commit(root, "Hydrants", box, plain, 90.0, false)
	cans.commit(root, "TrashCans", box, plain, 90.0, false)
	wires.commit(root, "PowerLines", box, plain, 140.0, false)
	cars.commit(root, "ParkedCars", box, paint, 160.0, true)
	cabins.commit(root, "ParkedCarCabins", box, paint, 160.0, false)
	awn.commit(root, "Awnings", box, plain, 160.0, false)
	signs.commit(root, "StreetSigns", box, plain, 120.0, false)
	# building collision: one static body, many shapes (no draw calls)
	var body: = StaticBody3D.new()
	body.name = "BuildingCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	for c in colliders:
		var cs: = CollisionShape3D.new()
		var bs: = BoxShape3D.new()
		bs.size = c[1]
		cs.shape = bs
		cs.position = c[0]
		body.add_child(cs)
	root.add_child(body)
	# parked cars collide too
	for i in cars.xf.size():
		var cs2: = CollisionShape3D.new()
		var bs2: = BoxShape3D.new()
		bs2.size = Vector3(4.2, 1.4, 1.8)
		cs2.shape = bs2
		cs2.position = (cars.xf[i] as Transform3D).origin + Vector3(0, 0.1, 0)
		body.add_child(cs2)
	# street-name labels at 26th St crossings only (Label3D = 1 draw call each)
	for a in NS_STREETS:
		var l: = Label3D.new()
		l.text = "%s\nW 26th St" % String(a[1])
		l.font_size = 40
		l.pixel_size = 0.006
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(float(a[0]) + 4.6, 3.3, 4.6)
		l.visibility_range_end = 60.0
		root.add_child(l)
	root.set_meta("building_count", colliders.size())
	root.set_meta("multimesh_count", 13)
	return root
