extends Node3D
class_name RealisticCarVisuals

@export var vehicle_body: VehicleBody3D
@export var body_pivot: Node3D
@export var paint_color: Color = Color(0.76, 0.14, 0.12)

@export var front_left_wheel_mesh: Node3D
@export var front_right_wheel_mesh: Node3D
@export var rear_left_wheel_mesh: Node3D
@export var rear_right_wheel_mesh: Node3D
@export var wheel_radius: float = 0.38

@export var roll_angle_deg: float = 4.2
@export var pitch_angle_deg: float = 2.6

var _paint_mat: StandardMaterial3D
var _glass_mat: StandardMaterial3D
var _tire_mat: StandardMaterial3D
var _rim_mat: StandardMaterial3D
var _headlight_mat: StandardMaterial3D
var _taillight_mat: StandardMaterial3D
var _wheel_spin_angle: float = 0.0
var _prev_forward_speed: float = 0.0

func _ready() -> void :
	if vehicle_body == null and get_parent() is VehicleBody3D:
		vehicle_body = get_parent() as VehicleBody3D
	_create_materials()
	_build_car_body_detail()

func _create_materials() -> void :
	_paint_mat = StandardMaterial3D.new()
	_paint_mat.albedo_color = paint_color
	_paint_mat.metallic = 0.82
	_paint_mat.roughness = 0.2
	_paint_mat.clearcoat_enabled = true
	_paint_mat.clearcoat = 1.0
	_paint_mat.clearcoat_roughness = 0.05

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.08, 0.11, 0.14, 0.58)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.metallic = 0.15
	_glass_mat.roughness = 0.06
	_glass_mat.clearcoat_enabled = true
	_glass_mat.clearcoat = 0.8

	_tire_mat = StandardMaterial3D.new()
	_tire_mat.albedo_color = Color(0.09, 0.09, 0.1)
	_tire_mat.metallic = 0.0
	_tire_mat.roughness = 0.88

	_rim_mat = StandardMaterial3D.new()
	_rim_mat.albedo_color = Color(0.78, 0.8, 0.84)
	_rim_mat.metallic = 0.9
	_rim_mat.roughness = 0.22

	_headlight_mat = StandardMaterial3D.new()
	_headlight_mat.albedo_color = Color(1.0, 0.96, 0.85)
	_headlight_mat.emission_enabled = true
	_headlight_mat.emission = Color(1.0, 0.92, 0.72)
	_headlight_mat.emission_energy_multiplier = 2.6

	_taillight_mat = StandardMaterial3D.new()
	_taillight_mat.albedo_color = Color(0.55, 0.04, 0.04)
	_taillight_mat.emission_enabled = true
	_taillight_mat.emission = Color(1.0, 0.08, 0.06)
	_taillight_mat.emission_energy_multiplier = 1.1

func _add_part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var box: = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _build_car_body_detail() -> void :
	if body_pivot == null:
		body_pivot = Node3D.new()
		body_pivot.name = "BodyPivot"
		add_child(body_pivot)

	_add_part(body_pivot, Vector3(1.92, 0.56, 4.35), Vector3(0.0, 0.55, 0.0), _paint_mat)
	_add_part(body_pivot, Vector3(1.66, 0.52, 2.1), Vector3(0.0, 1.06, 0.18), _paint_mat)
	_add_part(body_pivot, Vector3(1.7, 0.38, 1.92), Vector3(0.0, 1.05, 0.18), _glass_mat)
	_add_part(body_pivot, Vector3(1.96, 0.24, 0.22), Vector3(0.0, 0.36, -2.22), _tire_mat)
	_add_part(body_pivot, Vector3(1.96, 0.24, 0.22), Vector3(0.0, 0.36, 2.22), _tire_mat)

	_add_part(body_pivot, Vector3(0.38, 0.16, 0.08), Vector3(-0.66, 0.64, -2.18), _headlight_mat)
	_add_part(body_pivot, Vector3(0.38, 0.16, 0.08), Vector3(0.66, 0.64, -2.18), _headlight_mat)

	_add_part(body_pivot, Vector3(0.44, 0.16, 0.08), Vector3(-0.68, 0.68, 2.18), _taillight_mat)
	_add_part(body_pivot, Vector3(0.44, 0.16, 0.08), Vector3(0.68, 0.68, 2.18), _taillight_mat)

	for side_x in [-0.66, 0.66]:
		var spot: = SpotLight3D.new()
		spot.position = Vector3(side_x, 0.64, -2.25)
		spot.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
		spot.light_color = Color(1.0, 0.93, 0.78)
		spot.light_energy = 2.4
		spot.spot_range = 24.0
		spot.spot_angle = 36.0
		body_pivot.add_child(spot)

func _process(delta: float) -> void :
	if vehicle_body == null:
		return

	var forward_dir: = - vehicle_body.global_transform.basis.z
	var right_dir: = vehicle_body.global_transform.basis.x
	var forward_speed: = vehicle_body.linear_velocity.dot(forward_dir)
	var lateral_speed: = vehicle_body.linear_velocity.dot(right_dir)
	var accel: = (forward_speed - _prev_forward_speed) / maxf(delta, 0.001)
	_prev_forward_speed = forward_speed

	_wheel_spin_angle -= (forward_speed * delta) / maxf(wheel_radius, 0.1)

	for w in [front_left_wheel_mesh, front_right_wheel_mesh, rear_left_wheel_mesh, rear_right_wheel_mesh]:
		if w:
			w.rotation.x = _wheel_spin_angle

	if front_left_wheel_mesh:
		front_left_wheel_mesh.rotation.y = vehicle_body.steering
	if front_right_wheel_mesh:
		front_right_wheel_mesh.rotation.y = vehicle_body.steering

	if body_pivot:
		var target_roll: = deg_to_rad(clampf( - lateral_speed * 0.45, - roll_angle_deg, roll_angle_deg))
		var target_pitch: = deg_to_rad(clampf(accel * 0.12, - pitch_angle_deg, pitch_angle_deg))
		body_pivot.rotation.z = lerp_angle(body_pivot.rotation.z, target_roll, clampf(10.0 * delta, 0.0, 1.0))
		body_pivot.rotation.x = lerp_angle(body_pivot.rotation.x, target_pitch, clampf(10.0 * delta, 0.0, 1.0))

	var is_braking: = vehicle_body.brake > 2.0 or (forward_speed > 0.5 and accel < -4.0)
	_taillight_mat.emission_energy_multiplier = 3.4 if is_braking else 1.1
