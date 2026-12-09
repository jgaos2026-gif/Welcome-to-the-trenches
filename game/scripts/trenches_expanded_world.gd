class_name TrenchesExpandedWorldBuilder
extends RefCounted
## Builds the districts AROUND 26th St (v1.1 expansion, ~360m x 260m).
## The existing 26th St (TrenchWorld) is district 1, the home district —
## it is NOT rebuilt here. The full-map layer makes the avenue storefronts
## REAL shops: each one is a distinct business id from game_data.gd
## (donuts/check-cashing/flowers/phones, north + south), with its own
## stock, cash, jobs and robbery — never a duplicate of a 26th St shop.
## Safe houses, the police station, garages, the gun/clothing/car shops,
## the warehouses, the chop shop and the airport terminal are real
## enterable places with the same interior pattern (world.gd, x=300+ row).
## Parks have benches you can sit on to rest and lay low.
## Interactables built here are collected in last_interactables so main
## can merge them into the player's interactable list (the builder's
## children are in GLOBAL coordinates, so positions are absolute).
## Roads use the same wet-asphalt material as 26th St; lamps are emissive
## heads only (no new OmniLights — the phone's light budget stays flat).
## The one real water system lives at the South Canal, not on 26th St.

static var _mats: Dictionary = {}
static var last_interactables: Array = []
static var district_interactables: Dictionary = {}  # district id -> the
# interactables built for that district (last_interactables is cleared
# per build_district, so main.gd reads this dict to merge them all).

static func _interactable(iid: String, kind: String, pos: Vector3, radius: float, label: String, data: Dictionary = {}) -> void:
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
		# Remaster pass (23:06 CST): downtown (business), lakefront
		# (Lake Michigan shore), and Lake Shore Drive (23:32 CST) — the
		# lakeside highway connecting the lakefront to downtown.
		{"id": "downtown", "center": Vector3(140, 0, -90), "name": "Downtown — The Loop", "radius": 150.0},
		{"id": "lakefront", "center": Vector3(230, 0, 30), "name": "Lakefront — Lake Michigan", "radius": 180.0},
		{"id": "lake_shore_drive", "center": Vector3(270, 0, -30), "name": "Lake Shore Drive", "radius": 180.0},
		# v1.3.0 expansion (Task C): four scenery-only districts filling
		# the gaps the old map left. Gap-checked against the old centers:
		# Humboldt Park sits between West Blocks / North Ave / Highway
		# (90m from West Blocks, ~147m from North Ave); Pilsen between
		# West Blocks / South Ave / Waterfront (90m from West Blocks);
		# Back of the Yards between East Industrial / Waterfront /
		# Lakefront (90m from East Industrial); Wicker Park north of the
		# airport runway, east of its end (105m from Downtown, ~141m
		# from the Airport). No new district overlaps an old core, and
		# each one joins the map by an existing road end or a short
		# connector that dodges the old districts' collision boxes
		# (apartment blocks, freight building, containers, chop shop).
		# Wicker Park (z = -195) is the one that grows the map bounds:
		# max |z| goes 175 -> 195. All four stream on the default
		# 140 m radius (main.gd does not pass the def radius through).
		{"id": "humboldt_park", "center": Vector3(-140, 0, -90), "name": "Humboldt Park"},
		{"id": "pilsen", "center": Vector3(-140, 0, 90), "name": "Pilsen"},
		{"id": "back_of_the_yards", "center": Vector3(140, 0, 90), "name": "Back of the Yards"},
		{"id": "wicker_park", "center": Vector3(140, 0, -195), "name": "Wicker Park"},
	]

static func build_district(district_id: String) -> Node3D:
	last_interactables.clear()
	var root := Node3D.new()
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
		"humboldt_park":
			_build_humboldt_park(root)
		"pilsen":
			_build_pilsen(root)
		"back_of_the_yards":
			_build_back_of_the_yards(root)
		"wicker_park":
			_build_wicker_park(root)
	district_interactables[district_id] = last_interactables.duplicate()
	return root

# ---------------------------------------------------------------- helpers
static func _mat(color: Color) -> StandardMaterial3D:
	var key := str(color)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	_mats[key] = m
	return m

static func _mat_tex(tex: Texture2D, uv_scale: Vector3, roughness: float = 0.9, rough_tex: Texture2D = null, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = uv_scale
	m.roughness = roughness
	m.albedo_color = tint
	if rough_tex != null:
		m.roughness_texture = rough_tex
	return m

static func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.position = pos
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		parent.add_child(body)
	return mi

static func _label(parent: Node, text: String, pos: Vector3, size_px: int = 56, color: Color = Color(1, 1, 1)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size_px
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = color
	l.position = pos
	parent.add_child(l)
	return l

static func _road(parent: Node, pos: Vector3, size: Vector3) -> void:
	# Wet asphalt, same material as 26th St (CC0 photo + clearcoat).
	var m := Textures.wet_asphalt_mat(Vector3(size.x * 0.5, size.z * 0.5, 1))
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x, 0.08, size.z)
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)

static func _sidewalk(parent: Node, pos: Vector3, size: Vector3) -> void:
	_box(parent, pos, Vector3(size.x, 0.12, size.z),
		_mat_tex(Textures.concrete(), Vector3(size.x * 0.25, size.z * 0.25, 1), 0.9, Textures.rough_map("concrete_pavement")))

static func _lamp_post(parent: Node, pos: Vector3) -> void:
	# Emissive head only — no OmniLight, so the phone's light budget is flat.
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 5.0
	pole.mesh = cyl
	pole.material_override = _mat(Color(0.20, 0.20, 0.22))
	pole.position = pos + Vector3(0, 2.5, 0)
	parent.add_child(pole)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.78, 0.45)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.78, 0.45)
	head_mat.emission_energy_multiplier = 1.5
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.5, 0.25, 0.9)
	head.mesh = hb
	head.material_override = head_mat
	head.position = pos + Vector3(0, 5.1, 0)
	parent.add_child(head)

static func _tree(parent: Node, pos: Vector3) -> void:
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.18
	cyl.height = 1.8
	trunk.mesh = cyl
	trunk.material_override = _mat(Color(0.35, 0.25, 0.15))
	trunk.position = pos + Vector3(0, 0.9, 0)
	parent.add_child(trunk)
	var top := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.3
	sph.height = 2.6
	top.mesh = sph
	top.material_override = _mat(_canopy_color())
	top.position = pos + Vector3(0, 2.6, 0)
	parent.add_child(top)

static func _canopy_color() -> Color:
	# Foliage (remaster pass): the tree canopy color swaps by season —
	# green in summer, orange in fall, bare in winter (the canopy is
	# hidden — main calls _refresh_seasonal() after the real date changes).
	match RealTime.season():
		"fall":
			return Color(0.55, 0.30, 0.10)
		"winter":
			return Color(0.15, 0.35, 0.15)
		_:
			return Color(0.15, 0.35, 0.15)

static func _bush(parent: Node, pos: Vector3) -> void:
	# A bush: a low sphere, cheap, no collision. Perf-capped foliage.
	var b := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.6
	sph.height = 1.2
	b.mesh = sph
	b.material_override = _mat(Color(0.12, 0.30, 0.12))
	b.position = pos + Vector3(0, 0.5, 0)
	parent.add_child(b)

static func _grass_patch(parent: Node, pos: Vector3) -> void:
	# A grass patch: a flat green quad, the cheapest foliage there is.
	var g := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	g.mesh = qm
	g.material_override = _mat(Color(0.18, 0.35, 0.14))
	g.rotation_degrees = Vector3(-90, 0, randf_range(0, 90))
	g.position = pos + Vector3(0, 0.05, 0)
	parent.add_child(g)

static func _payphone(parent: Node, pos: Vector3, district: String) -> void:
	# A payphone (idea 6, second batch): mission contacts + anonymous
	# tips. One per district, 5 across the map + the opening one on 26th.
	var booth := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 2.2, 0.6)
	booth.mesh = bm
	booth.material_override = _mat(Color(0.20, 0.35, 0.55))
	booth.position = pos + Vector3(0, 1.1, 0)
	parent.add_child(booth)
	var handset := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.15, 0.4, 0.15)
	handset.mesh = hm
	handset.material_override = _mat(Color(0.10, 0.10, 0.10))
	handset.position = pos + Vector3(0.3, 1.5, 0.35)
	parent.add_child(handset)
	_interactable("payphone_" + district, "payphone", pos, 2.5, "Use the payphone", {"district": district})

static func _mural_wall(parent: Node, pos: Vector3, rot_y: float, district: String) -> void:
	# A mural wall (idea 17, first batch): paint it with a transparent
	# quad (decals do NOT work in Compatibility — the research). Tags
	# spread rep in a district; rivals paint over them; turf is visible
	# on the map (the phone Map tab reads world["tags"]).
	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(8, 4, 0.3)
	wall.mesh = wm
	wall.material_override = _mat_tex(Textures.brick(Color(0.45, 0.35, 0.30)), Vector3(2, 1, 1), 0.9, Textures.rough_map("brick_wall_001"), Color(0.45, 0.35, 0.30))
	wall.position = pos
	wall.rotation.y = rot_y
	parent.add_child(wall)
	# The tag quad: a transparent, emissive quad that appears when the
	# player has tagged this district (main refreshes it from world["tags"]).
	var tag := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(5, 2.5)
	tag.mesh = qm
	var tm := StandardMaterial3D.new()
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

static func _storefront(parent: Node, pos: Vector3, rot_y: float, shop_name: String, wall: Color, sign: Color, awn: Color, business_id: String = "") -> void:
	# A facade: wall, sign, awning, window, door. When business_id is
	# set, the door is a REAL enter_business door into that business's
	# interior (stock/cash/jobs/robbery all live in game_data.gd).
	var front := Node3D.new()
	front.position = pos
	front.rotation.y = rot_y
	parent.add_child(front)
	_box(front, Vector3(0, 2.5, 0), Vector3(10, 5, 0.6),
		_mat_tex(Textures.brick(wall), Vector3(2.5, 1.2, 1), 0.9, Textures.rough_map("brick_wall_001"), wall), true)
	_box(front, Vector3(0, 4.4, 0.45), Vector3(7.5, 0.8, 0.2), _mat(sign))
	_box(front, Vector3(0, 3.1, 0.9), Vector3(9, 0.2, 1.4), _mat(awn))
	var win := StandardMaterial3D.new()
	win.albedo_color = Color(0.10, 0.12, 0.18)
	win.roughness = 0.25
	_box(front, Vector3(-2.2, 1.8, 0.35), Vector3(4.2, 2.2, 0.12), win)
	_box(front, Vector3(2.6, 1.35, 0.35), Vector3(1.6, 2.7, 0.15), _mat(Color(0.25, 0.20, 0.15)))
	_label(front, shop_name, Vector3(0, 4.4, 0.6), 64, Color(1, 1, 1))
	if business_id != "":
		# Door position in global coords: the front's door is at local
		# (2.6, 0, 0.6), rotated by rot_y around the front position.
		var door_local := Vector3(2.6, 0, 0.9)
		var door_global := pos + door_local.rotated(Vector3.UP, rot_y)
		_interactable("enter_" + business_id, "enter_business", door_global, 3.0, "Enter " + shop_name, {"business": business_id})

static func _parked_car(parent: Node, pos: Vector3, rot_y: float, paint: Color) -> void:
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = rot_y
	parent.add_child(car)
	var body := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(2.0, 0.7, 4.4)
	body.mesh = bb
	body.material_override = Textures.car_paint_mat(paint)
	body.position = Vector3(0, 0.55, 0)
	car.add_child(body)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.11, 0.14, 0.6)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.15
	glass.roughness = 0.06
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.8
	var cabin := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(1.7, 0.55, 2.1)
	cabin.mesh = cb
	cabin.material_override = glass
	cabin.position = Vector3(0, 1.12, -0.15)
	car.add_child(cabin)
	var tire := _mat(Color(0.05, 0.05, 0.06))
	var rim := _mat(Color(0.75, 0.77, 0.80))
	for wx in [-0.95, 0.95]:
		for wz in [-1.45, 1.45]:
			var wheel := MeshInstance3D.new()
			var wc := CylinderMesh.new()
			wc.top_radius = 0.35
			wc.bottom_radius = 0.35
			wc.height = 0.25
			wheel.mesh = wc
			wheel.material_override = tire
			wheel.rotation.z = PI / 2.0
			wheel.position = Vector3(wx, 0.35, wz)
			car.add_child(wheel)
			var hub := MeshInstance3D.new()
			var hc := CylinderMesh.new()
			hc.top_radius = 0.16
			hc.bottom_radius = 0.16
			hc.height = 0.27
			hub.mesh = hc
			var hmat := StandardMaterial3D.new()
			hmat.albedo_color = Color(0.75, 0.77, 0.80)
			hmat.metallic = 0.9
			hmat.roughness = 0.22
			hub.material_override = hmat
			hub.rotation.z = PI / 2.0
			hub.position = Vector3(wx, 0.35, wz)
			car.add_child(hub)
	var hl := StandardMaterial3D.new()
	hl.albedo_color = Color(1, 0.96, 0.85)
	hl.emission_enabled = true
	hl.emission = Color(1, 0.92, 0.72)
	hl.emission_energy_multiplier = 2.2
	var tl := StandardMaterial3D.new()
	tl.albedo_color = Color(0.55, 0.04, 0.04)
	tl.emission_enabled = true
	tl.emission = Color(1, 0.08, 0.06)
	tl.emission_energy_multiplier = 1.1
	for hx in [-0.62, 0.62]:
		_box(car, Vector3(hx, 0.62, -2.22), Vector3(0.38, 0.16, 0.08), hl)
		_box(car, Vector3(hx, 0.66, 2.22), Vector3(0.42, 0.16, 0.08), tl)

# ---------------------------------------------------------------- districts
static func _build_avenue(root: Node3D, z: float, north: bool) -> void:
	# A parallel E-W avenue (x -90..90) with sidewalks, visual storefronts,
	# lamps, parked cars, and the north/south halves of the cross-streets.
	_road(root, Vector3(0, 0, z), Vector3(180, 0, 9))
	_sidewalk(root, Vector3(0, 0.06, z - 6.5), Vector3(180, 0, 4))
	_sidewalk(root, Vector3(0, 0.06, z + 6.5), Vector3(180, 0, 4))
	# Cross-streets (N-S) at x -60 / 0 / 60, this avenue's half (z to 0).
	var zc := (z - 22.5) if north else (z + 22.5)
	var zlen := 22.5
	for cx in [-60.0, 0.0, 60.0]:
		_road(root, Vector3(cx, 0, zc), Vector3(7, 0, zlen))
	# Real shops (distinct business ids — never a 26th St duplicate):
	# each storefront is enterable into its own interior.
	var names: Array = []
	if north:
		names = [
			["DONUTS", Color(0.55, 0.30, 0.20), Color(0.95, 0.75, 0.30), Color(0.85, 0.35, 0.25), "donuts_n"],
			["CHECK CASHING", Color(0.30, 0.35, 0.45), Color(0.85, 0.85, 0.30), Color(0.25, 0.25, 0.25), "checkcash_n"],
			["FLOWERS", Color(0.45, 0.30, 0.35), Color(0.85, 0.45, 0.65), Color(0.35, 0.55, 0.30), "flowers_n"],
			["CELL PHONES", Color(0.25, 0.25, 0.30), Color(0.40, 0.70, 0.95), Color(0.20, 0.20, 0.20), "phones_n"],
		]
	else:
		names = [
			["DONUTS", Color(0.55, 0.30, 0.20), Color(0.95, 0.75, 0.30), Color(0.85, 0.35, 0.25), "donuts_s"],
			["CHECK CASHING", Color(0.30, 0.35, 0.45), Color(0.85, 0.85, 0.30), Color(0.25, 0.25, 0.25), "checkcash_s"],
			["FLOWERS", Color(0.45, 0.30, 0.35), Color(0.85, 0.45, 0.65), Color(0.35, 0.55, 0.30), "flowers_s"],
			["CELL PHONES", Color(0.25, 0.25, 0.30), Color(0.40, 0.70, 0.95), Color(0.20, 0.20, 0.20), "phones_s"],
		]
	var i := 0
	for sx in [-75.0, -35.0, 35.0, 75.0]:
		var n: Array = names[i % names.size()]
		# North-side row faces the road (+Z); south-side row faces -Z.
		var fz := z - 9.5 if north else z + 9.5
		var ry := 0.0 if north else PI
		_storefront(root, Vector3(sx, 0, fz), ry, String(n[0]), n[1] as Color, n[2] as Color, n[3] as Color, String(n[4]))
		i += 1
	# Opposite side: the avenue's other buildings.
	var oz := z + 9.5 if north else z - 9.5
	var ory := PI if north else 0.0
	# A payphone on each avenue (idea 6, second batch).
	_payphone(root, Vector3(-80, 0, z - 5.2), "north_avenue" if north else "south_avenue")
	if north:
		_storefront(root, Vector3(-50, 0, oz), ory, "SAFE HOUSE", Color(0.40, 0.50, 0.40), Color(0.70, 0.85, 0.70), Color(0.30, 0.40, 0.30), "safehouse_north")
	else:
		_storefront(root, Vector3(-50, 0, oz), ory, "FRESH FIT", Color(0.45, 0.30, 0.45), Color(0.90, 0.60, 0.85), Color(0.40, 0.20, 0.45), "clothing")
		_storefront(root, Vector3(50, 0, oz), ory, "CPD 10TH DISTRICT", Color(0.25, 0.30, 0.50), Color(0.20, 0.30, 0.70), Color(0.10, 0.15, 0.45), "police_station")
		# The home garage (south avenue, opposite side).
		_storefront(root, Vector3(0, 0, oz), ory, "GARAGE — HOME", Color(0.45, 0.45, 0.48), Color(0.60, 0.60, 0.65), Color(0.35, 0.35, 0.38), "garage_home")
	for lx in [-80.0, -40.0, 0.0, 40.0, 80.0]:
		_lamp_post(root, Vector3(lx, 0, z - 5.2))
		_lamp_post(root, Vector3(lx + 20.0, 0, z + 5.2))
	_parked_car(root, Vector3(-20, 0, z - 2.2), 0.0, Color(0.55, 0.15, 0.15))
	_parked_car(root, Vector3(45, 0, z + 2.2), PI, Color(0.20, 0.25, 0.35))
	_tree(root, Vector3(-52, 0, z + 6.5))
	_tree(root, Vector3(12, 0, z - 6.5))
	_tree(root, Vector3(68, 0, z + 6.5))
	# Foliage (remaster pass): +4 bushes + 2 grass patches per avenue.
	_bush(root, Vector3(-30, 0, z + 6.5))
	_bush(root, Vector3(30, 0, z - 6.5))
	_bush(root, Vector3(55, 0, z + 6.5))
	_bush(root, Vector3(-70, 0, z - 6.5))
	_grass_patch(root, Vector3(-45, 0, z + 6.5))
	_grass_patch(root, Vector3(20, 0, z - 6.5))
	# Seasonal: a wreath on the avenue's shops in December (the group
	# "christmas_decor" is toggled by main from the real date).
	var wreath := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.4
	tm.outer_radius = 0.7
	wreath.mesh = tm
	wreath.material_override = _mat(Color(0.10, 0.35, 0.12))
	wreath.position = Vector3(0, 3.5, z - 9.0 if north else z + 9.0)
	wreath.add_to_group("christmas_decor")
	root.add_child(wreath)

static func _build_industrial(root: Node3D) -> void:
	# East Industrial (x 100..180): warehouses, containers, fences, lot.
	_road(root, Vector3(140, 0, 0), Vector3(80, 0, 9))
	_sidewalk(root, Vector3(140, 0.06, -6.5), Vector3(80, 0, 4))
	_box(root, Vector3(120, 4, -25), Vector3(24, 8, 16),
		_mat_tex(Textures.concrete_wall(), Vector3(6, 2, 1), 0.9, Textures.rough_map("concrete_wall_001"), Color(0.65, 0.65, 0.66)), true)
	_box(root, Vector3(120, 2.2, -16.6), Vector3(8, 4.4, 0.3), _mat(Color(0.35, 0.38, 0.42)))
	_box(root, Vector3(155, 3.5, 25), Vector3(28, 7, 18),
		_mat_tex(Textures.brick(Color(0.45, 0.30, 0.22)), Vector3(7, 1.8, 1), 0.9, Textures.rough_map("brick_wall_001"), Color(0.45, 0.30, 0.22)), true)
	_box(root, Vector3(155, 2.0, 15.6), Vector3(10, 4, 0.3), _mat(Color(0.30, 0.32, 0.36)))
	_label(root, "WAREHOUSE 7", Vector3(120, 8.6, -16.6), 72, Color(0.95, 0.85, 0.4))
	_label(root, "MIDWAY FREIGHT", Vector3(155, 7.6, 15.6), 72, Color(0.90, 0.90, 0.90))
	var cont_colors: Array = [Color(0.75, 0.25, 0.15), Color(0.20, 0.45, 0.65), Color(0.25, 0.55, 0.30)]
	var ci := 0
	for cx in [112.0, 124.0, 136.0]:
		for cz in [38.0, 46.0]:
			_box(root, Vector3(cx, 1.3, cz), Vector3(10, 2.6, 2.6), _mat(cont_colors[ci % 3] as Color), true)
			ci += 1
	# Fence line along the lot edge.
	for fx in range(100, 181, 8):
		_box(root, Vector3(float(fx), 1.0, 58), Vector3(0.15, 2.0, 0.15), _mat(Color(0.45, 0.48, 0.50)))
	_box(root, Vector3(140, 1.9, 58), Vector3(80, 0.12, 0.12), _mat(Color(0.45, 0.48, 0.50)))
	_lamp_post(root, Vector3(115, 0, -5.2))
	_lamp_post(root, Vector3(165, 0, 5.2))
	_parked_car(root, Vector3(140, 0, -2.2), 0.0, Color(0.35, 0.35, 0.38))
	# Real doors: the warehouses are enterable work interiors.
	_interactable("enter_warehouse7", "enter_business", Vector3(120, 0, -16.4), 3.0, "Enter Warehouse 7", {"business": "warehouse7"})
	_interactable("enter_midway_freight", "enter_business", Vector3(155, 0, 15.4), 3.0, "Enter Midway Freight", {"business": "midway_freight"})
	# The industrial shops: gun shop, car shop, east garage, chop shop.
	_storefront(root, Vector3(112, 0, -9.5), 0.0, "IRON & LEAD", Color(0.40, 0.30, 0.28), Color(0.80, 0.25, 0.15), Color(0.15, 0.15, 0.15), "gunshop")
	_storefront(root, Vector3(168, 0, -9.5), 0.0, "LOWRIDER CUSTOMS", Color(0.30, 0.40, 0.28), Color(0.95, 0.75, 0.30), Color(0.20, 0.55, 0.25), "carshop")
	_storefront(root, Vector3(112, 0, 9.5), PI, "GARAGE — EAST", Color(0.45, 0.45, 0.48), Color(0.60, 0.60, 0.65), Color(0.35, 0.35, 0.38), "garage_east")
	# Chop shop: a fenced yard with a bay. Drive a stolen car here.
	_box(root, Vector3(168, 2.0, 30), Vector3(14, 4, 10), _mat_tex(Textures.concrete_wall(), Vector3(3.5, 1, 1), 0.9, Textures.rough_map("concrete_wall_001"), Color(0.45, 0.45, 0.46)), true)
	_label(root, "CHOP SHOP", Vector3(168, 4.6, 24.8), 72, Color(0.95, 0.60, 0.20))
	_interactable("chop", "chop", Vector3(168, 0, 24.0), 8.0, "Chop the stolen car", {})
	_payphone(root, Vector3(140, 0, 10), "east_industrial")

static func _build_west_blocks(root: Node3D) -> void:
	# West Blocks (x -180..-100): apartment blocks + a pocket park.
	_road(root, Vector3(-140, 0, 0), Vector3(80, 0, 9))
	_sidewalk(root, Vector3(-140, 0.06, -6.5), Vector3(80, 0, 4))
	_sidewalk(root, Vector3(-140, 0.06, 6.5), Vector3(80, 0, 4))
	var block_colors: Array = [Color(0.55, 0.40, 0.30), Color(0.45, 0.38, 0.32), Color(0.50, 0.45, 0.38)]
	var bi := 0
	for bx in [-165.0, -140.0, -115.0]:
		var h := 14.0 + float(bi % 2) * 4.0
		_box(root, Vector3(bx, h * 0.5, -22), Vector3(18, h, 12),
			_mat_tex(Textures.painted_brick(), Vector3(4.5, h * 0.25, 1), 0.9, Textures.rough_map("painted_brick"), block_colors[bi % 3] as Color), true)
		# Window grid (dark inset boxes — cheap, no extra lights).
		for wy in range(2, int(h), 3):
			for wx in range(-7, 8, 4):
				_box(root, Vector3(bx + float(wx), float(wy), -15.8), Vector3(2.0, 1.6, 0.1), _mat(Color(0.12, 0.14, 0.20)))
		bi += 1
	# Pocket park: lawn, trees, benches. Benches are real: sit to rest
	# and lay low (a little time passes, a little heat cools).
	_box(root, Vector3(-140, 0.05, 30), Vector3(60, 0.1, 24), _mat(Color(0.16, 0.32, 0.14)))
	for tx in [-165.0, -150.0, -135.0, -120.0]:
		_tree(root, Vector3(tx, 0, 22))
		_tree(root, Vector3(tx + 6.0, 0, 38))
	_box(root, Vector3(-150, 0.35, 30), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
	_box(root, Vector3(-130, 0.35, 30), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
	_interactable("bench_west_1", "park_bench", Vector3(-150, 0, 30), 2.5, "Sit on the bench", {})
	_interactable("bench_west_2", "park_bench", Vector3(-130, 0, 30), 2.5, "Sit on the bench", {})
	# Foliage (remaster pass): +4 trees + 6 bushes + 3 grass in the park.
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
	# A collectible stash in the park + the Christmas tree (December only,
	# group "christmas_decor" — main toggles it from the real date).
	_interactable("stash_west_park", "collectible", Vector3(-140, 0, 35), 2.0, "Pick up the stash", {"id": "stash_west_park", "value": 50.0})
	var xmas := Node3D.new()
	xmas.position = Vector3(-140, 0, 30)
	xmas.add_to_group("christmas_decor")
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 1.5
	cm.height = 3.5
	cone.mesh = cm
	cone.material_override = _mat(Color(0.08, 0.35, 0.12))
	cone.position = Vector3(0, 1.75, 0)
	xmas.add_child(cone)
	var star := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	star.mesh = sm
	var star_mat := StandardMaterial3D.new()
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
	_parked_car(root, Vector3(-140, 0, -2.2), 0.0, Color(0.15, 0.35, 0.20))
	# West safe house on the park's edge.
	_storefront(root, Vector3(-165, 0, 9.5), PI, "SAFE HOUSE", Color(0.40, 0.50, 0.40), Color(0.70, 0.85, 0.70), Color(0.30, 0.40, 0.30), "safehouse_west")
	_payphone(root, Vector3(-140, 0, -10), "west_blocks")

static func _build_waterfront(root: Node3D) -> void:
	# South Canal Waterfront (z 80..130): quay promenade, railing, canal
	# bed, and the one place water belongs — TrenchesWaterSystem.
	_sidewalk(root, Vector3(0, 0.15, 87), Vector3(200, 0, 14))
	_label(root, "SOUTH CANAL — No swimming", Vector3(0, 3.2, 92), 64, Color(0.90, 0.85, 0.70))
	# Railing posts + top rail along the quay edge (z = 94).
	for rx in range(-95, 96, 5):
		_box(root, Vector3(float(rx), 0.7, 94), Vector3(0.12, 1.4, 0.12), _mat(Color(0.25, 0.28, 0.32)))
	_box(root, Vector3(0, 1.35, 94), Vector3(190, 0.1, 0.1), _mat(Color(0.25, 0.28, 0.32)))
	# Railing collision: the player stops at the water's edge.
	var rail_body := StaticBody3D.new()
	rail_body.position = Vector3(0, 0.7, 94)
	var rail_shape := CollisionShape3D.new()
	var rail_box := BoxShape3D.new()
	rail_box.size = Vector3(190, 1.4, 0.3)
	rail_shape.shape = rail_box
	rail_body.add_child(rail_shape)
	root.add_child(rail_body)
	# Canal bed (dark, below the water) + the animated water itself.
	_box(root, Vector3(0, -0.6, 112), Vector3(200, 0.4, 36), _mat(Color(0.03, 0.05, 0.07)))
	var water := TrenchesWaterSystem.new()
	water.water_size = Vector2(200, 34)
	water.position = Vector3(0, -0.2, 112)
	root.add_child(water)
	# Benches + lamps along the quay. Benches are real: sit to rest and lay low.
	for bx in [-60.0, -20.0, 20.0, 60.0]:
		_box(root, Vector3(bx, 0.45, 86), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
		_interactable("bench_canal_%d" % int(bx), "park_bench", Vector3(bx, 0, 86), 2.5, "Sit on the bench", {})
		_lamp_post(root, Vector3(bx + 4.0, 0, 88))
	# Canal safe house on the quay's west end.
	_storefront(root, Vector3(-85, 0, 82), 0.0, "SAFE HOUSE", Color(0.40, 0.50, 0.40), Color(0.70, 0.85, 0.70), Color(0.30, 0.40, 0.30), "safehouse_canal")
	_payphone(root, Vector3(0, 0, 86), "waterfront")
	# A mural wall on the quay (idea 17, first batch).
	_mural_wall(root, Vector3(-40, 0, 88), 0.0, "waterfront")
	# The bootstrap stash (the time-travel packet): the canal stash is
	# the thing you're chasing — and it turns out to be something you set
	# in motion yourself. Collecting it is step 1 of the bootstrap.
	_interactable("stash_bootstrap", "collectible", Vector3(-60, 0, 86), 2.0, "Pick up the canal stash", {"id": "stash_bootstrap", "value": 75.0, "bootstrap": true})

static func _build_highway(root: Node3D) -> void:
	# The Highway: a fast east-west road along the map's north edge
	# (z = -130), built for speed — long straights, speed-FOV and the
	# driving feel apply here. On/off ramps at x = -60 and x = +60 join
	# the north avenue (z = -45). One streamed district, radius 200.
	_road(root, Vector3(0, 0, -130), Vector3(360, 0, 10))
	# Median + shoulder lines (thin pale boxes on the asphalt).
	_box(root, Vector3(0, 0.06, -130), Vector3(360, 0.02, 0.3), _mat(Color(0.85, 0.75, 0.30)))
	for rx in range(-170, 171, 10):
		_box(root, Vector3(float(rx), 0.06, -130), Vector3(3.0, 0.02, 0.15), _mat(Color(0.90, 0.90, 0.90)))
	# Ramps: north-south connectors from the highway to the north avenue.
	for rx in [-60.0, 60.0]:
		_road(root, Vector3(rx, 0, -87.5), Vector3(7, 0, 85))
		_label(root, "RAMP", Vector3(rx, 2.6, -100), 56, Color(0.95, 0.85, 0.4))
	# Overhead highway signs.
	for sx in [-120.0, 0.0, 120.0]:
		_box(root, Vector3(sx, 3.5, -124.5), Vector3(0.3, 7.0, 0.3), _mat(Color(0.30, 0.30, 0.32)))
		_box(root, Vector3(sx, 6.8, -124.5), Vector3(12, 2.2, 0.3), _mat(Color(0.10, 0.25, 0.45)))
		_label(root, "I-55  •  CHICAGO", Vector3(sx, 6.8, -124.2), 48, Color(0.95, 0.95, 0.95))
	for lx in [-150.0, -90.0, -30.0, 30.0, 90.0, 150.0]:
		_lamp_post(root, Vector3(lx, 0, -135.5))
		_lamp_post(root, Vector3(lx + 5.0, 0, -124.5))
	# Stunt ramp (remaster pass): a rotated wedge at the highway's east
	# end — hit it fast, catch air, the stunt system scores it.
	var ramp := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(6, 0.4, 8)
	ramp.mesh = rm
	ramp.material_override = _mat(Color(0.85, 0.75, 0.30))
	ramp.position = Vector3(100, 1.2, -130)
	ramp.rotation_degrees = Vector3(-20, 0, 0)
	root.add_child(ramp)
	_label(root, "STUNT JUMP", Vector3(100, 4.0, -130), 64, Color(0.95, 0.85, 0.4))
	_interactable("stash_highway", "collectible", Vector3(170, 0, -130), 2.0, "Pick up the stash", {"id": "stash_highway", "value": 60.0})

static func _build_airport(root: Node3D) -> void:
	# Midway Airport: at the map's north edge (z = -175). Runway along x,
	# terminal with a ticket counter + waiting area, hangars, a helipad.
	# A connector road runs south to the north avenue (z = -45).
	_road(root, Vector3(0, 0, -110), Vector3(10, 0, 130))
	# Runway: long, flat, marked. Planes take off and land here.
	_road(root, Vector3(0, 0, -175), Vector3(220, 0, 12))
	for mx in range(-100, 101, 10):
		_box(root, Vector3(float(mx), 0.06, -175), Vector3(4.0, 0.02, 0.4), _mat(Color(0.95, 0.95, 0.95)))
	_box(root, Vector3(0, 0.06, -181), Vector3(220, 0.02, 0.3), _mat(Color(0.85, 0.75, 0.30)))
	_box(root, Vector3(0, 0.06, -169), Vector3(220, 0.02, 0.3), _mat(Color(0.85, 0.75, 0.30)))
	_label(root, "RUNWAY 09", Vector3(-95, 1.2, -175), 64, Color(0.95, 0.95, 0.95))
	_label(root, "RUNWAY 27", Vector3(95, 1.2, -175), 64, Color(0.95, 0.95, 0.95))
	# Terminal (enterable) on the runway's south side.
	_box(root, Vector3(0, 3, -158), Vector3(40, 6, 14), _mat_tex(Textures.concrete_wall(), Vector3(10, 1.5, 1), 0.9, Textures.rough_map("concrete_wall_001"), Color(0.55, 0.60, 0.65)), true)
	_box(root, Vector3(0, 6.4, -158), Vector3(42, 0.4, 16), _mat(Color(0.30, 0.60, 0.90)))
	_label(root, "MIDWAY TERMINAL", Vector3(0, 6.2, -150.6), 72, Color(0.30, 0.60, 0.90))
	_interactable("enter_terminal", "enter_business", Vector3(0, 0, -150.4), 3.5, "Enter the terminal", {"business": "terminal"})
	# Hangars.
	for hx in [-80.0, 80.0]:
		_box(root, Vector3(hx, 3.5, -185), Vector3(24, 7, 18), _mat_tex(Textures.concrete_wall(), Vector3(6, 1.8, 1), 0.9, Textures.rough_map("concrete_wall_001"), Color(0.50, 0.50, 0.52)), true)
		_box(root, Vector3(hx, 3.0, -175.6), Vector3(12, 6, 0.3), _mat(Color(0.35, 0.38, 0.42)))
		_label(root, "HANGAR", Vector3(hx, 7.6, -175.6), 64, Color(0.90, 0.90, 0.90))
	# Helipad (marked circle pad) + parking apron.
	_box(root, Vector3(-40, 0.06, -160), Vector3(14, 0.1, 14), _mat(Color(0.25, 0.25, 0.28)))
	_label(root, "H", Vector3(-40, 0.4, -160), 96, Color(0.95, 0.85, 0.30))
	_box(root, Vector3(40, 0.05, -160), Vector3(30, 0.1, 12), _mat(Color(0.30, 0.30, 0.32)))
	for lx in [-60.0, -20.0, 20.0, 60.0]:
		_lamp_post(root, Vector3(lx, 0, -150))
	# A collectible stash in the west hangar.
	_interactable("stash_hangar", "collectible", Vector3(-80, 0, -180), 2.0, "Pick up the stash", {"id": "stash_hangar", "value": 80.0})

static func _build_downtown(root: Node3D) -> void:
	# Downtown — The Loop (remaster pass, 23:06 CST): the business
	# district. Five tall towers (15-60m) with window grids + emissive
	# windows at night, a plaza, benches, a collectible stash. The
	# skyline reads from the highway and the lakefront.
	_road(root, Vector3(140, 0, -90), Vector3(120, 0, 9))
	_sidewalk(root, Vector3(140, 0.06, -96.5), Vector3(120, 0, 4))
	_sidewalk(root, Vector3(140, 0.06, -83.5), Vector3(120, 0, 4))
	var towers: Array = [
		[Vector3(110, 0, -110), 30.0, Color(0.25, 0.30, 0.40)],
		[Vector3(140, 0, -115), 60.0, Color(0.35, 0.35, 0.40)],
		[Vector3(170, 0, -110), 45.0, Color(0.20, 0.25, 0.35)],
		[Vector3(120, 0, -70), 20.0, Color(0.40, 0.35, 0.30)],
		[Vector3(165, 0, -70), 15.0, Color(0.30, 0.35, 0.45)],
	]
	for t in towers:
		var pos: Vector3 = t[0]
		var h: float = t[1]
		var col: Color = t[2]
		_box(root, Vector3(pos.x, h * 0.5, pos.z), Vector3(16, h, 16),
			_mat_tex(Textures.concrete_wall(), Vector3(4, h * 0.25, 1), 0.9, Textures.rough_map("concrete_wall_001"), col), true)
		# Window grid: dark insets, some emissive at night (the sky
		# controller + the lamp system light them — here they are static
		# emissive quads, cheap).
		for wy in range(3, int(h), 3):
			for wx in [-6.0, -2.0, 2.0, 6.0]:
				var win := StandardMaterial3D.new()
				win.albedo_color = Color(0.12, 0.14, 0.20)
				if (int(wy) + int(wx)) % 3 == 0:
					win.emission_enabled = true
					win.emission = Color(1.0, 0.8, 0.4)
					win.emission_energy_multiplier = 0.8
				_box(root, Vector3(pos.x + wx, float(wy), pos.z + 8.1), Vector3(2.0, 1.6, 0.1), win)
	# Plaza: a paved square with benches + trees + bushes.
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
	# A collectible stash in the plaza.
	_interactable("stash_downtown", "collectible", Vector3(140, 0, -85), 2.0, "Pick up the stash", {"id": "stash_downtown", "value": 75.0})
	# The library + the tattoo shop (third + fourth batch places).
	_storefront(root, Vector3(110, 0, -83.5), PI, "LIBRARY", Color(0.40, 0.55, 0.35), Color(0.40, 0.55, 0.35), Color(0.25, 0.35, 0.22), "library")
	_storefront(root, Vector3(170, 0, -83.5), PI, "INK & SOUL", Color(0.15, 0.15, 0.15), Color(0.15, 0.15, 0.15), Color(0.35, 0.10, 0.10), "tattoo")
	# The black-market dealer (industrial, the better stock).
	_storefront(root, Vector3(155, 0, -96.5), 0.0, "DEALER", Color(0.10, 0.10, 0.10), Color(0.10, 0.10, 0.10), Color(0.25, 0.05, 0.05), "black_market")
	# A mural wall downtown (idea 17, first batch).
	_mural_wall(root, Vector3(120, 0, -95), 0.0, "downtown")

static func _build_lakefront(root: Node3D) -> void:
	# Lakefront — Lake Michigan (remaster pass, 23:06 CST): sand, water,
	# boardwalk, piers. At least one meaningful interaction wired to real
	# systems: the fishing pier (fish → sell at the pawn), the basketball
	# court (hoops → a bet), the boardwalk shop (the real shop economy),
	# and the benches (rest / lay low). The boat is at the pier.
	# Sand.
	_box(root, Vector3(260, 0.05, 30), Vector3(120, 0.1, 80), _mat(Color(0.80, 0.72, 0.55)))
	# The lake: a big water system east of the sand.
	_box(root, Vector3(330, -0.6, 30), Vector3(120, 0.4, 120), _mat(Color(0.03, 0.08, 0.12)))
	var water := TrenchesWaterSystem.new()
	water.water_size = Vector2(120, 120)
	water.position = Vector3(330, -0.2, 30)
	root.add_child(water)
	_label(root, "LAKE MICHIGAN", Vector3(330, 3.0, 30), 72, Color(0.85, 0.92, 1.0))
	# Boardwalk: wood planks along the sand's west edge.
	for pz in range(-5, 66, 5):
		_box(root, Vector3(205, 0.1, float(pz)), Vector3(10, 0.15, 4.5), _mat(Color(0.55, 0.40, 0.25)))
	# Two piers out into the lake.
	for px in [250.0, 270.0]:
		_box(root, Vector3(px, 0.3, 30), Vector3(4, 0.4, 40), _mat(Color(0.50, 0.38, 0.22)))
		_box(root, Vector3(px, 0.3, 52), Vector3(8, 0.4, 8), _mat(Color(0.50, 0.38, 0.22)))
	# The fishing pier: a real interaction (fish → sell at the pawn).
	_interactable("fish_pier", "fish", Vector3(250, 0, 52), 3.0, "Fish from the pier", {})
	# The basketball court: hoops (a bet, $10, win $20).
	_box(root, Vector3(215, 0.08, 10), Vector3(16, 0.1, 10), _mat(Color(0.25, 0.35, 0.55)))
	_box(root, Vector3(215, 2.5, 4.5), Vector3(0.2, 2.5, 0.2), _mat(Color(0.85, 0.85, 0.85)))
	_box(root, Vector3(215, 3.8, 4.5), Vector3(1.5, 1.0, 0.1), _mat(Color(0.85, 0.45, 0.15)))
	_interactable("hoops_lakefront", "hoops", Vector3(215, 0, 10), 3.0, "Shoot hoops ($10 bet)", {})
	# The boardwalk shop (the real shop economy).
	_storefront(root, Vector3(205, 0, 40), PI, "LAKEFRONT SNACKS", Color(0.55, 0.40, 0.25), Color(0.95, 0.75, 0.30), Color(0.20, 0.55, 0.25), "boardwalk")
	# Benches + trees + bushes.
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
	# The boat is at the pier (main spawns it here).
	_interactable("boat_lakefront", "boat", Vector3(250, 0, 48), 3.5, "Board the boat", {})
	# A collectible stash at the pier + a photo spot (Lake Shore Drive).
	_interactable("stash_lakefront", "collectible", Vector3(270, 0, 52), 2.0, "Pick up the stash", {"id": "stash_lakefront", "value": 100.0})
	_interactable("photo_lakefront", "photo_spot", Vector3(260, 0, 45), 3.0, "Photo spot — the lake + the skyline", {"district": "lakefront"})

static func _build_lake_shore_drive(root: Node3D) -> void:
	# Lake Shore Drive (23:32 CST, Part B): Chicago's lakeside highway
	# along the lakefront district. Drivable, lake on one side, skyline
	# on the other. It connects the lakefront district to downtown:
	# the road runs north-south at x = 270, from the lakefront (z = 30)
	# to downtown (z = -90), where it meets the downtown road at
	# (270, 0, -90) — the existing downtown road runs east-west at
	# z = -90, so the drive joins it there. Cruising, race routes (the
	# racing league), car meet spots (the lakefront meets), scenic photo
	# spots (the lakefront photo spot + one here).
	_road(root, Vector3(270, 0, -30), Vector3(10, 0, 140))
	# The lake on the east side (x > 275), the skyline on the west.
	_box(root, Vector3(330, -0.6, -30), Vector3(120, 0.4, 140), _mat(Color(0.03, 0.08, 0.12)))
	var water := TrenchesWaterSystem.new()
	water.water_size = Vector2(120, 140)
	water.position = Vector3(330, -0.2, -30)
	root.add_child(water)
	# A railing between the drive and the lake.
	for rz in range(-95, 36, 5):
		_box(root, Vector3(276, 0.7, float(rz)), Vector3(0.12, 1.4, 0.12), _mat(Color(0.25, 0.28, 0.32)))
	_box(root, Vector3(276, 1.35, -30), Vector3(0.1, 0.1, 130), _mat(Color(0.25, 0.28, 0.32)))
	# Center line + lamps.
	for cz in range(-90, 31, 10):
		_box(root, Vector3(270, 0.06, float(cz)), Vector3(0.3, 0.02, 3.0), _mat(Color(0.85, 0.75, 0.30)))
	for lx in [-80.0, -40.0, 0.0, 20.0]:
		_lamp_post(root, Vector3(264, 0, float(lx)))
	# The car meet spot (lakefront meets) + a scenic photo spot.
	_box(root, Vector3(270, 0.08, 20), Vector3(20, 0.1, 16), _mat(Color(0.30, 0.30, 0.32)))
	_label(root, "LAKE SHORE DRIVE", Vector3(270, 4.0, -30), 72, Color(0.95, 0.85, 0.4))
	_label(root, "CAR MEET", Vector3(270, 2.0, 20), 56, Color(0.95, 0.75, 0.30))
	_interactable("car_meet_lsd", "car_meet", Vector3(270, 0, 20), 5.0, "Lakefront car meet", {})
	_interactable("photo_lsd", "photo_spot", Vector3(274, 0, -10), 3.0, "Photo spot — the drive + the skyline", {"district": "lake_shore_drive"})
	# The drive joins downtown at (270, 0, -90) and the lakefront at (270, 0, 30).
	_interactable("stash_lsd", "collectible", Vector3(270, 0, -60), 2.0, "Pick up the stash", {"id": "stash_lsd", "value": 50.0})

# ---------------------------------------------------------------- v1.3.0 districts
static func _two_flat(parent: Node, pos: Vector3, w: float, h: float, col: Color, face_south: bool) -> void:
	# A brick two-flat: the residential workhorse of the four new
	# districts. Windows face the road: +Z when the block stands north
	# of its road (face_south), -Z when it stands south of it.
	_box(parent, Vector3(pos.x, h * 0.5, pos.z), Vector3(w, h, 10),
		_mat_tex(Textures.painted_brick(), Vector3(w * 0.25, h * 0.25, 1), 0.9, Textures.rough_map("painted_brick"), col), true)
	var wz := pos.z + 5.1 if face_south else pos.z - 5.1
	for wy in range(2, int(h), 3):
		for wx in range(-int(w / 2) + 2, int(w / 2) - 1, 4):
			_box(parent, Vector3(pos.x + float(wx), float(wy), wz), Vector3(2.0, 1.6, 0.1), _mat(Color(0.12, 0.14, 0.20)))

static func _build_humboldt_park(root: Node3D) -> void:
	# Humboldt Park (v1.3.0): north-west residential. E-W road at z=-90
	# (x -180..-100) + a connector at x=-100 up to the West Blocks road
	# (z=0) — x=-100 threads between the West Blocks apartment blocks
	# (the x=-140 line would run straight through the middle block).
	# Three two-flats, a corner market (visual only, no new business),
	# a mural wall, a payphone, a park bench pair + a stash in the park.
	_road(root, Vector3(-140, 0, -90), Vector3(80, 0, 9))
	_sidewalk(root, Vector3(-140, 0.06, -96.5), Vector3(80, 0, 4))
	_sidewalk(root, Vector3(-140, 0.06, -83.5), Vector3(80, 0, 4))
	_road(root, Vector3(-100, 0, -45), Vector3(7, 0, 90))
	_two_flat(root, Vector3(-165, 0, -105), 18.0, 12.0, Color(0.55, 0.40, 0.30), true)
	_two_flat(root, Vector3(-115, 0, -105), 18.0, 16.0, Color(0.45, 0.38, 0.32), true)
	_two_flat(root, Vector3(-140, 0, -75), 18.0, 10.0, Color(0.50, 0.45, 0.38), false)
	_storefront(root, Vector3(-165, 0, -80.5), PI, "HUMBOLDT MARKET", Color(0.45, 0.35, 0.25), Color(0.95, 0.75, 0.30), Color(0.20, 0.55, 0.25))
	# Pocket park on the south-east corner: lawn, trees, benches, stash.
	_box(root, Vector3(-115, 0.05, -60), Vector3(30, 0.1, 20), _mat(Color(0.16, 0.32, 0.14)))
	_tree(root, Vector3(-125, 0, -65))
	_tree(root, Vector3(-105, 0, -55))
	_tree(root, Vector3(-118, 0, -52))
	_bush(root, Vector3(-128, 0, -55))
	_bush(root, Vector3(-102, 0, -65))
	_box(root, Vector3(-120, 0.35, -60), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
	_box(root, Vector3(-108, 0.35, -60), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
	_interactable("bench_humboldt_1", "park_bench", Vector3(-120, 0, -60), 2.5, "Sit on the bench", {})
	_interactable("bench_humboldt_2", "park_bench", Vector3(-108, 0, -60), 2.5, "Sit on the bench", {})
	_interactable("stash_humboldt", "collectible", Vector3(-115, 0, -58), 2.0, "Pick up the stash", {"id": "stash_humboldt", "value": 50.0})
	_mural_wall(root, Vector3(-120, 0, -78), 0.0, "humboldt_park")
	_payphone(root, Vector3(-105, 0, -95.2), "humboldt_park")
	for lx in [-170.0, -140.0, -110.0]:
		_lamp_post(root, Vector3(lx, 0, -95.2))
		_lamp_post(root, Vector3(lx + 15.0, 0, -84.8))
	_parked_car(root, Vector3(-125, 0, -87.8), 0.0, Color(0.35, 0.30, 0.45))
	_label(root, "HUMBOLDT PARK", Vector3(-140, 5.0, -90), 72, Color(0.95, 0.85, 0.4))

static func _build_pilsen(root: Node3D) -> void:
	# Pilsen (v1.3.0): south-west residential, the connector between
	# West Blocks and the Waterfront. E-W road at z=90 (x -180..-100) +
	# a connector at x=-172 down to the West Blocks road (z=0) — x=-172
	# runs west of the West Blocks park lawn (x=-140 would bury the
	# road under it for 24 m). Three two-flats, a bakery storefront
	# (visual only), a mural wall, a payphone, a park + a stash.
	_road(root, Vector3(-140, 0, 90), Vector3(80, 0, 9))
	_sidewalk(root, Vector3(-140, 0.06, 83.5), Vector3(80, 0, 4))
	_sidewalk(root, Vector3(-140, 0.06, 96.5), Vector3(80, 0, 4))
	_road(root, Vector3(-172, 0, 45), Vector3(7, 0, 90))
	_two_flat(root, Vector3(-165, 0, 78), 18.0, 9.0, Color(0.50, 0.38, 0.30), true)
	_two_flat(root, Vector3(-115, 0, 78), 18.0, 11.0, Color(0.45, 0.42, 0.35), true)
	_two_flat(root, Vector3(-140, 0, 102), 18.0, 10.0, Color(0.55, 0.42, 0.32), false)
	_storefront(root, Vector3(-165, 0, 99.5), PI, "PILSEN BAKERY", Color(0.55, 0.40, 0.30), Color(0.95, 0.80, 0.40), Color(0.35, 0.20, 0.15))
	# Pocket park on the south-east corner: lawn, trees, bench, stash.
	_box(root, Vector3(-115, 0.05, 105), Vector3(30, 0.1, 14), _mat(Color(0.16, 0.32, 0.14)))
	_tree(root, Vector3(-125, 0, 108))
	_tree(root, Vector3(-105, 0, 102))
	_bush(root, Vector3(-120, 0, 102))
	_bush(root, Vector3(-108, 0, 108))
	_box(root, Vector3(-115, 0.35, 105), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
	_interactable("bench_pilsen_1", "park_bench", Vector3(-115, 0, 105), 2.5, "Sit on the bench", {})
	_interactable("stash_pilsen", "collectible", Vector3(-112, 0, 107), 2.0, "Pick up the stash", {"id": "stash_pilsen", "value": 55.0})
	_mural_wall(root, Vector3(-140, 0, 82), 0.0, "pilsen")
	_payphone(root, Vector3(-105, 0, 95.2), "pilsen")
	for lx in [-170.0, -140.0, -110.0]:
		_lamp_post(root, Vector3(lx, 0, 84.8))
		_lamp_post(root, Vector3(lx + 15.0, 0, 95.2))
	_parked_car(root, Vector3(-125, 0, 92.2), PI, Color(0.20, 0.30, 0.25))
	_label(root, "PILSEN", Vector3(-140, 5.0, 90), 72, Color(0.95, 0.85, 0.4))

static func _build_back_of_the_yards(root: Node3D) -> void:
	# Back of the Yards (v1.3.0): south-east residential + a rail spur.
	# E-W road at z=90 (x 100..180); its west end meets the Waterfront
	# quay at x=100, so the district is reachable from the promenade.
	# A short stub at x=105 dead-ends at the industrial lot's south
	# fence (z=58) — a gated service entrance, not a through-road: any
	# full N-S connector would plough through the freight building,
	# the container rows, or the chop shop. Rail spur along x=172.
	_road(root, Vector3(140, 0, 90), Vector3(80, 0, 9))
	_sidewalk(root, Vector3(140, 0.06, 83.5), Vector3(80, 0, 4))
	_sidewalk(root, Vector3(140, 0.06, 96.5), Vector3(80, 0, 4))
	_road(root, Vector3(105, 0, 75), Vector3(7, 0, 30))
	# Rail spur: ballast, two rails, ties. No trains — scenery only.
	_box(root, Vector3(172, 0.05, 90), Vector3(4, 0.1, 80), _mat(Color(0.25, 0.24, 0.22)))
	for rz in range(52, 129, 4):
		_box(root, Vector3(172, 0.12, float(rz)), Vector3(3.6, 0.06, 0.5), _mat(Color(0.35, 0.25, 0.15)))
	_box(root, Vector3(171.2, 0.18, 90), Vector3(0.15, 0.08, 80), _mat(Color(0.55, 0.56, 0.58)))
	_box(root, Vector3(172.8, 0.18, 90), Vector3(0.15, 0.08, 80), _mat(Color(0.55, 0.56, 0.58)))
	_two_flat(root, Vector3(115, 0, 78), 18.0, 9.0, Color(0.48, 0.36, 0.28), true)
	_two_flat(root, Vector3(160, 0, 78), 18.0, 11.0, Color(0.42, 0.38, 0.34), true)
	_two_flat(root, Vector3(140, 0, 102), 18.0, 10.0, Color(0.52, 0.40, 0.30), false)
	_storefront(root, Vector3(115, 0, 99.5), PI, "YARDS DELI", Color(0.40, 0.32, 0.25), Color(0.85, 0.85, 0.30), Color(0.25, 0.25, 0.25))
	_tree(root, Vector3(128, 0, 105))
	_tree(root, Vector3(155, 0, 105))
	_bush(root, Vector3(135, 0, 105))
	_bush(root, Vector3(150, 0, 105))
	# The stash sits by the rail spur, at the district's east edge.
	_interactable("stash_yards", "collectible", Vector3(168, 0, 110), 2.0, "Pick up the stash", {"id": "stash_yards", "value": 60.0})
	_payphone(root, Vector3(105, 0, 95.2), "back_of_the_yards")
	for lx in [110.0, 140.0, 170.0]:
		_lamp_post(root, Vector3(lx, 0, 84.8))
		_lamp_post(root, Vector3(lx + 5.0, 0, 95.2))
	_parked_car(root, Vector3(155, 0, 92.2), PI, Color(0.45, 0.35, 0.20))
	_label(root, "BACK OF THE YARDS", Vector3(140, 5.0, 90), 72, Color(0.95, 0.85, 0.4))

static func _build_wicker_park(root: Node3D) -> void:
	# Wicker Park (v1.3.0): north-east residential, the far edge of the
	# map — z=-195 grows the world bounds (max |z| 175 -> 195). E-W
	# road at z=-195 (x 100..180) + a connector at x=140 south to the
	# highway (z=-130): it runs EAST of the airport runway (which ends
	# at x=110) and clear of the downtown towers, so nothing is crossed.
	# Three two-flats, a bookshop storefront (visual only), a mural
	# wall, a payphone, a park + a stash.
	_road(root, Vector3(140, 0, -195), Vector3(80, 0, 9))
	_sidewalk(root, Vector3(140, 0.06, -201.5), Vector3(80, 0, 4))
	_sidewalk(root, Vector3(140, 0.06, -188.5), Vector3(80, 0, 4))
	_road(root, Vector3(140, 0, -162.5), Vector3(7, 0, 65))
	_two_flat(root, Vector3(115, 0, -207), 18.0, 10.0, Color(0.50, 0.42, 0.34), true)
	_two_flat(root, Vector3(165, 0, -207), 18.0, 12.0, Color(0.44, 0.38, 0.32), true)
	_two_flat(root, Vector3(140, 0, -183), 18.0, 9.0, Color(0.54, 0.40, 0.30), false)
	_storefront(root, Vector3(115, 0, -185.5), PI, "WICKER BOOKS", Color(0.35, 0.30, 0.40), Color(0.90, 0.70, 0.30), Color(0.20, 0.20, 0.25))
	# Pocket park on the south-east corner: lawn, trees, bench, stash.
	_box(root, Vector3(168, 0.05, -183), Vector3(20, 0.1, 14), _mat(Color(0.16, 0.32, 0.14)))
	_tree(root, Vector3(162, 0, -186))
	_tree(root, Vector3(174, 0, -180))
	_bush(root, Vector3(160, 0, -180))
	_bush(root, Vector3(176, 0, -186))
	_box(root, Vector3(168, 0.35, -183), Vector3(2.2, 0.7, 0.8), _mat(Color(0.35, 0.22, 0.12)))
	_interactable("bench_wicker_1", "park_bench", Vector3(168, 0, -183), 2.5, "Sit on the bench", {})
	_interactable("stash_wicker", "collectible", Vector3(170, 0, -181), 2.0, "Pick up the stash", {"id": "stash_wicker", "value": 55.0})
	_mural_wall(root, Vector3(125, 0, -188), 0.0, "wicker_park")
	_payphone(root, Vector3(105, 0, -189.8), "wicker_park")
	for lx in [110.0, 140.0, 170.0]:
		_lamp_post(root, Vector3(lx, 0, -200.2))
		_lamp_post(root, Vector3(lx + 5.0, 0, -189.8))
	_parked_car(root, Vector3(155, 0, -192.8), 0.0, Color(0.25, 0.25, 0.35))
	_label(root, "WICKER PARK", Vector3(140, 5.0, -195), 72, Color(0.95, 0.85, 0.4))
