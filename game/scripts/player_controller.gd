extends CharacterBody3D
class_name TrenchesPlayer

@export var walk_speed := 5.2
@export var acceleration := 18.0
@export var gravity := 18.0
var move_input := Vector2.ZERO
var look_input := Vector2.ZERO
var in_vehicle := false
var active_vehicle: VehicleBody3D
var camera_pivot: Node3D
var camera: Camera3D
var interact_target: Node3D

func _ready() -> void:
	name = "Player"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.75
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.88
	add_child(collision)
	var visual := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.36
	body_mesh.height = 1.72
	visual.mesh = body_mesh
	visual.position.y = 0.88
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.49, 0.29, 0.20)
	visual.material_override = skin
	add_child(visual)
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 1.55, 0)
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 2.6, 6.8)
	camera.rotation_degrees.x = -12
	camera.current = true
	camera.fov = 72
	camera_pivot.add_child(camera)
	set_physics_process(true)

func set_controls(move: Vector2, look: Vector2 = Vector2.ZERO) -> void:
	move_input = move.limit_length(1.0)
	look_input = look

func apply_look(delta_pixels: Vector2) -> void:
	camera_pivot.rotation.y -= delta_pixels.x * 0.004
	camera_pivot.rotation.x = clamp(camera_pivot.rotation.x - delta_pixels.y * 0.003, -0.65, 0.25)

func _physics_process(delta: float) -> void:
	if in_vehicle:
		visible = false
		global_position = active_vehicle.global_position
		return
	visible = true
	var input_dir := move_input
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var pad := pads[0]
		var left_x := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		var left_y := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		var stick := Vector2(left_x, left_y)
		if stick.length() < 0.16:
			stick = Vector2.ZERO
		else:
			stick = stick.limit_length(1.0)
		input_dir = stick if stick.length() > move_input.length() else input_dir
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): input_dir.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): input_dir.x += 1.0
	input_dir = input_dir.limit_length(1.0)
	var direction := Vector3(input_dir.x, 0, input_dir.y)
	if direction.length() > 0.01:
		direction = direction.rotated(Vector3.UP, camera_pivot.rotation.y)
		velocity.x = move_toward(velocity.x, direction.x * walk_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, direction.z * walk_speed, acceleration * delta)
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 10.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	if not pads.is_empty():
		var pad := pads[0]
		var right_x := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X)
		var right_y := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		if absf(right_x) > 0.14:
			camera_pivot.rotation.y -= right_x * delta * 2.2
		if absf(right_y) > 0.14:
			camera_pivot.rotation.x = clamp(camera_pivot.rotation.x - right_y * delta * 1.5, -0.65, 0.25)
	if look_input.length() > 0.01:
		camera_pivot.rotation.y -= look_input.x * delta * 2.2
		camera_pivot.rotation.x = clamp(camera_pivot.rotation.x - look_input.y * delta, -0.65, 0.25)

func enter_vehicle(vehicle: VehicleBody3D) -> void:
	active_vehicle = vehicle
	in_vehicle = true
	visible = false
	camera.reparent(vehicle)
	camera.position = Vector3(0, 3.0, 7.5)
	camera.rotation_degrees = Vector3(-14, 0, 0)

func exit_vehicle() -> void:
	if not is_instance_valid(active_vehicle): return
	var vehicle := active_vehicle
	in_vehicle = false
	active_vehicle = null
	camera.reparent(camera_pivot)
	camera.position = Vector3(0, 2.6, 6.8)
	camera.rotation_degrees = Vector3(-12, 0, 0)
	global_position = vehicle.global_position + vehicle.global_basis.x * 2.0 + Vector3.UP * 0.2
	visible = true
