class_name TrenchBoat
extends CharacterBody3D
## Boats (the encyclopedia: vehicle simulation). A lakefront boat on the
## lake water: enter, drive, exit — the same vehicle flow as cars
## (Interact/E to enter, the same camera handoff in main). Water-level
## movement, forward/back + steer, no gravity, no fuel. The boat stays
## on the water (y = the water level); steering is slower than a car.

var boat_id := "lake_boat"
var speed := 0.0
var top_speed := 14.0
var accel := 6.0
var steer_angle := 0.0
var occupied := false
var water_y := -0.2

func setup(bid: String, pos: Vector3) -> void:
	boat_id = bid
	global_position = pos
	_build_mesh()

func _build_mesh() -> void:
	# Hull: a long box, tapered at the bow (a second, smaller box).
	var hull := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(2.2, 0.6, 5.0)
	hull.mesh = hm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.85, 0.85)
	mat.roughness = 0.4
	hull.material_override = mat
	hull.position = Vector3(0, 0.3, 0)
	add_child(hull)
	var bow := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 0.5, 1.2)
	bow.mesh = bm
	bow.material_override = mat
	bow.position = Vector3(0, 0.35, 2.8)
	add_child(bow)
	# A bench seat + a small outboard motor.
	var seat := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(1.8, 0.15, 0.6)
	seat.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.4, 0.2, 0.1)
	seat.material_override = smat
	seat.position = Vector3(0, 0.65, -0.5)
	add_child(seat)
	var motor := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.4, 0.7, 0.3)
	motor.mesh = mm
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.1, 0.1, 0.1)
	motor.material_override = mmat
	motor.position = Vector3(0, 0.5, -2.6)
	add_child(motor)
	# Collision: a box the player can stand on / bump into.
	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.0, 5.0)
	shape.shape = box
	shape.position = Vector3(0, 0.5, 0)
	body.add_child(shape)
	add_child(body)

func enter() -> void:
	occupied = true

func exit() -> void:
	occupied = false
	speed = 0.0

func _physics_process(delta: float) -> void:
	# The boat floats at the water level (no gravity).
	global_position.y = water_y
	if not occupied:
		speed = move_toward(speed, 0.0, accel * delta)
		velocity = Vector3.ZERO
		return
	var throttle := Input.get_axis("move_down", "move_up")
	var steer := Input.get_axis("move_left", "move_right")
	speed = clampf(speed + throttle * accel * delta, -top_speed * 0.4, top_speed)
	if absf(speed) > 0.5:
		steer_angle = lerpf(steer_angle, steer * 0.6, clampf(delta * 3.0, 0.0, 1.0))
		rotation.y -= steer_angle * delta * (1.0 if speed > 0 else -1.0) * 0.8
	var fwd := -global_transform.basis.z
	velocity = fwd * speed
	move_and_slide()
