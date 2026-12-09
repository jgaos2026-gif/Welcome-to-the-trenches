class_name TrenchCar
extends CharacterBody3D





signal entered(car)
signal exited(car)
signal crashed(speed_drop)

var car_id: = "tired_sedan"
var car_name: = "Tired Sedan"
var top_speed: = 28.0
var accel: = 10.0
var fuel_cap: = 12.0
var fuel: = 12.0
var hot: = false
var owned: = false
var speed: = 0.0
var steer_angle: = 0.0
var driven: = false
var damage: = 0.0
var handbrake: = false
var throttle_override: = 0.0

var grip: = 1.0
var stolen: = false
var autopilot: = false
var human_powered: = false
var cruise_speed: = 12.0
var paint_color: = Color(0.55, 0.56, 0.6)
var rims_style: = "stock"
var hydraulics: = false
var upgrades: = {"engine": 0, "brakes": 0, "handling": 0}
var _hyd_bounce: = 0.0
var _gas_warned: = false

func apply_stored(entry: Dictionary) -> void :


	paint_color = Color.html(String(entry.get("color", "c8c8c8")))
	rims_style = String(entry.get("rims", "stock"))
	hydraulics = bool(entry.get("hydraulics", false))
	var up: Dictionary = entry.get("upgrades", {"engine": 0, "brakes": 0, "handling": 0})
	upgrades = {"engine": int(up.get("engine", 0)), "brakes": int(up.get("brakes", 0)), "handling": int(up.get("handling", 0))}
	damage = float(entry.get("damage", 0.0))
	fuel = float(entry.get("fuel", fuel_cap))
	_apply_paint()

func _apply_paint() -> void :

	for ch in get_children():
		if ch is MeshInstance3D and String(ch.name) == "Body":
			var model: = ch.get_node_or_null("CarModel") as Node3D
			if model != null:
				TrenchesCarModels.repaint(model, paint_color)  # v1.2 real car model
			else:
				ch.material_override = Textures.car_paint_mat(paint_color)

var _model_cache: Node3D = null
func _car_model() -> Node3D:
	if _model_cache == null or not is_instance_valid(_model_cache):
		var body: = get_node_or_null("Body")
		_model_cache = body.get_node_or_null("CarModel") as Node3D if body != null else null
	return _model_cache

# v1.2: autopilot traffic brakes for anything in front instead of ploughing into it
func _blocked_ahead(dist: float) -> bool:
	var space: = get_world_3d().direct_space_state
	var fwd: = - global_transform.basis.z
	var from: = global_position + Vector3(0, 0.8, 0) + fwd * 2.6
	var q: = PhysicsRayQueryParameters3D.create(from, from + fwd * dist, 1 | 2 | 4 | 8)
	q.exclude = [get_rid()]
	return not space.intersect_ray(q).is_empty()

func to_stored(garage_id: String) -> Dictionary:

	return {"car_id": car_id, "name": car_name, "color": paint_color.to_html(false), "finish": "gloss", "damage": damage, "fuel": fuel, "garage": garage_id, "rims": rims_style, "hydraulics": hydraulics, "upgrades": upgrades.duplicate()}

func bounce_hydraulics() -> void :


	if hydraulics:
		_hyd_bounce = 1.0

func effective_top_speed() -> float:


	var base: = top_speed + 4.0 * float(int(upgrades.get("engine", 0)))
	return base * (1.0 - 0.25 * clampf(damage / 100.0, 0.0, 1.0))

func repair_cost() -> float:

	return roundf(damage * 1.5 * 100.0) / 100.0

func repair() -> Dictionary:


	var cost: = repair_cost()
	if damage <= 0.0:
		return {"ok": false, "msg": "No damage to repair."}
	if not Game.spend(cost, "repair car", {"car": car_id, "damage": damage}):
		return {"ok": false, "msg": "Repair costs $%.2f. You have $%.2f." % [cost, float(Game.active_char()["cash"])]}
	damage = 0.0
	Game.ledger_append("CAR_REPAIRED", {"character": Game.active, "car": car_id, "cost": cost})
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Repaired for $%.2f. Good as new." % cost}

func setup(p_car_id: String, p_name: String, p_top: float, p_accel: float, p_cap: float, p_hot: bool, p_owned: bool) -> void :
	car_id = p_car_id
	car_name = p_name
	top_speed = p_top
	accel = p_accel
	fuel_cap = p_cap
	fuel = p_cap
	hot = p_hot
	owned = p_owned

func _physics_process(delta: float) -> void :
	if not driven:
		velocity = Vector3.ZERO
		return
	var input_y: = 0.0
	var input_x: = 0.0
	if autopilot:


		input_y = 1.0
		if _blocked_ahead(maxf(5.0, absf(speed) * 0.8)):
			input_y = -1.0 if speed > 0.5 else 0.0
	elif throttle_override != 0.0:


		input_y = throttle_override
		input_x = Input.get_axis("move_left", "move_right")
	else:
		# v1.3.1 analog pedals: R2 gas / L2 brake strengths (keys + touch press at 1.0)
		var gas_s: = maxf(Input.get_action_strength("gas"), 1.0 if Input.is_action_pressed("move_up") else 0.0)
		var brk_s: = maxf(Input.get_action_strength("brake"), 1.0 if Input.is_action_pressed("move_down") else 0.0)
		input_y = DriveControls.combine_pedals(gas_s, brk_s)
		var dz: = 0.15
		if Game != null:
			dz = float(Game.settings.get("stick_deadzone", 0.15))
		var stick_x: = DriveControls.apply_deadzone(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), dz * 0.5)
		input_x = stick_x
		if Game != null and bool(Game.settings.get("tilt_steer", false)) and absf(stick_x) < 0.05:
			input_x = DriveControls.tilt_steer(Input.get_gravity(), float(Game.settings.get("stick_sens", 1.0)))

	if fuel <= 0.0 and input_y > 0.0 and not human_powered:
		input_y = 0.0




	var drive_skill: = 0
	if Game != null:
		drive_skill = int(float(Game.active_char().get("driving_xp", 0.0)) / 25.0)
	var steer_scale: = 1.5 if handbrake else 1.0
	steer_scale *= grip
	steer_scale *= 1.0 + 0.05 * float(drive_skill)
	var steer_response: = 12.0 + 2.0 * float(int(upgrades.get("handling", 0))) + float(drive_skill)
	var steer_target: = input_x * 0.55 * (1.0 - clampf(absf(speed) / effective_top_speed(), 0.0, 0.7)) * steer_scale
	steer_angle = lerpf(steer_angle, steer_target, clampf(delta * steer_response, 0.0, 1.0))
	speed += input_y * accel * grip * delta
	if input_y == 0.0:
		var decay: = accel * 0.6 * delta
		if handbrake:
			decay *= 0.35
		speed = move_toward(speed, 0.0, decay)
	if input_y < 0.0 and speed > 0.5:

		speed = move_toward(speed, 0.0, accel * 1.6 * delta * (1.0 + 0.3 * float(int(upgrades.get("brakes", 0)))))
	speed = clampf(speed, -8.0, cruise_speed if autopilot else effective_top_speed())
	var yaw_rate: = - steer_angle * delta * clampf(speed / 8.0, -1.0, 1.0) * 2.0
	if handbrake and absf(speed) > 3.0:
		yaw_rate *= 1.6
	rotate_y(yaw_rate)
	var forward: = - global_transform.basis.z
	velocity = forward * speed
	velocity.y = -9.8 * delta

	if _hyd_bounce > 0.0:
		_hyd_bounce = maxf(0.0, _hyd_bounce - delta * 2.0)
		for ch in get_children():
			if ch is MeshInstance3D and String(ch.name) == "Body":
				ch.position.y = 0.6 + sin(_hyd_bounce * PI) * 0.18
	move_and_slide()
	TrenchesCarModels.spin_wheels(_car_model(), speed * delta)
	if get_slide_collision_count() > 0 and absf(speed) > 6.0 and not autopilot:
		var col: = get_slide_collision(0)
		if col != null:


			var drop: = absf(speed) * 0.6
			damage += absf(speed) * 0.4
			speed *= 0.4
			if damage > 100.0:
				damage = 100.0
			if drop > 4.5:
				crashed.emit(drop)
	if input_y != 0.0 and absf(speed) > 0.5 and not autopilot and not human_powered:
		fuel = maxf(0.0, fuel - 0.004 * delta * absf(speed))
		if fuel <= 0.0 and not _gas_warned:
			_gas_warned = true
			Game.emit_signal("toast", "Out of gas. Walk to a station — or push it.")
	if fuel > 0.5:
		_gas_warned = false

func refuel(gallons: float) -> Dictionary:
	var cost: = gallons * GameData.GAS_PRICE
	if not Game.spend(cost, "gas", {"gallons": gallons}):
		return {"ok": false, "msg": "Can't afford $%.2f of gas." % cost}
	fuel = minf(fuel_cap, fuel + gallons)
	return {"ok": true, "msg": "Fueled %.1f gal for $%.2f." % [gallons, cost]}

func enter() -> void :
	driven = true
	emit_signal("entered", self)

func exit_car() -> void :
	driven = false
	speed = 0.0
	emit_signal("exited", self)
