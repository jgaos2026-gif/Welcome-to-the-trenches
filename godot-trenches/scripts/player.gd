class_name TrenchPlayer
extends CharacterBody3D





const WALK_SPEED: = 4.0
const SPRINT_SPEED: = 7.0
const CROUCH_SPEED: = 2.2
const JUMP_VELOCITY: = 5.0
const GRAVITY: = 20.0
const MOUSE_SENS: = 0.0022
const TOUCH_SENS: = 0.004

var yaw: = 0.0
var pitch: = 0.0
var driving: = false
var parachuting: = false
var _chute: MeshInstance3D = null
var _parachute_stumble: = 0.0
var _chute_late: = false
var current_weapon: = "none"
var fire_cooldown: = 0.0
var reload_lockout: = 0.0
var interactables: Array = []
var npcs: Array = []
var aim_target: TrenchNPC = null
var _aim_lock_timer: = 0.0

var _stamina: = 100.0



const WEAPON_ORDER: = ["pistol", "desert_eagle", "shotgun", "sawn_shotgun", "rifle", "ak47", "ak74", "sniper", "smg", "uzi", "bazooka", "knife", "katana", "machete", "bat", "grenade", "sticky_bomb", "molotov"]



const COYOTE_TIME: = 0.12
const JUMP_BUFFER_TIME: = 0.12
const MOVE_ACCEL: = 22.0
const MOVE_DECEL: = 26.0
var _coyote_timer: = 0.0
var _jump_buffer_timer: = 0.0
var _fall_speed: = 0.0


var _shake_trauma: = 0.0
var _shake_noise: = FastNoiseLite.new()
var _shake_time: = 0.0
var _head_base_y: = 1.7
var _tp_head: MeshInstance3D = null

@onready var head: Node3D = $Head
@onready var fp_camera: Camera3D = $Head / FPCamera
@onready var tp_pivot: Node3D = $Head / TPPivot
@onready var tp_camera: Camera3D = $Head / TPPivot / SpringArm3D / TPCamera
@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var muzzle_light: OmniLight3D = $Head / MuzzleLight
@onready var tracer: MeshInstance3D = $Head / Tracer

var _tracer_timer: = 0.0
var _flash_timer: = 0.0
var _viewmodel: MeshInstance3D = null
var _viewmodel_mat_pistol: StandardMaterial3D
var _viewmodel_mat_knife: StandardMaterial3D
var _vis: TrenchesCharacterVisual = null
var _vis_char: = ""

# v1.2: Marcus and Renee are rigged, animated models (Quaternius, CC0) in third person
func _ensure_visual() -> void :
	var who: String = String(Game.active)
	if _vis != null and _vis_char == who:
		return
	if _vis != null:
		_vis.queue_free()
		_vis = null
	_vis_char = who
	var v: = TrenchesCharacterVisual.new()
	v.name = "PlayerVisual"
	add_child(v)
	var model: = "f_casual" if who == "renee" else "m_casual_hoodie"
	var skin: = Color(0.62, 0.43, 0.3) if who == "marcus" else Color(0.78, 0.58, 0.44)
	var hair: = Color(0.07, 0.05, 0.04) if who == "marcus" else Color(0.18, 0.1, 0.06)
	if v.setup(model, _outfit_color(), skin, hair, true, 1.8 if who == "marcus" else 1.68):
		_vis = v
	else:
		v.queue_free()

func _outfit_color() -> Color:
	var oid: = String(Game.active_char().get("outfit", "street"))
	var o: = GameData.outfit_by_id(oid)
	var col: = Color(0.2, 0.35, 0.6)
	if not o.is_empty():
		col = o["color"]
		if oid == "gang":
			var g: = GameData.gang_by_id(String(Game.active_char().get("gang", "")))
			if not g.is_empty():
				col = g["color"]
	return col

func _ready() -> void :
	yaw = float(Game.active_char()["yaw"])
	rotation.y = yaw

	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_shake_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_shake_noise.frequency = 18.0
	_apply_camera_mode()
	_build_viewmodel()
	_build_tp_head()
	_ensure_visual()
	_apply_camera_mode()
	# v1.2 camera fix: the spring arm was tilted +35 deg (camera BELOW the head, looking up the
	# player's back). Now it sits above and behind, tilted down, and its orbit pitch is clamped.
	var arm: = tp_pivot.get_node_or_null("SpringArm3D") as SpringArm3D
	if arm != null:
		arm.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-14.0)), Vector3(0, 0.25, 0))
		arm.spring_length = 4.2
		arm.margin = 0.25
		arm.collision_mask = 1
	fp_camera.near = 0.08
	tp_camera.near = 0.15
	# v1.3 cinematic follow camera: tp_camera stays the (spring-arm) target; cine_cam is the
	# one actually rendered in third person and follows it with slight lag + handheld sway.
	cine_cam = Camera3D.new()
	cine_cam.name = "CineCam"
	cine_cam.top_level = true
	cine_cam.near = 0.15
	cine_cam.far = tp_camera.far
	add_child(cine_cam)
	_apply_camera_mode()

func _build_viewmodel() -> void :

	_viewmodel = MeshInstance3D.new()
	_viewmodel_mat_pistol = StandardMaterial3D.new()
	_viewmodel_mat_pistol.albedo_color = Color(0.12, 0.12, 0.14)
	_viewmodel_mat_pistol.roughness = 0.35
	_viewmodel_mat_knife = StandardMaterial3D.new()
	_viewmodel_mat_knife.albedo_color = Color(0.75, 0.78, 0.82)
	_viewmodel_mat_knife.roughness = 0.25
	_viewmodel_mat_knife.metallic = 0.7
	_viewmodel.position = Vector3(0.35, -0.28, -0.6)
	_viewmodel.visible = false
	head.add_child(_viewmodel)
	_update_viewmodel()

func _update_viewmodel() -> void :
	if _viewmodel == null:
		return
	if current_weapon == "pistol":
		var bm: = BoxMesh.new()
		bm.size = Vector3(0.07, 0.12, 0.3)
		_viewmodel.mesh = bm
		_viewmodel.material_override = _viewmodel_mat_pistol
		_viewmodel.visible = true
	elif current_weapon == "knife":
		var bm2: = BoxMesh.new()
		bm2.size = Vector3(0.02, 0.1, 0.42)
		_viewmodel.mesh = bm2
		_viewmodel.material_override = _viewmodel_mat_knife
		_viewmodel.visible = true
	else:
		_viewmodel.visible = false

func _build_tp_head() -> void :



	_tp_head = MeshInstance3D.new()
	var sph: = SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	_tp_head.mesh = sph
	var hmat: = StandardMaterial3D.new()
	hmat.albedo_color = Color(0.85, 0.65, 0.5)
	_tp_head.material_override = hmat
	_tp_head.position = Vector3(0, 0.15, 0)
	_tp_head.visible = false
	head.add_child(_tp_head)
	var eye_mat: = StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.05, 0.05, 0.06)
	for ex in [-0.08, 0.08]:
		var eye: = MeshInstance3D.new()
		var es: = SphereMesh.new()
		es.radius = 0.025
		es.height = 0.05
		eye.mesh = es
		eye.material_override = eye_mat
		eye.position = Vector3(ex, 0.19, -0.2)
		_tp_head.add_child(eye)
	var nose: = MeshInstance3D.new()
	var nb: = BoxMesh.new()
	nb.size = Vector3(0.04, 0.06, 0.05)
	nose.mesh = nb
	nose.material_override = eye_mat
	nose.position = Vector3(0, 0.13, -0.22)
	_tp_head.add_child(nose)
	var mouth: = MeshInstance3D.new()
	var mb: = BoxMesh.new()
	mb.size = Vector3(0.09, 0.015, 0.02)
	mouth.mesh = mb
	var mmat: = StandardMaterial3D.new()
	mmat.albedo_color = Color(0.45, 0.2, 0.18)
	mouth.material_override = mmat
	mouth.position = Vector3(0, 0.06, -0.21)
	_tp_head.add_child(mouth)
	var hair: = MeshInstance3D.new()
	var hs: = SphereMesh.new()
	hs.radius = 0.23
	hs.height = 0.3
	hair.mesh = hs
	var hair_mat: = StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.08, 0.06, 0.05)
	hair.material_override = hair_mat
	hair.position = Vector3(0, 0.22, 0.03)
	hair.scale = Vector3(1.0, 0.7, 1.0)
	_tp_head.add_child(hair)

func add_shake(amount: float) -> void :
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)

var cine_cam: Camera3D = null
var _cine_snap: = true
var _sway_t: = 0.0

func third_camera() -> Camera3D:
	return cine_cam if cine_cam != null else tp_camera

func _apply_camera_mode() -> void :
	var mode: String = Game.settings.get("camera", "first")
	if mode == "third":
		fp_camera.current = false
		tp_camera.current = cine_cam == null
		if cine_cam != null:
			cine_cam.current = true
			_cine_snap = true
		body_mesh.visible = _vis == null
		if _tp_head != null:
			_tp_head.visible = _vis == null
		if _vis != null:
			_vis.visible = true
	else:
		fp_camera.current = true
		tp_camera.current = false
		if cine_cam != null:
			cine_cam.current = false
		body_mesh.visible = false
		if _tp_head != null:
			_tp_head.visible = false
		if _vis != null:
			_vis.visible = false

func toggle_camera() -> void :
	Game.settings["camera"] = "third" if Game.settings.get("camera", "first") == "first" else "first"
	_apply_camera_mode()
	Game.emit_signal("toast", "Camera: %s person" % Game.settings["camera"])

func _unhandled_input(event: InputEvent) -> void :
	if driving:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative * MOUSE_SENS)
	if event is InputEventScreenDrag:
		var vp: = get_viewport().get_visible_rect().size
		if event.position.x > vp.x * 0.45:
			_look(event.relative * TOUCH_SENS * float(Game.settings.get("cam_sens", 1.0)))

func _look(delta_vec: Vector2) -> void :
	yaw -= delta_vec.x
	pitch = clampf(pitch - delta_vec.y, -1.45, 1.45)
	rotation.y = yaw
	head.rotation.x = pitch
	var c: = Game.active_char()
	if bool(c["onboarding"]["move"]) and not bool(c["onboarding"]["look"]):
		c["onboarding"]["look"] = true
		Game.emit_signal("state_changed")

func _process(delta: float) -> void :
	if fire_cooldown > 0.0:
		fire_cooldown -= delta
	if reload_lockout > 0.0:
		reload_lockout -= delta
	if _tracer_timer > 0.0:
		_tracer_timer -= delta
		if _tracer_timer <= 0.0:
			tracer.visible = false
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			muzzle_light.light_energy = 0.0

	if bool(Game.settings.get("gyro", false)):
		var gyro: = Input.get_gyroscope()
		if gyro.length() > 0.01:
			_look(Vector2( - gyro.y, gyro.x) * delta * 2.0)

	var rx: = Input.get_joy_axis(0, JOY_AXIS_RIGHT_X) + TouchGamepad.cam_vec.x
	var ry: = Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y) + TouchGamepad.cam_vec.y
	# v1.3.1: settings-driven deadzone (rescaled) + camera sensitivity
	var dzv: = DriveControls.stick_deadzone(Vector2(rx, ry), float(Game.settings.get("stick_deadzone", 0.15)))
	rx = dzv.x
	ry = dzv.y
	var csens: = 2.4 * float(Game.settings.get("cam_sens", 1.0))
	if absf(rx) > 0.0 or absf(ry) > 0.0:
		yaw -= rx * delta * csens
		pitch = clampf(pitch - ry * delta * csens, -1.45, 1.45)
		rotation.y = yaw
		head.rotation.x = pitch








	var aiming: = Input.is_action_pressed("aim")
	if not driving and current_weapon != "none" and String(GameData.WEAPONS.get(current_weapon, {}).get("kind", "")) == "gun":
		var cam: = fp_camera if fp_camera.current else tp_camera
		var t: = Weapons.aim_assist_target(self, cam, npcs)
		if t != null:
			aim_target = t
			_aim_lock_timer = 0.3
		elif _aim_lock_timer > 0.0:
			_aim_lock_timer -= delta
		else:
			aim_target = null
		if aim_target != null and is_instance_valid(aim_target):
			var assist: = float(Game.settings.get("aim_assist", 0.7))
			if aiming:
				assist = minf(1.0, assist + 0.2)

			var to_t: Vector3 = (aim_target.global_position + Vector3(0, 1.2, 0)) - head.global_position
			var want_yaw: = atan2( - to_t.x, - to_t.z)
			var want_pitch: = atan2(to_t.y, Vector2(to_t.x, to_t.z).length())
			yaw = lerpf(yaw, want_yaw, clampf(assist * 0.35 * delta * 10.0, 0.0, 1.0))
			pitch = lerpf(pitch, clampf(want_pitch, -1.45, 1.45), clampf(assist * 0.35 * delta * 10.0, 0.0, 1.0))
			rotation.y = yaw
			head.rotation.x = pitch
	else:
		aim_target = null


	if not driving:
		var sprinting: = Input.is_action_pressed("sprint") and velocity.length() > 1.0
		var target_fov: = 79.0 if sprinting else 70.0
		if aiming:
			target_fov -= 8.0
		if not fp_camera.current:
			target_fov = 74.0 if sprinting else 65.0
			if aiming:
				target_fov -= 8.0
		fp_camera.fov = lerpf(fp_camera.fov, target_fov, clampf(12.0 * delta, 0.0, 1.0))
		tp_camera.fov = lerpf(tp_camera.fov, target_fov, clampf(12.0 * delta, 0.0, 1.0))



	# keep the third-person orbit between looking slightly up and looking well down
	tp_pivot.rotation.x = clampf(pitch, -0.85, 0.35) - pitch
	_update_cine_cam(delta)
	_shake_time += delta * 24.0
	if _shake_trauma > 0.0:
		var shake: = _shake_trauma * _shake_trauma
		var ox: = _shake_noise.get_noise_2d(_shake_time, 0.0) * 0.08 * shake
		var oy: = _shake_noise.get_noise_2d(0.0, _shake_time) * 0.08 * shake
		var roll: = _shake_noise.get_noise_2d(_shake_time, 10.0) * deg_to_rad(2.2) * shake
		head.position = Vector3(ox, _head_base_y + oy, 0.0)
		head.rotation.z = roll
		_shake_trauma = maxf(_shake_trauma - delta * 1.8, 0.0)
	else:
		head.position = Vector3(lerpf(head.position.x, 0.0, clampf(20.0 * delta, 0.0, 1.0)), _head_base_y, 0.0)
		head.rotation.z = lerpf(head.rotation.z, 0.0, clampf(20.0 * delta, 0.0, 1.0))

func apply_outfit() -> void :


	var oid: = String(Game.active_char().get("outfit", "street"))
	var o: = GameData.outfit_by_id(oid)
	var col: = Color(0.2, 0.35, 0.6)
	if not o.is_empty():
		col = o["color"]
		if oid == "gang":
			var g: = GameData.gang_by_id(String(Game.active_char().get("gang", "")))
			if not g.is_empty():
				col = g["color"]
	if body_mesh != null and body_mesh.material_override is StandardMaterial3D:
		(body_mesh.material_override as StandardMaterial3D).albedo_color = col
	_ensure_visual()
	if _vis != null:
		_vis.set_outfit(col)
	_apply_camera_mode()

func deploy_parachute() -> void :


	if parachuting or is_on_floor():
		return
	parachuting = true
	_chute_late = velocity.y < -12.0
	_chute = MeshInstance3D.new()
	_chute.name = "Chute"
	var cm: = BoxMesh.new()
	cm.size = Vector3(2.4, 0.15, 2.4)
	_chute.mesh = cm
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.3, 0.2)
	mat.roughness = 0.7
	_chute.material_override = mat
	_chute.position = Vector3(0, 1.6, 0)
	add_child(_chute)
	Game.emit_signal("toast", "Chute out. Steer with the stick — land soft.")

func _land_parachute() -> void :



	parachuting = false
	if _chute != null:
		_chute.queue_free()
		_chute = null
	var impact: = 9.0 if _chute_late else 3.0
	if impact > 6.0:
		var c: = Game.active_char()
		var hp: = int(c["skills"]["health"])
		c["skills"]["health"] = maxi(5, hp - 15)
		_parachute_stumble = 1.0
		add_shake(0.5)
		Game.emit_signal("toast", "Hard landing! Health %d." % int(c["skills"]["health"]))
	else:
		Game.emit_signal("toast", "Soft landing.")

# v1.3 bug sweep: fall-through-the-map recovery. If the body drops far below the
# street (a district streamed in late, a seam, a teleport into unloaded ground),
# put it back on the last spot where it stood on a floor.
var _last_safe_pos: = Vector3(-20, 0.2, 2.6)
var _safe_timer: = 0.0
const FALL_LIMIT_Y: = -20.0

# v1.3.1 shop interiors are 12x10 m rooms: short spring arm, no cinematic lag (the lagging
# camera used to swing through the walls), snap on enter/exit.
var interior_mode: = false
func set_interior_mode(on: bool) -> void:
	interior_mode = on
	var arm: = tp_pivot.get_node_or_null("SpringArm3D") as SpringArm3D
	if arm != null:
		arm.spring_length = 2.3 if on else 4.2
		arm.margin = 0.35 if on else 0.25
	_cine_snap = true
	_last_safe_pos = global_position if on else _last_safe_pos

func fall_recover() -> bool:
	if global_position.y >= FALL_LIMIT_Y:
		return false
	global_position = _last_safe_pos + Vector3(0, 1.0, 0)
	velocity = Vector3.ZERO
	parachuting = false
	Game.emit_signal("toast", "You lost your footing. Back on the block.")
	return true

# v1.3: smooth follow with slight lag, gentle handheld sway on foot (cinematic + tier)
var sway_enabled: = true
func _update_cine_cam(delta: float) -> void:
	if cine_cam == null or not cine_cam.current:
		return
	cine_cam.fov = tp_camera.fov
	var target: = tp_camera.global_transform
	if interior_mode or _cine_snap or cine_cam.global_position.distance_to(target.origin) > 6.0:
		cine_cam.global_transform = target
		_cine_snap = false
		return
	var kp: = clampf(11.0 * delta, 0.0, 1.0)
	var kr: = clampf(14.0 * delta, 0.0, 1.0)
	var pos: = cine_cam.global_position.lerp(target.origin, kp)
	var q: = cine_cam.global_transform.basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(), kr)
	var b: = Basis(q)
	if sway_enabled and TrenchCinematic.enabled():
		_sway_t += delta
		var amp: = 0.012 + 0.02 * clampf(Vector2(velocity.x, velocity.z).length() / SPRINT_SPEED, 0.0, 1.0)
		pos += b * Vector3(sin(_sway_t * 1.3) * amp, sin(_sway_t * 1.9 + 1.0) * amp * 0.7, 0.0)
		b = b * Basis(Vector3.FORWARD, sin(_sway_t * 0.9) * 0.004)
	cine_cam.global_transform = Transform3D(b, pos)

# v1.3: in third person the body turns to face where it is moving (no more strafing
# sideways with a forward walk cycle); with a gun out it faces the camera.
func _face_motion(delta: float) -> void:
	if _vis == null or fp_camera.current:
		return
	var hv: = Vector2(velocity.x, velocity.z)
	var target_local: = 0.0
	var armed: = current_weapon != "none" and String(GameData.WEAPONS.get(current_weapon, {}).get("kind", "")) == "gun"
	if hv.length() > 0.4 and not armed:
		target_local = wrapf(atan2(-velocity.x, -velocity.z) - yaw, -PI, PI)
	elif hv.length() <= 0.4 and not armed:
		target_local = _vis.rotation.y
	_vis.rotation.y = lerp_angle(_vis.rotation.y, target_local, clampf(12.0 * delta, 0.0, 1.0))

func _physics_process(delta: float) -> void :
	if driving:
		return
	if fall_recover():
		return
	_safe_timer -= delta
	if _safe_timer <= 0.0 and is_on_floor() and global_position.y > -2.0:
		_safe_timer = 0.5
		_last_safe_pos = global_position
	if _parachute_stumble > 0.0:
		_parachute_stumble -= delta
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	if parachuting:

		var input_vec: = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var dir: Vector3 = (transform.basis * Vector3(input_vec.x, 0, input_vec.y))
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
		velocity.x = move_toward(velocity.x, dir.x * 4.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, dir.z * 4.0, 12.0 * delta)
		velocity.y = move_toward(velocity.y, -3.0, 10.0 * delta)
		move_and_slide()
		if is_on_floor():
			_land_parachute()
		return
	var input_vec: = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var sprinting: = Input.is_action_pressed("sprint")
	var crouching: = Input.is_action_pressed("crouch")



	var c0: = Game.active_char()
	var stamina_skill: = float(c0.get("skills", {}).get("stamina", 3))
	if sprinting and input_vec.length() > 0.1 and float(c0.get("needs", {}).get("energy", 100.0)) > 10.0 and _stamina > 0.0:
		_stamina = maxf(0.0, _stamina - maxf(2.0, 8.0 - stamina_skill) * delta)
	else:
		sprinting = false
		_stamina = minf(100.0, _stamina + 4.0 * delta)
	var speed: = CROUCH_SPEED if crouching else (SPRINT_SPEED if sprinting else WALK_SPEED)

	var injury_sev: = int(Game.active_char().get("injury", {}).get("severity", 0))
	if injury_sev > 0:
		speed *= maxf(0.25, 1.0 - 0.25 * float(injury_sev))
	var dir: Vector3 = (transform.basis * Vector3(input_vec.x, 0, input_vec.y))
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
	if dir != Vector3.ZERO:
		var c: = Game.active_char()
		if not bool(c["onboarding"]["move"]):
			c["onboarding"]["move"] = true
			Game.emit_signal("state_changed")

	var target_vel: = dir * speed
	var rate: = MOVE_ACCEL if dir.length() > 0.01 else MOVE_DECEL
	velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)

	if is_on_floor():
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)
		velocity.y -= GRAVITY * delta
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = JUMP_BUFFER_TIME
	elif _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = JUMP_VELOCITY
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
	_head_base_y = lerpf(_head_base_y, 1.1 if crouching else 1.7, clampf(delta * 10.0, 0.0, 1.0))
	move_and_slide()
	if _vis != null:
		_vis.set_motion(Vector2(velocity.x, velocity.z).length(), delta)
		_face_motion(delta)


	if is_on_floor() and velocity.y <= 0.0 and _fall_speed > 8.0:
		add_shake(0.2)
		if _fall_speed > 12.0:
			var c: = Game.active_char()
			c["skills"]["health"] = maxi(5, int(c["skills"]["health"]) - 20)
			_parachute_stumble = 1.0
			Game.emit_signal("toast", "Hard landing! Health %d." % int(c["skills"]["health"]))
	_fall_speed = - velocity.y if not is_on_floor() else 0.0


func nearest_interactable() -> Dictionary:
	var best: = {}
	var best_d: = 1000000000.0
	var fwd: = - global_transform.basis.z
	for it in interactables:
		var pos: Vector3 = it["pos"]
		var d: = global_position.distance_to(pos)
		if d > float(it["radius"]) + 1.5:
			continue
		var to: Vector3 = (pos - global_position)
		to.y = 0.0
		if to.length() > 0.5 and fwd.dot(to.normalized()) < 0.1:
			continue
		if d < best_d:
			best_d = d
			best = it
	return best


func take_damage(amount: float, source: String = "") -> void :



	var c: = Game.active_char()
	var hp: = float(c.get("health", 100.0)) - amount
	c["health"] = maxf(hp, 0.0)
	if Weapons.sfx != null:
		Weapons.sfx.play_pain(global_position)
	add_shake(clampf(amount / 40.0, 0.1, 0.6))
	if hp <= 0.0:
		Game.ledger_append("PLAYER_DOWN", {"character": Game.active, "source": source})
		Game.game_over = true

func select_weapon(weapon_id: String) -> Dictionary:
	var c: = Game.active_char()
	var w: Dictionary = c.get("weapons", {}).get(weapon_id, {})
	if w.is_empty() or not bool(w.get("owned", false)):

		if GameData.WEAPONS.has(weapon_id) and String(GameData.WEAPONS[weapon_id]["kind"]) == "throwable":
			if int(c.get("inventory", []).count(weapon_id + "_item")) > 0 or int(c.get("inventory", []).count(weapon_id)) > 0:
				current_weapon = weapon_id
				_update_viewmodel()
				Game.emit_signal("state_changed")
				return {"ok": true, "msg": "Weapon: %s" % weapon_id}
		return {"ok": false, "msg": "You don't own that weapon."}
	current_weapon = weapon_id
	_update_viewmodel()
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Weapon: %s" % weapon_id}

func swap_weapon() -> Dictionary:

	var owned: Array = []
	for wid in WEAPON_ORDER:
		var w: Dictionary = Game.active_char().get("weapons", {}).get(wid, {})
		if not w.is_empty() and bool(w.get("owned", false)):
			owned.append(wid)
	if owned.is_empty():
		return {"ok": false, "msg": "No weapons."}
	var idx: = owned.find(current_weapon)
	var next_w: String = owned[(idx + 1) % owned.size()] if idx >= 0 else String(owned[0])
	return select_weapon(next_w)

func fire() -> void :
	if driving or fire_cooldown > 0.0 or reload_lockout > 0.0:
		return
	if current_weapon == "none":
		return
	var wdef: Dictionary = GameData.WEAPONS.get(current_weapon, {})
	if wdef.is_empty():
		return
	var kind: = String(wdef.get("kind", "gun"))
	if kind == "throwable":

		fire_cooldown = 1.0
		var target: = global_position + - global_transform.basis.z * 12.0
		if aim_target != null:
			target = aim_target.global_position
		var res: = Weapons.throw_throwable(self, current_weapon, target, npcs)
		if not bool(res.get("ok", true)):
			Game.emit_signal("toast", String(res.get("msg", "")))
		return
	if kind == "melee":
		fire_cooldown = float(wdef.get("swing_interval", 0.5))
		var res: = Weapons.try_melee(self, npcs, current_weapon)
		add_shake(0.12)
		if not bool(res.get("hit", false)):
			Game.emit_signal("toast", "Swung at air.")
		return


	fire_cooldown = float(Game.weapon_stats(current_weapon).get("fire_interval", 0.4))
	var cam: = fp_camera if fp_camera.current else tp_camera
	var res2: = Weapons.try_shoot(self, cam, npcs, current_weapon)
	_muzzle_flash()
	add_shake(0.25)
	if not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(0, 0.2, 0.35, 0.08)
	if res2.has("point"):
		_show_tracer(res2["point"])
	if not bool(res2.get("ok", true)):
		Game.emit_signal("toast", String(res2.get("msg", "")))

func reload() -> void :
	if current_weapon == "none" or reload_lockout > 0.0:
		return
	var wdef: Dictionary = GameData.WEAPONS.get(current_weapon, {})
	if String(wdef.get("kind", "gun")) != "gun" and String(wdef.get("kind", "")) != "launcher":
		return
	var res: = Weapons.try_reload(current_weapon)
	if bool(res.get("ok", false)):
		reload_lockout = float(Game.weapon_stats(current_weapon).get("reload_time", 1.5))
	Game.emit_signal("toast", String(res.get("msg", "")))


func _muzzle_flash() -> void :
	muzzle_light.light_energy = 4.0
	_flash_timer = 0.06

func _show_tracer(point: Vector3) -> void :
	var from: Vector3 = head.global_position + - head.global_transform.basis.z * 0.5
	var mid: = (from + point) * 0.5
	tracer.visible = true
	tracer.global_position = mid
	tracer.look_at(point, Vector3.UP)
	var len: = from.distance_to(point)
	tracer.scale = Vector3(0.03, 0.03, len)
	_tracer_timer = 0.08

func save_position() -> void :
	var c: = Game.active_char()
	c["pos"] = [global_position.x, global_position.y, global_position.z]
	c["yaw"] = yaw

func load_position() -> void :
	var c: = Game.active_char()
	var p: Array = c["pos"]
	global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	yaw = float(c["yaw"])
	rotation.y = yaw
