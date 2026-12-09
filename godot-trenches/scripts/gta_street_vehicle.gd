extends VehicleBody3D
class_name GtaStreetVehicle

@export_group("Engine & Braking")
@export var max_engine_force: float = 1750.0
@export var reverse_engine_force: float = 1150.0
@export var brake_force: float = 52.0
@export var max_speed_kph: float = 165.0

@export_group("Steering & Drift")
@export var max_steer_angle: float = 0.54
@export var high_speed_steer_scale: float = 0.42
@export var steer_response: float = 12.0
@export var normal_grip: float = 2.8
@export var drift_grip_scale: float = 0.46

@export_group("Camera & Feedback")
@export var camera_pivot: Node3D
@export var camera: Camera3D
@export var camera_juice: GtaCameraJuice
@export var base_fov: float = 75.0
@export var max_speed_fov: float = 92.0
@export var mouse_sensitivity: float = 0.0022
@export var auto_center_delay: float = 1.2

@export var wheel_fl: VehicleWheel3D
@export var wheel_fr: VehicleWheel3D
@export var wheel_rl: VehicleWheel3D
@export var wheel_rr: VehicleWheel3D

var is_driven: bool = false
var _current_steer: float = 0.0
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.2
var _manual_look_timer: float = 0.0
var _prev_speed: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

func _ready() -> void :
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	if camera_pivot:
		camera_pivot.top_level = true

func set_driven(active: bool) -> void :
	is_driven = active
	if active and camera_pivot:
		_cam_yaw = rotation.y
		_cam_pitch = -0.2
		camera_pivot.global_position = global_position + Vector3(0.0, 1.85, 0.0)
		camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

func _on_body_entered(_body: Node) -> void :
	if not is_driven:
		return
	var speed_drop: = maxf(_prev_speed - linear_velocity.length(), 0.0)
	if speed_drop > 4.5 and camera_juice:
		camera_juice.add_trauma(clampf(speed_drop / 18.0, 0.15, 0.85))

func _unhandled_input(event: InputEvent) -> void :
	if not is_driven:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_cam_yaw -= event.relative.x * mouse_sensitivity
		_cam_pitch = clamp(_cam_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-42.0), deg_to_rad(52.0))
		_manual_look_timer = auto_center_delay

func _process(delta: float) -> void :
	if not is_driven or camera_pivot == null:
		return

	camera_pivot.global_position = global_position + Vector3(0.0, 1.85, 0.0)

	if _manual_look_timer > 0.0:
		_manual_look_timer -= delta
	else:
		var forward_yaw: = atan2( - global_transform.basis.z.x, - global_transform.basis.z.z)
		_cam_yaw = lerp_angle(_cam_yaw, forward_yaw, clamp(2.5 * delta, 0.0, 1.0))

	camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

	if camera:
		var speed_ratio: float = clampf(linear_velocity.length() / (max_speed_kph / 3.6), 0.0, 1.0)
		var target_fov: float = lerpf(base_fov, max_speed_fov, speed_ratio)
		camera.fov = lerp(camera.fov, target_fov, clamp(11.0 * delta, 0.0, 1.0))

func _physics_process(delta: float) -> void :
	_prev_speed = linear_velocity.length()

	if not is_driven:
		engine_force = 0.0
		brake = brake_force * 0.6
		return

	var throttle: = Input.get_axis("move_back", "move_forward")
	if is_zero_approx(throttle):
		throttle = Input.get_axis("ui_down", "ui_up")

	var steer_input: = Input.get_axis("move_right", "move_left")
	if is_zero_approx(steer_input):
		steer_input = Input.get_axis("ui_right", "ui_left")

	var drifting: = Input.is_key_pressed(KEY_SPACE)
	var speed_mps: = linear_velocity.length()
	var max_mps: = max_speed_kph / 3.6
	var speed_ratio: float = clampf(speed_mps / max_mps, 0.0, 1.0)

	var steer_scale: float = lerpf(1.0, high_speed_steer_scale, speed_ratio)
	_current_steer = lerp(_current_steer, steer_input * max_steer_angle * steer_scale, clamp(steer_response * delta, 0.0, 1.0))
	steering = _current_steer

	var forward_dir: = - global_transform.basis.z
	var forward_speed: = linear_velocity.dot(forward_dir)

	if throttle > 0.0:
		if forward_speed < -0.5:
			brake = brake_force
			engine_force = 0.0
		else:
			brake = 0.0
			engine_force = max_engine_force * throttle if speed_mps < max_mps else 0.0
	elif throttle < 0.0:
		if forward_speed > 1.0:
			brake = brake_force * abs(throttle)
			engine_force = 0.0
		else:
			brake = 0.0
			engine_force = - reverse_engine_force * abs(throttle)
	else:
		engine_force = 0.0
		brake = brake_force * 0.25 if speed_mps > 0.4 else brake_force

	var grip: = normal_grip * (drift_grip_scale if drifting else 1.0)
	for wheel in [wheel_fl, wheel_fr, wheel_rl, wheel_rr]:
		if wheel:
			wheel.wheel_friction_slip = grip

	apply_central_force(Vector3.DOWN * _gravity * 0.28 * mass * speed_ratio)
