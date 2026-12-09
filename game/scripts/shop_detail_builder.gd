extends Node3D
class_name ShopDetailBuilder

@export var shop_id: String = "panaderia_luz"
@export var shop_name: String = "PANADERIA LUZ"
## Game business id for this shop ("panaderia", "taqueria", ...).
## Passed to the keeper so its dialogue can find open Ωs about the
## shop (v1.5.0 #2). Distinct from shop_id (the builder's interior
## variant key: "panaderia_luz", "discos_26", "lavanderia").
@export var business_id: String = "panaderia"
@export var wall_color: Color = Color(0.58, 0.27, 0.19)
@export var trim_color: Color = Color(0.14, 0.13, 0.12)
@export var awning_color: Color = Color(0.85, 0.58, 0.18)
@export var interior_light_color: Color = Color(1.0, 0.78, 0.48)
@export var facade_width: float = 12.0
@export var facade_height: float = 5.4
@export var facade_depth: float = 6.5

var exterior_group: Node3D
var interior_group: Node3D
var interior_spawn: Marker3D
var exit_point: Marker3D
var shopkeeper: ShopkeeperNPC

func _ready() -> void:
	exterior_group = Node3D.new()
	exterior_group.name = "Exterior"
	add_child(exterior_group)

	interior_group = Node3D.new()
	interior_group.name = "Interior"
	add_child(interior_group)

	_build_exterior_storefront()
	_build_interior_shop()

func _make_box_body(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, color: Color, metallic: float = 0.0, roughness: float = 0.65, emission: Color = Color.BLACK, emission_energy: float = 0.0, with_collision: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)

	if with_collision:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)

	parent.add_child(body)
	return body

func _build_exterior_storefront() -> void:
	_make_box_body(exterior_group, "SidewalkApron", Vector3(facade_width, 0.18, 2.2), Vector3(0.0, 0.09, facade_depth * 0.5 + 1.1), Color(0.42, 0.42, 0.45), 0.0, 0.85)

	var pier_w := (facade_width - 6.4) * 0.5
	_make_box_body(exterior_group, "LeftPier", Vector3(pier_w, facade_height, 0.5), Vector3(-facade_width * 0.5 + pier_w * 0.5, facade_height * 0.5, facade_depth * 0.5), wall_color, 0.0, 0.72)
	_make_box_body(exterior_group, "RightPier", Vector3(pier_w, facade_height, 0.5), Vector3(facade_width * 0.5 - pier_w * 0.5, facade_height * 0.5, facade_depth * 0.5), wall_color, 0.0, 0.72)

	_make_box_body(exterior_group, "UpperFacade", Vector3(facade_width, 1.8, 0.6), Vector3(0.0, facade_height - 0.9, facade_depth * 0.5), wall_color.darkened(0.12), 0.0, 0.7)
	_make_box_body(exterior_group, "SignBoard", Vector3(facade_width * 0.76, 0.78, 0.25), Vector3(0.0, facade_height - 0.85, facade_depth * 0.5 + 0.35), trim_color, 0.2, 0.35, interior_light_color, 0.45, false)

	_make_box_body(exterior_group, "DisplayWindow", Vector3(4.2, 2.2, 0.12), Vector3(-1.1, 1.85, facade_depth * 0.5), Color(0.55, 0.72, 0.82, 0.45), 0.1, 0.08, interior_light_color, 0.65, false)
	_make_box_body(exterior_group, "DoorFrame", Vector3(2.0, 2.7, 0.2), Vector3(2.1, 1.35, facade_depth * 0.5), trim_color, 0.3, 0.4)

	var awning := _make_box_body(exterior_group, "AwningCanopy", Vector3(facade_width * 0.88, 0.22, 1.55), Vector3(0.0, 3.15, facade_depth * 0.5 + 0.75), awning_color, 0.05, 0.55, Color.BLACK, 0.0, false)
	awning.rotation.x = deg_to_rad(-12.0)

	_make_box_body(exterior_group, "BackWall", Vector3(facade_width, facade_height, 0.4), Vector3(0.0, facade_height * 0.5, -facade_depth * 0.5), wall_color.darkened(0.15), 0.0, 0.75)
	_make_box_body(exterior_group, "LeftWall", Vector3(0.4, facade_height, facade_depth), Vector3(-facade_width * 0.5, facade_height * 0.5, 0.0), wall_color.darkened(0.1), 0.0, 0.75)
	_make_box_body(exterior_group, "RightWall", Vector3(0.4, facade_height, facade_depth), Vector3(facade_width * 0.5, facade_height * 0.5, 0.0), wall_color.darkened(0.1), 0.0, 0.75)

func _build_interior_shop() -> void:
	_make_box_body(interior_group, "ShopFloor", Vector3(10.0, 0.2, 9.0), Vector3(0.0, 0.0, 0.0), Color(0.28, 0.24, 0.21), 0.05, 0.55)
	_make_box_body(interior_group, "ShopCeiling", Vector3(10.0, 0.2, 9.0), Vector3(0.0, 3.6, 0.0), Color(0.18, 0.18, 0.2), 0.0, 0.8)
	_make_box_body(interior_group, "IntBackWall", Vector3(10.0, 3.6, 0.3), Vector3(0.0, 1.8, -4.35), wall_color.darkened(0.2), 0.0, 0.7)
	_make_box_body(interior_group, "IntLeftWall", Vector3(0.3, 3.6, 9.0), Vector3(-4.85, 1.8, 0.0), wall_color.darkened(0.2), 0.0, 0.7)
	_make_box_body(interior_group, "IntRightWall", Vector3(0.3, 3.6, 9.0), Vector3(4.85, 1.8, 0.0), wall_color.darkened(0.2), 0.0, 0.7)
	_make_box_body(interior_group, "IntFrontWall", Vector3(10.0, 3.6, 0.3), Vector3(0.0, 1.8, 4.35), wall_color.darkened(0.2), 0.0, 0.7)

	_make_box_body(interior_group, "ServiceCounter", Vector3(4.4, 1.05, 1.1), Vector3(-0.6, 0.525, -1.4), trim_color.lightened(0.12), 0.15, 0.4)
	_make_box_body(interior_group, "BackShelfA", Vector3(2.4, 2.1, 0.65), Vector3(-2.4, 1.05, -3.5), Color(0.35, 0.26, 0.18), 0.0, 0.6, interior_light_color, 0.15)
	_make_box_body(interior_group, "BackShelfB", Vector3(2.4, 2.1, 0.65), Vector3(0.8, 1.05, -3.5), Color(0.35, 0.26, 0.18), 0.0, 0.6, interior_light_color, 0.15)

	match shop_id:
		"discos_26":
			_make_box_body(interior_group, "SpeakerLeft", Vector3(0.85, 1.8, 0.8), Vector3(-3.6, 0.9, -2.6), Color(0.08, 0.08, 0.1), 0.3, 0.4, Color(0.35, 0.55, 1.0), 0.5)
			_make_box_body(interior_group, "SpeakerRight", Vector3(0.85, 1.8, 0.8), Vector3(3.4, 0.9, -2.6), Color(0.08, 0.08, 0.1), 0.3, 0.4, Color(0.95, 0.35, 0.65), 0.5)
		"lavanderia":
			for i in range(3):
				_make_box_body(interior_group, "Washer_%d" % i, Vector3(0.95, 1.05, 0.95), Vector3(-3.6, 0.525, -1.5 + i * 1.4), Color(0.86, 0.88, 0.9), 0.4, 0.25)

	var light := OmniLight3D.new()
	light.light_color = interior_light_color
	light.light_energy = 1.8
	light.omni_range = 9.0
	light.position = Vector3(0.0, 3.1, -1.2)
	interior_group.add_child(light)

	interior_spawn = Marker3D.new()
	interior_spawn.name = "InteriorSpawn"
	interior_spawn.position = Vector3(0.0, 0.2, 2.8)
	interior_group.add_child(interior_spawn)

	exit_point = Marker3D.new()
	exit_point.name = "ExitPoint"
	exit_point.position = Vector3(0.0, 0.2, 3.4)
	interior_group.add_child(exit_point)

	shopkeeper = ShopkeeperNPC.new()
	shopkeeper.name = "Shopkeeper"
	shopkeeper.shop_title = shop_name
	shopkeeper.business_id = business_id
	shopkeeper.position = Vector3(-0.6, 0.1, -2.45)
	var keeper_mesh := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.65
	keeper_mesh.mesh = cap
	keeper_mesh.position = Vector3(0.0, 0.825, 0.0)
	shopkeeper.add_child(keeper_mesh)
	interior_group.add_child(shopkeeper)
