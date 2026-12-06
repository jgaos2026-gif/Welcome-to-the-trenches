extends VehicleBody3D
class_name TrenchesVehicle

var fuel_percent := 82.0
var engine_condition := 94.0
var body_condition := 100.0
var trunk_capacity_kg := 90.0
var occupied := false
var display_name := "1988 Sedan"

func _ready() -> void:
	mass = 1250.0
	engine_force = 0.0
	brake = 0.0
	_build_car()

func _mat(color: Color, metallic := 0.0, roughness := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _build_car() -> void:
	var paint := _mat(Color(0.46, 0.16, 0.12), 0.55, 0.28)
	var glass := _mat(Color(0.09, 0.18, 0.21), 0.35, 0.16)
	var black := _mat(Color(0.035, 0.04, 0.04), 0.1, 0.78)
	var chassis := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.9, 0.62, 4.2)
	chassis.mesh = body_mesh
	chassis.position.y = 0.35
	chassis.material_override = paint
	add_child(chassis)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.58, 0.78, 2.0)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0, 1.0, -0.15)
	cabin.material_override = glass
	add_child(cabin)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.9, 0.72, 4.2)
	shape.shape = box
	shape.position.y = 0.42
	add_child(shape)
	for x in [-0.88, 0.88]:
		for z in [-1.35, 1.35]:
			var wheel := VehicleWheel3D.new()
			wheel.name = "Wheel_%s_%s" % [x, z]
			wheel.position = Vector3(x, -0.08, z)
			wheel.wheel_radius = 0.36
			wheel.wheel_rest_length = 0.18
			wheel.suspension_stiffness = 28.0
			wheel.damping_compression = 0.45
			wheel.damping_relaxation = 0.55
			wheel.use_as_traction = z < 0
			wheel.use_as_steering = absf(z) > 1.0
			add_child(wheel)
			var tire := MeshInstance3D.new()
			var tire_mesh := CylinderMesh.new()
			tire_mesh.top_radius = 0.36
			tire_mesh.bottom_radius = 0.36
			tire_mesh.height = 0.22
			tire.mesh = tire_mesh
			tire.position = wheel.position
			tire.rotation_degrees.z = 90
			tire.material_override = black
			add_child(tire)
	var lights := _mat(Color(1.0, 0.82, 0.48), 0.0, 0.2)
	for x in [-0.62, 0.62]:
		var lamp := MeshInstance3D.new()
		var lamp_mesh := BoxMesh.new()
		lamp_mesh.size = Vector3(0.32, 0.18, 0.08)
		lamp.mesh = lamp_mesh
		lamp.position = Vector3(x, 0.48, -2.12)
		lamp.material_override = lights
		add_child(lamp)

func drive(throttle: float, steering: float, braking: bool) -> void:
	if fuel_percent <= 0.0 or engine_condition <= 0.0:
		engine_force = 0.0
	else:
		engine_force = throttle * 1050.0 * (engine_condition / 100.0)
	steering = clamp(steering, -1.0, 1.0)
	self.steering = steering * 0.42
	brake = 28.0 if braking else 0.0
	if absf(throttle) > 0.1 and fuel_percent > 0.0:
		fuel_percent = maxf(0.0, fuel_percent - absf(throttle) * 0.0009)
