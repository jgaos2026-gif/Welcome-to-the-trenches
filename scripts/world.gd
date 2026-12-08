class_name TrenchWorld
extends Node3D
## Procedural street builder (GDD §5, §6, §20; WORLD_SPEC contract).
## Little Village: 26th St from the Arch (west) to the Pink Line station (east),
## all 13 businesses, Cook County Jail at 26th & California, CTA elevated track,
## Kedzie sign, car lot, homes, alleys. Other districts reuse the same builder
## with their own business set (HOT district only — the rest run on Ledger).
## Everything is Godot primitives + code. No external assets.

var interactables: Array = []
var npc_spawns: Dictionary = {}
var player_spawn := Vector3(-34, 0, 0)
var lamp_positions: Array = []  # street-lamp head positions; the light
# pool (main.gd) recycles 3 OmniLights onto the nearest of these at night.
var interior_origins: Dictionary = {}
var _interior_lights: Dictionary = {}
var _interior_bulb_mats: Dictionary = {}
var _mats: Dictionary = {}
var district_id := "little_village"
# Lighting state (visual only): one shared window-glass material so every
# shop window lights up together at dusk, plus the lamp lights, lamp-head
# materials and the warm light-pool discs under the lamps.
var _win_mat: StandardMaterial3D = null
var _lamp_lights: Array = []
var _lamp_head_mats: Array = []
var _lamp_pool_mats: Array = []
var _last_light_hour := -1

func update_lighting(hour: int) -> void:
	# Called once per game minute from main.gd — visual only, no game logic.
	if hour == _last_light_hour:
		return
	_last_light_hour = hour
	var night := hour >= 19 or hour < 6
	var dusk := hour >= 17 and hour < 19
	if _win_mat != null:
		_win_mat.emission_enabled = night or dusk
		_win_mat.emission_energy_multiplier = 1.6 if night else (0.9 if dusk else 0.0)
	var lamp_e := 0.0
	if night:
		lamp_e = 2.2
	elif dusk:
		lamp_e = 1.4
	for l in _lamp_lights:
		(l as OmniLight3D).light_energy = lamp_e
	for m in _lamp_head_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 2.0 if lamp_e > 0.0 else 0.4
	for p in _lamp_pool_mats:
		var pm := p as StandardMaterial3D
		var c: Color = pm.albedo_color
		c.a = 0.32 if night else (0.22 if dusk else 0.08)
		pm.albedo_color = c

func _win_glass_mat() -> StandardMaterial3D:
	# Shared window glass: dark by day, warm-lit at dusk/night (see
	# update_lighting). One material for the whole street.
	if _win_mat == null:
		_win_mat = StandardMaterial3D.new()
		_win_mat.albedo_color = Color(0.10, 0.12, 0.18)
		_win_mat.roughness = 0.25
		_win_mat.emission = Color(1.0, 0.72, 0.38)
		_win_mat.emission_enabled = false
		_win_mat.emission_energy_multiplier = 1.6
	return _win_mat

func _mat(color: Color) -> StandardMaterial3D:
	var key := str(color)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	_mats[key] = m
	return m

func _mat_tex(tex: Texture2D, uv_scale: Vector3, roughness: float = 0.9, rough_tex: Texture2D = null, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key := "tex_%s_%s_%s_%s" % [tex.resource_path, str(uv_scale), str(rough_tex.resource_path if rough_tex != null else ""), str(tint)]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = uv_scale
	m.roughness = roughness
	if rough_tex != null:
		m.roughness_texture = rough_tex
	m.albedo_color = tint
	_mats[key] = m
	return m

func _box_tex(parent: Node, pos: Vector3, size: Vector3, mat: StandardMaterial3D, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		parent.add_child(body)
	return mi

func _box(parent: Node, pos: Vector3, size: Vector3, color: Color, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		parent.add_child(body)
	return mi

func _label(parent: Node, text: String, pos: Vector3, size_px: int = 64, color: Color = Color(1, 1, 1)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size_px
	l.pixel_size = 0.012
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color(0, 0, 0, 0.8)
	parent.add_child(l)
	return l

func _add_interactable(id: String, kind: String, pos: Vector3, radius: float, label: String, data: Dictionary = {}) -> void:
	interactables.append({"id": id, "kind": kind, "pos": pos, "radius": radius, "label": label, "data": data})

func clear() -> void:
	for child in get_children():
		child.queue_free()
	interactables.clear()
	npc_spawns.clear()
	interior_origins.clear()
	_interior_lights.clear()
	_interior_bulb_mats.clear()
	_lamp_lights.clear()
	_lamp_head_mats.clear()
	_lamp_pool_mats.clear()
	_last_light_hour = -1

func interior_origin(business_id: String) -> Vector3:
	return interior_origins.get(business_id, Vector3(300, 0, 0))

func set_interior_lit(business_id: String, lit: bool) -> void:
	# Interior lights stay OFF unless the player is inside (perf: one
	# OmniLight per interior would otherwise be 13 live lights).
	var lamp: OmniLight3D = _interior_lights.get(business_id, null)
	if lamp != null:
		lamp.light_energy = 1.6 if lit else 0.0
	var bmat: StandardMaterial3D = _interior_bulb_mats.get(business_id, null)
	if bmat != null:
		bmat.emission_energy_multiplier = 2.0 if lit else 0.15

func build(p_district: String) -> void:
	clear()
	district_id = p_district
	var is_lv := p_district == "little_village"
	var businesses: Array = GameData.BUSINESSES_LV if is_lv else GameData.DISTRICT_BUSINESSES_GEN
	# Ground, road, sidewalks (CC0 photo textures — see scripts/textures.gd).
	# The road is wet asphalt: glossy, clearcoated, catches the sun and lamps.
	_box_tex(self, Vector3(0, -0.15, 0), Vector3(240, 0.3, 70), _mat_tex(Textures.concrete(), Vector3(60, 18, 1), 0.95, Textures.rough_map("concrete_pavement")), true)
	_box_tex(self, Vector3(0, 0.02, 0), Vector3(200, 0.1, 8), Textures.wet_asphalt_mat(Vector3(50, 2, 1)), false)
	_box_tex(self, Vector3(0, 0.06, -5.5), Vector3(200, 0.12, 3), _mat_tex(Textures.concrete(), Vector3(50, 1, 1), 0.95, Textures.rough_map("concrete_pavement")), false)
	_box_tex(self, Vector3(0, 0.06, 5.5), Vector3(200, 0.12, 3), _mat_tex(Textures.concrete(), Vector3(50, 1, 1), 0.95, Textures.rough_map("concrete_pavement")), false)
	# Cross streets: Kedzie (x=-20) and California (x=+40), wet asphalt.
	_box_tex(self, Vector3(-20, 0.02, 0), Vector3(6, 0.1, 60), Textures.wet_asphalt_mat(Vector3(2, 15, 1)), false)
	_box_tex(self, Vector3(40, 0.02, 0), Vector3(6, 0.1, 60), Textures.wet_asphalt_mat(Vector3(2, 15, 1)), false)
	# Businesses: north side z=-11, south side z=+11.
	var north_x := [-85.0, -60.0, -35.0, -10.0, 15.0, 40.0, 65.0]
	var south_x := [-75.0, -50.0, -20.0, 5.0, 30.0, 55.0]
	for i in range(businesses.size()):
		var b: Dictionary = businesses[i]
		var north := i < north_x.size()
		var x: float = north_x[i] if north else south_x[i - north_x.size()]
		var z := -11.0 if north else 11.0
		_build_business(b, Vector3(x, 0, z), north, i)
	# Little Village Arch = the gate (west end, x=-95).
	if is_lv:
		_build_arch(Vector3(-95, 0, 0))
		_add_interactable("gate", "gate", Vector3(-95, 0, 0), 4.0, "Pass through the gate")
	else:
		_label(self, GameData.DISTRICTS[p_district]["name"], Vector3(-95, 6, 0), 96, GameData.PALETTE["neon_gold"])
	# Payphone at the station end (east, x=+92, north sidewalk).
	_box(self, Vector3(92, 0.8, -5.5), Vector3(0.5, 1.6, 0.5), Color(0.25, 0.35, 0.45), true)
	_box(self, Vector3(92, 1.5, -5.5), Vector3(0.7, 0.9, 0.35), Color(0.15, 0.20, 0.30))
	_label(self, "Payphone", Vector3(92, 2.6, -5.5), 48, Color(0.9, 0.9, 0.9))
	_add_interactable("payphone", "payphone", Vector3(92, 0, -5.5), 3.0, "Answer the payphone")
	# Mural wall on 26th St (the third tag spot: waterfront + downtown
	# are in the expanded builder). Transparent emissive quad — decals
	# do NOT work in Compatibility, per the research.
	var mw := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(8, 4, 0.3)
	mw.mesh = wm
	mw.material_override = _mat_tex(Textures.brick(Color(0.45, 0.35, 0.30)), Vector3(2, 1, 1), 0.9, Textures.rough_map("brick_wall_001"), Color(0.45, 0.35, 0.30))
	mw.position = Vector3(60, 2, -8.5)
	add_child(mw)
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
	tag.position = Vector3(60, 2, -8.3)
	tag.add_to_group("mural_tag_little_village")
	tag.visible = false
	add_child(tag)
	_label(self, "MURAL WALL — paint your tag", Vector3(60, 4.8, -8.5), 48, Color(0.95, 0.85, 0.4))
	_add_interactable("mural_little_village", "mural", Vector3(60, 0, -8.5), 3.0, "Paint your tag ($5)", {"district": "little_village"})
	# CTA Pink Line elevated track (landmark) + station.
	_build_pink_line()
	# Kedzie street sign.
	_box(self, Vector3(-20, 1.2, -5.8), Vector3(0.15, 2.4, 0.15), Color(0.3, 0.3, 0.3))
	# P2: street signs sit 1.2 m in front of the shopfront face (z=±7.0).
	# At ±7.2 they were 0.2 m BEHIND the face plane, so the building
	# swallowed the outer characters ("W 26…").
	_label(self, "S Kedzie Ave", Vector3(-20, 2.6, -5.8), 48, Color(0.95, 0.95, 0.95))
	# Cook County Jail (Little Village only) at 26th & California.
	if is_lv:
		_build_jail(Vector3(70, 0, 26))
	# Car lot (Pulaski) + homes.
	_build_car_lot(Vector3(-70, 0, 16))
	_add_interactable("home", "home", Vector3(55, 0, 7.5), 3.5, "Sleep at home")
	# Every business gets a real enterable interior (built far from the
	# street at x=300+, one per business). Rosa's keeps x=300 so existing
	# saves that park the player inside still land in the right room.
	# The city businesses + enterable places follow in the same row.
	var ordered: Array = []
	for b in businesses:
		if String(b["id"]) == "taqueria":
			ordered.push_front(b)
		else:
			ordered.append(b)
	# The city businesses + enterable places have interiors in every
	# district build — they are teleports, not street geometry, so they
	# must exist wherever the player is or entering one would land in
	# the wrong room.
	ordered.append_array(GameData.BUSINESSES_CITY)
	ordered.append_array(GameData.PLACES)
	var slot := 0
	for b in ordered:
		var origin := Vector3(300 + slot * 20, 0, 0)
		interior_origins[String(b["id"])] = origin
		_build_interior(origin, b)
		slot += 1
	# Streetlamps — every other lamp carries a real warm light (perf: 5 lights).
	var lamp_i := 0
	for x in [-80.0, -40.0, 0.0, 40.0, 80.0]:
		_build_lamp(Vector3(x, 0, -7.0), lamp_i % 2 == 0)
		_build_lamp(Vector3(x + 10.0, 0, 7.0), lamp_i % 2 == 1)
		lamp_i += 1
	# Street props: hydrants, trees, parked cars, crosswalks, signs.
	for hx in [-70.0, -30.0, 10.0, 50.0, 85.0]:
		_build_hydrant(Vector3(hx, 0, -7.0 if int(hx) % 20 == 0 else 7.0))
	for tx in [-65.0, -25.0, 25.0, 75.0]:
		_build_tree(Vector3(tx, 0, -7.0 if tx < 0.0 else 7.0))
	_build_parked_car(Vector3(-45, 0, -2.8), 0.0, Color(0.55, 0.15, 0.15))
	_build_parked_car(Vector3(-5, 0, 2.8), 3.14159, Color(0.20, 0.25, 0.35))
	_build_parked_car(Vector3(20, 0, -2.8), 0.0, Color(0.75, 0.70, 0.60))
	_build_parked_car(Vector3(55, 0, 2.8), 3.14159, Color(0.15, 0.35, 0.20))
	_build_parked_car(Vector3(80, 0, -2.8), 0.0, Color(0.35, 0.35, 0.38))
	_build_crosswalk(Vector3(-20, 0, 0))
	_build_crosswalk(Vector3(40, 0, 0))
	# W 26th St blades + a stop sign at California.
	_box(self, Vector3(-20, 1.2, 5.8), Vector3(0.15, 2.4, 0.15), Color(0.3, 0.3, 0.3))
	_label(self, "W 26th St", Vector3(-20, 2.6, 5.8), 48, Color(0.95, 0.95, 0.95))
	_box(self, Vector3(40, 1.2, 5.8), Vector3(0.15, 2.4, 0.15), Color(0.3, 0.3, 0.3))
	_label(self, "W 26th St", Vector3(40, 2.6, 5.8), 48, Color(0.95, 0.95, 0.95))
	_box(self, Vector3(43.2, 1.3, 7.2), Vector3(0.12, 2.6, 0.12), Color(0.35, 0.35, 0.35))
	var stop := MeshInstance3D.new()
	var oct := CylinderMesh.new()
	oct.top_radius = 0.45
	oct.bottom_radius = 0.45
	oct.height = 0.06
	oct.radial_segments = 8
	stop.mesh = oct
	stop.material_override = _mat(Color(0.75, 0.10, 0.10))
	stop.position = Vector3(43.2, 2.9, 7.2)
	stop.rotation_degrees = Vector3(90, 0, 22.5)
	add_child(stop)
	_label(self, "STOP", Vector3(43.2, 2.9, 7.35), 32, Color(1, 1, 1))
	# NPC spawn points.
	npc_spawns["rosa"] = Vector3(-60, 0, -7.5)
	npc_spawns["don_mateo"] = Vector3(-20, 0, 7.5)
	npc_spawns["mr_johnson"] = Vector3(5, 0, 7.5)
	npc_spawns["marta"] = Vector3(-85, 0, -7.5)
	npc_spawns["ellis"] = Vector3(40, 0, -7.5)
	npc_spawns["tony"] = Vector3(-50, 0, 7.5)
	npc_spawns["sal"] = Vector3(65, 0, -7.5)
	npc_spawns["aunt"] = Vector3(55, 0, 7.5)
	npc_spawns["mother"] = Vector3(55, 0, 7.5)
	npc_spawns["brother"] = Vector3(5, 0, 7.5)
	npc_spawns["home"] = Vector3(55, 0, 7.5)

func _build_business(b: Dictionary, pos: Vector3, north: bool, idx: int = 0) -> void:
	var h := 6.0 + (absf(pos.x) * 0.7) * 0.13
	var brick: Color = GameData.PALETTE["brick"]
	var wall_tex: Texture2D = null
	var wall_rough := "brick_wall_001"
	if String(b["type"]) == "church":
		brick = Color(0.75, 0.70, 0.60)
		wall_tex = Textures.plaster()
		wall_rough = "white_plaster_rough_01"
	elif String(b["type"]) == "auto":
		brick = Color(0.45, 0.45, 0.48)
		wall_tex = Textures.concrete_wall()
		wall_rough = "concrete_wall_001"
	elif String(b["type"]) == "apt":
		wall_tex = Textures.painted_brick()
		wall_rough = "painted_brick"
	elif idx % 3 == 2:
		# Every third storefront uses the second brick variant.
		wall_tex = Textures.brick2()
		wall_rough = "brick_wall_02"
	else:
		wall_tex = Textures.brick(brick)
	_box_tex(self, Vector3(pos.x, h / 2.0, pos.z), Vector3(18, h, 8), _mat_tex(wall_tex, Vector3(4.5, h / 4.0, 2.0), 0.9, Textures.rough_map(wall_rough), brick), true)
	# Awning — striped: main slab + two darker slats.
	_box(self, Vector3(pos.x, 3.2, pos.z + (-4.6 if north else 4.6)), Vector3(18, 0.25, 2.2), b["awn"])
	var awn_dark := Color(b["awn"]).darkened(0.35)
	_box(self, Vector3(pos.x - 6.0, 3.34, pos.z + (-4.6 if north else 4.6)), Vector3(2.4, 0.06, 2.2), awn_dark)
	_box(self, Vector3(pos.x + 6.0, 3.34, pos.z + (-4.6 if north else 4.6)), Vector3(2.4, 0.06, 2.2), awn_dark)
	# Sign backboard behind the name.
	var sign_z := pos.z + (-4.3 if north else 4.3)
	_box(self, Vector3(pos.x, h + 0.45, sign_z), Vector3(16, 1.7, 0.18), Color(0.07, 0.07, 0.09))
	# Sign.
	_label(self, String(b["name"]), Vector3(pos.x, h + 0.8, sign_z), 72, b["sign"])
	_label(self, String(b["subtitle"]), Vector3(pos.x, h + 0.1, sign_z), 40, Color(0.9, 0.9, 0.9))
	# Windows: dark glass with a frame box behind, flanking the door.
	var face_z := pos.z + (-4.05 if north else 4.05)
	for wx in [-5.5, 5.5]:
		_box(self, Vector3(pos.x + wx, 1.6, face_z), Vector3(3.6, 2.3, 0.12), Color(0.55, 0.50, 0.42))
		_box(self, Vector3(pos.x + wx, 1.6, face_z + (-0.06 if north else 0.06)), Vector3(3.2, 2.0, 0.12), Color(0.10, 0.12, 0.18))
	# Door.
	_box(self, Vector3(pos.x, 1.1, face_z), Vector3(1.6, 2.2, 0.2), Color(0.12, 0.10, 0.10))
	# Street props in front of the shop: crates + a bench.
	_props_for(pos, north)
	# Door: every business is enterable now (its interior is built in build()).
	var door_pos := Vector3(pos.x, 0, pos.z + (-7.0 if north else 7.0))
	_add_interactable("enter_" + String(b["id"]), "enter_business", door_pos, 3.5, "Enter " + String(b["name"]), {"business": b["id"]})
	# Job board: any business with jobs offers them, shop or not — the
	# community center's warehouse and office-temp jobs were unreachable
	# because this used to require shop == true.
	var jobs := GameData.jobs_for_business(String(b["id"]))
	if not jobs.is_empty():
		_add_interactable("job_" + String(b["id"]), "job", door_pos + Vector3(3.0, 0, 0), 3.0, "Work at " + String(b["name"]), {"business": b["id"]})
	if String(b["id"]) == "gym":
		_add_interactable("gym_train", "gym", door_pos + Vector3(-3.0, 0, 0), 3.0, "Train at the gym", {})
	if String(b["id"]) == "cornerstore":
		_add_interactable("atm", "atm", door_pos + Vector3(-3.0, 0, 0), 3.0, "ATM — deposit / withdraw", {})
	if String(b["id"]) == "autoshop":
		_add_interactable("gas", "gas", door_pos + Vector3(5.0, 0, 0), 3.0, "Buy gas ($%.2f/gal)" % GameData.GAS_PRICE, {})

func _props_for(pos: Vector3, north: bool) -> void:
	# Two crates + a bench on the sidewalk in front of a shop.
	var fz := pos.z + (-6.4 if north else 6.4)
	_box(self, Vector3(pos.x - 7.5, 0.35, fz), Vector3(0.7, 0.7, 0.7), Color(0.45, 0.32, 0.18), true)
	_box(self, Vector3(pos.x - 7.5, 1.05, fz), Vector3(0.6, 0.6, 0.6), Color(0.50, 0.36, 0.20))
	_box(self, Vector3(pos.x + 7.5, 0.25, fz), Vector3(1.8, 0.12, 0.5), Color(0.35, 0.22, 0.12))
	_box(self, Vector3(pos.x + 6.9, 0.12, fz), Vector3(0.12, 0.25, 0.45), Color(0.25, 0.25, 0.25))
	_box(self, Vector3(pos.x + 8.1, 0.12, fz), Vector3(0.12, 0.25, 0.45), Color(0.25, 0.25, 0.25))

func _build_arch(pos: Vector3) -> void:
	_box(self, Vector3(pos.x, 3.5, -4.5), Vector3(1.2, 7, 1.2), Color(0.85, 0.80, 0.70), true)
	_box(self, Vector3(pos.x, 3.5, 4.5), Vector3(1.2, 7, 1.2), Color(0.85, 0.80, 0.70), true)
	_box(self, Vector3(pos.x, 7.2, 0), Vector3(1.5, 1.4, 11.5), Color(0.85, 0.80, 0.70), true)
	_label(self, "Little Village", Vector3(pos.x, 8.6, 0), 96, GameData.PALETTE["neon_gold"])
	_label(self, "26th Street", Vector3(pos.x, 7.9, 0), 64, Color(1, 1, 1))

func _build_pink_line() -> void:
	# Elevated beam along the south side + pillars + station platform.
	_box(self, Vector3(0, 8.0, 14.0), Vector3(200, 1.0, 3.0), Color(0.35, 0.35, 0.38), false)
	for x in [-90.0, -60.0, -30.0, 0.0, 30.0, 60.0, 90.0]:
		_box(self, Vector3(x, 4.0, 14.0), Vector3(1.0, 8.0, 1.0), Color(0.30, 0.30, 0.33), true)
	_box(self, Vector3(95, 0.4, 10.0), Vector3(10, 0.8, 6), Color(0.62, 0.60, 0.55))
	_label(self, "CTA Pink Line — California", Vector3(95, 3.2, 10.0), 56, GameData.PALETTE["cta_pink"])
	_add_interactable("cta", "cta", Vector3(95, 0, 10.0), 4.0, "Ride the Pink Line ($%.2f)" % GameData.CTA_FARE)

func _build_jail(pos: Vector3) -> void:
	_box(self, Vector3(pos.x, 4.0, pos.z), Vector3(20, 8, 12), Color(0.55, 0.55, 0.58), true)
	_box(self, Vector3(pos.x, 8.4, pos.z), Vector3(20, 0.8, 12), Color(0.40, 0.40, 0.43))
	_label(self, "Cook County Jail", Vector3(pos.x, 9.6, pos.z - 6.2), 72, Color(0.95, 0.95, 0.95))
	_label(self, "2700 S California Ave", Vector3(pos.x, 8.9, pos.z - 6.2), 44, Color(0.9, 0.9, 0.9))
	# Fence.
	for i in range(6):
		_box(self, Vector3(pos.x - 12 + i * 4.8, 1.5, pos.z - 8.0), Vector3(0.2, 3.0, 0.2), Color(0.35, 0.35, 0.35))
	_box(self, Vector3(pos.x, 3.0, pos.z - 8.0), Vector3(24, 0.15, 0.15), Color(0.35, 0.35, 0.35))
	_add_interactable("jail_door", "jail", Vector3(pos.x, 0, pos.z - 8.0), 3.5, "Cook County Jail — visit")

func _build_interior(origin: Vector3, b: Dictionary) -> void:
	# One enterable room per business, built far from the street (x=300+);
	# the player teleports in/out. Shops get a counter + shelves + a menu
	# board; the church gets pews + an altar; apartments get a lobby.
	# The interior light stays OFF until the player steps inside (perf).
	var o := origin
	var bid := String(b["id"])
	var btype := String(b["type"])
	var is_church := btype == "church"
	var is_apt := btype == "apt"
	var is_auto := btype == "auto"
	var is_safehouse := btype == "safehouse"
	var is_police := btype == "police"
	var is_garage := btype == "garage"
	var is_terminal := btype == "terminal"
	var is_warehouse := btype == "warehouse"
	# Floor (wood for shops, concrete for the auto shop), ceiling, walls.
	var floor_tex: Texture2D = Textures.concrete() if is_auto else Textures.wood()
	var floor_rough := "concrete_pavement" if is_auto else "dark_wooden_planks"
	_box_tex(self, Vector3(o.x, -0.1, o.z), Vector3(12, 0.2, 10), _mat_tex(floor_tex, Vector3(3, 2.5, 1), 0.85, Textures.rough_map(floor_rough)), true)
	_box_tex(self, Vector3(o.x, 4.1, o.z), Vector3(12, 0.2, 10), _mat_tex(Textures.stucco(Color(0.85, 0.82, 0.75)), Vector3(3, 2.5, 1), 0.95, Textures.rough_map("beige_wall_001")), false)
	var wall_tex: Texture2D
	var wall_rough := "brick_wall_001"
	var wall_tint: Color = GameData.PALETTE["brick"]
	if is_church:
		wall_tex = Textures.plaster()
		wall_rough = "white_plaster_rough_01"
		wall_tint = Color(0.88, 0.85, 0.78)
	elif is_apt:
		wall_tex = Textures.painted_brick()
		wall_rough = "painted_brick"
		wall_tint = Color(0.78, 0.74, 0.68)
	elif is_auto:
		wall_tex = Textures.concrete_wall()
		wall_rough = "concrete_wall_001"
		wall_tint = Color(0.65, 0.65, 0.66)
	else:
		wall_tex = Textures.brick(GameData.PALETTE["brick"])
	_box_tex(self, Vector3(o.x, 2.0, o.z - 5.0), Vector3(12, 4.2, 0.3), _mat_tex(wall_tex, Vector3(3, 1, 1), 0.9, Textures.rough_map(wall_rough), wall_tint), true)
	_box_tex(self, Vector3(o.x, 2.0, o.z + 5.0), Vector3(12, 4.2, 0.3), _mat_tex(wall_tex, Vector3(3, 1, 1), 0.9, Textures.rough_map(wall_rough), wall_tint), true)
	_box_tex(self, Vector3(o.x - 6.0, 2.0, o.z), Vector3(0.3, 4.2, 10), _mat_tex(wall_tex, Vector3(2.5, 1, 1), 0.9, Textures.rough_map(wall_rough), wall_tint), true)
	_box_tex(self, Vector3(o.x + 6.0, 2.0, o.z), Vector3(0.3, 4.2, 10), _mat_tex(wall_tex, Vector3(2.5, 1, 1), 0.9, Textures.rough_map(wall_rough), wall_tint), true)
	if is_church:
		# Pews + altar.
		for pz in [-2.5, -0.5, 1.5]:
			_box(self, Vector3(o.x, 0.3, o.z + pz), Vector3(8, 0.6, 0.6), Color(0.40, 0.28, 0.16), true)
			_box(self, Vector3(o.x, 0.55, o.z + pz + 0.45), Vector3(8, 0.5, 0.12), Color(0.40, 0.28, 0.16))
		_box(self, Vector3(o.x, 0.6, o.z - 3.5), Vector3(3.0, 1.2, 1.0), Color(0.85, 0.82, 0.75), true)
		_box(self, Vector3(o.x, 1.5, o.z - 4.7), Vector3(0.25, 1.0, 0.25), Color(0.85, 0.75, 0.35))
		_box(self, Vector3(o.x, 1.5, o.z - 4.7), Vector3(0.7, 0.25, 0.25), Color(0.85, 0.75, 0.35))
		_label(self, "Mass Sun 9 AM  •  All are welcome", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.95, 0.90, 0.75))
	elif is_apt:
		# Lobby: front desk + bench + mailboxes.
		_box(self, Vector3(o.x, 0.55, o.z - 3.0), Vector3(6, 1.1, 1.0), Color(0.45, 0.38, 0.30), true)
		_box(self, Vector3(o.x + 3.5, 0.3, o.z + 1.5), Vector3(2.0, 0.6, 0.7), Color(0.35, 0.22, 0.12))
		for mx in [-4.0, -3.0, -2.0, -1.0]:
			_box(self, Vector3(o.x + mx, 1.6, o.z - 4.7), Vector3(0.8, 1.0, 0.25), Color(0.55, 0.50, 0.42))
		_label(self, "Office  •  Rent due weekly", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.90, 0.85, 0.70))
	elif is_safehouse:
		# Safe house: a bed, a wardrobe (change outfit), a save desk.
		_box(self, Vector3(o.x - 3.0, 0.3, o.z - 2.0), Vector3(2.2, 0.6, 3.2), Color(0.35, 0.25, 0.45), true)
		_box(self, Vector3(o.x - 3.0, 0.65, o.z - 3.2), Vector3(1.8, 0.3, 0.6), Color(0.85, 0.85, 0.80))
		_box(self, Vector3(o.x + 4.5, 1.0, o.z - 4.0), Vector3(1.6, 2.0, 0.8), Color(0.45, 0.30, 0.20), true)
		_box(self, Vector3(o.x + 2.0, 0.4, o.z + 2.5), Vector3(2.4, 0.08, 1.2), Color(0.55, 0.50, 0.42))
		_label(self, "Safe house — sleep, save, change your look", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.90, 0.85, 0.70))
	elif is_police:
		# Police station: front desk, holding cells (barred), evidence shelves.
		_box(self, Vector3(o.x, 0.55, o.z - 2.0), Vector3(8, 1.1, 1.2), Color(0.25, 0.30, 0.45), true)
		_label(self, "CPD — FRONT DESK", Vector3(o.x, 2.6, o.z - 4.7), 44, Color(0.85, 0.85, 0.95))
		for cx in [-4.0, 2.0]:
			_box(self, Vector3(o.x + cx, 1.0, o.z + 3.0), Vector3(2.6, 2.0, 0.15), Color(0.20, 0.20, 0.22), true)
			for k in range(5):
				_box(self, Vector3(o.x + cx - 1.0 + k * 0.5, 1.0, o.z + 2.9), Vector3(0.08, 2.0, 0.08), Color(0.60, 0.60, 0.62))
			_label(self, "HOLDING", Vector3(o.x + cx, 2.4, o.z + 2.8), 36, Color(0.95, 0.85, 0.4))
		for sx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			_box(self, Vector3(o.x + sx, 1.8, o.z - 4.6), Vector3(1.4, 0.12, 0.6), Color(0.5, 0.35, 0.2))
			_box(self, Vector3(o.x + sx, 2.1, o.z - 4.6), Vector3(0.9, 0.5, 0.4), Color(0.70, 0.65, 0.45))
		_label(self, "EVIDENCE", Vector3(o.x, 2.8, o.z - 4.7), 36, Color(0.95, 0.85, 0.4))
	elif is_garage:
		# Garage bay: concrete floor, tool bench, tire stack, lift posts.
		_box(self, Vector3(o.x - 4.5, 0.45, o.z - 3.5), Vector3(2.0, 0.9, 1.0), Color(0.35, 0.35, 0.38), true)
		for ty in [0.0, 0.7, 1.4]:
			var tire := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.35
			tc.bottom_radius = 0.35
			tc.height = 0.22
			tire.mesh = tc
			tire.material_override = _mat(Color(0.06, 0.06, 0.07))
			tire.position = Vector3(o.x + 4.5, 0.11 + ty, o.z - 3.5)
			add_child(tire)
		for lx in [-2.0, 2.0]:
			_box(self, Vector3(o.x + lx, 1.0, o.z), Vector3(0.3, 2.0, 0.3), Color(0.80, 0.65, 0.20), true)
		_label(self, "GARAGE — store, retrieve, customize", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.90, 0.85, 0.70))
	elif is_terminal:
		# Airport terminal: ticket counter + waiting seats + departure board.
		_box(self, Vector3(o.x, 0.55, o.z - 3.0), Vector3(8, 1.1, 1.2), Color(0.30, 0.45, 0.65), true)
		_box(self, Vector3(o.x - 3.5, 2.6, o.z - 4.8), Vector3(3.2, 1.2, 0.1), Color(0.10, 0.08, 0.06))
		_label(self, "DEPARTURES  •  RUNWAY 1  •  ON TIME", Vector3(o.x - 3.5, 2.6, o.z - 4.7), 36, Color(0.40, 0.85, 0.45))
		for sx in [-3.0, 0.0, 3.0]:
			_box(self, Vector3(o.x + sx, 0.3, o.z + 1.5), Vector3(2.2, 0.6, 0.7), Color(0.25, 0.35, 0.55))
		_label(self, "Tickets $25 — a Flight Pass is the ticket to fly", Vector3(o.x, 2.8, o.z - 4.7), 36, Color(0.90, 0.85, 0.70))
	elif is_warehouse:
		# Warehouse: pallets + shelves, no counter — work, not shopping.
		for px in [-3.5, 0.0, 3.5]:
			_box(self, Vector3(o.x + px, 0.5, o.z - 2.0), Vector3(2.2, 1.0, 2.2), Color(0.55, 0.45, 0.30), true)
			_box(self, Vector3(o.x + px, 1.2, o.z - 2.0), Vector3(1.8, 0.4, 1.8), Color(0.70, 0.60, 0.40))
		for sx in [-4.0, 4.0]:
			_box(self, Vector3(o.x + sx, 1.8, o.z - 4.6), Vector3(1.4, 0.12, 0.6), Color(0.5, 0.35, 0.2))
			_box(self, Vector3(o.x + sx, 2.1, o.z - 4.6), Vector3(1.2, 0.5, 0.4), Color(0.60, 0.55, 0.45))
		_label(self, "WAREHOUSE — loading dock", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.90, 0.85, 0.70))
	else:
		# Counter (the owner/clerk works behind it).
		_box(self, Vector3(o.x, 0.55, o.z - 3.0), Vector3(8, 1.1, 1.2), Color(0.45, 0.30, 0.18), true)
		_box_tex(self, Vector3(o.x, 1.15, o.z - 3.0), Vector3(8, 0.1, 1.4), _mat_tex(Textures.wood(), Vector3(2, 0.4, 1), 0.85, Textures.rough_map("dark_wooden_planks")), false)
		# Shelves with goods along the back wall.
		for sx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			_box(self, Vector3(o.x + sx, 1.8, o.z - 4.6), Vector3(1.4, 0.12, 0.6), Color(0.5, 0.35, 0.2))
			for k in range(3):
				var gc: Color = [Color(0.8, 0.3, 0.2), Color(0.2, 0.6, 0.3), Color(0.9, 0.7, 0.2)][k]
				_box(self, Vector3(o.x + sx - 0.45 + k * 0.45, 2.1, o.z - 4.6), Vector3(0.35, 0.5, 0.4), gc)
		# Menu / price board on the back wall + stools at the counter.
		var board_text := ""
		if bid == "taqueria":
			board_text = "TACOS  $3  •  AL PASTOR  $9  •  CONCHA  $2"
		else:
			var parts: Array = []
			for it in GameData.items_for_business(bid):
				if parts.size() >= 3:
					break
				parts.append("%s  $%.0f" % [String(it["name"]).to_upper(), float(it["price"])])
			board_text = "  •  ".join(parts) if not parts.is_empty() else String(b["subtitle"]).to_upper()
		_box(self, Vector3(o.x - 3.5, 2.6, o.z - 4.8), Vector3(3.2, 1.2, 0.1), Color(0.10, 0.08, 0.06))
		_label(self, board_text, Vector3(o.x - 3.5, 2.6, o.z - 4.7), 36, Color(0.95, 0.75, 0.35))
		for stx in [-2.5, 0.0, 2.5]:
			_box(self, Vector3(o.x + stx, 0.35, o.z - 1.6), Vector3(0.45, 0.7, 0.45), Color(0.30, 0.15, 0.10))
	if bid == "taqueria":
		# History Wall (idea 19, batch 3): photos of the block through
		# the years — the player's deeds add photos to it (visible legacy).
		_box(self, Vector3(o.x + 5.7, 2.2, o.z), Vector3(0.12, 2.0, 3.2), Color(0.15, 0.20, 0.25))
		_label(self, "HISTORY WALL", Vector3(o.x + 5.7, 3.6, o.z), 36, Color(0.95, 0.85, 0.4))
		for py in [-0.8, 0.0, 0.8]:
			_box(self, Vector3(o.x + 5.7, 2.2 + py, o.z - 1.0), Vector3(0.06, 0.6, 0.8), Color(0.85, 0.75, 0.55))
		_add_interactable("interior_history_" + bid, "interior_history", Vector3(o.x + 5.0, 0, o.z), 3.0, "Look at the History Wall", {"business": bid})
		# Tables + chairs (Rosa's dining room).
		for tx in [-3.5, 0.0, 3.5]:
			_box_tex(self, Vector3(o.x + tx, 0.4, o.z + 1.5), Vector3(1.6, 0.08, 1.6), _mat_tex(Textures.wood(), Vector3(0.5, 0.5, 1), 0.85, Textures.rough_map("dark_wooden_planks")), false)
			_box(self, Vector3(o.x + tx, 0.2, o.z + 1.5), Vector3(0.12, 0.4, 0.12), Color(0.3, 0.2, 0.12))
			_box(self, Vector3(o.x + tx - 1.3, 0.25, o.z + 1.5), Vector3(0.5, 0.5, 0.5), Color(0.55, 0.25, 0.2))
			_box(self, Vector3(o.x + tx + 1.3, 0.25, o.z + 1.5), Vector3(0.5, 0.5, 0.5), Color(0.25, 0.35, 0.55))
	if bid == "community":
		# Job board on the side wall + folding tables.
		_box(self, Vector3(o.x - 5.7, 2.2, o.z), Vector3(0.12, 1.6, 3.0), Color(0.15, 0.25, 0.35))
		_label(self, "JOB BOARD", Vector3(o.x - 5.6, 2.2, o.z), 44, Color(0.95, 0.85, 0.4))
		for tx in [-3.5, 3.5]:
			_box(self, Vector3(o.x + tx, 0.4, o.z + 1.5), Vector3(2.4, 0.08, 1.2), Color(0.55, 0.50, 0.42))
	if bid == "discos":
		# Speaker stacks (shop_detail_builder idea): the shop's sound.
		for sx in [-4.6, 4.6]:
			_box(self, Vector3(o.x + sx, 0.9, o.z - 3.8), Vector3(0.85, 1.8, 0.8), Color(0.08, 0.08, 0.10), true)
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(0.35, 0.55, 1.0) if sx < 0.0 else Color(0.95, 0.35, 0.65)
			glow.emission_enabled = true
			glow.emission = Color(0.35, 0.55, 1.0) if sx < 0.0 else Color(0.95, 0.35, 0.65)
			glow.emission_energy_multiplier = 0.5
			_box_tex(self, Vector3(o.x + sx, 1.4, o.z - 3.35), Vector3(0.5, 0.5, 0.08), glow)
		# The bar games (encyclopedia: gambling + sports): a pool table,
		# a dartboard, and the dice table.
		_box(self, Vector3(o.x - 3.0, 0.4, o.z + 1.0), Vector3(2.4, 0.8, 1.2), Color(0.10, 0.35, 0.15), true)
		_box(self, Vector3(o.x + 3.0, 2.0, o.z - 4.7), Vector3(1.0, 1.0, 0.1), Color(0.85, 0.85, 0.80))
		_box(self, Vector3(o.x + 3.0, 2.0, o.z - 4.65), Vector3(0.3, 0.3, 0.05), Color(0.85, 0.25, 0.15))
		_label(self, "DICE • DARTS • POOL", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.95, 0.75, 0.35))
	if bid == "clinic":
		# An exam bed + a medicine cabinet.
		_box(self, Vector3(o.x - 3.0, 0.4, o.z - 1.0), Vector3(2.0, 0.8, 3.0), Color(0.85, 0.88, 0.90), true)
		_box(self, Vector3(o.x + 4.5, 1.5, o.z - 4.6), Vector3(1.5, 1.0, 0.4), Color(0.70, 0.75, 0.80))
		_label(self, "ST. ANTHONY CLINIC — walk-ins welcome", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.90, 0.90, 0.95))
	if bid == "library":
		# Book shelves + a computer row.
		for sx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			_box(self, Vector3(o.x + sx, 1.2, o.z - 4.6), Vector3(1.4, 2.4, 0.5), Color(0.35, 0.25, 0.15), true)
			for k in range(3):
				var bc: Color = [Color(0.8, 0.3, 0.2), Color(0.2, 0.6, 0.3), Color(0.9, 0.7, 0.2)][k]
				_box(self, Vector3(o.x + sx - 0.4 + k * 0.4, 1.5, o.z - 4.3), Vector3(0.3, 0.5, 0.3), bc)
		_box(self, Vector3(o.x + 3.0, 0.4, o.z + 1.5), Vector3(2.0, 0.8, 0.8), Color(0.25, 0.30, 0.35))
		_label(self, "LITTLE VILLAGE LIBRARY — quiet, please", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.85, 0.90, 0.75))
	if bid == "barbershop":
		# Two barber chairs + mirrors. Neutral ground: no violence inside.
		for cx in [-2.0, 2.0]:
			_box(self, Vector3(o.x + cx, 0.4, o.z - 1.0), Vector3(0.9, 0.8, 0.9), Color(0.25, 0.25, 0.30), true)
			var mirror := StandardMaterial3D.new()
			mirror.albedo_color = Color(0.75, 0.80, 0.85)
			mirror.metallic = 0.9
			mirror.roughness = 0.05
			_box_tex(self, Vector3(o.x + cx, 2.0, o.z - 4.7), Vector3(1.2, 1.4, 0.1), mirror)
		_label(self, "FRESH CUTS — neutral ground", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.85, 0.90, 1.0))
	if bid == "tattoo":
		# A tattoo chair + an ink station.
		_box(self, Vector3(o.x - 2.0, 0.4, o.z - 1.0), Vector3(1.0, 0.8, 2.0), Color(0.15, 0.15, 0.18), true)
		_box(self, Vector3(o.x + 3.0, 0.5, o.z - 2.0), Vector3(1.2, 1.0, 0.6), Color(0.35, 0.35, 0.38))
		_label(self, "INK & SOUL — every mark means something", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.95, 0.85, 0.70))
	if bid == "lavanderia":
		# Washer row along the side wall (shop_detail_builder idea).
		for i in range(3):
			_box(self, Vector3(o.x - 5.2, 0.55, o.z - 1.5 + i * 1.5), Vector3(0.95, 1.1, 0.95), Color(0.86, 0.88, 0.90), true)
			var door_mat := StandardMaterial3D.new()
			door_mat.albedo_color = Color(0.15, 0.20, 0.28)
			door_mat.metallic = 0.6
			door_mat.roughness = 0.15
			_box_tex(self, Vector3(o.x - 4.7, 0.55, o.z - 1.5 + i * 1.5), Vector3(0.08, 0.5, 0.5), door_mat)
	# Hanging light + warm interior light. OFF until the player steps
	# inside — see set_interior_lit() (perf: one light per interior).
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(o.x, 3.4, o.z)
	lamp.light_color = Color(1, 0.85, 0.6)
	lamp.light_energy = 0.0
	lamp.omni_range = 12.0
	add_child(lamp)
	_interior_lights[bid] = lamp
	var bulb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.18
	sph.height = 0.36
	bulb.mesh = sph
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1, 0.9, 0.6)
	bmat.emission_enabled = true
	bmat.emission = Color(1, 0.85, 0.5)
	bmat.emission_energy_multiplier = 0.15
	bulb.material_override = bmat
	bulb.position = Vector3(o.x, 3.4, o.z)
	add_child(bulb)
	_interior_bulb_mats[bid] = bmat
	_label(self, "%s — %s" % [String(b["name"]), String(b["subtitle"])], Vector3(o.x, 3.6, o.z - 4.7), 56, b["sign"])
	# Interactables inside.
	# The car shop has no counter stock — its counter is the car panel.
	if bool(b.get("shop", false)) and bid != "carshop":
		_add_interactable("interior_counter_" + bid, "interior_counter", Vector3(o.x, 0, o.z - 3.0), 3.0, "Order at the counter", {"business": bid})
	if not GameData.jobs_for_business(bid).is_empty():
		_add_interactable("interior_jobs_" + bid, "interior_jobs", Vector3(o.x - 5.0, 0, o.z), 3.0, "Check the job board", {"business": bid})
	if is_church:
		_add_interactable("interior_reflect_" + bid, "interior_reflect", Vector3(o.x, 0, o.z - 1.0), 3.0, "Sit and reflect", {"business": bid})
	if is_apt or is_safehouse:
		_add_interactable("interior_sleep_" + bid, "interior_sleep", Vector3(o.x, 0, o.z - 3.0), 3.0, "Rest here", {"business": bid})
	if is_safehouse:
		_add_interactable("interior_save_" + bid, "interior_save", Vector3(o.x + 2.0, 0, o.z + 2.5), 3.0, "Save the game", {"business": bid})
		_add_interactable("interior_outfit_" + bid, "interior_outfit", Vector3(o.x + 4.5, 0, o.z - 4.0), 3.0, "Change outfit", {"business": bid})
		# The home loop (23:23 CST, feature 4): stash cash (the ATM),
		# check the block (the Street tab), the planning board (heists),
		# upgrades, the mailbox (letters), and housecleaning (23:32 CST).
		_add_interactable("interior_stash_" + bid, "interior_stash", Vector3(o.x - 2.0, 0, o.z + 2.5), 3.0, "Stash cash (ATM)", {"business": bid})
		_add_interactable("interior_block_" + bid, "interior_block", Vector3(o.x + 2.0, 0, o.z - 4.0), 3.0, "Check the block", {"business": bid})
		_add_interactable("interior_board_" + bid, "interior_board", Vector3(o.x - 4.5, 0, o.z + 1.0), 3.0, "Heist planning board", {"business": bid})
		_add_interactable("interior_upgrades_" + bid, "interior_upgrades", Vector3(o.x + 4.5, 0, o.z + 1.0), 3.0, "Safehouse upgrades", {"business": bid})
		_add_interactable("interior_mailbox_" + bid, "interior_mailbox", Vector3(o.x, 0, o.z + 4.0), 3.0, "Check the mailbox", {"business": bid})
		_add_interactable("interior_clean_" + bid, "interior_clean", Vector3(o.x - 2.0, 0, o.z - 4.0), 3.0, "Clean the home ($5, 30 min)", {"business": bid})
		# A baby on the block (idea 11, batch 4): a crib in the corner
		# when the flag is set — the safehouse changes with a little one.
		var crib := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.2, 0.6, 0.7)
		crib.mesh = cm
		crib.material_override = _mat(Color(0.75, 0.65, 0.5))
		crib.position = Vector3(o.x - 4.5, 0.3, o.z + 3.5)
		crib.add_to_group("baby_crib")
		crib.visible = bool(Game.world.get("baby_on_block", false))
		add_child(crib)
	if is_police:
		_add_interactable("interior_fine_" + bid, "interior_fine", Vector3(o.x, 0, o.z - 2.0), 3.0, "Pay a fine at the desk", {"business": bid})
		_add_interactable("interior_surrender_" + bid, "interior_surrender", Vector3(o.x, 0, o.z - 2.0), 3.0, "Surrender (turn yourself in)", {"business": bid})
		# Impounded cars + the evidence room (destroy evidence, cut heat).
		_add_interactable("interior_impound_" + bid, "interior_impound", Vector3(o.x + 4.5, 0, o.z), 3.0, "Impound lot", {"business": bid})
		_add_interactable("interior_evidence_" + bid, "interior_evidence", Vector3(o.x - 4.5, 0, o.z), 3.0, "Evidence room", {"business": bid})
	if bid == "discos":
		# The bar games (encyclopedia: gambling + sports): dice, darts, pool.
		_add_interactable("interior_dice_" + bid, "interior_dice", Vector3(o.x - 3.0, 0, o.z - 1.0), 3.0, "Shoot dice ($10)", {"business": bid})
		_add_interactable("interior_darts_" + bid, "interior_darts", Vector3(o.x + 3.0, 0, o.z - 1.0), 3.0, "Throw darts ($5)", {"business": bid})
		_add_interactable("interior_pool_" + bid, "interior_pool", Vector3(o.x, 0, o.z + 1.5), 3.0, "Play pool ($10)", {"business": bid})
	if bid == "clinic":
		_add_interactable("interior_treat_" + bid, "interior_treat", Vector3(o.x, 0, o.z - 2.0), 3.0, "Treat an injury", {"business": bid})
	if bid == "library":
		_add_interactable("interior_read_" + bid, "interior_read", Vector3(o.x, 0, o.z - 2.0), 3.0, "Read (knowledge +1)", {"business": bid})
		_add_interactable("interior_research_" + bid, "interior_research", Vector3(o.x + 3.0, 0, o.z - 2.0), 3.0, "Research on the computers", {"business": bid})
	if bid == "barbershop":
		_add_interactable("interior_cut_" + bid, "interior_cut", Vector3(o.x, 0, o.z - 2.0), 3.0, "Get a cut ($15)", {"business": bid})
		_add_interactable("interior_gossip_" + bid, "interior_gossip", Vector3(o.x + 3.0, 0, o.z - 2.0), 3.0, "Hear the gossip", {"business": bid})
	if bid == "tattoo":
		_add_interactable("interior_ink_" + bid, "interior_ink", Vector3(o.x, 0, o.z - 2.0), 3.0, "Get ink ($80)", {"business": bid})
	if is_garage:
		_add_interactable("interior_store_car_" + bid, "interior_store_car", Vector3(o.x - 2.0, 0, o.z), 3.5, "Store the current car", {"business": bid})
		_add_interactable("interior_retrieve_car_" + bid, "interior_retrieve_car", Vector3(o.x + 2.0, 0, o.z), 3.5, "Retrieve a stored car", {"business": bid})
		_add_interactable("interior_customize_" + bid, "interior_customize", Vector3(o.x - 4.5, 0, o.z - 3.5), 3.0, "Customize a stored car", {"business": bid})
	if bid == "carshop":
		_add_interactable("interior_cars_" + bid, "interior_cars", Vector3(o.x, 0, o.z - 3.0), 3.0, "Buy a car", {"business": bid})
		_add_interactable("interior_customize_" + bid, "interior_customize", Vector3(o.x - 4.5, 0, o.z - 3.5), 3.0, "Customize a stored car", {"business": bid})
	if is_terminal:
		_add_interactable("interior_reflect_" + bid, "interior_reflect", Vector3(o.x, 0, o.z + 1.5), 3.0, "Sit in the waiting area", {"business": bid})
	_add_interactable("interior_exit_" + bid, "interior_exit", Vector3(o.x, 0, o.z + 4.5), 3.0, "Step outside", {"business": bid})
	npc_spawns[bid + "_interior"] = Vector3(o.x, 0, o.z - 4.0)

func _build_car_lot(pos: Vector3) -> void:
	_box(self, Vector3(pos.x, 0.05, pos.z), Vector3(24, 0.1, 12), Color(0.30, 0.30, 0.32))
	_label(self, "Used Cars — Pulaski Lot", Vector3(pos.x, 3.0, pos.z + 5.0), 56, GameData.PALETTE["neon_gold"])
	_add_interactable("car_lot", "car_lot", Vector3(pos.x, 0, pos.z), 5.0, "Buy a car — Tired Sedan $2,500")

func _build_lamp(pos: Vector3, with_light: bool = false) -> void:
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 5.0
	pole.mesh = cyl
	pole.material_override = _mat(Color(0.20, 0.20, 0.22))
	pole.position = pos + Vector3(0, 2.5, 0)
	add_child(pole)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = GameData.PALETTE["neon_gold"]
	head_mat.emission_enabled = true
	head_mat.emission = GameData.PALETTE["neon_gold"]
	head_mat.emission_energy_multiplier = 1.5
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.5, 0.25, 0.9)
	head.mesh = hb
	head.material_override = head_mat
	head.position = pos + Vector3(0, 5.1, 0)
	add_child(head)
	lamp_positions.append(pos)
	if with_light:
		# Real warm pool of light on the sidewalk (no shadows — phone budget).
		var lamp_light := OmniLight3D.new()
		lamp_light.position = pos + Vector3(0, 4.9, 0)
		lamp_light.light_color = Color(1.0, 0.78, 0.45)
		lamp_light.light_energy = 1.4
		lamp_light.omni_range = 10.0
		lamp_light.shadow_enabled = false
		add_child(lamp_light)

func _build_hydrant(pos: Vector3) -> void:
	# Red fire hydrant on the sidewalk.
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.19
	cyl.height = 0.75
	body.mesh = cyl
	body.material_override = _mat(Color(0.75, 0.12, 0.10))
	body.position = pos + Vector3(0, 0.38, 0)
	add_child(body)
	var cap := MeshInstance3D.new()
	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.17
	cap_mesh.height = 0.34
	cap.mesh = cap_mesh
	cap.material_override = _mat(Color(0.75, 0.12, 0.10))
	cap.position = pos + Vector3(0, 0.82, 0)
	add_child(cap)

func _build_tree(pos: Vector3) -> void:
	# Sidewalk tree: brown trunk + green canopy.
	var trunk := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = 0.10
	tcyl.bottom_radius = 0.14
	tcyl.height = 1.8
	trunk.mesh = tcyl
	trunk.material_override = _mat(Color(0.35, 0.22, 0.12))
	trunk.position = pos + Vector3(0, 0.9, 0)
	add_child(trunk)
	var leaf_col := Color(0.16, 0.38, 0.14)
	for off in [Vector3(0, 2.3, 0), Vector3(0.35, 1.9, 0.2)]:
		var leaf := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.85
		sm.height = 1.7
		leaf.mesh = sm
		leaf.material_override = _mat(leaf_col)
		leaf.position = pos + off
		add_child(leaf)

func _build_parked_car(pos: Vector3, rot_y: float, paint: Color) -> void:
	# Parked car: clearcoat paint body, glass cabin, 4 wheels with rims,
	# bumpers, headlights + taillights (realistic_car_visuals values).
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = rot_y
	add_child(car)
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
	cb.size = Vector3(1.7, 0.55, 2.2)
	cabin.mesh = cb
	cabin.material_override = glass
	cabin.position = Vector3(0, 1.12, -0.15)
	car.add_child(cabin)
	for wx in [-0.95, 0.95]:
		for wz in [-1.45, 1.45]:
			var wheel := MeshInstance3D.new()
			var wc := CylinderMesh.new()
			wc.top_radius = 0.35
			wc.bottom_radius = 0.35
			wc.height = 0.25
			wheel.mesh = wc
			wheel.material_override = _mat(Color(0.05, 0.05, 0.06))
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
		_box_tex(car, Vector3(hx, 0.62, -2.22), Vector3(0.38, 0.16, 0.08), hl)
		_box_tex(car, Vector3(hx, 0.66, 2.22), Vector3(0.42, 0.16, 0.08), tl)
	_box(car, Vector3(0, 0.36, -2.22), Vector3(1.96, 0.24, 0.22), Color(0.09, 0.09, 0.10))
	_box(car, Vector3(0, 0.36, 2.22), Vector3(1.96, 0.24, 0.22), Color(0.09, 0.09, 0.10))
	var sbody := StaticBody3D.new()
	sbody.collision_layer = 1
	sbody.collision_mask = 0
	sbody.position = pos + Vector3(0, 0.6, 0)
	sbody.rotation.y = rot_y
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.0, 1.2, 4.4)
	shape.shape = bs
	sbody.add_child(shape)
	add_child(sbody)

func _build_crosswalk(pos: Vector3) -> void:
	# White stripes across the road (road runs along X; stripes span Z).
	for i in range(7):
		_box(self, Vector3(pos.x - 4.2 + i * 1.4, 0.06, pos.z), Vector3(0.7, 0.02, 6.0), Color(0.92, 0.92, 0.90))
