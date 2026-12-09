class_name TrenchesWorldBounds
extends Node3D
# v1.3.1 world edge. Before this, only the 240x70 m Little Village slab had floor
# collision: every district road was visual only, so walking or driving past the slab
# dropped the body to y -20 (void, then a respawn). This node owns:
#  - floor collision over the whole playable rectangle (minus the canal + lake water)
#  - invisible walls at the rectangle edge (cars + people stop there)
#  - a visual ground ring + Lake Michigan surface that run on to the horizon
#  - a low-poly skyline ring (one MultiMesh per side) so the edge is never a void
#  - safe respawn: a player or car found outside the rectangle / below the street
#    is put back inside on the nearest point.

const RECT: = Rect2(-360.0, -215.0, 760.0, 365.0)   # x -360..400, z -215..150
const WALL_H: = 40.0
const VOID_Y: = -6.0
# water cut-outs (no floor: boats float there, the swim recovery handles people)
const WATER_RECTS: = [Rect2(-100.0, 94.0, 200.0, 36.0), Rect2(276.0, -100.0, 124.0, 190.0)]
# floor boxes covering RECT minus WATER_RECTS (x0, z0, x1, z1)
const FLOOR_BOXES: = [
	[-360.0, -215.0, 400.0, -100.0],
	[-360.0, -100.0, 276.0, 94.0],
	[-360.0, 94.0, -100.0, 150.0],
	[100.0, 94.0, 276.0, 150.0],
	[-100.0, 130.0, 100.0, 150.0],
	[276.0, 90.0, 400.0, 150.0],
]

var main: Node = null
var respawns: = 0
var _toast_cd: = 0.0

static func inside(p: Vector3, margin: float = 0.0) -> bool:
	return p.x >= RECT.position.x + margin and p.x <= RECT.end.x - margin and p.z >= RECT.position.y + margin and p.z <= RECT.end.y - margin

static func clamp_inside(p: Vector3, margin: float = 4.0) -> Vector3:
	return Vector3(clampf(p.x, RECT.position.x + margin, RECT.end.x - margin), p.y, clampf(p.z, RECT.position.y + margin, RECT.end.y - margin))

static func in_water(p: Vector3) -> bool:
	for r in WATER_RECTS:
		if (r as Rect2).has_point(Vector2(p.x, p.z)):
			return true
	return false

static func has_floor_at(x: float, z: float) -> bool:
	for b in FLOOR_BOXES:
		if x >= b[0] and x <= b[2] and z >= b[1] and z <= b[3]:
			return true
	return false

func _ready() -> void:
	name = "WorldBounds"
	_build_floor()
	_build_walls()
	_build_far_ground()
	_build_skyline()

func _static_box(pos: Vector3, size: Vector3) -> void:
	var body: = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs: = CollisionShape3D.new()
	var bs: = BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = pos
	add_child(body)

func _build_floor() -> void:
	for b in FLOOR_BOXES:
		var sx: float = b[2] - b[0]
		var sz: float = b[3] - b[1]
		_static_box(Vector3(b[0] + sx * 0.5, -0.5, b[1] + sz * 0.5), Vector3(sx, 1.0, sz))
		# visual ground under the districts (gaps between district meshes used to show sky)
		_plane(Vector3(b[0] + sx * 0.5, -0.04, b[1] + sz * 0.5), Vector2(sx, sz), _ground_mat())

var _gm: StandardMaterial3D = null
func _ground_mat() -> StandardMaterial3D:
	if _gm == null:
		_gm = StandardMaterial3D.new()
		_gm.albedo_color = Color(0.36, 0.35, 0.33)
		_gm.roughness = 0.95
		var tex: Texture2D = Textures.concrete()
		if tex != null:
			_gm.albedo_texture = tex
			_gm.uv1_scale = Vector3(160, 160, 1)
			_gm.albedo_color = Color(0.55, 0.54, 0.52)
	return _gm

func _build_walls() -> void:
	var c: = RECT.get_center()
	var t: = 2.0
	_static_box(Vector3(RECT.position.x - t * 0.5, WALL_H * 0.5, c.y), Vector3(t, WALL_H, RECT.size.y + 4))
	_static_box(Vector3(RECT.end.x + t * 0.5, WALL_H * 0.5, c.y), Vector3(t, WALL_H, RECT.size.y + 4))
	_static_box(Vector3(c.x, WALL_H * 0.5, RECT.position.y - t * 0.5), Vector3(RECT.size.x + 4, WALL_H, t))
	_static_box(Vector3(c.x, WALL_H * 0.5, RECT.end.y + t * 0.5), Vector3(RECT.size.x + 4, WALL_H, t))

func _flat(col: Color, rough: float = 0.95) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m

func _plane(pos: Vector3, size: Vector2, mat: Material) -> void:
	var mi: = MeshInstance3D.new()
	var pm: = PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_far_ground() -> void:
	# ground ring outside the playable rectangle (4 planes), lake continues east
	var g: = _flat(Color(0.2, 0.2, 0.21))
	var lake: = _flat(Color(0.05, 0.12, 0.17), 0.15)
	lake.metallic_specular = 0.8
	var far: = 2500.0
	var x0: = RECT.position.x
	var x1: = RECT.end.x
	var z0: = RECT.position.y
	var z1: = RECT.end.y
	_plane(Vector3((x0 - far + x0) * 0.5, -0.05, (z0 + z1) * 0.5), Vector2(far, (z1 - z0) + far * 2.0), g)      # west
	_plane(Vector3((x0 + x1) * 0.5, -0.05, z0 - far * 0.5), Vector2(x1 - x0, far), g)                             # north
	_plane(Vector3((x0 + x1) * 0.5, -0.05, z1 + far * 0.5), Vector2(x1 - x0, far), g)                             # south
	_plane(Vector3(x1 + far * 0.5, -0.25, (z0 + z1) * 0.5), Vector2(far, (z1 - z0) + far * 2.0), lake)           # east = Lake Michigan

func _build_skyline() -> void:
	# one MultiMesh per side: distant blocks of flats + a taller downtown cluster to the
	# north-east. Low poly, no collision, faded by the scene fog.
	var rng: = RandomNumberGenerator.new()
	rng.seed = 13101
	var mat: = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	var box: = BoxMesh.new()
	box.size = Vector3.ONE
	box.material = mat
	var sides: = [
		["west", Vector2(RECT.position.x - 30.0, RECT.position.y - 40.0), Vector2(RECT.position.x - 160.0, RECT.end.y + 40.0)],
		["north", Vector2(RECT.position.x - 40.0, RECT.position.y - 30.0), Vector2(RECT.end.x - 60.0, RECT.position.y - 170.0)],
		["south", Vector2(RECT.position.x - 40.0, RECT.end.y + 30.0), Vector2(RECT.end.x - 60.0, RECT.end.y + 160.0)],
	]
	for s in sides:
		var a: Vector2 = s[1]
		var b: Vector2 = s[2]
		var mm: = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = box
		var n: = 90
		mm.instance_count = n
		for i in n:
			var x: = rng.randf_range(minf(a.x, b.x), maxf(a.x, b.x))
			var z: = rng.randf_range(minf(a.y, b.y), maxf(a.y, b.y))
			var h: = rng.randf_range(7.0, 18.0)
			if String(s[0]) == "north" and x > 60.0:
				h = rng.randf_range(30.0, 110.0)   # the Loop on the skyline
			var w: = rng.randf_range(12.0, 26.0)
			var d: = rng.randf_range(10.0, 22.0)
			var t: = Transform3D(Basis().scaled(Vector3(w, h, d)), Vector3(x, h * 0.5, z))
			mm.set_instance_transform(i, t)
			var v: = rng.randf_range(0.28, 0.45)
			mm.set_instance_color(i, Color(v * 1.05, v * 0.95, v * 0.9))
		var mmi: = MultiMeshInstance3D.new()
		mmi.name = "Skyline_" + String(s[0])
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

func _physics_process(delta: float) -> void:
	_toast_cd = maxf(_toast_cd - delta, 0.0)
	if main == null:
		return
	if bool(main.get("_in_interior")):
		return
	var car = main.get("current_car")
	if car != null and is_instance_valid(car):
		if check_body(car, true):
			car.speed = 0.0
	elif main.get("current_aircraft") == null:
		var p = main.get("player_node")
		if p != null and is_instance_valid(p):
			check_body(p, false)

# returns true when the body was moved back inside
func check_body(body: Node3D, is_car: bool) -> bool:
	var p: = body.global_position
	var outside: = not inside(p, -1.0)
	var fell: = p.y < VOID_Y and not in_water(p)
	if not outside and not fell:
		return false
	var q: = clamp_inside(p, 6.0)
	if not has_floor_at(q.x, q.z) or in_water(q):
		q = Vector3(-20, 0, 2.6)
	q.y = 0.6 if is_car else 0.3
	body.global_position = q
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
	respawns += 1
	if _toast_cd <= 0.0 and body.is_inside_tree():
		var g = body.get_tree().root.get_node_or_null("Game")
		if g != null:
			g.emit_signal("toast", "That's the edge of the neighborhood. Turn back.")
		_toast_cd = 4.0
	return true
