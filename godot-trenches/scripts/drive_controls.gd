class_name DriveControls
extends RefCounted
# v1.3.1 driving: standard driving-game layout + car camera views.
#  Pad:   R2 gas (analog)  L2 brake/reverse (analog)  left stick steer
#         A (bottom face) or X (left face) handbrake   R1 look back   L1 horn
#         R3 (right-stick click) VIEW: chase -> hood -> cockpit  (saved in settings)
#  Touch: left stick steers; GAS / BRAKE pedals bottom-right; HBRK, VIEW, HORN, LOOK
#         buttons beside them; optional tilt steering (Settings).
#  Keys:  W/S or Up/Down gas/brake, A/D steer, Space handbrake, V view, H horn, B look back
# Pure functions here are unit-tested in tests/test_v131.gd.

const VIEWS: = ["chase", "hood", "cockpit"]
const PAD_BUTTONS: = {"car_view": JOY_BUTTON_RIGHT_STICK, "horn": JOY_BUTTON_LEFT_SHOULDER, "look_back": JOY_BUTTON_RIGHT_SHOULDER}
const KEYS: = {"car_view": KEY_V, "horn": KEY_H, "look_back": KEY_B}
const HANDBRAKE_BUTTONS: = [JOY_BUTTON_A, JOY_BUTTON_X]

static func next_view(cur: String) -> String:
	var i: = VIEWS.find(cur)
	return VIEWS[(i + 1) % VIEWS.size()] if i >= 0 else "chase"

static func view_from_settings(settings: Dictionary) -> String:
	var v: = String(settings.get("car_view", "chase"))
	return v if VIEWS.has(v) else "chase"

# radial deadzone with rescale: no jump from 0 to the deadzone value at the edge
static func apply_deadzone(v: float, dz: float) -> float:
	var a: = absf(v)
	if a <= dz:
		return 0.0
	return signf(v) * clampf((a - dz) / maxf(0.0001, 1.0 - dz), 0.0, 1.0)

static func stick_deadzone(v: Vector2, dz: float) -> Vector2:
	var l: = v.length()
	if l <= dz:
		return Vector2.ZERO
	return v.normalized() * clampf((l - dz) / maxf(0.0001, 1.0 - dz), 0.0, 1.0)

# throttle in [-1,1] from analog gas / brake strengths (brake reverses when stopped)
static func combine_pedals(gas: float, brake: float) -> float:
	return clampf(gas, 0.0, 1.0) - clampf(brake, 0.0, 1.0)

# tilt steering: phone in landscape, gravity along the device's long axis
static func tilt_steer(gravity: Vector3, sensitivity: float = 1.0) -> float:
	return apply_deadzone(clampf(gravity.y / 6.0 * sensitivity, -1.0, 1.0), 0.08)

static func ensure_actions() -> void:
	for a in PAD_BUTTONS.keys():
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
		var has_pad: = false
		var has_key: = false
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == PAD_BUTTONS[a]:
				has_pad = true
			if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEYS[a]:
				has_key = true
		if not has_pad:
			var b: = InputEventJoypadButton.new()
			b.device = -1
			b.button_index = PAD_BUTTONS[a]
			InputMap.action_add_event(a, b)
		if not has_key:
			var k: = InputEventKey.new()
			k.physical_keycode = KEYS[a]
			InputMap.action_add_event(a, k)
	if not InputMap.has_action("handbrake"):
		InputMap.add_action("handbrake", 0.2)
	for bi in HANDBRAKE_BUTTONS:
		var found: = false
		for ev in InputMap.action_get_events("handbrake"):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == bi:
				found = true
		if not found:
			var hb: = InputEventJoypadButton.new()
			hb.device = -1
			hb.button_index = bi
			InputMap.action_add_event("handbrake", hb)
	apply_move_deadzone(float(Game.settings.get("stick_deadzone", 0.2)) if Game != null else 0.2)
	for a in ["gas", "brake"]:
		if InputMap.has_action(a):
			InputMap.action_set_deadzone(a, 0.05)   # analog triggers: tiny deadzone

static func pad_button_for(action: String) -> int:
	for ev in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
		if ev is InputEventJoypadButton:
			return (ev as InputEventJoypadButton).button_index
	return -1

# camera offsets in car-local space (car faces -Z)
static func view_offset(view: String) -> Vector3:
	match view:
		"hood":
			return Vector3(0.0, 1.35, -0.9)
		"cockpit":
			return Vector3(-0.32, 1.12, 0.05)
	return Vector3(0.0, 3.2, 7.5)

# ---------------------------------------------------------------- cockpit model
# dashboard, a steering wheel that turns with the car's steer angle, A-pillars, roof
# rail, two side mirrors and a rear-view mirror (housings only, no reflection render).
static func build_cockpit(car: Node3D) -> Node3D:
	var root: = Node3D.new()
	root.name = "Cockpit"
	var dark: = StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.09)
	dark.roughness = 0.7
	var trim: = StandardMaterial3D.new()
	trim.albedo_color = Color(0.22, 0.22, 0.24)
	trim.roughness = 0.5
	var glass: = StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.62, 0.7)
	glass.metallic = 0.9
	glass.roughness = 0.08
	_part(root, Vector3(0, 0.82, -0.75), Vector3(1.5, 0.22, 0.5), dark)          # dash
	_part(root, Vector3(0, 0.95, -0.95), Vector3(1.5, 0.06, 0.3), trim)          # dash top
	_part(root, Vector3(-0.32, 0.9, -0.62), Vector3(0.36, 0.12, 0.06), trim)      # gauge hood
	for sx in [-0.74, 0.74]:
		var p: = _part(root, Vector3(sx, 1.3, -0.85), Vector3(0.07, 0.75, 0.07), dark)   # A-pillars
		p.rotation.x = deg_to_rad(-32)
		_part(root, Vector3(sx * 1.22, 1.05, -0.6), Vector3(0.18, 0.11, 0.04), glass)    # side mirrors
	_part(root, Vector3(0, 1.62, -0.35), Vector3(1.5, 0.06, 0.9), dark)            # roof rail
	_part(root, Vector3(0, 1.5, -0.68), Vector3(0.24, 0.07, 0.03), glass)           # rear-view mirror
	var col: = Node3D.new()
	col.name = "WheelPivot"
	col.position = Vector3(-0.32, 0.98, -0.5)
	col.rotation.x = deg_to_rad(-62)
	root.add_child(col)
	var wheel: = MeshInstance3D.new()
	wheel.name = "SteeringWheel"
	var tm: = TorusMesh.new()
	tm.inner_radius = 0.15
	tm.outer_radius = 0.19
	tm.rings = 20
	tm.ring_segments = 8
	wheel.mesh = tm
	wheel.material_override = dark
	col.add_child(wheel)
	var spoke: = MeshInstance3D.new()
	var sb: = BoxMesh.new()
	sb.size = Vector3(0.32, 0.03, 0.04)
	spoke.mesh = sb
	spoke.material_override = trim
	wheel.add_child(spoke)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.visible = false
	car.add_child(root)
	return root

static func _part(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	var bm: = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

# steering wheel turns ~ 2.5x the road-wheel angle (looks right on screen)
static func wheel_turn(steer_angle: float) -> float:
	return clampf(-steer_angle * 2.5 * 2.0, -2.4, 2.4)

static func update_cockpit(cockpit: Node3D, steer_angle: float) -> void:
	if cockpit == null:
		return
	var w: = cockpit.get_node_or_null("WheelPivot/SteeringWheel") as Node3D
	if w != null:
		w.rotation.y = wheel_turn(steer_angle)

static func apply_move_deadzone(dz: float) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		if InputMap.has_action(a):
			InputMap.action_set_deadzone(a, clampf(dz, 0.02, 0.6))
