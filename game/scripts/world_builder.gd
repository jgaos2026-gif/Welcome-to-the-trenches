extends Node3D
class_name TrenchesWorld

var npc_spawns: Array[Dictionary] = []
var vehicle_spawn := Vector3(5.0, 0.15, 4.0)
var sun_light: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var environment_resource: Environment

func _ready() -> void:
	_build_environment()
	_build_neighborhood()

func _mat(color: Color, roughness := 0.82, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func _box(parent: Node3D, name: String, size: Vector3, pos: Vector3, material: Material, collision := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = material
	parent.add_child(instance)
	if collision:
		var body := StaticBody3D.new()
		body.name = name + "_Collision"
		body.position = pos
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		add_child(body)
	return instance

func _build_environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.10, 0.20, 0.30)
	sky_material.sky_horizon_color = Color(0.92, 0.53, 0.30)
	sky_material.ground_bottom_color = Color(0.10, 0.12, 0.12)
	sky_material.ground_horizon_color = Color(0.45, 0.35, 0.28)
	sky.sky_material = sky_material
	e.sky = sky
	environment_resource = e
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	e.fog_enabled = true
	e.fog_light_color = Color(0.78, 0.57, 0.43)
	e.fog_density = 0.0025
	env.environment = e
	add_child(env)
	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-34, -28, 0)
	sun_light.light_energy = 1.15
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 48.0
	add_child(sun_light)

func set_time_of_day(hour: float) -> void:
	var normalized_hour := fposmod(hour, 24.0)
	var daylight := clampf(sin((normalized_hour - 6.0) / 12.0 * PI), 0.0, 1.0)
	var dawn_dusk := 1.0 - absf(normalized_hour - 12.0) / 12.0
	sun_light.light_energy = 0.08 + daylight * 1.12
	sun_light.light_color = Color(0.30, 0.38, 0.62).lerp(Color(1.0, 0.86, 0.70), daylight)
	var sun_phase := clampf((normalized_hour - 6.0) / 12.0, 0.0, 1.0)
	sun_light.rotation_degrees.x = lerpf(18.0, -58.0, sun_phase)
	sky_material.sky_top_color = Color(0.012, 0.022, 0.075).lerp(Color(0.10, 0.20, 0.30), daylight)
	sky_material.sky_horizon_color = Color(0.07, 0.08, 0.16).lerp(Color(0.92, 0.53, 0.30), clampf(daylight + dawn_dusk * 0.15, 0.0, 1.0))
	environment_resource.ambient_light_energy = 0.16 + daylight * 0.39
	environment_resource.fog_light_color = Color(0.10, 0.12, 0.22).lerp(Color(0.78, 0.57, 0.43), daylight)

func _build_neighborhood() -> void:
	var asphalt := _mat(Color(0.105, 0.12, 0.12), 0.96)
	var sidewalk := _mat(Color(0.40, 0.39, 0.35))
	var curb := _mat(Color(0.57, 0.53, 0.45))
	_box(self, "Neighborhood_Ground", Vector3(100, 0.4, 54), Vector3(0, -0.42, 0), _mat(Color(0.20, 0.22, 0.19)), true)
	_box(self, "West_26th_Asphalt", Vector3(82, 0.18, 15), Vector3(0, -0.12, 0), asphalt, true)
	_box(self, "North_Sidewalk", Vector3(82, 0.32, 4.2), Vector3(0, -0.16, -9.5), sidewalk, true)
	_box(self, "South_Sidewalk", Vector3(82, 0.32, 4.2), Vector3(0, -0.16, 9.5), sidewalk, true)
	_box(self, "North_Curb", Vector3(82, 0.42, 0.28), Vector3(0, -0.02, -7.25), curb)
	_box(self, "South_Curb", Vector3(82, 0.42, 0.28), Vector3(0, -0.02, 7.25), curb)
	for i in range(15):
		_box(self, "Lane_Dash_%02d" % i, Vector3(2.1, 0.025, 0.13), Vector3(-38 + i * 5.4, -0.015, 0), _mat(Color(0.78, 0.70, 0.48)))
	var brick := _mat(Color(0.38, 0.19, 0.14))
	var cream := _mat(Color(0.68, 0.58, 0.43))
	var faded_blue := _mat(Color(0.25, 0.34, 0.37))
	var green := _mat(Color(0.25, 0.34, 0.27))
	var shop_red := _mat(Color(0.48, 0.19, 0.15))
	var shops := [
		{"x": -28.0, "z": -18.0, "w": 13.0, "color": brick, "label": "LAUNDROMAT"},
		{"x": -11.0, "z": -18.0, "w": 14.0, "color": faded_blue, "label": "PANADERIA"},
		{"x": 8.0, "z": -18.0, "w": 15.0, "color": shop_red, "label": "TAQUERIA ROSA"},
		{"x": 28.0, "z": -18.0, "w": 13.0, "color": green, "label": "AUTO REPAIR"},
		{"x": -27.0, "z": 18.0, "w": 15.0, "color": cream, "label": "COMMUNITY"},
		{"x": -7.0, "z": 18.0, "w": 14.0, "color": green, "label": "CORNER STORE"},
		{"x": 13.0, "z": 18.0, "w": 14.0, "color": faded_blue, "label": "GOLDEN GYM"},
		{"x": 31.0, "z": 18.0, "w": 12.0, "color": brick, "label": "ST. AGNES"}
	]
	for s in shops:
		_build_shop(s, s["color"])
	_build_arch()
	_build_street_furniture()

func _build_shop(data: Dictionary, wall: Material) -> void:
	var x: float = data["x"]
	var z: float = data["z"]
	var w: float = data["w"]
	var front_sign := _mat(Color(0.12, 0.13, 0.12), 0.45)
	var glass := _mat(Color(0.13, 0.26, 0.29, 0.82), 0.18, 0.25)
	var door := _mat(Color(0.18, 0.13, 0.10))
	var front_z := z + (5.2 if z < 0 else -5.2)
	_box(self, data["label"] + "_Building", Vector3(w, 10.0, 10.5), Vector3(x, 5.0, z), wall, true)
	_box(self, data["label"] + "_Storefront", Vector3(w * 0.78, 2.3, 0.18), Vector3(x, 3.3, front_z), front_sign)
	_box(self, data["label"] + "_Window", Vector3(w * 0.48, 2.3, 0.12), Vector3(x - w * 0.13, 1.45, front_z), glass)
	_box(self, data["label"] + "_Door", Vector3(1.5, 2.8, 0.16), Vector3(x + w * 0.30, 1.45, front_z), door)
	_box(self, data["label"] + "_Awning", Vector3(w * 0.84, 0.28, 1.15), Vector3(x, 2.75, front_z + (0.55 if z < 0 else -0.55)), _mat(Color(0.58, 0.28, 0.16)))
	for j in range(3):
		_box(self, "Upper_Window", Vector3(1.8, 1.4, 0.12), Vector3(x - w * 0.28 + j * w * 0.26, 7.0, front_z), glass)

func _build_arch() -> void:
	var stone := _mat(Color(0.69, 0.60, 0.46))
	_box(self, "Arch_Left_Pillar", Vector3(1.0, 6.5, 1.0), Vector3(-37, 3.2, -4.5), stone)
	_box(self, "Arch_Right_Pillar", Vector3(1.0, 6.5, 1.0), Vector3(-29, 3.2, -4.5), stone)
	_box(self, "Little_Village_Arch", Vector3(9.0, 1.0, 1.0), Vector3(-33, 6.5, -4.5), stone)
	_box(self, "Arch_Plaque", Vector3(6.6, 0.75, 0.18), Vector3(-33, 6.5, -3.9), _mat(Color(0.12, 0.16, 0.14), 0.4, 0.15))

func _build_street_furniture() -> void:
	var metal := _mat(Color(0.16, 0.18, 0.18), 0.38, 0.72)
	var warm := _mat(Color(1.0, 0.68, 0.30), 0.3, 0.1)
	for x in [-30.0, -15.0, 0.0, 15.0, 30.0]:
		var pole := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.055
		mesh.bottom_radius = 0.08
		mesh.height = 6.0
		pole.mesh = mesh
		pole.position = Vector3(x, 3.0, -7.0)
		pole.material_override = metal
		add_child(pole)
		_box(self, "Streetlight_Lamp", Vector3(0.38, 0.18, 0.38), Vector3(x, 5.85, -7.0), warm)
	for x in [-24.0, -4.0, 17.0, 34.0]:
		_box(self, "Tree_Trunk", Vector3(0.35, 2.3, 0.35), Vector3(x, 1.0, 12.0), _mat(Color(0.25, 0.16, 0.11)))
		var crown := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.5
		sphere.height = 3.0
		crown.mesh = sphere
		crown.position = Vector3(x, 3.0, 12.0)
		crown.material_override = _mat(Color(0.16, 0.27, 0.17))
		add_child(crown)
	npc_spawns = [
		{"id":"rosa","name":"Rosa","role":"Taqueria owner","position":Vector3(8.0, 0.0, -10.8),"trust":42.0,"loyalty":20.0,"grudge":0.0,"suspicion":8.0},
		{"id":"johnson","name":"Mr. Johnson","role":"Neighborhood elder","position":Vector3(-7.0, 0.0, 11.0),"trust":55.0,"loyalty":35.0,"grudge":0.0,"suspicion":4.0},
		{"id":"tony","name":"Tony","role":"Mechanic","position":Vector3(28.0, 0.0, -10.8),"trust":30.0,"loyalty":25.0,"grudge":5.0,"suspicion":18.0},
		{"id":"nia","name":"Nia","role":"Local artist","position":Vector3(14.0, 0.0, 11.0),"trust":38.0,"loyalty":18.0,"grudge":0.0,"suspicion":12.0},
		{"id":"payphone","name":"Payphone","role":"26th Street phone","position":Vector3(0.0, 0.0, -5.8),"trust":0.0,"loyalty":0.0,"grudge":0.0,"suspicion":0.0}
	]
