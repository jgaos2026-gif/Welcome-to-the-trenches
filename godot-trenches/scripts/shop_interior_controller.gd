extends Node3D
class_name ShopInteriorController

signal entered_shop(shop_id: String, shop_name: String)
signal exited_shop(shop_id: String, shop_name: String)

@export var player_body: CharacterBody3D
@export var street_root: Node3D
@export var interior_root: Node3D
@export var interior_spawn: Marker3D
@export var exit_door_point: Marker3D
@export var shopkeeper_node: Node3D
@export var prompt_label: Label

@export var shop_id: String = "panaderia_luz"
@export var shop_name: String = "PANADERIA LUZ"
@export var door_interact_radius: float = 2.4

var is_inside: bool = false
var _street_return_pos: Vector3 = Vector3.ZERO
var _street_return_rot_y: float = 0.0

func _ready() -> void :
	if interior_root:
		interior_root.visible = false
		_set_subtree_active(interior_root, false)

func _process(_delta: float) -> void :
	if player_body == null or prompt_label == null:
		return

	if not is_inside and street_root and street_root.visible:
		var dist_to_door: = player_body.global_position.distance_to(global_position)
		if dist_to_door <= door_interact_radius:
			prompt_label.text = "[Interact] Enter " + shop_name
			prompt_label.visible = true
			return
	elif is_inside and exit_door_point:
		var dist_to_exit: = player_body.global_position.distance_to(exit_door_point.global_position)
		if dist_to_exit <= door_interact_radius:
			prompt_label.text = "[Interact] Step out to 26th St"
			prompt_label.visible = true
			return

func try_interact() -> bool:
	if player_body == null:
		return false

	if not is_inside:
		if player_body.global_position.distance_to(global_position) <= door_interact_radius:
			enter()
			return true
	else:
		if exit_door_point and player_body.global_position.distance_to(exit_door_point.global_position) <= door_interact_radius:
			exit()
			return true
	return false

func enter() -> void :
	if is_inside:
		return
	is_inside = true
	_street_return_pos = player_body.global_position
	_street_return_rot_y = player_body.rotation.y

	if street_root:
		street_root.visible = false
		_set_subtree_active(street_root, false)

	if interior_root:
		interior_root.visible = true
		_set_subtree_active(interior_root, true)

	if interior_spawn:
		player_body.velocity = Vector3.ZERO
		player_body.global_position = interior_spawn.global_position
		player_body.rotation.y = interior_spawn.global_rotation.y

	entered_shop.emit(shop_id, shop_name)

func exit() -> void :
	if not is_inside:
		return
	is_inside = false

	if interior_root:
		interior_root.visible = false
		_set_subtree_active(interior_root, false)

	if street_root:
		street_root.visible = true
		_set_subtree_active(street_root, true)

	player_body.velocity = Vector3.ZERO
	player_body.global_position = _street_return_pos + ( - player_body.global_transform.basis.z * 0.6)
	player_body.rotation.y = _street_return_rot_y

	exited_shop.emit(shop_id, shop_name)

func _set_subtree_active(root: Node, active: bool) -> void :
	root.set_process(active)
	root.set_physics_process(active)
	for child in root.get_children():
		if child is CollisionShape3D or child is CollisionPolygon3D:
			child.disabled = not active
		_set_subtree_active(child, active)
