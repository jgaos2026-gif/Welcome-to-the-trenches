class_name TrenchesExpandedWorldBuilder
extends RefCounted

















static var _mats: Dictionary = {}
static var last_interactables: Array = []
static var district_interactables: Dictionary = {}



static func _interactable(iid: String, kind: String, pos: Vector3, radius: float, label: String, data: Dictionary = {}) -> void :
	last_interactables.append({"id": iid, "kind": kind, "pos": pos, "radius": radius, "label": label, "data": data})

static func district_defs() -> Array:
	return [
		{"id": "north_avenue", "center": Vector3(0, 0, -45), "name": "North Avenue"}, 
		{"id": "south_avenue", "center": Vector3(0, 0, 45), "name": "South Avenue"}, 
		{"id": "east_industrial", "center": Vector3(140, 0, 0), "name": "East Industrial"}, 
		{"id": "west_blocks", "center": Vector3(-140, 0, 0), "name": "West Blocks"}, 
		{"id": "waterfront", "center": Vector3(0, 0, 108), "name": "South Canal Waterfront"}, 
		{"id": "highway", "center": Vector3(0, 0, -130), "name": "The Highway", "radius": 200.0}, 
		{"id": "airport", "center": Vector3(0, 0, -175), "name": "Midway Airport", "radius": 200.0}, 



		{"id": "downtown", "center": Vector3(140, 0, -90), "name": "Downtown — The Loop", "radius": 150.0}, 
		{"id": "lakefront", "center": Vector3(230, 0, 30), "name": "Lakefront — Lake Michigan", "radius": 180.0}, 
		{"id": "lake_shore_drive", "center": Vector3(270, 0, -30), "name": "Lake Shore Drive", "radius": 180.0}, 
	]

static func build_district(district_id: String) -> Node3D:
	last_interactables.clear()
	var root: = Node3D.new()
	root.name = "District_" + district_id
	match district_id:
		"north_avenue":
			_build_avenue(root, -45.0, true)
		"south_avenue":
			_build_avenue(root, 45.0, false)
		"east_industrial":
			_build_industrial(root)
		"west_blocks":
			_build_west_blocks(root)
		"waterfront":
			_build_waterfront(root)
		"highway":
			_build_highway(root)
		"airport":
			_build_airport(root)
		"downtown":
			_build_downtown(root)
		"lakefront":
			_build_lakefront(root)
		"lake_shore_drive":
			_build_lake_shore_drive(root)
	district_interactables[district_id] = last_interactables.duplicate()
	return root


static func _mat(color: Color) -> StandardMaterial3D:
	var key: = str(color)
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	_mats[key] = m
	return m

static func _mat_tex(tex: Texture2D, uv_scale: Vector3, roughness: float = 0.9, rough_tex: Texture2D = null, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = uv_scale
	m.roughness = roughness
	m.albedo_color = tint
	if rough_tex != null:
		m.roughness_texture = rough_tex
	return m

static func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material, collide: bool = false) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body: = StaticBody3D.new()
		body.position = pos
		var shape: = CollisionShape3D.new()
		var bs: = BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		parent.add_child(body)
	return mi

static func _label(parent: Node, text: String, pos: Vector3, size_px: int = 56, color: Color = Color(1, 1, 1)) -> Label3D:
	var l: = Label3D.new()
	l.text = text
	l.font_size = size_px
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = color
	l.position = pos
	parent.add_child(l)
	return l

static var _road_layer: = 0

static func _road(parent: Node, pos: Vector3, size: Vector3) -> void :
	# v1.2: overlapping roads used to share the same top height (z-fighting shimmer at
	# every junction). Each road now sits 2 cm higher than the previous one in its district.
	_road_layer = (_road_layer + 1) % 4
	pos.y += 0.02 * float(_road_layer)

	var m: = Textures.wet_asphalt_mat(Vector3(size.x * 0.5, size.z * 0.5, 1))
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = Vector3(size.x, 0.08, size.z)
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)

static func _sidewalk(parent: Node, pos: Vector3, size: Vector3) -> void :
	_box(parent, pos, Vector3(size.x, 0.12, size.z), 
		_mat_tex(Textures.concrete(), Vector3(size.x * 0.25, size.z * 0.25, 1), 0.9, Textures.rough_map("concrete_pavement")))

static func _lamp_post(parent: Node, pos: Vector3) -> void :

	var pole: = MeshInstance3D.new()
	var cyl: = CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 5.0
	pole.mesh = cyl
	pole.material_override = _mat(Color(0.2, 0.2, 0.22))
	pole.position = pos + Vector3(0, 2.5, 0)
	parent.add_child(pole)
	var head_mat: = StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.78, 0.45)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.78, 0.45)
	head_mat.emission_energy_multiplier = 1.5
	var head: = MeshInstance3D.new()
	var hb: = BoxMesh.new()
	hb.size = Vector3(0.5, 0.25, 0.9)
	head.mesh = hb
	head.material_override = head_mat
	head.position = pos + Vector3(0, 5.1, 0)
	parent.add_child(head)

static func _tree(parent: Node, pos: Vector3) -> void :
	var trunk: = MeshInstance3D.new()
	var cyl: = CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.18
	cyl.height = 1.8
	trunk.mesh = cyl
	trunk.material_override = _mat(Color(0.35, 0.25, 0.15))
	trunk.position = pos + Vector3(0, 0.9, 0)
	parent.add_child(trunk)
	var top: = MeshInstance3D.new()
	var sph: = SphereMesh.new()
	sph.radius = 1.3
	sph.height = 2.6
	top.mesh = sph
	top.material_override = _mat(_canopy_color())
	top.position = pos + Vector3(0, 2.6, 0)
	parent.add_child(top)

static func _canopy_color() -> Color:



	match Game.game_season():
		"fall":
			return Color(0.55, 0.3, 0.1)
		"winter":
			return Color(0.15, 0.35, 0.15)
		_:
			return Color(0.15, 0.35, 0.15)

static func _bush(parent: Node, pos: Vector3) -> void :

	var b: = MeshInstance3D.new()
	var sph: = SphereMesh.new()
	sph.radius = 0.6
	sph.height = 1.2
	b.mesh = sph
	b.material_override = _mat(Color(0.12, 0.3, 0.12))
	b.position = pos + Vector3(0, 0.5, 0)
	parent.add_child(b)

static func _grass_patch(parent: Node, pos: Vector3) -> void :

	var g: = MeshInstance3D.new()
	var qm: = QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	g.mesh = qm
	g.material_override = _mat(Color(0.18, 0.35, 0.14))
	g.rotation_degrees = Vector3(-90, 0, randf_range(0, 90))
	g.position = pos + Vector3(0, 0.05, 0)
	parent.add_child(g)

static func _payphone(parent: Node, pos: Vector3, district: String) -> void :


	var booth: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = Vector3(0.8, 2.2, 0.6)
	booth.mesh = bm
	booth.material_override = _mat(Color(0.2, 0.35, 0.55))
	booth.position = pos + Vector3(0, 1.1, 0)
	parent.add_child(booth)
	var handset: = MeshInstance3D.new()
	var hm: = BoxMesh.new()
	hm.size = Vector3(0.15, 0.4, 0.15)
	handset.mesh = hm
	handset.material_override = _mat(Color(0.1, 0.1, 0.1))
	handset.position = pos + Vector3(0.3, 1.5, 0.35)
	parent.add_child(handset)
	_interactable("payphone_" + district, "payphone", pos, 2.5, "Use the payphone", {"district": district})

static func _mural_wall(parent: Node, pos: Vector3, rot_y: float, district: String) -> void :




	var wall: = MeshInstance3D.new()
	var wm: = BoxMesh.new()
	wm.size = Vector3(8, 4, 0.3)
	wall.mesh = wm
	wall.material_override = _mat_tex(Textures.brick(Color(0.45, 0.35, 0.3)), Vector3(2, 1, 1), 0.9, Textures.rough_map("brick_wall_001"), Color(0.45, 0.35, 0.3))
	wall.position = pos
	wall.rotation.y = rot_y
	parent.add_child(wall)


	var tag: = MeshInstance3D.new()
	var qm: = QuadMesh.new()
	qm.size = Vector2(5, 2.5)
	tag.mesh = qm
	var tm: = StandardMaterial3D.new()
	tm.albedo_color = Color(0.95, 0.35, 0.65, 0.85)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.emission_enabled = true
	tm.emission = Color(0.95, 0.35, 0.65)
	tm.emission_energy_multiplier = 0.6
	tag.material_override = tm
	tag.position = pos + Vector3(0, 0, 0.2).rotated(Vector3.UP, rot_y)
	tag.rotation.y = rot_y
	tag.add_to_group("mural_tag_" + district)
	tag.visible = false
	parent.add_child(tag)
	_label(parent, "MURAL WALL — paint your tag", pos + Vector3(0, 2.6, 0), 48, Color(0.95, 0.85, 0.4))
	_interactable("mural_" + district, "mural", pos, 3.0, "Paint your tag ($5)", {"district": district})

static func _storefront(parent: Node, pos: Vector3, rot_y: float, shop_name: String, wall: Color, sign: Color, awn: Color, business_id: String = "") -> void :



	var front: = Node3D.new()
	front.position = pos
	front.rotation.y = rot_y
	parent.add_child(front)
	_box(front, Vector3(0, 2.5, 0), Vector3(10, 5, 0.6), 
		_mat_tex(Textures.brick(wall), Vector3(2.5, 1.2, 1), 0.9, Textures.rough_map("brick_wall_001"), wall), true)
	_box(front, Vector3(0, 4.4, 0.45), Vector3(7.5, 0.8, 0.2), _mat(sign))
	_box(front, Vector3(0, 3.1, 0.9), Vector3(9, 0.2, 1.4), _mat(awn))
	var win: = StandardMaterial3D.new()
	win.albedo_color = Color(0.1, 0.12, 0.18)
	win.roughness = 0.25
	_box(front, Vector3(-2.2, 1.8, 0.35), Vector3(4.2, 2.2, 0.12), win)
	_box(front, Vector3(2.6, 1.35, 0.35), Vector3(1.6, 2.7, 0.15), _mat(Color(0.25, 0.2, 0.15)))
	_label(front, shop_name, Vector3(0, 4.4, 0.6), 64, Color(1, 1, 1))
	if business_id != "":


		var door_local: = Vector3(2.6, 0, 0.9)
		var door_global: = pos + door_local.rotated(Vector3.UP, rot_y)
		_interactable("enter_" + business_id, "enter_business", door_global, 3.0, "Enter " + shop_name, {"business": business_id})

static func _parked_car(parent: Node, pos: Vector3, rot_y: float, paint: Color) -> void :
	# v1.2: real car model (Kenney Car Kit, CC0). Districts used rot 0 / PI (car across z);
	# models face along -Z like v1.1 so the orientation is kept.
	var keys: = ["sedan", "suv", "van", "hatchback-sports", "sedan-sports", "truck"]
	var model_name: String = keys[abs(int(pos.x * 7.0 + pos.z * 13.0)) % keys.size()]
	var car: = TrenchesCarModels.instance(model_name, paint, true)
	if car != null:
		car.position = pos
		car.rotation.y = rot_y
		parent.add_child(car)
	var sbody: = StaticBody3D.new()
	sbody.position = pos + Vector3(0, 0.75, 0)
	sbody.rotation.y = rot_y
	var shape: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = Vector3(1.9, 1.5, 4.5)
	shape.shape = bs
	sbody.add_child(shape)
	parent.add_child(sbody)

static func _build_avenue(root: Node3D, z: float, north: bool) -> void :


	_road(root, Vector3(0, 0, z), Vector3(180, 0, 9))
	_sidewalk(root, Vector3(0, 0.06, z - 6.5), Vector3(180, 0, 4))
	_sidewalk(root, Vector3(0, 0.06, z + 6.5), Vector3(180, 0, 4))

	var zc: = (z - 22.5) if north else (z + 22.5)
	var zlen: = 22.5
	for cx in [-60.0, 0.0, 60.0]:
		_road(root, Vector3(cx, 0, zc), Vector3(7, 0, zlen))


	var names: Array = []
	if north:
		names = [
			["DONUTS", Color(0.55, 0.3, 0.2), Color(0.95, 0.75, 0.3), Color(0.85, 0.35, 0.25), "donuts_n"], 
			["CHECK CASHING", Color(0.3, 0.35, 0.45), Color(0.85, 0.85, 0.3), Color(0.25, 0.25, 0.25), "checkcash_n"], 
			["FLOWERS", Color(0.45, 0.3, 0.35), Color(0.85, 0.45, 0.65), Color(0.35, 0.55, 0.3), "flowers_n"], 
			["CELL PHONES", Color(0.25, 0.25, 0.3), Color(0.4, 0.7, 0.95), Color(0.2, 0.2, 0.2), "phones_n"], 
		]
	else:
		names = [
			["DONUTS", Color(0.55, 0.3, 0.2), Color(0.95, 0.75, 0.3), Color(0.85, 0.35, 0.25), "donuts_s"], 
			["CHECK CASHING", Color(0.3, 0.35, 0.45), Color(0.85, 0.85, 0.3), Color(0.25, 0.25, 0.25), "checkcash_s"], 
			["FLOWERS", Color(0.45, 0.3, 0.35), Color(0.85, 0.45, 0.65), Color(0.35, 0.55, 0.3), "flowers_s"], 
			["CELL PHONES", Color(0.25, 0.25, 0.3), Color(0.4, 0.7, 0.95), Color(0.2, 0.2, 0.2), "phones_s"], 
		]
	var i: = 0
	for sx in [-75.0, -35.0, 35.0, 75.0]:
		var n: Array = names[i % names.size()]

		var fz: = z - 9.5 if north else z + 9.5
		var ry: = 0.0 if north else PI
		_storefront(root, Vector3(sx, 0, fz), ry, String(n[0]), n[1] as Color, n[2] as Color, n[3] as Color, String(n[4]))
		i += 1

	var oz: = z + 9.5 if north else z - 9.5
	var ory: = PI if north else 0.0

	_payphone(root, Vector3(-80, 0, z - 5.2), "north_avenue" if north else "south_avenue")
	if north:
		_storefront(root, Vector3(-50, 0, oz), ory, "SAFE HOUSE", Color(0.4, 0.5, 0.4), Color(0.7, 0.85, 0.7), Color(0.3, 0.4, 0.3), "safehouse_north")
	else:
		_storefront(root, Vector3(-50, 0, oz), ory, "FRESH FIT", Color(0.45, 0.3, 0.45), Color(0.9, 0.6, 0.85), Color(0.4, 0.2, 0.45), "clothing")
		_storefront(root, Vector3(50, 0, oz), ory, "CPD 10TH DISTRICT", Color(0.25, 0.3, 0.5), Color(0.2, 0.3, 0.7), Color(0.1, 0.15, 0.45), "police_station")

		_storefront(root, Vector3(0, 0, oz), ory, "GARAGE — HOME", Color(0.45, 0.45, 0.48), Color(0.6, 0.6, 0.65), Color(0.35, 0.35, 0.38), "garage_home")
	for lx in [-80.0, -40.0, 0.0, 40.0, 80.0]:
		_lamp_post(root, Vector3(lx, 0, z - 5.2))
		_lamp_post(root, Vector3(lx + 20.0, 0, z + 5.2))
	_parked_car(root, Vector3(-20, 0, z - 2.6), PI * 0.5, Color(0.55, 0.15, 0.15))
	_parked_car(root, Vector3(45, 0, z + 2.6), - PI * 0.5, Color(0.2, 0.25, 0.35))
	_tree(root, Vector3(-52, 0, z + 6.5))
	_tree(root, Vector3(12, 0, z - 6.5))
	_tree(root, Vector3(68, 0, z + 6.5))

	_bush(root, Vector3(-30, 0, z + 6.5))
	_bush(root, Vector3(30, 0, z - 6.5))
	_bush(root, Vector3(55, 0, z + 6.5))
	_bush(root, Vector3(-70, 0, z - 6.5))
	_grass_patch(root, Vector3(-45, 0, z + 6.5))
	_grass_patch(root, Vector3(20, 0, z - 6.5))


	var wreath: = MeshInstance3D.new()
	var tm: = TorusMesh.new()
	tm.inner_radius = 0.4
	tm.outer_radius = 0.7
	wreath.mesh = tm
	wreath.material_override = _mat(Color(0.1, 0.35, 0.12))
	wreath.position = Vector3(0, 3.5, z - 9.0 if north else z + 9.0)
	wreath.add_to_group("christmas_decor")
	root.add_child(wreath)

static func _build_industrial(root: Node3D) -> void :

	_road(root, Vector3(140, 0, 0), Vector3(80, 0, 9))
	_sidewalk(root, Vector3(140, 0.06, -6.5), Vector3(80, 0, 4))
	_box(root, Vector3(120, 4, -25), Vector3(24, 8, 16), 
		_mat_tex(Textures.concrete_wall(), Vector3(6, 2, 1), 0.9, Textures.rough_map("concrete_wall_001"), Color(0.65, 0.65, 0.66)), true)
	_box(root, Vector3(120, 2.2, -16.6), Vector3(8, 4.4, 0.3), _mat(Color(0.35, 0.38, 0.42)))
	_box(root, Vector3(155, 3.5, 25), Vector3(28, 7, 18), 
		_mat_tex(Textures.brick(Color(0.45, 0.3, 0.22)), Vector3(7, 1.8, 1), 0.9, Textures.rough_map("brick_wall_001"), Color(0.45, 0.3, 0.22)), true)
	_box(root, Vector3(155, 2.0, 15.6), Vector3(10, 4, 0.3), _mat(Color(0.3, 0.32, 0.36)))
	_label(root, "WAREHOUSE 7", Vector3(120, 8.6, -16.6), 72, Color(0.95, 0.85, 0.4))
	_label(root, "MIDWAY FREIGHT", Vector3(155, 7.6, 15.6), 72, Color(0.9, 0.9, 0.9))
	var cont_colors: Array = [Color(0.75, 0.25, 0.15), Color(0.2, 0.45, 0.65), Color(0.25, 0.55, 0.3)]
	var ci: = 0
	for cx in [112.0, 124.0, 136.0]:
		for cz in [38.0, 46.0]:
			_box(root, Vector3(cx, 1.3, cz), Vector3(10, 2.6, 2.6), _mat(cont_colors[ci % 3] as Color), true)
			ci += 1

	for fx in range(100, 181, 8):
		_box(root, Vector3(float(fx), 1.0, 58), Vector3(0.15, 2.0, 0.15), _mat(Color(0.45, 0.48, 0.5)))
	_box(root, Vector3(140, 1.9, 58), Vector3(80, 0.12, 0.12), _mat(Color(0.45, 0.48, 0.5)))
	_lamp_post(root, Vector3(115, 0, -5.2))
	_lamp_post(root, Vector3(165, 0, 5.2))
	_parked_car(root, Vector3(140, 0, -2.6), PI * 0.5, Color(0.35, 0.35, 0.38))

	_interactable("enter_warehouse7", "enter_business", Vector3(120, 0, -16.4), 3.0, "Enter Warehouse 7", {"business": "warehouse7"})
	_interactable("enter_midway_freight", "enter_business", Vector3(155, 0, 15.4), 3.0, "Enter Midway Freight", {"business": "midway_freight"})

	_storefront(root, Vector3(112, 0, -9.5), 0.0, "IRON & LEAD", Color(0.4, 0.3, 0.28), Color(0.8, 0.25, 0.15), Color(0.15, 0.15, 0.15), "gunshop")
	_storefront(root, Vector3(168, 0, -9.5), 0.0, "LOWRIDER CUSTOMS", Color(0.3, 0.4, 0.28), Color(0.95, 0.75, 0.3), Color(0.2, 0.55, 0.25), "carshop")
	_storefront(root, Vector3(112, 0, 9.5), PI, "GARAGE — EAST", Color(0.45, 0.45, 0.48), Color(0.6, 0.6, 0.65), Color(0.35, 0.35, 0.38), "garage_east")

	_box(root, Vector3(168, 2.0, 30), Vector3(14, 4, 10), _mat_tex(Textures.concrete_wall(), Vector3(3.5, 1, 1), 0.9, Textures.rough_map("concrete_wall_001"), Color(0.45, 0.45, 0.46)), true)
	_label(root, "CHOP SHOP", Vector3(168, 4.6, 24.8), 72, Color(0.95, 0.6, 0.2))
	_interactable("chop", "chop", Vector3(168, 0, 24.0), 8.0, "Chop the stolen car", {})
	_payphone(root, Vector3(140, 0, 10), "east_industrial")

static func _build_west_blocks(root: Node3D) -> void :

	_road(root, Vector3(-140, 0, 0), Vector3(80, 0, 9))
	_sidewalk(root, Vector3(-140, 0.06, -6.5), Vector3(80, 0, 4))
	_sidewalk(root, Vector3(-140, 0.06, 6.5), Vector3(80, 0, 4))
	var block_colors: Array = [Color(0.55, 0.4, 0.3), Color(0.45, 0.38, 0.32), Color(0.5, 0.45, 0.38)]
	var bi: = 0
	for bx in [-165.0, -140.0, -115.0]:
		var h: = 14.0 + float(bi % 2) * 4.0
		_box(root, Vector3(bx, h * 0.5, -22), Vector3(18, h, 12), 
			_mat_tex(Textures.painted_brick(), Vector3(4.5, h * 0.25, 1), 0.9, Textures.rough_map("painted_brick"), block_colors[bi % 3] as Color), true)

		for wy in range(2, int(h), 3):
			for wx in range(-7, 8, 4):
				_box(root, Vector3(bx + float(wx), float(wy), -15.8), Vector3(2.0, 1.6, 0.1), _mat(Color(0.12, 0.14, 0.2)))
		bi += 1


	_box(root, Vector3(-140, 0.05, 30), Vector3(60, 0.1, 24), _mat(Color(0.16, 0.32, 0.14)))
	for tx in [-165.0, -150.0, -135.0, -120.0]:
		_tree(root, Vector3(tx, 0, 22))
		_tree(root, Vector3(tx + 6.0, 0, 38))
	_box(root, Vector3(-150, 0.35, 30), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
	_box(root, Vector3(-130, 0.35, 30), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
	_interactable("bench_west_1", "park_bench", Vector3(-150, 0, 30), 2.5, "Sit on the bench", {})
	_interactable("bench_west_2", "park_bench", Vector3(-130, 0, 30), 2.5, "Sit on the bench", {})

	_tree(root, Vector3(-158, 0, 38))
	_tree(root, Vector3(-142, 0, 22))
	_tree(root, Vector3(-125, 0, 38))
	_tree(root, Vector3(-112, 0, 22))
	_bush(root, Vector3(-160, 0, 25))
	_bush(root, Vector3(-148, 0, 38))
	_bush(root, Vector3(-138, 0, 25))
	_bush(root, Vector3(-128, 0, 38))
	_bush(root, Vector3(-118, 0, 25))
	_bush(root, Vector3(-155, 0, 35))
	_grass_patch(root, Vector3(-150, 0, 25))
	_grass_patch(root, Vector3(-135, 0, 35))
	_grass_patch(root, Vector3(-120, 0, 28))


	_interactable("stash_west_park", "collectible", Vector3(-140, 0, 35), 2.0, "Pick up the stash", {"id": "stash_west_park", "value": 50.0})
	var xmas: = Node3D.new()
	xmas.position = Vector3(-140, 0, 30)
	xmas.add_to_group("christmas_decor")
	var cone: = MeshInstance3D.new()
	var cm: = CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 1.5
	cm.height = 3.5
	cone.mesh = cm
	cone.material_override = _mat(Color(0.08, 0.35, 0.12))
	cone.position = Vector3(0, 1.75, 0)
	xmas.add_child(cone)
	var star: = MeshInstance3D.new()
	var sm: = SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	star.mesh = sm
	var star_mat: = StandardMaterial3D.new()
	star_mat.albedo_color = Color(1.0, 0.85, 0.2)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 0.85, 0.2)
	star_mat.emission_energy_multiplier = 2.0
	star.material_override = star_mat
	star.position = Vector3(0, 3.7, 0)
	xmas.add_child(star)
	root.add_child(xmas)
	_lamp_post(root, Vector3(-160, 0, -5.2))
	_lamp_post(root, Vector3(-120, 0, 5.2))
	_parked_car(root, Vector3(-140, 0, -2.6), PI * 0.5, Color(0.15, 0.35, 0.2))

	_storefront(root, Vector3(-165, 0, 9.5), PI, "SAFE HOUSE", Color(0.4, 0.5, 0.4), Color(0.7, 0.85, 0.7), Color(0.3, 0.4, 0.3), "safehouse_west")
	_payphone(root, Vector3(-140, 0, -10), "west_blocks")

static func _build_waterfront(root: Node3D) -> void :


	_sidewalk(root, Vector3(0, 0.15, 87), Vector3(200, 0, 14))
	_label(root, "SOUTH CANAL — No swimming", Vector3(0, 3.2, 92), 64, Color(0.9, 0.85, 0.7))

	for rx in range(-95, 96, 5):
		_box(root, Vector3(float(rx), 0.7, 94), Vector3(0.12, 1.4, 0.12), _mat(Color(0.25, 0.28, 0.32)))
	_box(root, Vector3(0, 1.35, 94), Vector3(190, 0.1, 0.1), _mat(Color(0.25, 0.28, 0.32)))

	var rail_body: = StaticBody3D.new()
	rail_body.position = Vector3(0, 0.7, 94)
	var rail_shape: = CollisionShape3D.new()
	var rail_box: = BoxShape3D.new()
	rail_box.size = Vector3(190, 1.4, 0.3)
	rail_shape.shape = rail_box
	rail_body.add_child(rail_shape)
	root.add_child(rail_body)

	_box(root, Vector3(0, -0.6, 112), Vector3(200, 0.4, 36), _mat(Color(0.03, 0.05, 0.07)))
	var water: = TrenchesWaterSystem.new()
	water.water_size = Vector2(200, 34)
	water.position = Vector3(0, -0.2, 112)
	root.add_child(water)

	for bx in [-60.0, -20.0, 20.0, 60.0]:
		_box(root, Vector3(bx, 0.45, 86), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
		_interactable("bench_canal_%d" % int(bx), "park_bench", Vector3(bx, 0, 86), 2.5, "Sit on the bench", {})
		_lamp_post(root, Vector3(bx + 4.0, 0, 88))

	_storefront(root, Vector3(-85, 0, 82), 0.0, "SAFE HOUSE", Color(0.4, 0.5, 0.4), Color(0.7, 0.85, 0.7), Color(0.3, 0.4, 0.3), "safehouse_canal")
	_payphone(root, Vector3(0, 0, 86), "waterfront")

	_mural_wall(root, Vector3(-40, 0, 88), 0.0, "waterfront")



	_interactable("stash_bootstrap", "collectible", Vector3(-60, 0, 86), 2.0, "Pick up the canal stash", {"id": "stash_bootstrap", "value": 75.0, "bootstrap": true})

static func _build_highway(root: Node3D) -> void :




	_road(root, Vector3(0, 0, -130), Vector3(360, 0, 10))

	_box(root, Vector3(0, 0.06, -130), Vector3(360, 0.02, 0.3), _mat(Color(0.85, 0.75, 0.3)))
	for rx in range(-170, 171, 10):
		_box(root, Vector3(float(rx), 0.06, -130), Vector3(3.0, 0.02, 0.15), _mat(Color(0.9, 0.9, 0.9)))

	for rx in [-60.0, 60.0]:
		_road(root, Vector3(rx, 0, -87.5), Vector3(7, 0, 85))
		_label(root, "RAMP", Vector3(rx, 2.6, -100), 56, Color(0.95, 0.85, 0.4))

	for sx in [-120.0, 0.0, 120.0]:
		_box(root, Vector3(sx, 3.5, -124.5), Vector3(0.3, 7.0, 0.3), _mat(Color(0.3, 0.3, 0.32)))
		_box(root, Vector3(sx, 6.8, -124.5), Vector3(12, 2.2, 0.3), _mat(Color(0.1, 0.25, 0.45)))
		_label(root, "I-55  •  CHICAGO", Vector3(sx, 6.8, -124.2), 48, Color(0.95, 0.95, 0.95))
	for lx in [-150.0, -90.0, -30.0, 30.0, 90.0, 150.0]:
		_lamp_post(root, Vector3(lx, 0, -135.5))
		_lamp_post(root, Vector3(lx + 5.0, 0, -124.5))


	var ramp: = MeshInstance3D.new()
	var rm: = BoxMesh.new()
	rm.size = Vector3(6, 0.4, 8)
	ramp.mesh = rm
	ramp.material_override = _mat(Color(0.85, 0.75, 0.3))
	ramp.position = Vector3(100, 1.2, -130)
	ramp.rotation_degrees = Vector3(-20, 0, 0)
	root.add_child(ramp)
	_label(root, "STUNT JUMP", Vector3(100, 4.0, -130), 64, Color(0.95, 0.85, 0.4))
	_interactable("stash_highway", "collectible", Vector3(170, 0, -130), 2.0, "Pick up the stash", {"id": "stash_highway", "value": 60.0})

static func _build_airport(root: Node3D) -> void :



	_road(root, Vector3(0, 0, -110), Vector3(10, 0, 130))

	_road(root, Vector3(0, 0, -175), Vector3(220, 0, 12))
	for mx in range(-100, 101, 10):
		_box(root, Vector3(float(mx), 0.06, -175), Vector3(4.0, 0.02, 0.4), _mat(Color(0.95, 0.95, 0.95)))
	_box(root, Vector3(0, 0.06, -181), Vector3(220, 0.02, 0.3), _mat(Color(0.85, 0.75, 0.3)))
	_box(root, Vector3(0, 0.06, -169), Vector3(220, 0.02, 0.3), _mat(Color(0.85, 0.75, 0.3)))
	_label(root, "RUNWAY 09", Vector3(-95, 1.2, -175), 64, Color(0.95, 0.95, 0.95))
	_label(root, "RUNWAY 27", Vector3(95, 1.2, -175), 64, Color(0.95, 0.95, 0.95))

	_box(root, Vector3(0, 3, -158), Vector3(40, 6, 14), _mat_tex(Textures.concrete_wall(), Vector3(10, 1.5, 1), 0.9, Textures.rough_map("concrete_wall_001"), Color(0.55, 0.6, 0.65)), true)
	_box(root, Vector3(0, 6.4, -158), Vector3(42, 0.4, 16), _mat(Color(0.3, 0.6, 0.9)))
	_label(root, "MIDWAY TERMINAL", Vector3(0, 6.2, -150.6), 72, Color(0.3, 0.6, 0.9))
	_interactable("enter_terminal", "enter_business", Vector3(0, 0, -150.4), 3.5, "Enter the terminal", {"business": "terminal"})

	for hx in [-80.0, 80.0]:
		_box(root, Vector3(hx, 3.5, -185), Vector3(24, 7, 18), _mat_tex(Textures.concrete_wall(), Vector3(6, 1.8, 1), 0.9, Textures.rough_map("concrete_wall_001"), Color(0.5, 0.5, 0.52)), true)
		_box(root, Vector3(hx, 3.0, -175.6), Vector3(12, 6, 0.3), _mat(Color(0.35, 0.38, 0.42)))
		_label(root, "HANGAR", Vector3(hx, 7.6, -175.6), 64, Color(0.9, 0.9, 0.9))

	_box(root, Vector3(-40, 0.06, -160), Vector3(14, 0.1, 14), _mat(Color(0.25, 0.25, 0.28)))
	_label(root, "H", Vector3(-40, 0.4, -160), 96, Color(0.95, 0.85, 0.3))
	_box(root, Vector3(40, 0.05, -160), Vector3(30, 0.1, 12), _mat(Color(0.3, 0.3, 0.32)))
	for lx in [-60.0, -20.0, 20.0, 60.0]:
		_lamp_post(root, Vector3(lx, 0, -150))

	_interactable("stash_hangar", "collectible", Vector3(-80, 0, -180), 2.0, "Pick up the stash", {"id": "stash_hangar", "value": 80.0})

static func _build_downtown(root: Node3D) -> void :




	_road(root, Vector3(140, 0, -90), Vector3(120, 0, 9))
	_sidewalk(root, Vector3(140, 0.06, -96.5), Vector3(120, 0, 4))
	_sidewalk(root, Vector3(140, 0.06, -83.5), Vector3(120, 0, 4))
	var towers: Array = [
		[Vector3(110, 0, -110), 30.0, Color(0.25, 0.3, 0.4)], 
		[Vector3(140, 0, -115), 60.0, Color(0.35, 0.35, 0.4)], 
		[Vector3(170, 0, -110), 45.0, Color(0.2, 0.25, 0.35)], 
		[Vector3(120, 0, -70), 20.0, Color(0.4, 0.35, 0.3)], 
		[Vector3(165, 0, -70), 15.0, Color(0.3, 0.35, 0.45)], 
	]
	for t in towers:
		var pos: Vector3 = t[0]
		var h: float = t[1]
		var col: Color = t[2]
		_box(root, Vector3(pos.x, h * 0.5, pos.z), Vector3(16, h, 16), 
			_mat_tex(Textures.concrete_wall(), Vector3(4, h * 0.25, 1), 0.9, Textures.rough_map("concrete_wall_001"), col), true)



		for wy in range(3, int(h), 3):
			for wx in [-6.0, -2.0, 2.0, 6.0]:
				var win: = StandardMaterial3D.new()
				win.albedo_color = Color(0.12, 0.14, 0.2)
				if (int(wy) + int(wx)) % 3 == 0:
					win.emission_enabled = true
					win.emission = Color(1.0, 0.8, 0.4)
					win.emission_energy_multiplier = 0.8
				_box(root, Vector3(pos.x + wx, float(wy), pos.z + 8.1), Vector3(2.0, 1.6, 0.1), win)

	_box(root, Vector3(140, 0.05, -90), Vector3(40, 0.1, 20), _mat(Color(0.45, 0.45, 0.48)))
	for bx in [128.0, 152.0]:
		_box(root, Vector3(bx, 0.45, -90), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
		_interactable("bench_downtown_%d" % int(bx), "park_bench", Vector3(bx, 0, -90), 2.5, "Sit on the bench", {})
	_tree(root, Vector3(125, 0, -98))
	_tree(root, Vector3(155, 0, -82))
	_bush(root, Vector3(130, 0, -98))
	_bush(root, Vector3(150, 0, -82))
	_bush(root, Vector3(140, 0, -98))
	_bush(root, Vector3(145, 0, -82))
	_grass_patch(root, Vector3(135, 0, -95))
	_grass_patch(root, Vector3(148, 0, -85))
	_label(root, "DOWNTOWN — THE LOOP", Vector3(140, 8.0, -90), 72, Color(0.95, 0.85, 0.4))

	_interactable("stash_downtown", "collectible", Vector3(140, 0, -85), 2.0, "Pick up the stash", {"id": "stash_downtown", "value": 75.0})

	_storefront(root, Vector3(110, 0, -83.5), PI, "LIBRARY", Color(0.4, 0.55, 0.35), Color(0.4, 0.55, 0.35), Color(0.25, 0.35, 0.22), "library")
	_storefront(root, Vector3(170, 0, -83.5), PI, "INK & SOUL", Color(0.15, 0.15, 0.15), Color(0.15, 0.15, 0.15), Color(0.35, 0.1, 0.1), "tattoo")

	_storefront(root, Vector3(155, 0, -96.5), 0.0, "DEALER", Color(0.1, 0.1, 0.1), Color(0.1, 0.1, 0.1), Color(0.25, 0.05, 0.05), "black_market")

	_mural_wall(root, Vector3(120, 0, -95), 0.0, "downtown")

static func _build_lakefront(root: Node3D) -> void :






	_box(root, Vector3(260, 0.05, 30), Vector3(120, 0.1, 80), _mat(Color(0.8, 0.72, 0.55)))

	_box(root, Vector3(330, -0.6, 30), Vector3(120, 0.4, 120), _mat(Color(0.03, 0.08, 0.12)))
	var water: = TrenchesWaterSystem.new()
	water.water_size = Vector2(120, 120)
	water.position = Vector3(330, -0.2, 30)
	root.add_child(water)
	_label(root, "LAKE MICHIGAN", Vector3(330, 3.0, 30), 72, Color(0.85, 0.92, 1.0))

	for pz in range(-5, 66, 5):
		_box(root, Vector3(205, 0.1, float(pz)), Vector3(10, 0.15, 4.5), _mat(Color(0.55, 0.4, 0.25)))

	for px in [250.0, 270.0]:
		_box(root, Vector3(px, 0.3, 30), Vector3(4, 0.4, 40), _mat(Color(0.5, 0.38, 0.22)))
		_box(root, Vector3(px, 0.3, 52), Vector3(8, 0.4, 8), _mat(Color(0.5, 0.38, 0.22)))

	_interactable("fish_pier", "fish", Vector3(250, 0, 52), 3.0, "Fish from the pier", {})

	_box(root, Vector3(215, 0.08, 10), Vector3(16, 0.1, 10), _mat(Color(0.25, 0.35, 0.55)))
	_box(root, Vector3(215, 2.5, 4.5), Vector3(0.2, 2.5, 0.2), _mat(Color(0.85, 0.85, 0.85)))
	_box(root, Vector3(215, 3.8, 4.5), Vector3(1.5, 1.0, 0.1), _mat(Color(0.85, 0.45, 0.15)))
	_interactable("hoops_lakefront", "hoops", Vector3(215, 0, 10), 3.0, "Shoot hoops ($10 bet)", {})

	_storefront(root, Vector3(205, 0, 40), PI, "LAKEFRONT SNACKS", Color(0.55, 0.4, 0.25), Color(0.95, 0.75, 0.3), Color(0.2, 0.55, 0.25), "boardwalk")

	for bx in [220.0, 240.0, 260.0]:
		_box(root, Vector3(bx, 0.45, 20), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
		_interactable("bench_lake_%d" % int(bx), "park_bench", Vector3(bx, 0, 20), 2.5, "Sit on the bench", {})
	_tree(root, Vector3(215, 0, 55))
	_tree(root, Vector3(235, 0, 5))
	_tree(root, Vector3(255, 0, 60))
	_tree(root, Vector3(275, 0, 0))
	_tree(root, Vector3(225, 0, 65))
	_tree(root, Vector3(245, 0, -2))
	_bush(root, Vector3(220, 0, 50))
	_bush(root, Vector3(240, 0, 8))
	_bush(root, Vector3(260, 0, 55))
	_bush(root, Vector3(280, 0, 5))

	_interactable("boat_lakefront", "boat", Vector3(250, 0, 48), 3.5, "Board the boat", {})

	_interactable("stash_lakefront", "collectible", Vector3(270, 0, 52), 2.0, "Pick up the stash", {"id": "stash_lakefront", "value": 100.0})
	_interactable("photo_lakefront", "photo_spot", Vector3(260, 0, 45), 3.0, "Photo spot — the lake + the skyline", {"district": "lakefront"})

static func _build_lake_shore_drive(root: Node3D) -> void :









	_road(root, Vector3(270, 0, -30), Vector3(10, 0, 140))

	_box(root, Vector3(330, -0.6, -65), Vector3(120, 0.4, 70), _mat(Color(0.03, 0.08, 0.12)))
	var water: = TrenchesWaterSystem.new()
	water.water_size = Vector2(120, 70)
	water.position = Vector3(330, -0.2, -65)  # v1.2: no longer overlaps the lakefront water plane
	root.add_child(water)

	for rz in range(-95, 36, 5):
		_box(root, Vector3(276, 0.7, float(rz)), Vector3(0.12, 1.4, 0.12), _mat(Color(0.25, 0.28, 0.32)))
	_box(root, Vector3(276, 1.35, -30), Vector3(0.1, 0.1, 130), _mat(Color(0.25, 0.28, 0.32)))

	for cz in range(-90, 31, 10):
		_box(root, Vector3(270, 0.06, float(cz)), Vector3(0.3, 0.02, 3.0), _mat(Color(0.85, 0.75, 0.3)))
	for lx in [-80.0, -40.0, 0.0, 20.0]:
		_lamp_post(root, Vector3(264, 0, float(lx)))

	_box(root, Vector3(270, 0.08, 20), Vector3(20, 0.1, 16), _mat(Color(0.3, 0.3, 0.32)))
	_label(root, "LAKE SHORE DRIVE", Vector3(270, 4.0, -30), 72, Color(0.95, 0.85, 0.4))
	_label(root, "CAR MEET", Vector3(270, 2.0, 20), 56, Color(0.95, 0.75, 0.3))
	_interactable("car_meet_lsd", "car_meet", Vector3(270, 0, 20), 5.0, "Lakefront car meet", {})
	_interactable("photo_lsd", "photo_spot", Vector3(274, 0, -10), 3.0, "Photo spot — the drive + the skyline", {"district": "lake_shore_drive"})

	_interactable("stash_lsd", "collectible", Vector3(270, 0, -60), 2.0, "Pick up the stash", {"id": "stash_lsd", "value": 50.0})
