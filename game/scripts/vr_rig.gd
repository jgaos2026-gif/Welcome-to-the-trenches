class_name TrenchesVRRig
extends Node3D
## VR rig for Welcome to the Trenches (v1.1) — Godot 4.3 built-in OpenXR.
## XROrigin3D + XRCamera3D + two XRController3D, built under the Player.
## It is NOT a second player: it reuses the EXISTING player and vehicle
## systems. The controllers only inject the same Input actions the touch
## joystick and buttons already use (move / look / fire / interact /
## crouch), and entering/exiting a car still goes through main's
## _enter_car/_exit_car flow. Locomotion is smooth (thumbstick), crouch
## is the left grip, interact is the left primary button.
## The rig is built at startup but stays INACTIVE (hidden, camera not
## current) until main's try_start_vr() succeeds — OpenXR initialized AND
## a headset present. No headset means it never activates and the game
## plays flat. Controller action names are Godot 4.3's default OpenXR
## map ("thumbstick", "trigger", "grip", "primary"); with no headset
## they return defaults (zero/false), never a crash. Actual VR rendering
## is UNTESTED — there is no headset on this VM or on John's phone.
## NOTE: the paste's 4.6+/4.7 Vendors-plugin path does not apply here;
## 4.3 ships OpenXR built in, and this rig uses only that.

var active := false
var player: TrenchPlayer = null

var _origin: XROrigin3D
var _xr_camera: XRCamera3D
var _left: XRController3D
var _right: XRController3D
var _interact_held := false

func _ready() -> void:
	_origin = XROrigin3D.new()
	_origin.name = "XROrigin"
	add_child(_origin)
	_xr_camera = XRCamera3D.new()
	_xr_camera.name = "XRCamera"
	_xr_camera.fov = 70.0
	_xr_camera.near = 0.05
	_xr_camera.far = 400.0
	_xr_camera.current = false
	_origin.add_child(_xr_camera)
	_left = XRController3D.new()
	_left.name = "LeftController"
	_left.tracker = "left_hand"
	_origin.add_child(_left)
	_right = XRController3D.new()
	_right.name = "RightController"
	_right.tracker = "right_hand"
	_origin.add_child(_right)
	visible = false

func activate(p: TrenchPlayer) -> void:
	player = p
	active = true
	visible = true
	_origin.rotation.y = p.yaw
	_xr_camera.current = true

func deactivate() -> void:
	active = false
	visible = false
	_xr_camera.current = false
	_release_all()

func _release_all() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right", "fire", "crouch", "interact"]:
		Input.action_release(a)
	_interact_held = false

func _process(delta: float) -> void:
	if not active or player == null:
		return
	# Left thumbstick: smooth locomotion through the existing move actions.
	var mv := _left.get_vector2("thumbstick")
	_press_or_release("move_up", -mv.y)
	_press_or_release("move_down", mv.y)
	_press_or_release("move_left", -mv.x)
	_press_or_release("move_right", mv.x)
	# Right thumbstick: look (same rates as the gamepad right stick).
	var look := _right.get_vector2("thumbstick")
	if look.length() > 0.15:
		player._look(Vector2(look.x, look.y) * delta * 2.4)
	# Right trigger: fire. Left grip (held): crouch.
	if _right.is_button_pressed("trigger"):
		Input.action_press("fire")
	else:
		Input.action_release("fire")
	if _left.is_button_pressed("grip"):
		Input.action_press("crouch")
	else:
		Input.action_release("crouch")
	# Left primary button: interact (edge-triggered — the existing E flow).
	var want_interact := _left.is_button_pressed("primary")
	if want_interact and not _interact_held:
		_interact_held = true
		Input.action_press("interact")
	elif not want_interact and _interact_held:
		_interact_held = false
		Input.action_release("interact")

func _press_or_release(action: String, strength: float) -> void:
	if strength > 0.2:
		Input.action_press(action, clampf(strength, 0.0, 1.0))
	else:
		Input.action_release(action)
