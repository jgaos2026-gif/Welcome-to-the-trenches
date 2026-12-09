class_name TrenchPlayer
extends CharacterBody3D
## First-person player (GDD §12): walk/jog/sprint, crouch, jump, mouse look on
## desktop, touch drag look + virtual joystick on Android, gyro look where the
## device supports it. First person is the native view (VR uses it); third
## person is offered on the 2D build. One simulation, both views.

const WALK_SPEED := 4.0
const SPRINT_SPEED := 7.0
const CROUCH_SPEED := 2.2
const JUMP_VELOCITY := 5.0
const GRAVITY := 20.0
# v1.2.1 PS pad tuning: right-stick look dead zone matches the
# InputMap action dead zone (0.2), so a resting DualSense stick never
# drifts the camera — the old 0.15 let worn sticks wander. Sensitivity
# 2.6 keeps the stick feeling fast once it is past the dead zone.
# main.gd drive-look reads PAD_LOOK_DEADZONE too: one number, one place.
const PAD_LOOK_DEADZONE := 0.2
const PAD_LOOK_SENSITIVITY := 2.6
const MOUSE_SENS := 0.0022
const TOUCH_SENS := 0.004

var yaw := 0.0
var pitch := 0.0
var _display_yaw := 0.0  # v1.4.0: rendered facing, eased toward yaw/pitch at ~18/s (smooth turns)
var _display_pitch := 0.0  # v1.4.0: rendered pitch, eased the same way
var driving := false
var parachuting := false  # under the chute: slow steerable descent
var _chute: MeshInstance3D = null
var _parachute_stumble := 0.0  # seconds of control loss after a hard landing
var _chute_late := false  # deployed while already falling fast: rough landing
var current_weapon := "none"
var fire_cooldown := 0.0
var reload_lockout := 0.0
var interactables: Array = []
var npcs: Array = []
var aim_target: TrenchNPC = null  # the soft-lock target (aim assist)
var _aim_lock_timer := 0.0  # sticky: the lock holds ~0.3 s after the
# target leaves the cone
var _stamina := 100.0  # sprint stamina (0–100); sprint needs energy > 10

# The full arsenal order (weapons.gd / GameData.WEAPONS): the swap key
# cycles owned weapons in this order.
const WEAPON_ORDER := ["pistol", "desert_eagle", "shotgun", "sawn_shotgun", "rifle", "ak47", "ak74", "sniper", "smg", "uzi", "bazooka", "knife", "katana", "machete", "bat", "grenade", "sticky_bomb", "molotov"]

# Responsive movement (gta_style_rig values, adapted to this player):
# coyote time + jump buffer 0.12 s, accel 22 / decel 26, sprint FOV +9.
const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.12
const MOVE_ACCEL := 22.0
const MOVE_DECEL := 26.0
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _fall_speed := 0.0
# Trauma shake (gta_camera_juice math, applied at the head so it works
# for both cameras): trauma^2 * noise, decay 1.8/s.
var _shake_trauma := 0.0
var _shake_noise := FastNoiseLite.new()
var _shake_time := 0.0
var _head_base_y := 1.7
var _tp_head: MeshInstance3D = null

@onready var head: Node3D = $Head
@onready var fp_camera: Camera3D = $Head/FPCamera
@onready var tp_pivot: Node3D = $Head/TPPivot
@onready var tp_camera: Camera3D = $Head/TPPivot/SpringArm3D/TPCamera
@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var muzzle_light: OmniLight3D = $Head/MuzzleLight
@onready var tracer: MeshInstance3D = $Head/Tracer

var _tracer_timer := 0.0
var _flash_timer := 0.0
var _viewmodel: MeshInstance3D = null
var _viewmodel_mat_pistol: StandardMaterial3D
var _viewmodel_mat_knife: StandardMaterial3D

func _ready() -> void:
	yaw = float(Game.active_char()["yaw"])
	_display_yaw = yaw
	_display_pitch = pitch
	rotation.y = yaw
	# Desktop: capture the mouse. Touch devices never capture.
	if not DisplayServer.is_touchscreen_available():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_shake_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_shake_noise.frequency = 18.0
	_apply_camera_mode()
	_build_viewmodel()
	_build_tp_head()

func _build_viewmodel() -> void:
	# Simple first-person weapon viewmodel (primitives only — no fake photos).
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

func _update_viewmodel() -> void:
	if _viewmodel == null:
		return
	if current_weapon == "pistol":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.12, 0.3)
		_viewmodel.mesh = bm
		_viewmodel.material_override = _viewmodel_mat_pistol
		_viewmodel.visible = true
	elif current_weapon == "knife":
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.02, 0.1, 0.42)
		_viewmodel.mesh = bm2
		_viewmodel.material_override = _viewmodel_mat_knife
		_viewmodel.visible = true
	else:
		_viewmodel.visible = false

func _build_tp_head() -> void:
	# Third-person head with a face (same cheap primitives as the NPCs):
	# skin sphere + eyes + nose + mouth + hair. Visible only in third
	# person — first person never sees the back of its own head.
	_tp_head = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	_tp_head.mesh = sph
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.85, 0.65, 0.50)
	_tp_head.material_override = hmat
	_tp_head.position = Vector3(0, 0.15, 0)
	_tp_head.visible = false
	head.add_child(_tp_head)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.05, 0.05, 0.06)
	for ex in [-0.08, 0.08]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.025
		es.height = 0.05
		eye.mesh = es
		eye.material_override = eye_mat
		eye.position = Vector3(ex, 0.19, -0.20)
		_tp_head.add_child(eye)
	var nose := MeshInstance3D.new()
	var nb := BoxMesh.new()
	nb.size = Vector3(0.04, 0.06, 0.05)
	nose.mesh = nb
	nose.material_override = eye_mat
	nose.position = Vector3(0, 0.13, -0.22)
	_tp_head.add_child(nose)
	var mouth := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(0.09, 0.015, 0.02)
	mouth.mesh = mb
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.45, 0.20, 0.18)
	mouth.material_override = mmat
	mouth.position = Vector3(0, 0.06, -0.21)
	_tp_head.add_child(mouth)
	var hair := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.23
	hs.height = 0.30
	hair.mesh = hs
	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.08, 0.06, 0.05)
	hair.material_override = hair_mat
	hair.position = Vector3(0, 0.22, 0.03)
	hair.scale = Vector3(1.0, 0.7, 1.0)
	_tp_head.add_child(hair)

func add_shake(amount: float) -> void:
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)

func _apply_camera_mode() -> void:
	var mode: String = Game.settings.get("camera", "first")
	if mode == "third":
		fp_camera.current = false
		tp_camera.current = true
		body_mesh.visible = true
		if _tp_head != null:
			_tp_head.visible = true
	else:
		fp_camera.current = true
		tp_camera.current = false
		body_mesh.visible = false
		if _tp_head != null:
			_tp_head.visible = false

func toggle_camera() -> void:
	Game.settings["camera"] = "third" if Game.settings.get("camera", "first") == "first" else "first"
	_apply_camera_mode()
	Game.emit_signal("toast", "Camera: %s person" % Game.settings["camera"])

func _unhandled_input(event: InputEvent) -> void:
	if driving:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative * MOUSE_SENS)
	if event is InputEventScreenDrag:
		var vp := get_viewport().get_visible_rect().size
		if event.position.x > vp.x * 0.45:
			_look(event.relative * TOUCH_SENS)

func _look(delta_vec: Vector2) -> void:
	yaw -= delta_vec.x
	pitch = clampf(pitch - delta_vec.y, -1.45, 1.45)
	# v1.4.0: _look updates the logical yaw/pitch only; the rendered
	# facing eases toward them in _process (display smoothing).
	var c := Game.active_char()
	if bool(c["onboarding"]["move"]) and not bool(c["onboarding"]["look"]):
		c["onboarding"]["look"] = true
		Game.emit_signal("state_changed")

func _process(delta: float) -> void:
	# v1.4.0: display smoothing — the logical yaw/pitch are the
	# authority; the rendered facing eases toward them at ~18/s so
	# mouse/pad flicks and the aim-assist magnet turn smoothly instead
	# of snapping. This is the single writer of rotation.y /
	# head.rotation.x in _process; _look / pad / magnet only update
	# the logical values.
	_display_yaw = lerp_angle(_display_yaw, yaw, clampf(18.0 * delta, 0.0, 1.0))
	_display_pitch = lerpf(_display_pitch, pitch, clampf(18.0 * delta, 0.0, 1.0))
	rotation.y = _display_yaw
	head.rotation.x = _display_pitch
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
	# Gyro look (Android, when enabled in settings).
	if bool(Game.settings.get("gyro", false)):
		var gyro := Input.get_gyroscope()
		if gyro.length() > 0.01:
			_look(Vector2(-gyro.y, gyro.x) * delta * 2.0)
	# PlayStation controller: right stick look.
	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(rx) > PAD_LOOK_DEADZONE or absf(ry) > PAD_LOOK_DEADZONE:
		yaw -= rx * delta * PAD_LOOK_SENSITIVITY
		pitch = clampf(pitch - ry * delta * PAD_LOOK_SENSITIVITY, -1.45, 1.45)
	# Aim assist (research: NO built-in assist — soft-lock/magnet +
	# friction + sticky, nearest-in-cone + lerp, hitscan). Computed here
	# when a gun is equipped and not driving; the magnet lerps the look
	# toward the target, friction scales look sensitivity to ~0.35–0.5
	# while on target, and the sticky lock holds ~0.3 s after the target
	# leaves the cone. Strength comes from Game.settings["aim_assist"]
	# (default 0.7); aiming (L2 / right mouse) tightens the FOV -8 deg
	# and strengthens the assist.
	var aiming := Input.is_action_pressed("aim")
	if not driving and current_weapon != "none" and String(GameData.WEAPONS.get(current_weapon, {}).get("kind", "")) == "gun":
		var cam := fp_camera if fp_camera.current else tp_camera
		var t := Weapons.aim_assist_target(self, cam, npcs)
		if t != null:
			aim_target = t
			_aim_lock_timer = 0.3
		elif _aim_lock_timer > 0.0:
			_aim_lock_timer -= delta
		else:
			aim_target = null
		if aim_target != null and is_instance_valid(aim_target):
			var assist := float(Game.settings.get("aim_assist", 0.7))
			if aiming:
				assist = minf(1.0, assist + 0.2)
			# Magnet: lerp the yaw/pitch toward the target by assist.
			var to_t: Vector3 = (aim_target.global_position + Vector3(0, 1.2, 0)) - head.global_position
			var want_yaw := atan2(-to_t.x, -to_t.z)
			var want_pitch := atan2(to_t.y, Vector2(to_t.x, to_t.z).length())
			yaw = lerpf(yaw, want_yaw, clampf(assist * 0.35 * delta * 10.0, 0.0, 1.0))
			pitch = lerpf(pitch, clampf(want_pitch, -1.45, 1.45), clampf(assist * 0.35 * delta * 10.0, 0.0, 1.0))
	else:
		aim_target = null
	# Sprint FOV (gated on not driving): first person 70 -> 79, third
	# person 65 -> 74. Aiming tightens the FOV -8 deg.
	if not driving:
		var sprinting := Input.is_action_pressed("sprint") and velocity.length() > 1.0
		var target_fov := 79.0 if sprinting else 70.0
		if aiming:
			target_fov -= 8.0
		if not fp_camera.current:
			target_fov = 74.0 if sprinting else 65.0
			if aiming:
				target_fov -= 8.0
		fp_camera.fov = lerpf(fp_camera.fov, target_fov, clampf(12.0 * delta, 0.0, 1.0))
		tp_camera.fov = lerpf(tp_camera.fov, target_fov, clampf(12.0 * delta, 0.0, 1.0))
	# Trauma shake on the head (both cameras are children of it).
	# The shake offset rides on _head_base_y (set by the crouch lerp in
	# _physics_process) so it never accumulates into the head height.
	_shake_time += delta * 24.0
	if _shake_trauma > 0.0:
		var shake := _shake_trauma * _shake_trauma
		var ox := _shake_noise.get_noise_2d(_shake_time, 0.0) * 0.08 * shake
		var oy := _shake_noise.get_noise_2d(0.0, _shake_time) * 0.08 * shake
		var roll := _shake_noise.get_noise_2d(_shake_time, 10.0) * deg_to_rad(2.2) * shake
		head.position = Vector3(ox, _head_base_y + oy, 0.0)
		head.rotation.z = roll
		_shake_trauma = maxf(_shake_trauma - delta * 1.8, 0.0)
	else:
		head.position = Vector3(lerpf(head.position.x, 0.0, clampf(20.0 * delta, 0.0, 1.0)), _head_base_y, 0.0)
		head.rotation.z = lerpf(head.rotation.z, 0.0, clampf(20.0 * delta, 0.0, 1.0))

func apply_outfit() -> void:
	# The outfit the player wears is visible on the character: the body
	# mesh takes the outfit's color (gang colors use the player's gang).
	var oid := String(Game.active_char().get("outfit", "street"))
	var o := GameData.outfit_by_id(oid)
	var col := Color(0.20, 0.35, 0.60)
	if not o.is_empty():
		col = o["color"]
		if oid == "gang":
			var g := GameData.gang_by_id(String(Game.active_char().get("gang", "")))
			if not g.is_empty():
				col = g["color"]
	if body_mesh != null and body_mesh.material_override is StandardMaterial3D:
		(body_mesh.material_override as StandardMaterial3D).albedo_color = col

func deploy_parachute() -> void:
	# Jump from a helicopter or plane: the chute opens, the descent
	# caps at ~3 m/s, and the player steers with the move actions.
	if parachuting or is_on_floor():
		return
	parachuting = true
	_chute_late = velocity.y < -12.0  # yanked the chute late: rough landing
	_chute = MeshInstance3D.new()
	_chute.name = "Chute"
	var cm := BoxMesh.new()
	cm.size = Vector3(2.4, 0.15, 2.4)
	_chute.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.90, 0.30, 0.20)
	mat.roughness = 0.7
	_chute.material_override = mat
	_chute.position = Vector3(0, 1.6, 0)
	add_child(_chute)
	Game.emit_signal("toast", "Chute out. Steer with the stick — land soft.")

func _land_parachute() -> void:
	# Landing: too hard/fast costs health + a brief stumble (the existing
	# health system — skills.health — is the consequence). A late chute
	# deploy lands rough; a normal deploy lands soft.
	parachuting = false
	if _chute != null:
		_chute.queue_free()
		_chute = null
	var impact := 9.0 if _chute_late else 3.0
	if impact > 6.0:
		var c := Game.active_char()
		var hp := int(c["skills"]["health"])
		c["skills"]["health"] = maxi(5, hp - 15)
		_parachute_stumble = 1.0
		add_shake(0.5)
		Game.emit_signal("toast", "Hard landing! Health %d." % int(c["skills"]["health"]))
	else:
		Game.emit_signal("toast", "Soft landing.")

func _physics_process(delta: float) -> void:
	if driving:
		return
	if _parachute_stumble > 0.0:
		_parachute_stumble -= delta
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	if parachuting:
		# Under the chute: slow descent (~3 m/s), steerable glide.
		var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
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
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var sprinting := Input.is_action_pressed("sprint")
	var crouching := Input.is_action_pressed("crouch")
	# Stamina (encyclopedia: player simulation): sprint is gated on
	# energy > 10 and drains stamina (8/s minus the stamina skill, min
	# 2/s); it regens 4/s otherwise. No stamina, no sprint.
	var c0 := Game.active_char()
	var stamina_skill := float(c0.get("skills", {}).get("stamina", 3))
	if sprinting and input_vec.length() > 0.1 and float(c0.get("needs", {}).get("energy", 100.0)) > 10.0 and _stamina > 0.0:
		_stamina = maxf(0.0, _stamina - maxf(2.0, 8.0 - stamina_skill) * delta)
	else:
		sprinting = false
		_stamina = minf(100.0, _stamina + 4.0 * delta)
	var speed := CROUCH_SPEED if crouching else (SPRINT_SPEED if sprinting else WALK_SPEED)
	# Injury (clinic + injuries): each severity level costs 25% speed.
	var injury_sev := int(Game.active_char().get("injury", {}).get("severity", 0))
	if injury_sev > 0:
		speed *= maxf(0.25, 1.0 - 0.25 * float(injury_sev))
	var dir: Vector3 = (transform.basis * Vector3(input_vec.x, 0, input_vec.y))
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
	if dir != Vector3.ZERO:
		var c := Game.active_char()
		if not bool(c["onboarding"]["move"]):
			c["onboarding"]["move"] = true
			Game.emit_signal("state_changed")
	# Smoothed movement (accel 22 / decel 26) instead of instant velocity.
	var target_vel := dir * speed
	var rate := MOVE_ACCEL if dir.length() > 0.01 else MOVE_DECEL
	velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)
	# Coyote time + jump buffer (0.12 s each).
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
	# Landing shake when the fall was hard; a very hard fall (no chute)
	# costs health + a brief stumble.
	if is_on_floor() and velocity.y <= 0.0 and _fall_speed > 8.0:
		add_shake(0.2)
		if _fall_speed > 12.0:
			var c := Game.active_char()
			c["skills"]["health"] = maxi(5, int(c["skills"]["health"]) - 20)
			_parachute_stumble = 1.0
			Game.emit_signal("toast", "Hard landing! Health %d." % int(c["skills"]["health"]))
	_fall_speed = -velocity.y if not is_on_floor() else 0.0

# ---------------------------------------------------------------- interact
func nearest_interactable() -> Dictionary:
	var best := {}
	var best_d := 1e9
	var fwd := -global_transform.basis.z
	for it in interactables:
		var pos: Vector3 = it["pos"]
		var d := global_position.distance_to(pos)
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

# ---------------------------------------------------------------- weapons
func take_damage(amount: float, source: String = "") -> void:
	# Player hurt: health drops, the pain sound plays, the HUD shows
	# the red vignette (blood on the screen edge) when health < 50.
	# Death is the "Gone" ending (game_state.compute_ending).
	var c := Game.active_char()
	var hp := float(c.get("health", 100.0)) - amount
	c["health"] = maxf(hp, 0.0)
	if Weapons.sfx != null:
		Weapons.sfx.play_pain(global_position)
	add_shake(clampf(amount / 40.0, 0.1, 0.6))
	if hp <= 0.0:
		Game.ledger_append("PLAYER_DOWN", {"character": Game.active, "source": source})
		Game.game_over = true

func select_weapon(weapon_id: String) -> Dictionary:
	var c := Game.active_char()
	var w: Dictionary = c.get("weapons", {}).get(weapon_id, {})
	if w.is_empty() or not bool(w.get("owned", false)):
		# Throwables live in the inventory stack, not the weapons dict.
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
	# Triangle tap / R1: cycle owned weapons in arsenal order.
	var owned: Array = []
	for wid in WEAPON_ORDER:
		var w: Dictionary = Game.active_char().get("weapons", {}).get(wid, {})
		if not w.is_empty() and bool(w.get("owned", false)):
			owned.append(wid)
	if owned.is_empty():
		return {"ok": false, "msg": "No weapons."}
	var idx := owned.find(current_weapon)
	var next_w: String = owned[(idx + 1) % owned.size()] if idx >= 0 else String(owned[0])
	return select_weapon(next_w)

func fire() -> void:
	if driving or fire_cooldown > 0.0 or reload_lockout > 0.0:
		return
	if current_weapon == "none":
		return
	var wdef: Dictionary = GameData.WEAPONS.get(current_weapon, {})
	if wdef.is_empty():
		return
	var kind := String(wdef.get("kind", "gun"))
	if kind == "throwable":
		# Grenades / sticky bombs / molotovs: throw at the aim point.
		fire_cooldown = 1.0
		var target := global_position + -global_transform.basis.z * 12.0
		if aim_target != null:
			target = aim_target.global_position
		var res := Weapons.throw_throwable(self, current_weapon, target, npcs)
		if not bool(res.get("ok", true)):
			Game.emit_signal("toast", String(res.get("msg", "")))
		return
	if kind == "melee":
		fire_cooldown = float(wdef.get("swing_interval", 0.5))
		var res := Weapons.try_melee(self, npcs, current_weapon)
		add_shake(0.12)
		if not bool(res.get("hit", false)):
			Game.emit_signal("toast", "Swung at air.")
		return
	# Guns (incl. the bazooka/launcher): the interval comes from the
	# weapon data, and the shot goes through the generalized try_shoot.
	fire_cooldown = float(Game.weapon_stats(current_weapon).get("fire_interval", 0.4))
	var cam := fp_camera if fp_camera.current else tp_camera
	var res2 := Weapons.try_shoot(self, cam, npcs, current_weapon)
	_muzzle_flash()
	add_shake(0.25)
	if not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(0, 0.2, 0.35, 0.08)
	if res2.has("point"):
		_show_tracer(res2["point"])
	if not bool(res2.get("ok", true)):
		Game.emit_signal("toast", String(res2.get("msg", "")))

func reload() -> void:
	if current_weapon == "none" or reload_lockout > 0.0:
		return
	var wdef: Dictionary = GameData.WEAPONS.get(current_weapon, {})
	if String(wdef.get("kind", "gun")) != "gun" and String(wdef.get("kind", "")) != "launcher":
		return
	var res := Weapons.try_reload(current_weapon)
	if bool(res.get("ok", false)):
		reload_lockout = float(Game.weapon_stats(current_weapon).get("reload_time", 1.5))
	Game.emit_signal("toast", String(res.get("msg", "")))


func _muzzle_flash() -> void:
	muzzle_light.light_energy = 4.0
	_flash_timer = 0.06

func _show_tracer(point: Vector3) -> void:
	var from: Vector3 = head.global_position + -head.global_transform.basis.z * 0.5
	var mid := (from + point) * 0.5
	tracer.visible = true
	tracer.global_position = mid
	tracer.look_at(point, Vector3.UP)
	var len := from.distance_to(point)
	tracer.scale = Vector3(0.03, 0.03, len)
	_tracer_timer = 0.08

func save_position() -> void:
	var c := Game.active_char()
	c["pos"] = [global_position.x, global_position.y, global_position.z]
	c["yaw"] = yaw

func load_position() -> void:
	var c := Game.active_char()
	var p: Array = c["pos"]
	global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	yaw = float(c["yaw"])
	_display_yaw = yaw
	_display_pitch = pitch
	rotation.y = yaw
