class_name TrenchAircraft
extends CharacterBody3D
## Flyable aircraft (v1.1): helicopters + planes, on the SAME vehicle
## enter/exit flow as cars (Interact/E, same camera handoff in main).
## No second vehicle system: main's _enter_aircraft/_exit_aircraft mirror
## _enter_car/_exit_car, and the world manager's focus follows the
## aircraft so districts stream correctly from the air.
## Feel is lift, tilt, speed. Sound-less is fine. Helicopters hover and
## climb; planes need runway speed for lift and land back on the runway
## (or anywhere flat enough). Parachute: jump from the air, deploy the
## chute, steer the descent, land on foot (player.gd owns the chute).

signal entered(aircraft)
signal exited(aircraft)
signal crashed(speed_drop)

var aircraft_id := ""
var aircraft_name := ""
var kind := "heli"  # "heli" or "plane"
var top_speed := 22.0
var climb_rate := 12.0
var damage := 0.0
var fuel := 100.0
var owned := false
var hot := false
var occupied := false
var on_ground := true
var throttle := 0.0
var rotor: Node3D = null
var prop: Node3D = null
var body_mesh: MeshInstance3D = null

func setup(aid: String, aname: String, akind: String, atop: float, ahot: bool = false, aowned: bool = false) -> void:
	aircraft_id = aid
	aircraft_name = aname
	kind = akind
	top_speed = atop
	hot = ahot
	owned = aowned
	_build_visual()

func _build_visual() -> void:
	for ch in get_children():
		if ch is MeshInstance3D:
			ch.queue_free()
	var mat := Textures.car_paint_mat(Color(0.75, 0.75, 0.78))
	var glass := Textures.glass_mat()
	body_mesh = MeshInstance3D.new()
	var body := BoxMesh.new()
	if kind == "heli":
		body.size = Vector3(2.4, 1.6, 4.2)
		body_mesh.mesh = body
		body_mesh.material_override = mat
		body_mesh.position = Vector3(0, 1.2, 0)
		add_child(body_mesh)
		var cabin := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(2.0, 0.9, 1.6)
		cabin.mesh = cm
		cabin.material_override = glass
		cabin.position = Vector3(0, 1.5, 1.2)
		add_child(cabin)
		# Rotor: a long thin box that spins over the body.
		rotor = Node3D.new()
		rotor.position = Vector3(0, 2.3, 0)
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(9.0, 0.08, 0.5)
		blade.mesh = bm
		blade.material_override = mat
		rotor.add_child(blade)
		add_child(rotor)
		# Skids.
		for sx in [-0.9, 0.9]:
			var skid := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.12, 0.12, 3.6)
			skid.mesh = sm
			skid.material_override = Textures.metal_mat()
			skid.position = Vector3(sx, 0.15, 0)
			add_child(skid)
	else:
		body.size = Vector3(2.2, 1.2, 7.0)
		body_mesh.mesh = body
		body_mesh.material_override = mat
		body_mesh.position = Vector3(0, 1.0, 0)
		add_child(body_mesh)
		var cabin := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.8, 0.8, 2.0)
		cabin.mesh = cm
		cabin.material_override = glass
		cabin.position = Vector3(0, 1.6, 1.5)
		add_child(cabin)
		# Wings + tail.
		var wing := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(11.0, 0.15, 1.8)
		wing.mesh = wm
		wing.material_override = mat
		wing.position = Vector3(0, 1.2, 0.5)
		add_child(wing)
		var tail := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(4.0, 0.12, 1.2)
		tail.mesh = tm
		tail.material_override = mat
		tail.position = Vector3(0, 1.3, -3.2)
		add_child(tail)
		# Propeller at the nose.
		prop = Node3D.new()
		prop.position = Vector3(0, 1.0, 3.6)
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 3.2, 0.08)
		blade.mesh = bm
		blade.material_override = Textures.metal_mat()
		prop.add_child(blade)
		add_child(prop)
	# Collision shape (shared).
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.5, 8.0) if kind == "plane" else Vector3(3.0, 2.5, 5.0)
	shape.shape = box
	shape.position = Vector3(0, 1.2, 0)
	add_child(shape)

func enter() -> void:
	occupied = true
	emit_signal("entered", self)

func exit() -> void:
	occupied = false
	throttle = 0.0
	emit_signal("exited", self)

func _physics_process(delta: float) -> void:
	if rotor != null:
		rotor.rotate_y(delta * (8.0 + throttle * 20.0))
	if prop != null:
		prop.rotate_z(delta * (4.0 + throttle * 24.0))
	if not occupied:
		# Parked: sit on the ground.
		if not is_on_floor():
			velocity.y -= 20.0 * delta
			velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
			move_and_slide()
		return
	var fwd := -global_transform.basis.z
	var steer := Input.get_axis("move_left", "move_right")
	var climb := Input.get_axis("crouch", "jump")
	if kind == "heli":
		# Helicopter: W/S forward/back, A/D turn, SPACE up, CTRL down.
		var drive := Input.get_axis("move_down", "move_up")
		var target_h := fwd * drive * top_speed
		target_h += global_transform.basis.x * Input.get_axis("move_left", "move_right") * top_speed * 0.5
		velocity.x = move_toward(velocity.x, target_h.x, 30.0 * delta)
		velocity.z = move_toward(velocity.z, target_h.z, 30.0 * delta)
		velocity.y = move_toward(velocity.y, climb * climb_rate, 20.0 * delta)
		rotation.y -= steer * 1.6 * delta
		# Tilt the body with the motion.
		if body_mesh != null:
			body_mesh.rotation.x = clampf(drive * 0.12, -0.15, 0.15)
			body_mesh.rotation.z = clampf(-steer * 0.15, -0.2, 0.2)
	else:
		# Plane: W throttle up, S throttle down, A/D bank/turn.
		throttle = clampf(throttle + Input.get_axis("move_down", "move_up") * 0.5 * delta, 0.0, 1.0)
		var speed := throttle * top_speed
		var target_h := fwd * speed
		velocity.x = move_toward(velocity.x, target_h.x, 8.0 * delta)
		velocity.z = move_toward(velocity.z, target_h.z, 8.0 * delta)
		# Lift once fast enough; stall (sink) below lift speed.
		var lift := 0.0
		if speed > 15.0:
			lift = (speed - 15.0) * 0.45 + climb * 2.0
		elif on_ground:
			lift = 0.0
		else:
			lift = -6.0
		velocity.y = move_toward(velocity.y, lift, 6.0 * delta)
		rotation.y -= steer * (0.6 + 0.8 * (speed / top_speed)) * delta
		if body_mesh != null:
			body_mesh.rotation.z = clampf(-steer * 0.35, -0.45, 0.45)
	move_and_slide()
	# Ground contact.
	if is_on_floor() or global_position.y <= 0.05:
		if velocity.y < -8.0:
			emit_signal("crashed", -velocity.y)
		on_ground = true
		if global_position.y < 0.05:
			global_position.y = 0.05
		velocity.y = 0.0
	else:
		on_ground = false
