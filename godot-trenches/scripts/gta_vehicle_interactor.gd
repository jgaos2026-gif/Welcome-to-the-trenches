extends Node
class_name GtaVehicleInteractor

@export var player_body: CharacterBody3D
@export var player_camera_pivot: Node3D
@export var player_camera: Camera3D
@export var interact_range: float = 3.2
@export var vehicle_group: StringName = &"vehicles"

var current_vehicle: GtaStreetVehicle = null

func _unhandled_input(event: InputEvent) -> void :
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if current_vehicle != null:
			exit_vehicle()
		else:
			var nearby: = _find_nearest_vehicle()
			if nearby != null:
				enter_vehicle(nearby)

func _find_nearest_vehicle() -> GtaStreetVehicle:
	if player_body == null:
		return null
	var best: GtaStreetVehicle = null
	var best_dist: = interact_range
	for node in get_tree().get_nodes_in_group(vehicle_group):
		if node is GtaStreetVehicle:
			var dist: = player_body.global_position.distance_to(node.global_position)
			if dist <= best_dist:
				best_dist = dist
				best = node
	return best

func enter_vehicle(vehicle: GtaStreetVehicle) -> void :
	current_vehicle = vehicle
	if player_body:
		player_body.visible = false
		player_body.set_physics_process(false)
		player_body.set_process_unhandled_input(false)
		var col: = player_body.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col:
			col.disabled = true

	if player_camera_pivot:
		player_camera_pivot.top_level = false
	if player_camera and vehicle.camera:
		player_camera.current = false
		vehicle.camera.current = true

	vehicle.set_driven(true)

func exit_vehicle() -> void :
	if current_vehicle == null:
		return
	var vehicle: = current_vehicle
	current_vehicle = null
	vehicle.set_driven(false)

	var exit_pos: = vehicle.global_position + vehicle.global_transform.basis.x * 2.2 + Vector3.UP * 0.6
	if player_body:
		player_body.global_position = exit_pos
		player_body.velocity = Vector3.ZERO
		player_body.visible = true
		player_body.set_physics_process(true)
		player_body.set_process_unhandled_input(true)
		var col: = player_body.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col:
			col.disabled = false

	if player_camera_pivot:
		player_camera_pivot.top_level = true
	if vehicle.camera and player_camera:
		vehicle.camera.current = false
		player_camera.current = true
