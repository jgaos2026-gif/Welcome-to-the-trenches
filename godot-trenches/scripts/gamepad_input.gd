class_name GamepadInput
extends RefCounted
# v1.3: one canonical controller map, applied at boot (Game._ready) so a Bluetooth
# PS / Xbox / generic pad works through Godot's SDL joypad database. Button indices
# are Godot's positional ones (A = bottom face, B = right, X = left, Y = top), so the
# same layout works on any brand. No brand symbols are used anywhere.
const FACE: = {"jump": JOY_BUTTON_A, "interact": JOY_BUTTON_B, "sprint": JOY_BUTTON_X, "phone": JOY_BUTTON_Y}
const BUTTONS: = {
	"cycle_prev": JOY_BUTTON_LEFT_SHOULDER, "cycle_next": JOY_BUTTON_RIGHT_SHOULDER,
	"pause_game": JOY_BUTTON_START, "map_open": JOY_BUTTON_BACK,
	"camera_toggle": JOY_BUTTON_RIGHT_STICK, "crouch": JOY_BUTTON_LEFT_STICK,
	"dpad_phone": JOY_BUTTON_DPAD_UP, "map_quick": JOY_BUTTON_DPAD_RIGHT,
	"inventory": JOY_BUTTON_DPAD_DOWN, "weapon_swap": JOY_BUTTON_DPAD_LEFT,
}
# triggers: L2 aim (on foot) / brake (driving); R2 shoot (on foot) / gas (driving)
const TRIGGERS: = {"aim": JOY_AXIS_TRIGGER_LEFT, "brake": JOY_AXIS_TRIGGER_LEFT, "fire": JOY_AXIS_TRIGGER_RIGHT, "gas": JOY_AXIS_TRIGGER_RIGHT}
const STICK: = {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0], "move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0]}

static func _clear_joy(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			InputMap.action_erase_event(action, ev)

static func ensure() -> void:
	var all: = {}
	for d in [FACE, BUTTONS, TRIGGERS, STICK]:
		for a in d.keys():
			all[a] = true
	for a in all.keys():
		_clear_joy(a)
	# legacy v1.2 pad binds that collide with the new layout (Y, B, BACK, D-pad)
	for a in ["switch_character", "reload", "handbrake"]:
		_clear_joy(a)
	var hb: = InputEventJoypadButton.new()
	hb.device = -1
	hb.button_index = JOY_BUTTON_A   # A while driving = handbrake (jump is ignored in cars)
	InputMap.action_add_event("handbrake", hb)
	for d in [FACE, BUTTONS]:
		for a in d.keys():
			var b: = InputEventJoypadButton.new()
			b.device = -1
			b.button_index = d[a]
			InputMap.action_add_event(a, b)
	for a in TRIGGERS.keys():
		var m: = InputEventJoypadMotion.new()
		m.device = -1
		m.axis = TRIGGERS[a]
		m.axis_value = 1.0
		InputMap.action_add_event(a, m)
	for a in STICK.keys():
		var s: = InputEventJoypadMotion.new()
		s.device = -1
		s.axis = STICK[a][0]
		s.axis_value = STICK[a][1]
		InputMap.action_add_event(a, s)

static func pad_connected() -> bool:
	return not Input.get_connected_joypads().is_empty()
