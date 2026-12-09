extends CharacterBody3D
class_name GtaStyleRig

@export_group("Movement")
@export var walk_speed: float = 5.5
@export var sprint_speed: float = 9.8
@export var acceleration: float = 22.0
@export var deceleration: float = 26.0
@export var air_control: float = 0.45
@export var turn_speed: float = 14.0
@export var jump_velocity: float = 6.2
@export var gravity_scale: float = 1.35

@export_group("Responsiveness")
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0022
@export var min_pitch: float = deg_to_rad(-55.0)
@export var max_pitch: float = deg_to_rad(70.0)
@export var base_fov: float = 75.0
@export var sprint_fov: float = 84.0
@export var aim_fov: float = 58.0
@export var fov_lerp_speed: float = 12.0

@onready var visual_pivot: Node3D = $VisualPivot
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot / SpringArm3D
@onready var camera: Camera3D = $CameraPivot / SpringArm3D / Camera3D

var _yaw: float = 0.0
var _pitch: float = -0.2
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void :
	if not (OS.has_feature("mobile") or OS.has_feature("android")):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	camera.fov = base_fov
	camera_pivot.top_level = true

func _unhandled_input(event: InputEvent) -> void :
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch = clamp(_pitch - event.relative.y * mouse_sensitivity, min_pitch, max_pitch)
		camera_pivot.rotation = Vector3(_pitch, _yaw, 0.0)

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED

	if InputMap.has_action("jump") and event.is_action_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	elif event.is_action_pressed("ui_accept"):
		_jump_buffer_timer = jump_buffer_time

func _process(delta: float) -> void :
	camera_pivot.global_position = global_position + Vector3(0.0, 1.55, 0.0)

	var is_sprinting: = Input.is_key_pressed(KEY_SHIFT) and velocity.length() > 1.0
	var is_aiming: = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

	var target_fov: = base_fov
	if is_aiming:
		target_fov = aim_fov
	elif is_sprinting:
		target_fov = sprint_fov

	camera.fov = lerp(camera.fov, target_fov, clamp(fov_lerp_speed * delta, 0.0, 1.0))

func _physics_process(delta: float) -> void :
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = max(_coyote_timer - delta, 0.0)
		velocity.y -= _gravity * gravity_scale * delta

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = max(_jump_buffer_timer - delta, 0.0)
		if _coyote_timer > 0.0:
			velocity.y = jump_velocity
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0

	var input_dir: = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	var forward: = - camera_pivot.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var right: = camera_pivot.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var wish_dir: = (right * input_dir.x + forward * input_dir.y).normalized()
	var sprinting: = Input.is_key_pressed(KEY_SHIFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var target_speed: = sprint_speed if sprinting else walk_speed
	var target_vel: = wish_dir * target_speed

	var rate: = acceleration if wish_dir.length() > 0.01 else deceleration
	if not is_on_floor():
		rate *= air_control

	velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)

	if wish_dir.length() > 0.05 and visual_pivot:
		var target_angle: = atan2( - wish_dir.x, - wish_dir.z)
		visual_pivot.rotation.y = lerp_angle(visual_pivot.rotation.y, target_angle, clamp(turn_speed * delta, 0.0, 1.0))

	move_and_slide()
