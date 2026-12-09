class_name TrenchWorld
extends Node3D







var interactables: Array = []
var npc_spawns: Dictionary = {}
var player_spawn: = Vector3(-34, 0, 0)
var lamp_positions: Array = []

var interior_origins: Dictionary = {}
var _interior_lights: Dictionary = {}
var _interior_bulb_mats: Dictionary = {}
var _mats: Dictionary = {}
var district_id: = "little_village"



var _win_mat: StandardMaterial3D = null
var _lamp_lights: Array = []
var _lamp_head_mats: Array = []
var _lamp_pool_mats: Array = []
var _last_light_hour: = -1

func update_lighting(hour: int) -> void :

	if hour == _last_light_hour:
		return
	_last_light_hour = hour
	var night: = hour >= 19 or hour < 6
	var dusk: = hour >= 17 and hour < 19
	TrenchesStreetKit.set_night(1.0 if night else (0.5 if dusk else 0.0))
	CityExpansion.set_night(night or dusk)
	if _win_mat != null:
		_win_mat.emission_enabled = night or dusk
		_win_mat.emission_energy_multiplier = 1.6 if night else (0.9 if dusk else 0.0)
	var lamp_e: = 0.0
	if night:
		lamp_e = 2.2
	elif dusk:
		lamp_e = 1.4
	for l in _lamp_lights:
		(l as OmniLight3D).light_energy = lamp_e
		(l as OmniLight3D).visible = lamp_e > 0.0  # v1.2: zero-energy lights still cost a pass in GL Compatibility
	for m in _lamp_head_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 2.0 if lamp_e > 0.0 else 0.4
	for p in _lamp_pool_mats:
		var pm: = p as StandardMaterial3D
		var c: Color = pm.albedo_color
		c.a = 0.32 if night else (0.22 if dusk else 0.08)
		pm.albedo_color = c

func _win_glass_mat() -> StandardMaterial3D:


	if _win_mat == null:
		_win_mat = StandardMaterial3D.new()
		_win_mat.albedo_color = Color(0.1, 0.12, 0.18)
		_win_mat.roughness = 0.25
		_win_mat.emission = Color(1.0, 0.72, 0.38)
		_win_mat.emission_enabled = false
		_win_mat.emission_energy_multiplier = 1.6
	return _win_mat

func _mat(color: Color) -> StandardMaterial3D:
	var key: = str(color)
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	_mats[key] = m
	return m

func _mat_tex(tex: Texture2D, uv_scale: Vector3, roughness: float = 0.9, rough_tex: Texture2D = null, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key: = "tex_%s_%s_%s_%s" % [tex.resource_path, str(uv_scale), str(rough_tex.resource_path if rough_tex != null else ""), str(tint)]
	if _mats.has(key):
		return _mats[key]
	var m: = StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = uv_scale
	m.roughness = roughness
	if rough_tex != null:
		m.roughness_texture = rough_tex
	m.albedo_color = tint
	_mats[key] = m
	return m

func _box_tex(parent: Node, pos: Vector3, size: Vector3, mat: StandardMaterial3D, collide: bool = false) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body: = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		var shape: = CollisionShape3D.new()
		var bs: = BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		parent.add_child(body)
	return mi

func _box(parent: Node, pos: Vector3, size: Vector3, color: Color, collide: bool = false) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body: = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		var shape: = CollisionShape3D.new()
		var bs: = BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		parent.add_child(body)
	return mi

func _label(parent: Node, text: String, pos: Vector3, size_px: int = 64, color: Color = Color(1, 1, 1)) -> Label3D:
	var l: = Label3D.new()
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

func _add_interactable(id: String, kind: String, pos: Vector3, radius: float, label: String, data: Dictionary = {}) -> void :
	interactables.append({"id": id, "kind": kind, "pos": pos, "radius": radius, "label": label, "data": data})

func clear() -> void :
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
	return interior_origins.get(business_id, INTERIOR_BASE)

func set_interior_lit(business_id: String, lit: bool) -> void :


	show_interior(business_id, lit)
	var lamp: OmniLight3D = _interior_lights.get(business_id, null)
	if lamp != null:
		lamp.light_energy = 1.6 if lit else 0.0
	var bmat: StandardMaterial3D = _interior_bulb_mats.get(business_id, null)
	if bmat != null:
		bmat.emission_energy_multiplier = 2.0 if lit else 0.15

func build(p_district: String) -> void :
	clear()
	district_id = p_district
	var is_lv: = p_district == "little_village"
	var businesses: Array = GameData.BUSINESSES_LV if is_lv else GameData.DISTRICT_BUSINESSES_GEN


	_build_26th_street(businesses, is_lv, p_district)





	var ordered: Array = []
	for b in businesses:
		if String(b["id"]) == "taqueria":
			ordered.push_front(b)
		else:
			ordered.append(b)




	ordered.append_array(GameData.BUSINESSES_CITY)
	ordered.append_array(GameData.PLACES)
	var slot: = 0
	for b in ordered:
		var origin: = INTERIOR_BASE + Vector3(slot * 20, 0, 0)
		interior_origins[String(b["id"])] = origin
		_build_interior(origin, b)
		slot += 1

	_finish_street_spawns()
	_collect_interior_nodes()

# v1.2 perf: the ~35 interiors live at x = 300+ in a row straight down 26th Street's axis,
# so v1.1 drew all of them (hundreds of draw calls) behind the fog. They are now hidden
# and only the interior the player walks into is shown.
var _interior_nodes: Dictionary = {}
# v1.3.1: interiors used to sit at x=300+ z=0, inside the Lake Michigan / Lake Shore Drive
# area, so lake water, pier posts and LSD rails showed through and lit the shop rooms.
# They now live in an empty pocket 3 km away from everything.
const INTERIOR_BASE: = Vector3(3000, 0, 3000)
func _collect_interior_nodes() -> void :
	_interior_nodes.clear()
	for ch in get_children():
		if ch is VisualInstance3D and (ch as Node3D).position.x >= INTERIOR_BASE.x - 10.0 and (ch as Node3D).position.z > INTERIOR_BASE.z - 100.0:
			var key: = int(roundf(((ch as Node3D).position.x - INTERIOR_BASE.x) / 20.0))
			if not _interior_nodes.has(key):
				_interior_nodes[key] = []
			(_interior_nodes[key] as Array).append(ch)
			(ch as Node3D).visible = false

func show_interior(business_id: String, on: bool) -> void :
	if not interior_origins.has(business_id):
		return
	var key: = int(roundf((Vector3(interior_origins[business_id]).x - INTERIOR_BASE.x) / 20.0))
	for n in _interior_nodes.get(key, []):
		if is_instance_valid(n):
			(n as Node3D).visible = on

func _build_business(b: Dictionary, pos: Vector3, north: bool, idx: int = 0) -> void :
	var h: = 6.0 + (absf(pos.x) * 0.7) * 0.13
	var brick: Color = GameData.PALETTE["brick"]
	var wall_tex: Texture2D = null
	var wall_rough: = "brick_wall_001"
	if String(b["type"]) == "church":
		brick = Color(0.75, 0.7, 0.6)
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

		wall_tex = Textures.brick2()
		wall_rough = "brick_wall_02"
	else:
		wall_tex = Textures.brick(brick)
	_box_tex(self, Vector3(pos.x, h / 2.0, pos.z), Vector3(18, h, 8), _mat_tex(wall_tex, Vector3(4.5, h / 4.0, 2.0), 0.9, Textures.rough_map(wall_rough), brick), true)

	_box(self, Vector3(pos.x, 3.2, pos.z + (-4.6 if north else 4.6)), Vector3(18, 0.25, 2.2), b["awn"])
	var awn_dark: = Color(b["awn"]).darkened(0.35)
	_box(self, Vector3(pos.x - 6.0, 3.34, pos.z + (-4.6 if north else 4.6)), Vector3(2.4, 0.06, 2.2), awn_dark)
	_box(self, Vector3(pos.x + 6.0, 3.34, pos.z + (-4.6 if north else 4.6)), Vector3(2.4, 0.06, 2.2), awn_dark)

	var sign_z: = pos.z + (-4.3 if north else 4.3)
	_box(self, Vector3(pos.x, h + 0.45, sign_z), Vector3(16, 1.7, 0.18), Color(0.07, 0.07, 0.09))

	_label(self, String(b["name"]), Vector3(pos.x, h + 0.8, sign_z), 72, b["sign"])
	_label(self, String(b["subtitle"]), Vector3(pos.x, h + 0.1, sign_z), 40, Color(0.9, 0.9, 0.9))

	var face_z: = pos.z + (-4.05 if north else 4.05)
	for wx in [-5.5, 5.5]:
		_box(self, Vector3(pos.x + wx, 1.6, face_z), Vector3(3.6, 2.3, 0.12), Color(0.55, 0.5, 0.42))
		_box(self, Vector3(pos.x + wx, 1.6, face_z + (-0.06 if north else 0.06)), Vector3(3.2, 2.0, 0.12), Color(0.1, 0.12, 0.18))

	_box(self, Vector3(pos.x, 1.1, face_z), Vector3(1.6, 2.2, 0.2), Color(0.12, 0.1, 0.1))

	_props_for(pos, north)

	var door_pos: = Vector3(pos.x, 0, pos.z + (-7.0 if north else 7.0))
	_add_interactable("enter_" + String(b["id"]), "enter_business", door_pos, 3.5, "Enter " + String(b["name"]), {"business": b["id"]})



	var jobs: = GameData.jobs_for_business(String(b["id"]))
	if not jobs.is_empty():
		_add_interactable("job_" + String(b["id"]), "job", door_pos + Vector3(3.0, 0, 0), 3.0, "Work at " + String(b["name"]), {"business": b["id"]})
	if String(b["id"]) == "gym":
		_add_interactable("gym_train", "gym", door_pos + Vector3(-3.0, 0, 0), 3.0, "Train at the gym", {})
	if String(b["id"]) == "cornerstore":
		_add_interactable("atm", "atm", door_pos + Vector3(-3.0, 0, 0), 3.0, "ATM — deposit / withdraw", {})
	if String(b["id"]) == "autoshop":
		_add_interactable("gas", "gas", door_pos + Vector3(5.0, 0, 0), 3.0, "Buy gas ($%.2f/gal)" % GameData.GAS_PRICE, {})

func _props_for(pos: Vector3, north: bool) -> void :

	var fz: = pos.z + (-6.4 if north else 6.4)
	_box(self, Vector3(pos.x - 7.5, 0.35, fz), Vector3(0.7, 0.7, 0.7), Color(0.45, 0.32, 0.18), true)
	_box(self, Vector3(pos.x - 7.5, 1.05, fz), Vector3(0.6, 0.6, 0.6), Color(0.5, 0.36, 0.2))
	_box(self, Vector3(pos.x + 7.5, 0.25, fz), Vector3(1.8, 0.12, 0.5), Color(0.35, 0.22, 0.12))
	_box(self, Vector3(pos.x + 6.9, 0.12, fz), Vector3(0.12, 0.25, 0.45), Color(0.25, 0.25, 0.25))
	_box(self, Vector3(pos.x + 8.1, 0.12, fz), Vector3(0.12, 0.25, 0.45), Color(0.25, 0.25, 0.25))

func _build_arch(pos: Vector3) -> void :
	_box(self, Vector3(pos.x, 3.5, -4.5), Vector3(1.2, 7, 1.2), Color(0.85, 0.8, 0.7), true)
	_box(self, Vector3(pos.x, 3.5, 4.5), Vector3(1.2, 7, 1.2), Color(0.85, 0.8, 0.7), true)
	_box(self, Vector3(pos.x, 7.2, 0), Vector3(1.5, 1.4, 11.5), Color(0.85, 0.8, 0.7), true)
	_label(self, "Little Village", Vector3(pos.x, 8.6, 0), 96, GameData.PALETTE["neon_gold"])
	_label(self, "26th Street", Vector3(pos.x, 7.9, 0), 64, Color(1, 1, 1))

func _build_pink_line() -> void :

	# v1.2: elevated track moved behind the south storefront row (was running through the buildings)
	_box(self, Vector3(0, 9.6, 17.0), Vector3(200, 1.0, 3.0), Color(0.35, 0.35, 0.38), false)
	for x in [-90.0, -60.0, -30.0, 0.0, 30.0, 60.0, 90.0]:
		_box(self, Vector3(x, 4.8, 17.0), Vector3(1.0, 9.6, 1.0), Color(0.3, 0.3, 0.33), true)
	_box(self, Vector3(95, 0.4, 10.0), Vector3(10, 0.8, 6), Color(0.62, 0.6, 0.55))
	_label(self, "CTA Pink Line — California", Vector3(95, 3.2, 10.0), 56, GameData.PALETTE["cta_pink"])
	_add_interactable("cta", "cta", Vector3(95, 0, 10.0), 4.0, "Ride the Pink Line ($%.2f)" % GameData.CTA_FARE)

func _build_jail(pos: Vector3) -> void :
	_box(self, Vector3(pos.x, 4.0, pos.z), Vector3(20, 8, 12), Color(0.55, 0.55, 0.58), true)
	_box(self, Vector3(pos.x, 8.4, pos.z), Vector3(20, 0.8, 12), Color(0.4, 0.4, 0.43))
	_label(self, "Cook County Jail", Vector3(pos.x, 9.6, pos.z - 6.2), 72, Color(0.95, 0.95, 0.95))
	_label(self, "2700 S California Ave", Vector3(pos.x, 8.9, pos.z - 6.2), 44, Color(0.9, 0.9, 0.9))

	for i in range(6):
		_box(self, Vector3(pos.x - 12 + i * 4.8, 1.5, pos.z - 8.0), Vector3(0.2, 3.0, 0.2), Color(0.35, 0.35, 0.35))
	_box(self, Vector3(pos.x, 3.0, pos.z - 8.0), Vector3(24, 0.15, 0.15), Color(0.35, 0.35, 0.35))
	_add_interactable("jail_door", "jail", Vector3(pos.x, 0, pos.z - 8.0), 3.5, "Cook County Jail — visit")

func _build_interior(origin: Vector3, b: Dictionary) -> void :




	var o: = origin
	var bid: = String(b["id"])
	var btype: = String(b["type"])
	var is_church: = btype == "church"
	var is_apt: = btype == "apt"
	var is_auto: = btype == "auto"
	var is_safehouse: = btype == "safehouse"
	var is_police: = btype == "police"
	var is_garage: = btype == "garage"
	var is_terminal: = btype == "terminal"
	var is_warehouse: = btype == "warehouse"

	var floor_tex: Texture2D = Textures.concrete() if is_auto else Textures.wood()
	var floor_rough: = "concrete_pavement" if is_auto else "dark_wooden_planks"
	_box_tex(self, Vector3(o.x, -0.1, o.z), Vector3(12, 0.2, 10), _mat_tex(floor_tex, Vector3(3, 2.5, 1), 0.85, Textures.rough_map(floor_rough)), true)
	_box_tex(self, Vector3(o.x, 4.1, o.z), Vector3(12, 0.2, 10), _mat_tex(Textures.stucco(Color(0.85, 0.82, 0.75)), Vector3(3, 2.5, 1), 0.95, Textures.rough_map("beige_wall_001")),true)  # v1.3.1 ceiling collides: keeps the spring-arm camera inside
	var wall_tex: Texture2D
	var wall_rough: = "brick_wall_001"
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

		for pz in [-2.5, -0.5, 1.5]:
			_box(self, Vector3(o.x, 0.3, o.z + pz), Vector3(8, 0.6, 0.6), Color(0.4, 0.28, 0.16), true)
			_box(self, Vector3(o.x, 0.55, o.z + pz + 0.45), Vector3(8, 0.5, 0.12), Color(0.4, 0.28, 0.16))
		_box(self, Vector3(o.x, 0.6, o.z - 3.5), Vector3(3.0, 1.2, 1.0), Color(0.85, 0.82, 0.75), true)
		_box(self, Vector3(o.x, 1.5, o.z - 4.7), Vector3(0.25, 1.0, 0.25), Color(0.85, 0.75, 0.35))
		_box(self, Vector3(o.x, 1.5, o.z - 4.7), Vector3(0.7, 0.25, 0.25), Color(0.85, 0.75, 0.35))
		_label(self, "Mass Sun 9 AM  •  All are welcome", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.95, 0.9, 0.75))
	elif is_apt:

		_box(self, Vector3(o.x, 0.55, o.z - 3.0), Vector3(6, 1.1, 1.0), Color(0.45, 0.38, 0.3), true)
		_box(self, Vector3(o.x + 3.5, 0.3, o.z + 1.5), Vector3(2.0, 0.6, 0.7), Color(0.35, 0.22, 0.12))
		for mx in [-4.0, -3.0, -2.0, -1.0]:
			_box(self, Vector3(o.x + mx, 1.6, o.z - 4.7), Vector3(0.8, 1.0, 0.25), Color(0.55, 0.5, 0.42))
		_label(self, "Office  •  Rent due weekly", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.9, 0.85, 0.7))
	elif is_safehouse:

		_box(self, Vector3(o.x - 3.0, 0.3, o.z - 2.0), Vector3(2.2, 0.6, 3.2), Color(0.35, 0.25, 0.45), true)
		_box(self, Vector3(o.x - 3.0, 0.65, o.z - 3.2), Vector3(1.8, 0.3, 0.6), Color(0.85, 0.85, 0.8))
		_box(self, Vector3(o.x + 4.5, 1.0, o.z - 4.0), Vector3(1.6, 2.0, 0.8), Color(0.45, 0.3, 0.2), true)
		_box(self, Vector3(o.x + 2.0, 0.4, o.z + 2.5), Vector3(2.4, 0.08, 1.2), Color(0.55, 0.5, 0.42))
		_label(self, "Safe house — sleep, save, change your look", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.9, 0.85, 0.7))
	elif is_police:

		_box(self, Vector3(o.x, 0.55, o.z - 2.0), Vector3(8, 1.1, 1.2), Color(0.25, 0.3, 0.45), true)
		_label(self, "CPD — FRONT DESK", Vector3(o.x, 2.6, o.z - 4.7), 44, Color(0.85, 0.85, 0.95))
		for cx in [-4.0, 2.0]:
			_box(self, Vector3(o.x + cx, 1.0, o.z + 3.0), Vector3(2.6, 2.0, 0.15), Color(0.2, 0.2, 0.22), true)
			for k in range(5):
				_box(self, Vector3(o.x + cx - 1.0 + k * 0.5, 1.0, o.z + 2.9), Vector3(0.08, 2.0, 0.08), Color(0.6, 0.6, 0.62))
			_label(self, "HOLDING", Vector3(o.x + cx, 2.4, o.z + 2.8), 36, Color(0.95, 0.85, 0.4))
		for sx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			_box(self, Vector3(o.x + sx, 1.8, o.z - 4.6), Vector3(1.4, 0.12, 0.6), Color(0.5, 0.35, 0.2))
			_box(self, Vector3(o.x + sx, 2.1, o.z - 4.6), Vector3(0.9, 0.5, 0.4), Color(0.7, 0.65, 0.45))
		_label(self, "EVIDENCE", Vector3(o.x, 2.8, o.z - 4.7), 36, Color(0.95, 0.85, 0.4))
	elif is_garage:

		_box(self, Vector3(o.x - 4.5, 0.45, o.z - 3.5), Vector3(2.0, 0.9, 1.0), Color(0.35, 0.35, 0.38), true)
		for ty in [0.0, 0.7, 1.4]:
			var tire: = MeshInstance3D.new()
			var tc: = CylinderMesh.new()
			tc.top_radius = 0.35
			tc.bottom_radius = 0.35
			tc.height = 0.22
			tire.mesh = tc
			tire.material_override = _mat(Color(0.06, 0.06, 0.07))
			tire.position = Vector3(o.x + 4.5, 0.11 + ty, o.z - 3.5)
			add_child(tire)
		for lx in [-2.0, 2.0]:
			_box(self, Vector3(o.x + lx, 1.0, o.z), Vector3(0.3, 2.0, 0.3), Color(0.8, 0.65, 0.2), true)
		_label(self, "GARAGE — store, retrieve, customize", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.9, 0.85, 0.7))
	elif is_terminal:

		_box(self, Vector3(o.x, 0.55, o.z - 3.0), Vector3(8, 1.1, 1.2), Color(0.3, 0.45, 0.65), true)
		_box(self, Vector3(o.x - 3.5, 2.6, o.z - 4.8), Vector3(3.2, 1.2, 0.1), Color(0.1, 0.08, 0.06))
		_label(self, "DEPARTURES  •  RUNWAY 1  •  ON TIME", Vector3(o.x - 3.5, 2.6, o.z - 4.7), 36, Color(0.4, 0.85, 0.45))
		for sx in [-3.0, 0.0, 3.0]:
			_box(self, Vector3(o.x + sx, 0.3, o.z + 1.5), Vector3(2.2, 0.6, 0.7), Color(0.25, 0.35, 0.55))
		_label(self, "Tickets $25 — a Flight Pass is the ticket to fly", Vector3(o.x, 2.8, o.z - 4.7), 36, Color(0.9, 0.85, 0.7))
	elif is_warehouse:

		for px in [-3.5, 0.0, 3.5]:
			_box(self, Vector3(o.x + px, 0.5, o.z - 2.0), Vector3(2.2, 1.0, 2.2), Color(0.55, 0.45, 0.3), true)
			_box(self, Vector3(o.x + px, 1.2, o.z - 2.0), Vector3(1.8, 0.4, 1.8), Color(0.7, 0.6, 0.4))
		for sx in [-4.0, 4.0]:
			_box(self, Vector3(o.x + sx, 1.8, o.z - 4.6), Vector3(1.4, 0.12, 0.6), Color(0.5, 0.35, 0.2))
			_box(self, Vector3(o.x + sx, 2.1, o.z - 4.6), Vector3(1.2, 0.5, 0.4), Color(0.6, 0.55, 0.45))
		_label(self, "WAREHOUSE — loading dock", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.9, 0.85, 0.7))
	else:

		_box(self, Vector3(o.x, 0.55, o.z - 3.0), Vector3(8, 1.1, 1.2), Color(0.45, 0.3, 0.18), true)
		_box_tex(self, Vector3(o.x, 1.15, o.z - 3.0), Vector3(8, 0.1, 1.4), _mat_tex(Textures.wood(), Vector3(2, 0.4, 1), 0.85, Textures.rough_map("dark_wooden_planks")), false)

		for sx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			_box(self, Vector3(o.x + sx, 1.8, o.z - 4.6), Vector3(1.4, 0.12, 0.6), Color(0.5, 0.35, 0.2))
			for k in range(3):
				var gc: Color = [Color(0.8, 0.3, 0.2), Color(0.2, 0.6, 0.3), Color(0.9, 0.7, 0.2)][k]
				_box(self, Vector3(o.x + sx - 0.45 + k * 0.45, 2.1, o.z - 4.6), Vector3(0.35, 0.5, 0.4), gc)

		var board_text: = ""
		if bid == "taqueria":
			board_text = "TACOS  $3  •  AL PASTOR  $9  •  CONCHA  $2"
		else:
			var parts: Array = []
			for it in GameData.items_for_business(bid):
				if parts.size() >= 3:
					break
				parts.append("%s  $%.0f" % [String(it["name"]).to_upper(), float(it["price"])])
			board_text = "  •  ".join(parts) if not parts.is_empty() else String(b["subtitle"]).to_upper()
		_box(self, Vector3(o.x - 3.5, 2.6, o.z - 4.8), Vector3(3.2, 1.2, 0.1), Color(0.1, 0.08, 0.06))
		_label(self, board_text, Vector3(o.x - 3.5, 2.6, o.z - 4.7), 36, Color(0.95, 0.75, 0.35))
		for stx in [-2.5, 0.0, 2.5]:
			_box(self, Vector3(o.x + stx, 0.35, o.z - 1.6), Vector3(0.45, 0.7, 0.45), Color(0.3, 0.15, 0.1))
	if bid == "taqueria":


		_box(self, Vector3(o.x + 5.7, 2.2, o.z), Vector3(0.12, 2.0, 3.2), Color(0.15, 0.2, 0.25))
		_label(self, "HISTORY WALL", Vector3(o.x + 5.7, 3.6, o.z), 36, Color(0.95, 0.85, 0.4))
		for py in [-0.8, 0.0, 0.8]:
			_box(self, Vector3(o.x + 5.7, 2.2 + py, o.z - 1.0), Vector3(0.06, 0.6, 0.8), Color(0.85, 0.75, 0.55))
		_add_interactable("interior_history_" + bid, "interior_history", Vector3(o.x + 5.0, 0, o.z), 3.0, "Look at the History Wall", {"business": bid})

		for tx in [-3.5, 0.0, 3.5]:
			_box_tex(self, Vector3(o.x + tx, 0.4, o.z + 1.5), Vector3(1.6, 0.08, 1.6), _mat_tex(Textures.wood(), Vector3(0.5, 0.5, 1), 0.85, Textures.rough_map("dark_wooden_planks")), false)
			_box(self, Vector3(o.x + tx, 0.2, o.z + 1.5), Vector3(0.12, 0.4, 0.12), Color(0.3, 0.2, 0.12))
			_box(self, Vector3(o.x + tx - 1.3, 0.25, o.z + 1.5), Vector3(0.5, 0.5, 0.5), Color(0.55, 0.25, 0.2))
			_box(self, Vector3(o.x + tx + 1.3, 0.25, o.z + 1.5), Vector3(0.5, 0.5, 0.5), Color(0.25, 0.35, 0.55))
	if bid == "community":

		_box(self, Vector3(o.x - 5.7, 2.2, o.z), Vector3(0.12, 1.6, 3.0), Color(0.15, 0.25, 0.35))
		_label(self, "JOB BOARD", Vector3(o.x - 5.6, 2.2, o.z), 44, Color(0.95, 0.85, 0.4))
		for tx in [-3.5, 3.5]:
			_box(self, Vector3(o.x + tx, 0.4, o.z + 1.5), Vector3(2.4, 0.08, 1.2), Color(0.55, 0.5, 0.42))
	if bid == "discos":

		for sx in [-4.6, 4.6]:
			_box(self, Vector3(o.x + sx, 0.9, o.z - 3.8), Vector3(0.85, 1.8, 0.8), Color(0.08, 0.08, 0.1), true)
			var glow: = StandardMaterial3D.new()
			glow.albedo_color = Color(0.35, 0.55, 1.0) if sx < 0.0 else Color(0.95, 0.35, 0.65)
			glow.emission_enabled = true
			glow.emission = Color(0.35, 0.55, 1.0) if sx < 0.0 else Color(0.95, 0.35, 0.65)
			glow.emission_energy_multiplier = 0.5
			_box_tex(self, Vector3(o.x + sx, 1.4, o.z - 3.35), Vector3(0.5, 0.5, 0.08), glow)


		_box(self, Vector3(o.x - 3.0, 0.4, o.z + 1.0), Vector3(2.4, 0.8, 1.2), Color(0.1, 0.35, 0.15), true)
		_box(self, Vector3(o.x + 3.0, 2.0, o.z - 4.7), Vector3(1.0, 1.0, 0.1), Color(0.85, 0.85, 0.8))
		_box(self, Vector3(o.x + 3.0, 2.0, o.z - 4.65), Vector3(0.3, 0.3, 0.05), Color(0.85, 0.25, 0.15))
		_label(self, "DICE • DARTS • POOL", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.95, 0.75, 0.35))
	if bid == "clinic":

		_box(self, Vector3(o.x - 3.0, 0.4, o.z - 1.0), Vector3(2.0, 0.8, 3.0), Color(0.85, 0.88, 0.9), true)
		_box(self, Vector3(o.x + 4.5, 1.5, o.z - 4.6), Vector3(1.5, 1.0, 0.4), Color(0.7, 0.75, 0.8))
		_label(self, "ST. ANTHONY CLINIC — walk-ins welcome", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.9, 0.9, 0.95))
	if bid == "library":

		for sx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			_box(self, Vector3(o.x + sx, 1.2, o.z - 4.6), Vector3(1.4, 2.4, 0.5), Color(0.35, 0.25, 0.15), true)
			for k in range(3):
				var bc: Color = [Color(0.8, 0.3, 0.2), Color(0.2, 0.6, 0.3), Color(0.9, 0.7, 0.2)][k]
				_box(self, Vector3(o.x + sx - 0.4 + k * 0.4, 1.5, o.z - 4.3), Vector3(0.3, 0.5, 0.3), bc)
		_box(self, Vector3(o.x + 3.0, 0.4, o.z + 1.5), Vector3(2.0, 0.8, 0.8), Color(0.25, 0.3, 0.35))
		_label(self, "LITTLE VILLAGE LIBRARY — quiet, please", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.85, 0.9, 0.75))
	if bid == "barbershop":

		for cx in [-2.0, 2.0]:
			_box(self, Vector3(o.x + cx, 0.4, o.z - 1.0), Vector3(0.9, 0.8, 0.9), Color(0.25, 0.25, 0.3), true)
			var mirror: = StandardMaterial3D.new()
			mirror.albedo_color = Color(0.75, 0.8, 0.85)
			mirror.metallic = 0.9
			mirror.roughness = 0.05
			_box_tex(self, Vector3(o.x + cx, 2.0, o.z - 4.7), Vector3(1.2, 1.4, 0.1), mirror)
		_label(self, "FRESH CUTS — neutral ground", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.85, 0.9, 1.0))
	if bid == "tattoo":

		_box(self, Vector3(o.x - 2.0, 0.4, o.z - 1.0), Vector3(1.0, 0.8, 2.0), Color(0.15, 0.15, 0.18), true)
		_box(self, Vector3(o.x + 3.0, 0.5, o.z - 2.0), Vector3(1.2, 1.0, 0.6), Color(0.35, 0.35, 0.38))
		_label(self, "INK & SOUL — every mark means something", Vector3(o.x, 2.8, o.z - 4.7), 40, Color(0.95, 0.85, 0.7))
	if bid == "lavanderia":

		for i in range(3):
			_box(self, Vector3(o.x - 5.2, 0.55, o.z - 1.5 + i * 1.5), Vector3(0.95, 1.1, 0.95), Color(0.86, 0.88, 0.9), true)
			var door_mat: = StandardMaterial3D.new()
			door_mat.albedo_color = Color(0.15, 0.2, 0.28)
			door_mat.metallic = 0.6
			door_mat.roughness = 0.15
			_box_tex(self, Vector3(o.x - 4.7, 0.55, o.z - 1.5 + i * 1.5), Vector3(0.08, 0.5, 0.5), door_mat)


	var lamp: = OmniLight3D.new()
	lamp.position = Vector3(o.x, 3.4, o.z)
	lamp.light_color = Color(1, 0.85, 0.6)
	lamp.light_energy = 0.0
	lamp.omni_range = 12.0
	add_child(lamp)
	_interior_lights[bid] = lamp
	var bulb: = MeshInstance3D.new()
	var sph: = SphereMesh.new()
	sph.radius = 0.18
	sph.height = 0.36
	bulb.mesh = sph
	var bmat: = StandardMaterial3D.new()
	bmat.albedo_color = Color(1, 0.9, 0.6)
	bmat.emission_enabled = true
	bmat.emission = Color(1, 0.85, 0.5)
	bmat.emission_energy_multiplier = 0.15
	bulb.material_override = bmat
	bulb.position = Vector3(o.x, 3.4, o.z)
	add_child(bulb)
	_interior_bulb_mats[bid] = bmat
	_label(self, "%s — %s" % [String(b["name"]), String(b["subtitle"])], Vector3(o.x, 3.6, o.z - 4.7), 56, b["sign"])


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



		_add_interactable("interior_stash_" + bid, "interior_stash", Vector3(o.x - 2.0, 0, o.z + 2.5), 3.0, "Stash cash (ATM)", {"business": bid})
		_add_interactable("interior_block_" + bid, "interior_block", Vector3(o.x + 2.0, 0, o.z - 4.0), 3.0, "Check the block", {"business": bid})
		_add_interactable("interior_board_" + bid, "interior_board", Vector3(o.x - 4.5, 0, o.z + 1.0), 3.0, "Heist planning board", {"business": bid})
		_add_interactable("interior_upgrades_" + bid, "interior_upgrades", Vector3(o.x + 4.5, 0, o.z + 1.0), 3.0, "Safehouse upgrades", {"business": bid})
		_add_interactable("interior_mailbox_" + bid, "interior_mailbox", Vector3(o.x, 0, o.z + 4.0), 3.0, "Check the mailbox", {"business": bid})
		_add_interactable("interior_clean_" + bid, "interior_clean", Vector3(o.x - 2.0, 0, o.z - 4.0), 3.0, "Clean the home ($5, 30 min)", {"business": bid})


		var crib: = MeshInstance3D.new()
		var cm: = BoxMesh.new()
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

		_add_interactable("interior_impound_" + bid, "interior_impound", Vector3(o.x + 4.5, 0, o.z), 3.0, "Impound lot", {"business": bid})
		_add_interactable("interior_evidence_" + bid, "interior_evidence", Vector3(o.x - 4.5, 0, o.z), 3.0, "Evidence room", {"business": bid})
	if bid == "discos":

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

func _build_car_lot(pos: Vector3) -> void :
	_box(self, Vector3(pos.x, 0.05, pos.z), Vector3(24, 0.1, 12), Color(0.3, 0.3, 0.32))
	_label(self, "Used Cars — Pulaski Lot", Vector3(pos.x, 3.0, pos.z + 5.0), 56, GameData.PALETTE["neon_gold"])
	_add_interactable("car_lot", "car_lot", Vector3(pos.x, 0, pos.z), 5.0, "Buy a car — Tired Sedan $2,500")

func _build_lamp(pos: Vector3, with_light: bool = false) -> void :
	var pole: = MeshInstance3D.new()
	var cyl: = CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 5.0
	pole.mesh = cyl
	pole.material_override = _mat(Color(0.2, 0.2, 0.22))
	pole.position = pos + Vector3(0, 2.5, 0)
	add_child(pole)
	var head_mat: = StandardMaterial3D.new()
	head_mat.albedo_color = GameData.PALETTE["neon_gold"]
	head_mat.emission_enabled = true
	head_mat.emission = GameData.PALETTE["neon_gold"]
	head_mat.emission_energy_multiplier = 1.5
	var head: = MeshInstance3D.new()
	var hb: = BoxMesh.new()
	hb.size = Vector3(0.5, 0.25, 0.9)
	head.mesh = hb
	head.material_override = head_mat
	head.position = pos + Vector3(0, 5.1, 0)
	add_child(head)
	lamp_positions.append(pos)
	if with_light:

		var lamp_light: = OmniLight3D.new()
		lamp_light.position = pos + Vector3(0, 4.9, 0)
		lamp_light.light_color = Color(1.0, 0.78, 0.45)
		lamp_light.light_energy = 0.0  # v1.2: update_lighting() sets it from the game clock
		lamp_light.omni_range = 10.0
		lamp_light.shadow_enabled = false
		add_child(lamp_light)

func _build_hydrant(pos: Vector3) -> void :

	var body: = MeshInstance3D.new()
	var cyl: = CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.19
	cyl.height = 0.75
	body.mesh = cyl
	body.material_override = _mat(Color(0.75, 0.12, 0.1))
	body.position = pos + Vector3(0, 0.38, 0)
	add_child(body)
	var cap: = MeshInstance3D.new()
	var cap_mesh: = SphereMesh.new()
	cap_mesh.radius = 0.17
	cap_mesh.height = 0.34
	cap.mesh = cap_mesh
	cap.material_override = _mat(Color(0.75, 0.12, 0.1))
	cap.position = pos + Vector3(0, 0.82, 0)
	add_child(cap)

func _build_tree(pos: Vector3) -> void :

	var trunk: = MeshInstance3D.new()
	var tcyl: = CylinderMesh.new()
	tcyl.top_radius = 0.1
	tcyl.bottom_radius = 0.14
	tcyl.height = 1.8
	trunk.mesh = tcyl
	trunk.material_override = _mat(Color(0.35, 0.22, 0.12))
	trunk.position = pos + Vector3(0, 0.9, 0)
	add_child(trunk)
	var leaf_col: = Color(0.16, 0.38, 0.14)
	for off in [Vector3(0, 2.3, 0), Vector3(0.35, 1.9, 0.2)]:
		var leaf: = MeshInstance3D.new()
		var sm: = SphereMesh.new()
		sm.radius = 0.85
		sm.height = 1.7
		leaf.mesh = sm
		leaf.material_override = _mat(leaf_col)
		leaf.position = pos + off
		add_child(leaf)

func _build_parked_car(pos: Vector3, rot_y: float, paint: Color, model_name: String = "sedan") -> void :
	# v1.2: real car model (Kenney Car Kit, CC0) instead of boxes
	var car: = TrenchesCarModels.instance(model_name, paint, true)
	if car == null:
		return
	car.position = pos
	car.rotation.y = rot_y
	add_child(car)
	var sbody: = StaticBody3D.new()
	sbody.collision_layer = 1
	sbody.collision_mask = 0
	sbody.position = pos + Vector3(0, 0.75, 0)
	sbody.rotation.y = rot_y
	var shape: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = Vector3(1.9, 1.5, 4.5)
	shape.shape = bs
	sbody.add_child(shape)
	add_child(sbody)

func _build_crosswalk(pos: Vector3) -> void :

	for i in range(7):
		_box(self, Vector3(pos.x - 4.2 + i * 1.4, 0.06, pos.z), Vector3(0.7, 0.02, 6.0), Color(0.92, 0.92, 0.9))


# =====================================================================================
# v1.2: 26th Street rebuilt with real storefronts (TrenchesStreetKit). Every business in
# game data for this district gets a visible storefront + working door; the rest of the
# block is filled with non-interactive Little Village facades.
# =====================================================================================
const FRONT_Z: = 7.6
const CURB_Z: = 4.0
const SIDEWALK_TOP: = 0.12
var door_points: Dictionary = {}
var _street_lamp_count: = 0

# Non-interactive facades (signs in Spanish / English, 26th Street flavour)
const LV_FACADES: = {
	"carniceria": {"name": "Carnicería La Cabaña", "subtitle": "Carnes Frescas · Fresh Meats", "wall": "white_stucco", "wall_tint": Color(1.0, 0.86, 0.84), "sign": Color(0.85, 0.15, 0.12), "awn": Color(0.75, 0.12, 0.1), "awning": "stripe", "floors": 2}, 
	"botanica": {"name": "Botánica San Lázaro", "subtitle": "Velas · Hierbas · Candles & Herbs", "wall": "blue_plaster_wall", "wall_tint": Color(0.9, 0.85, 1.0), "sign": Color(0.7, 0.45, 0.95), "awn": Color(0.4, 0.2, 0.55), "awning": "solid", "floors": 2, "blade": true}, 
	"cambio": {"name": "Cambio de Cheques", "subtitle": "Currency Exchange · Money Orders", "wall": "yellow_plaster", "wall_tint": Color(1, 1, 1), "sign": Color(0.98, 0.85, 0.2), "awn": Color(0.15, 0.2, 0.35), "awning": "solid", "floors": 3, "blade": true, "blade_text": "CAMBIO"}, 
	"cantina": {"name": "La Cantina 26", "subtitle": "Bar · Cerveza Fría · Cold Beer", "wall": "brick_wall_02", "wall_tint": Color(0.7, 0.62, 0.6), "sign": Color(1.0, 0.35, 0.65), "awn": Color(0.12, 0.12, 0.14), "awning": "none", "floors": 2, "kind": "bar", "neon": true, "blade": true, "blade_text": "BAR"}, 
	"llantera": {"name": "Llantera El Güero", "subtitle": "Tires · Llantas Usadas", "wall": "concrete_wall_001", "wall_tint": Color(0.95, 0.95, 0.92), "sign": Color(0.95, 0.75, 0.15), "awn": Color(0.2, 0.2, 0.2), "awning": "none", "floors": 1, "kind": "auto"}, 
	"celulares": {"name": "Celulares 26", "subtitle": "Phones · Prepaid · Recargas", "wall": "yellow_brick", "wall_tint": Color(1, 1, 1), "sign": Color(0.3, 0.8, 1.0), "awn": Color(0.1, 0.35, 0.7), "awning": "solid", "floors": 2}, 
	"taqueria2": {"name": "Taquería Los Primos", "subtitle": "Tacos al Pastor · Tortas", "wall": "white_stucco", "wall_tint": Color(1.0, 0.8, 0.6), "sign": Color(1.0, 0.55, 0.15), "awn": Color(0.1, 0.5, 0.2), "awning": "stripe", "floors": 2}, 
	"farmacia": {"name": "Farmacia Guadalupe", "subtitle": "Pharmacy · Se Habla Español", "wall": "white_stucco", "wall_tint": Color(0.92, 1.0, 0.92), "sign": Color(0.2, 0.75, 0.35), "awn": Color(0.15, 0.5, 0.25), "awning": "solid", "floors": 2, "blade": true, "blade_text": "Rx"}, 
	"zapateria": {"name": "Zapatería Del Valle", "subtitle": "Shoes · Botas · Zapatos", "wall": "yellow_brick", "wall_tint": Color(0.95, 0.9, 0.85), "sign": Color(0.95, 0.6, 0.3), "awn": Color(0.55, 0.25, 0.12), "awning": "stripe", "floors": 2}, 
	"joyeria": {"name": "Joyería Oro Fino", "subtitle": "Jewelry · Quinceañeras · Oro", "wall": "red_brick", "wall_tint": Color(1, 1, 1), "sign": Color(0.95, 0.8, 0.3), "awn": Color(0.1, 0.1, 0.12), "awning": "solid", "floors": 2}, 
	"muebleria": {"name": "Mueblería La Villita", "subtitle": "Furniture · Muebles", "wall": "red_brick", "wall_tint": Color(0.95, 0.9, 0.9), "sign": Color(0.9, 0.9, 0.95), "awn": Color(0.6, 0.1, 0.1), "awning": "solid", "floors": 3}, 
	"mural": {"name": "", "subtitle": "", "wall": "blue_plaster_wall", "wall_tint": Color(1, 0.95, 0.9), "kind": "mural", "floors": 2}, 
}

# Little Village 26th Street: [side, x_center, width, id]. ids in BUSINESSES_LV / PLACES are
# interactive storefronts; ids in LV_FACADES are decorative. Cross streets at x=-20 and x=40
# and the used-car lot (south, x -83..-57) and jail access lot (south, x 64..76) stay open.
const LV_LAYOUT: = [
	["N", -85.5, 13.0, "taqueria"], ["N", -72.0, 14.0, "carniceria"], ["N", -58.0, 14.0, "panaderia"], 
	["N", -44.0, 14.0, "botanica"], ["N", -30.0, 14.0, "discos"], 
	["N", -10.5, 13.0, "church"], ["N", 3.0, 14.0, "cambio"], ["N", 16.5, 13.0, "gym"], ["N", 30.0, 14.0, "pawn"], 
	["N", 49.0, 12.0, "cornerstore"], ["N", 61.5, 13.0, "mural"], ["N", 74.0, 12.0, "barbershop"], ["N", 86.0, 12.0, "cantina"], 
	["S", -87.5, 9.0, "llantera"], 
	["S", -51.5, 11.0, "autoshop"], ["S", -40.0, 12.0, "celulares"], ["S", -28.5, 11.0, "clinic"], 
	["S", -10.5, 13.0, "lavanderia"], ["S", 3.0, 14.0, "community"], ["S", 16.5, 13.0, "taqueria2"], ["S", 30.0, 14.0, "botas"], 
	["S", 47.5, 9.0, "farmacia"], ["S", 58.0, 12.0, "apartments"], ["S", 82.0, 12.0, "zapateria"], 
]
const GEN_FILL: = ["carniceria", "celulares", "cambio", "farmacia", "joyeria", "zapateria", "muebleria", "taqueria2", "botanica", "cantina"]

func _wall_for_business(b: Dictionary, idx: int) -> Dictionary:
	var t: = String(b.get("type", "shop"))
	var walls: = [["red_brick", Color(1, 1, 1)], ["yellow_brick", Color(1, 1, 1)], ["brick_wall_001", Color(1, 0.95, 0.92)], ["brick_wall_02", Color(1, 1, 1)], ["white_stucco", Color(1.0, 0.93, 0.8)], ["painted_brick", Color(1, 1, 1)], ["yellow_plaster", Color(1, 1, 1)]]
	var w: Array = walls[idx % walls.size()]
	var d: = {"wall": w[0], "wall_tint": w[1], "kind": "shop", "floors": 2 + (idx % 2), "awning": "stripe" if idx % 3 == 0 else "solid"}
	match t:
		"church":
			d = {"wall": "white_stucco", "wall_tint": Color(1.0, 0.97, 0.9), "kind": "church", "floors": 3}
		"auto":
			d = {"wall": "concrete_wall_001", "wall_tint": Color(0.95, 0.95, 0.95), "kind": "auto", "floors": 1}
		"apt":
			d = {"wall": "red_brick", "wall_tint": Color(0.95, 0.9, 0.88), "kind": "shop", "floors": 3, "awning": "none"}
		"clinic":
			d = {"wall": "white_stucco", "wall_tint": Color(0.95, 0.97, 1.0), "kind": "shop", "floors": 2, "awning": "solid", "blade": true, "blade_text": "+"}
		"barbershop":
			d["blade"] = true
			d["blade_text"] = "CUTS"
	return d

func _build_26th_street(businesses: Array, is_lv: bool, p_district: String) -> void :
	var K: = TrenchesStreetKit
	door_points.clear()
	lamp_positions.clear()
	_street_lamp_count = 0
	var ground: = K.Batch.new()
	# ground plane (collision) with real-scale concrete
	ground.box(Vector3(0, -0.15, 0), Vector3(240, 0.3, 70), K.pbr("concrete_pavement", 1.8, Color(0.82, 0.8, 0.78)))
	ground.commit(self, "Ground", false, 0.0)
	var gbody: = StaticBody3D.new()
	gbody.collision_layer = 1
	gbody.collision_mask = 0
	var gshape: = CollisionShape3D.new()
	var gbs: = BoxShape3D.new()
	gbs.size = Vector3(240, 0.3, 70)
	gshape.shape = gbs
	gbody.position = Vector3(0, -0.15, 0)
	gbody.add_child(gshape)
	add_child(gbody)

	# ---- roads: baked lane markings in the texture = no decal z-fighting ----
	var road: = K.Batch.new()
	var main_mat: = K.pbr("road_26th", 8.0, Color(0.95, 0.95, 0.97))
	main_mat.uv1_offset = Vector3(0, 0.5, 0)
	main_mat.roughness = 0.82
	road.box(Vector3(0, 0.01, 0), Vector3(200, 0.1, 8.0), main_mat)
	var cross_mat: = K.pbr("road_cross", 6.0, Color(0.95, 0.95, 0.97))
	cross_mat.uv1_offset = Vector3(0, 0.8333333, 0)
	cross_mat.roughness = 0.82
	for cx in [-20.0, 40.0]:
		for zs in [-1.0, 1.0]:
			road.box(Vector3(cx, 0.01, zs * 17.0), Vector3(26.0, 0.1, 6.0), cross_mat, Basis(Vector3.UP, PI * 0.5))
	# continental crosswalks across 26th St, both sides of each intersection (2 cm above road)
	var paint: = K.flat(Color(0.9, 0.9, 0.86), 0.7)
	for cx in [-20.0, 40.0]:
		for side in [-5.2, 5.2]:
			var zz: = -3.3
			while zz <= 3.31:
				road.box(Vector3(cx + side, 0.07, zz), Vector3(2.6, 0.02, 0.55), paint)
				zz += 1.1
	road.commit(self, "Roads", false, 0.0)

	# ---- sidewalks + curbs (segments stop at the cross streets) ----
	var walk: = K.Batch.new()
	var sw_mat: = K.pbr("concrete_pavement", 1.8, Color(0.92, 0.91, 0.88))
	var curb_mat: = K.pbr("concrete_wall_001", 1.5, Color(0.95, 0.95, 0.93))
	var segs: = [[-100.0, -23.0], [-17.0, 37.0], [43.0, 100.0]]
	var sw_h: = SIDEWALK_TOP + 0.05
	for zs in [-1.0, 1.0]:
		for sg in segs:
			var x0: float = sg[0]
			var x1: float = sg[1]
			var cxm: = (x0 + x1) * 0.5
			var wid: = x1 - x0
			var zc: float = zs * (CURB_Z + 0.15 + (FRONT_Z + 0.4 - CURB_Z - 0.15) * 0.5)
			var dep: = FRONT_Z + 0.4 - CURB_Z - 0.15
			walk.box(Vector3(cxm, SIDEWALK_TOP - sw_h * 0.5, zc), Vector3(wid, sw_h, dep), sw_mat)
			walk.box(Vector3(cxm, 0.07, zs * (CURB_Z + 0.075)), Vector3(wid, 0.16, 0.15), curb_mat)
			var cols: = [[x0, x1]]
			if zs > 0.0 and x0 < -83.0 and x1 > -57.0:
				cols = [[x0, -83.0], [-57.0, x1]]  # curb cut: driveway into the used-car lot
			for cseg in cols:
				var ca: float = cseg[0]
				var cb: float = cseg[1]
				_static_box(Vector3((ca + cb) * 0.5, SIDEWALK_TOP * 0.5, zs * (CURB_Z + (FRONT_Z + 0.4 - CURB_Z) * 0.5)), Vector3(cb - ca, SIDEWALK_TOP, FRONT_Z + 0.4 - CURB_Z))
		# cross-street sidewalks (both sides of each cross street, beyond 26th St sidewalks)
		for cx in [-20.0, 40.0]:
			for xs in [-1.0, 1.0]:
				var xx: float = cx + xs * 4.5
				var z0: = FRONT_Z + 0.4
				var z1: = 30.0
				walk.box(Vector3(xx, SIDEWALK_TOP - sw_h * 0.5, zs * (z0 + z1) * 0.5), Vector3(3.0, sw_h, z1 - z0), sw_mat)
	walk.commit(self, "Sidewalks", false, 0.0)

	# ---- storefront rows ----
	var layout: Array = []
	if is_lv:
		layout = LV_LAYOUT
	else:
		var i0: = 0
		for row in LV_LAYOUT:
			var r: Array = (row as Array).duplicate()
			if i0 < businesses.size():
				r[3] = String(businesses[i0]["id"])
			else:
				r[3] = GEN_FILL[(i0 - businesses.size()) % GEN_FILL.size()]
			layout.append(r)
			i0 += 1
	var row_shell: = K.Batch.new()
	var row_detail: = K.Batch.new()
	var idx: = 0
	for row in layout:
		var side: String = row[0]
		var x: float = row[1]
		var w: float = row[2]
		var id: String = row[3]
		var north: = side == "N"
		var origin: = Vector3(x, 0, (- FRONT_Z - 4.0) if north else (FRONT_Z + 4.0))
		var rot_y: = 0.0 if north else PI
		var spec: Dictionary = {}
		var b: Dictionary = GameData.business_by_id(id)
		if not b.is_empty():
			spec = _wall_for_business(b, idx)
			spec["name"] = String(b["name"])
			spec["subtitle"] = String(b.get("subtitle", ""))
			spec["sign"] = b["sign"]
			spec["awn"] = b["awn"]
		elif LV_FACADES.has(id):
			spec = (LV_FACADES[id] as Dictionary).duplicate()
		else:
			continue
		if not north and int(spec.get("floors", 2)) > 2:
			spec["floors"] = 2  # keep the south row under the elevated Pink Line
		spec["id"] = id
		spec["w"] = w
		spec["origin"] = origin
		spec["rot_y"] = rot_y
		spec["seed"] = idx + (0 if is_lv else 100)
		spec["batch_shell"] = row_shell
		spec["batch_detail"] = row_detail
		var door: = K.build_building(self, spec)
		_static_box(Vector3(x, 6.0, origin.z), Vector3(w, 12.0, 8.0))
		door_points[id] = door
		if not b.is_empty():
			_register_business_doors(b, door, north)
		if id == "mural":
			_build_mural(Vector3(x, 0, - FRONT_Z if north else FRONT_Z), north)
		idx += 1

	row_shell.commit(self, "StorefrontShells", true, 0.0)
	row_detail.commit(self, "StorefrontDetail", false, 0.0)

	# ---- street furniture ----
	var furn: = K.Batch.new()
	var rng: = RandomNumberGenerator.new()
	rng.seed = 2015
	var lamp_xs: = [-90.0, -70.0, -50.0, -30.0, -10.0, 10.0, 30.0, 50.0, 70.0, 90.0]
	for zs in [-1.0, 1.0]:
		var k: = 0
		for lx in lamp_xs:
			var px: float = lx + (0.0 if zs < 0.0 else 10.0)
			if absf(px - (-20.0)) < 4.0 or absf(px - 40.0) < 4.0 or px > 96.0:
				continue
			var lp: = Vector3(px, SIDEWALK_TOP, zs * (CURB_Z + 0.55))
			K.build_lamp(furn, lp, - zs)
			lamp_positions.append(Vector3(px, 0, zs * 7.0))
			if k % 2 == (0 if zs < 0.0 else 1) and _street_lamp_count < 10:
				var ll: = OmniLight3D.new()
				ll.position = lp + Vector3(0, 6.7, - zs * 2.2)
				ll.light_color = Color(1.0, 0.8, 0.52)
				ll.light_energy = 0.0
				ll.omni_range = 13.0
				ll.omni_attenuation = 1.2
				ll.shadow_enabled = false
				ll.distance_fade_enabled = true
				ll.distance_fade_begin = 70.0
				ll.distance_fade_length = 15.0
				add_child(ll)
				_lamp_lights.append(ll)
				_street_lamp_count += 1
			k += 1
	for t in [[-64.0, -1.0], [-36.0, -1.0], [8.0, -1.0], [56.0, -1.0], [-46.0, 1.0], [-2.0, 1.0], [24.0, 1.0], [70.0, 1.0]]:
		K.build_tree(furn, Vector3(t[0], SIDEWALK_TOP, t[1] * (CURB_Z + 1.4)), rng)
	for h in [[-25.0, -1.0], [35.5, -1.0], [-15.0, 1.0], [45.0, 1.0], [-78.0, -1.0], [62.0, 1.0]]:
		K.build_hydrant(furn, Vector3(h[0], SIDEWALK_TOP, h[1] * (CURB_Z + 0.5)))
	for tc in [[-24.5, -1.0], [36.0, 1.0], [-16.0, -1.0], [44.5, -1.0], [-55.0, 1.0], [80.0, -1.0]]:
		K.build_trash_can(furn, Vector3(tc[0], SIDEWALK_TOP, tc[1] * (CURB_Z + 0.6)))
	var nb_cols: = [Color(0.1, 0.25, 0.6), Color(0.8, 0.15, 0.1), Color(0.95, 0.8, 0.2)]
	for i in range(3):
		K.build_news_box(furn, Vector3(-26.0 - i * 0.6, SIDEWALK_TOP, - CURB_Z - 0.7), nb_cols[i])
		K.build_news_box(furn, Vector3(46.0 + i * 0.6, SIDEWALK_TOP, CURB_Z + 0.7), nb_cols[(i + 1) % 3])
	furn.commit(self, "StreetFurniture", false, TrenchesStreetKit.WARM_RANGE * 0.6)

	# ---- parked cars along both parking lanes ----
	var parked: = [
		[-62.0, -1.0, "sedan", Color(0.55, 0.12, 0.12)], [-41.0, -1.0, "suv", Color(0.12, 0.13, 0.15)], 
		[4.0, -1.0, "van", Color(0.85, 0.85, 0.82)], [52.0, -1.0, "sedan-sports", Color(0.15, 0.3, 0.55)], 
		[76.0, -1.0, "truck", Color(0.3, 0.32, 0.3)], [-50.0, 1.0, "hatchback-sports", Color(0.85, 0.7, 0.2)], 
		[-6.0, 1.0, "sedan", Color(0.2, 0.25, 0.35)], [20.0, 1.0, "suv-luxury", Color(0.75, 0.72, 0.65)], 
		[58.0, 1.0, "taxi", Color(1, 1, 1)], [84.0, 1.0, "sedan", Color(0.15, 0.35, 0.2)], 
	]
	for pc in parked:
		_build_parked_car(Vector3(pc[0], 0.0, pc[1] * 2.85), (PI * 0.5) if pc[1] < 0.0 else (- PI * 0.5), pc[3], pc[2])

	# ---- street name blades at the corners (not billboards: no label pile-ups) ----
	_street_sign(Vector3(-23.6, 0, - CURB_Z - 0.4), "S Kedzie Ave", "W 26th St")
	_street_sign(Vector3(-16.4, 0, CURB_Z + 0.4), "S Kedzie Ave", "W 26th St")
	_street_sign(Vector3(36.4, 0, CURB_Z + 0.4), "S Albany Ave", "W 26th St")
	_stop_sign(Vector3(43.6, 0, CURB_Z + 0.4))

	# ---- landmarks kept from v1.1 ----
	if is_lv:
		_build_arch(Vector3(-95, 0, 0))
		_add_interactable("gate", "gate", Vector3(-95, 0, 0), 4.0, "Pass through the gate")
	else:
		_label(self, GameData.DISTRICTS[p_district]["name"], Vector3(-95, 6, 0), 96, GameData.PALETTE["neon_gold"])
	_box(self, Vector3(92, 0.8, -5.5), Vector3(0.5, 1.6, 0.5), Color(0.25, 0.35, 0.45), true)
	_box(self, Vector3(92, 1.5, -5.5), Vector3(0.7, 0.9, 0.35), Color(0.15, 0.2, 0.3))
	var pl: = _label(self, "Payphone", Vector3(92, 2.6, -5.5), 48, Color(0.9, 0.9, 0.9))
	pl.visibility_range_end = TrenchesStreetKit.HOT_RANGE
	_add_interactable("payphone", "payphone", Vector3(92, 0, -5.5), 3.0, "Answer the payphone")
	_build_pink_line()
	if is_lv:
		_build_jail(Vector3(70, 0, 26))
		var js: = TrenchesStreetKit.sign_text(self, "Cook County Jail →", Vector3(70, 2.2, FRONT_Z + 0.3), 4.0, 0.4, Color(0.95, 0.95, 0.95))
		js.rotation.y = PI
	_build_car_lot(Vector3(-70, 0, 16))
	var home_door: Vector3 = door_points.get("apartments", Vector3(55, 0, 7.5))
	_add_interactable("home", "home", home_door + Vector3(2.0, 0, 0), 3.5, "Sleep at home")

func _static_box(pos: Vector3, size: Vector3) -> void :
	var body: = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var shape: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	add_child(body)

func _register_business_doors(b: Dictionary, door_pos: Vector3, north: bool) -> void :
	# same interactables as v1.1 (enter / job / gym / ATM / gas), now at the real doors
	var bid: = String(b["id"])
	var along: = Vector3(1, 0, 0) if north else Vector3(-1, 0, 0)
	_add_interactable("enter_" + bid, "enter_business", door_pos, 3.5, "Enter " + String(b["name"]), {"business": bid})
	var jobs: = GameData.jobs_for_business(bid)
	if not jobs.is_empty():
		_add_interactable("job_" + bid, "job", door_pos - along * 3.0, 3.0, "Work at " + String(b["name"]), {"business": bid})
	if bid == "gym":
		_add_interactable("gym_train", "gym", door_pos - along * 5.5, 3.0, "Train at the gym", {})
	if bid == "cornerstore":
		var atm_pos: = door_pos - along * 5.5
		_add_interactable("atm", "atm", atm_pos, 3.0, "ATM — deposit / withdraw", {})
		_build_atm(atm_pos, north)
	if bid == "autoshop":
		var gas_pos: = door_pos + Vector3(0, 0, (1.5 if north else -1.5))
		_add_interactable("gas", "gas", gas_pos, 3.0, "Buy gas ($%.2f/gal)" % GameData.GAS_PRICE, {})
		_build_gas_pump(gas_pos + Vector3(2.5 if not north else -2.5, 0, 0))

func _build_atm(pos: Vector3, north: bool) -> void :
	var zf: = (- FRONT_Z + 0.3) if north else (FRONT_Z - 0.3)
	var b: = TrenchesStreetKit.Batch.new()
	b.box(Vector3(pos.x, 0.85, zf), Vector3(0.8, 1.7, 0.6), TrenchesStreetKit.flat(Color(0.22, 0.24, 0.28), 0.4, 0.5))
	b.box(Vector3(pos.x, 1.25, zf + (0.31 if north else -0.31)), Vector3(0.5, 0.35, 0.02), TrenchesStreetKit.glow(Color(0.3, 0.7, 1.0), 0.8, 1.6))
	b.commit(self, "ATM", true, TrenchesStreetKit.WARM_RANGE)
	var l: = TrenchesStreetKit.sign_text(self, "ATM", Vector3(pos.x, 1.85, zf + (0.31 if north else -0.31)), 0.6, 0.22, Color(0.5, 0.85, 1.0))
	l.rotation.y = 0.0 if north else PI

func _build_gas_pump(pos: Vector3) -> void :
	var b: = TrenchesStreetKit.Batch.new()
	b.box(Vector3(pos.x, 0.1, pos.z), Vector3(1.4, 0.2, 0.9), TrenchesStreetKit.flat(Color(0.6, 0.6, 0.6), 0.8))
	b.box(Vector3(pos.x, 0.95, pos.z), Vector3(0.7, 1.5, 0.45), TrenchesStreetKit.flat(Color(0.8, 0.12, 0.1), 0.45, 0.3))
	b.box(Vector3(pos.x, 1.45, pos.z), Vector3(0.5, 0.3, 0.47), TrenchesStreetKit.glow(Color(0.9, 0.95, 1.0), 0.4, 1.2))
	b.commit(self, "GasPump", true, TrenchesStreetKit.WARM_RANGE)
	_static_box(Vector3(pos.x, 0.85, pos.z), Vector3(0.8, 1.7, 0.5))

func _build_mural(front: Vector3, north: bool) -> void :
	var zf: = front.z + (0.06 if north else -0.06)
	var tag: = MeshInstance3D.new()
	var qm: = QuadMesh.new()
	qm.size = Vector2(6, 3)
	tag.mesh = qm
	var tm: = StandardMaterial3D.new()
	tm.albedo_color = Color(0.95, 0.35, 0.65, 0.9)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	tm.emission_enabled = true
	tm.emission = Color(0.95, 0.35, 0.65)
	tm.emission_energy_multiplier = 0.4
	tag.material_override = tm
	tag.position = Vector3(front.x, 2.6, zf)
	tag.rotation.y = 0.0 if north else PI
	tag.add_to_group("mural_tag_little_village")
	tag.visible = false
	add_child(tag)
	var l: = TrenchesStreetKit.sign_text(self, "MURAL WALL — paint your tag", Vector3(front.x, 5.2, zf + (0.02 if north else -0.02)), 7.0, 0.45, Color(0.98, 0.88, 0.4))
	l.rotation.y = 0.0 if north else PI
	_add_interactable("mural_little_village", "mural", Vector3(front.x, 0, front.z + (1.2 if north else -1.2)), 3.0, "Paint your tag ($5)", {"district": "little_village"})

func _street_sign(pos: Vector3, a: String, b: String) -> void :
	var bt: = TrenchesStreetKit.Batch.new()
	var pole: = TrenchesStreetKit.flat(Color(0.35, 0.36, 0.37), 0.5, 0.6)
	var green: = TrenchesStreetKit.flat(Color(0.05, 0.35, 0.18), 0.4)
	bt.cylinder(pos + Vector3(0, SIDEWALK_TOP, 0), 0.05, 0.05, 3.2, 6, pole)
	bt.box(pos + Vector3(0, 3.05, 0), Vector3(1.6, 0.3, 0.03), green)
	bt.box(pos + Vector3(0, 2.7, 0), Vector3(0.03, 0.3, 1.6), green)
	bt.commit(self, "StreetSign", false, TrenchesStreetKit.WARM_RANGE)
	for r in [0.0, PI]:
		var l: = TrenchesStreetKit.sign_text(self, b, pos + Vector3(0, 3.05, 0.02 * (1.0 if r == 0.0 else -1.0)), 1.45, 0.2, Color(1, 1, 1), Color(0.05, 0.35, 0.18, 1.0), 40)
		l.rotation.y = r
		var l2: = TrenchesStreetKit.sign_text(self, a, pos + Vector3(0.02 * (1.0 if r == 0.0 else -1.0), 2.7, 0), 1.45, 0.2, Color(1, 1, 1), Color(0.05, 0.35, 0.18, 1.0), 40)
		l2.rotation.y = r + PI * 0.5

func _stop_sign(pos: Vector3) -> void :
	var bt: = TrenchesStreetKit.Batch.new()
	bt.cylinder(pos + Vector3(0, SIDEWALK_TOP, 0), 0.04, 0.04, 2.5, 6, TrenchesStreetKit.flat(Color(0.35, 0.36, 0.37), 0.5, 0.6))
	bt.commit(self, "StopPole", false, TrenchesStreetKit.WARM_RANGE)
	var stop: = MeshInstance3D.new()
	var oct: = CylinderMesh.new()
	oct.top_radius = 0.38
	oct.bottom_radius = 0.38
	oct.height = 0.04
	oct.radial_segments = 8
	stop.mesh = oct
	stop.material_override = _mat(Color(0.75, 0.08, 0.08))
	stop.position = pos + Vector3(0, 2.55, 0)
	stop.rotation_degrees = Vector3(90, 90, 22.5)
	add_child(stop)
	var l: = TrenchesStreetKit.sign_text(self, "STOP", pos + Vector3(-0.03, 2.55, 0), 0.55, 0.2, Color(1, 1, 1), Color(0.6, 0, 0, 1), 48)
	l.rotation.y = - PI * 0.5

func _finish_street_spawns() -> void :
	# named cast stands in front of the business they work at
	for def in GameData.NPC_CAST:
		var place: = String(def.get("place", ""))
		if door_points.has(place):
			var d: Vector3 = door_points[place]
			var off: = float(abs(hash(String(def["id"]))) % 5) - 2.0
			npc_spawns[String(def["id"])] = Vector3(d.x + off, 0, clampf(d.z, -6.4, 6.4))
	var hp: Vector3 = door_points.get("apartments", Vector3(55, 0, 6.4))
	hp.z = clampf(hp.z, -6.4, 6.4)
	npc_spawns["home"] = hp
	update_lighting(int(Game.date_parts()["hour"]))
