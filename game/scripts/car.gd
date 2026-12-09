class_name TrenchCar
extends CharacterBody3D
## Drivable car — simple arcade driving (GDD §13, GTA-style).
## Buy the tired sedan ($2,500) at the Pulaski lot, or steal a parked car
## (hot: plates reported within hours, Heat if witnessed).
## Gas is real: $2.62/gal, fuel gauge, running out strands you.

signal entered(car)
signal exited(car)
signal crashed(speed_drop)

var car_id := "tired_sedan"
var car_name := "Tired Sedan"
var top_speed := 28.0
var accel := 10.0
var fuel_cap := 12.0
var fuel := 12.0
var hot := false
var owned := false
var speed := 0.0
var steer_angle := 0.0
var driven := false
var damage := 0.0
var handbrake := false  # SPACE / Drift button: sharper steering, drift feel
var throttle_override := 0.0  # set by main from R2/L2 while driving
# (fire = accel, aim = brake/reverse); 0 = use the digital move keys.
var grip := 1.0  # weather: rain drops this to 0.85 — slick, not punishing
var stolen := false  # true when the player took a hot car that is not theirs
var autopilot := false  # traffic cars drive themselves (free-roam traffic)
var human_powered := false  # bicycles: no fuel, no gas, pedal power
var cruise_speed := 12.0  # traffic cruise speed (m/s)
var paint_color := Color(0.55, 0.56, 0.60)
var rims_style := "stock"
var hydraulics := false
var upgrades := {"engine": 0, "brakes": 0, "handling": 0}
var _hyd_bounce := 0.0
var _gas_warned := false

func apply_stored(entry: Dictionary) -> void:
	# Apply a saved garage entry (paint / rims / hydraulics / upgrades /
	# damage / fuel) to a spawned car node.
	paint_color = Color.html(String(entry.get("color", "c8c8c8")))
	rims_style = String(entry.get("rims", "stock"))
	hydraulics = bool(entry.get("hydraulics", false))
	var up: Dictionary = entry.get("upgrades", {"engine": 0, "brakes": 0, "handling": 0})
	upgrades = {"engine": int(up.get("engine", 0)), "brakes": int(up.get("brakes", 0)), "handling": int(up.get("handling", 0))}
	damage = float(entry.get("damage", 0.0))
	fuel = float(entry.get("fuel", fuel_cap))
	_apply_paint()

func _apply_paint() -> void:
	# Repaint the body mesh from the stored color/finish.
	for ch in get_children():
		if ch is MeshInstance3D and String(ch.name) == "Body":
			ch.material_override = Textures.car_paint_mat(paint_color)

func to_stored(garage_id: String) -> Dictionary:
	# Snapshot this car for the garage save.
	return {"car_id": car_id, "name": car_name, "color": paint_color.to_html(false), "finish": "gloss", "damage": damage, "fuel": fuel, "garage": garage_id, "rims": rims_style, "hydraulics": hydraulics, "upgrades": upgrades.duplicate()}

func bounce_hydraulics() -> void:
	# Lowrider hydraulics: raise/lower and bounce — a real interaction
	# on the car (only if the car has hydraulics fitted).
	if hydraulics:
		_hyd_bounce = 1.0

func effective_top_speed() -> float:
	# Engine upgrades add speed; damage takes it away (up to -25% at
	# 100 damage — a wrecked car drives like a wrecked car).
	var base := top_speed + 4.0 * float(int(upgrades.get("engine", 0)))
	return base * (1.0 - 0.25 * clampf(damage / 100.0, 0.0, 1.0))

func repair_cost() -> float:
	# $1.50 per point of damage, clean cash, at the garage / car shop.
	return roundf(damage * 1.5 * 100.0) / 100.0

func repair() -> Dictionary:
	# Repair the driven car in place (garage / car shop flow calls this
	# through main; stored cars repair through Game.customize_car).
	var cost := repair_cost()
	if damage <= 0.0:
		return {"ok": false, "msg": "No damage to repair."}
	if not Game.spend(cost, "repair car", {"car": car_id, "damage": damage}):
		return {"ok": false, "msg": "Repair costs $%.2f. You have $%.2f." % [cost, float(Game.active_char()["cash"])]}
	damage = 0.0
	Game.ledger_append("CAR_REPAIRED", {"character": Game.active, "car": car_id, "cost": cost})
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Repaired for $%.2f. Good as new." % cost}

func setup(p_car_id: String, p_name: String, p_top: float, p_accel: float, p_cap: float, p_hot: bool, p_owned: bool) -> void:
	car_id = p_car_id
	car_name = p_name
	top_speed = p_top
	accel = p_accel
	fuel_cap = p_cap
	fuel = p_cap
	hot = p_hot
	owned = p_owned

func _physics_process(delta: float) -> void:
	if not driven:
		velocity = Vector3.ZERO
		return
	var input_y := 0.0
	var input_x := 0.0
	if autopilot:
		# Traffic: drive straight down the lane at cruise speed. No
		# player input, no fuel use, no gas warnings.
		input_y = 1.0
	elif throttle_override != 0.0:
		# Analog throttle/brake (R2/L2 while driving): the trigger
		# strength is the input, not a digital on/off.
		input_y = throttle_override
		input_x = Input.get_axis("move_left", "move_right")
	else:
		if Input.is_action_pressed("move_up"):
			input_y += 1.0
		if Input.is_action_pressed("move_down"):
			input_y -= 1.0
		# Analog steering: the left stick's axis (circular deadzone in
		# the InputMap) beats the digital keys when it is moving.
		var stick_x := Input.get_axis("move_left", "move_right")
		if absf(stick_x) > 0.05:
			input_x = stick_x
		else:
			if Input.is_action_pressed("move_left"):
				input_x -= 1.0
			if Input.is_action_pressed("move_right"):
				input_x += 1.0
	# (Touch joystick feeds the same actions via Input.action_press in the HUD.)
	if fuel <= 0.0 and input_y > 0.0 and not human_powered:
		input_y = 0.0
	# Steering: more responsive at low speed, less at high speed (bundle
	# steer response 12 + handling upgrades). Rain loosens the grip.
	# Getaway-driver rep (idea 19, second batch): driving skill grows
	# with chases (Game.driving_escape); each level tightens handling.
	var drive_skill := 0
	if Game != null:
		drive_skill = int(float(Game.active_char().get("driving_xp", 0.0)) / 25.0)
	var steer_scale := 1.5 if handbrake else 1.0
	steer_scale *= grip
	steer_scale *= 1.0 + 0.05 * float(drive_skill)
	var steer_response := 12.0 + 2.0 * float(int(upgrades.get("handling", 0))) + float(drive_skill)
	var steer_target := input_x * 0.55 * (1.0 - clampf(absf(speed) / effective_top_speed(), 0.0, 0.7)) * steer_scale
	steer_angle = lerpf(steer_angle, steer_target, clampf(delta * steer_response, 0.0, 1.0))
	speed += input_y * accel * grip * delta
	if input_y == 0.0:
		var decay := accel * 0.6 * delta
		if handbrake:
			decay *= 0.35  # handbrake holds speed longer: the drift slides
		speed = move_toward(speed, 0.0, decay)
	if input_y < 0.0 and speed > 0.5:
		# Brakes upgrade: shorter stops.
		speed = move_toward(speed, 0.0, accel * 1.6 * delta * (1.0 + 0.3 * float(int(upgrades.get("brakes", 0)))))
	speed = clampf(speed, -8.0, cruise_speed if autopilot else effective_top_speed())
	var yaw_rate := -steer_angle * delta * clampf(speed / 8.0, -1.0, 1.0) * 2.0
	if handbrake and absf(speed) > 3.0:
		yaw_rate *= 1.6  # extra yaw while drifting
	rotate_y(yaw_rate)
	var forward := -global_transform.basis.z
	velocity = forward * speed
	velocity.y = -9.8 * delta  # keep it grounded
	# Hydraulics bounce: the body rides up and down for a beat.
	if _hyd_bounce > 0.0:
		_hyd_bounce = maxf(0.0, _hyd_bounce - delta * 2.0)
		for ch in get_children():
			if ch is MeshInstance3D and String(ch.name) == "Body":
				ch.position.y = 0.6 + sin(_hyd_bounce * PI) * 0.18
	move_and_slide()
	if get_slide_collision_count() > 0 and absf(speed) > 6.0:
		var col := get_slide_collision(0)
		if col != null:
			# The crash sheds 60% of the speed in one frame — that drop
			# is the impact the camera shake is scaled from.
			var drop := absf(speed) * 0.6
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
	var cost := gallons * GameData.GAS_PRICE
	if not Game.spend(cost, "gas", {"gallons": gallons}):
		return {"ok": false, "msg": "Can't afford $%.2f of gas." % cost}
	fuel = minf(fuel_cap, fuel + gallons)
	return {"ok": true, "msg": "Fueled %.1f gal for $%.2f." % [gallons, cost]}

func enter() -> void:
	driven = true
	emit_signal("entered", self)

func exit_car() -> void:
	driven = false
	speed = 0.0
	emit_signal("exited", self)
