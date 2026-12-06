extends CanvasLayer
class_name TrenchesHUD

signal move_changed(value: Vector2)
signal look_dragged(delta: Vector2)
signal interact_pressed
signal switch_pressed
signal pause_pressed
signal recover_pressed

var move_vector := Vector2.ZERO
var joy_origin := Vector2.ZERO
var joy_touch := -1
var joystick_center := Vector2(112, 590)
var joystick_radius := 70.0
var interact_button: Button
var switch_button: Button
var status_label: Label
var mission_label: Label
var dialogue_panel: PanelContainer
var dialogue_label: Label
var choice_box: HBoxContainer
var dialog_callback: Callable
var stick_control: Control
var look_area: Control
var look_touch := -1
var save_button: Button
var recover_button: Button
var active_joypad := -1

func _ready() -> void:
	layer = 10
	_build_ui()
	get_viewport().size_changed.connect(_layout)

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	look_area = Control.new()
	look_area.name = "LookArea"
	look_area.anchor_left = 0.5
	look_area.anchor_right = 1.0
	look_area.anchor_top = 0.0
	look_area.anchor_bottom = 1.0
	look_area.mouse_filter = Control.MOUSE_FILTER_STOP
	look_area.gui_input.connect(_on_look_input)
	root.add_child(look_area)
	status_label = Label.new()
	status_label.position = Vector2(22, 18)
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.58))
	root.add_child(status_label)
	mission_label = Label.new()
	mission_label.position = Vector2(22, 48)
	mission_label.add_theme_font_size_override("font_size", 15)
	mission_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.85))
	root.add_child(mission_label)
	var stick := Control.new()
	stick_control = stick
	stick.name = "VirtualStick"
	stick.position = Vector2(28, 500)
	stick.size = Vector2(170, 170)
	stick.mouse_filter = Control.MOUSE_FILTER_STOP
	stick.gui_input.connect(_on_stick_input)
	stick.draw.connect(func(): _draw_stick(stick))
	root.add_child(stick)
	interact_button = _make_button(root, "INTERACT", Vector2(-176, -118), Vector2(148, 70), Color(0.68, 0.48, 0.20))
	interact_button.pressed.connect(func(): interact_pressed.emit())
	switch_button = _make_button(root, "SWITCH", Vector2(-176, -42), Vector2(148, 62), Color(0.20, 0.28, 0.25))
	switch_button.pressed.connect(func(): switch_pressed.emit())
	save_button = _make_button(root, "SAVE", Vector2(-94, 18), Vector2(78, 42), Color(0.16, 0.20, 0.19))
	save_button.pressed.connect(func(): pause_pressed.emit())
	recover_button = _make_button(root, "RECOVER", Vector2(-176, -230), Vector2(148, 62), Color(0.38, 0.20, 0.16))
	recover_button.pressed.connect(func(): recover_pressed.emit())
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_panel.position = Vector2(-280, -190)
	dialogue_panel.size = Vector2(560, 150)
	dialogue_panel.visible = false
	var vb := VBoxContainer.new()
	dialogue_panel.add_child(vb)
	dialogue_label = Label.new()
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.custom_minimum_size.y = 65
	vb.add_child(dialogue_label)
	choice_box = HBoxContainer.new()
	vb.add_child(choice_box)
	root.add_child(dialogue_panel)
	_layout()

func _make_button(parent: Control, caption: String, offset: Vector2, size: Vector2, color: Color) -> Button:
	var b := Button.new()
	b.text = caption
	b.size = size
	b.position = Vector2(get_viewport().get_visible_rect().size.x + offset.x, get_viewport().get_visible_rect().size.y + offset.y)
	b.add_theme_font_size_override("font_size", 16)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.85, 0.70, 0.43)
	b.add_theme_stylebox_override("normal", style)
	parent.add_child(b)
	return b

func _layout() -> void:
	if not is_instance_valid(interact_button): return
	var size := get_viewport().get_visible_rect().size
	interact_button.position = Vector2(size.x - 170, size.y - 154)
	switch_button.position = Vector2(size.x - 170, size.y - 78)
	save_button.position = Vector2(size.x - 100, 18)
	recover_button.position = Vector2(size.x - 170, size.y - 226)
	stick_control.position = Vector2(28, size.y - 190)
	for child in get_children():
		pass

func _draw_stick(stick: Control) -> void:
	stick.draw_circle(Vector2(85, 85), 70, Color(0.04, 0.07, 0.07, 0.48))
	stick.draw_arc(Vector2(85, 85), 70, 0, TAU, 48, Color(0.85, 0.70, 0.43, 0.8), 3)
	var knob := Vector2(85, 85) + move_vector * 48
	stick.draw_circle(knob, 26, Color(0.82, 0.63, 0.30, 0.85))

func _on_look_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			look_touch = event.index
		elif event.index == look_touch:
			look_touch = -1
	elif event is InputEventScreenDrag and event.index == look_touch:
		look_dragged.emit(event.relative)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		look_dragged.emit(event.relative)

func _on_stick_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if joy_touch == -1:
				joy_touch = event.index
				_update_stick(_stick_local_position(event))
		elif event.index == joy_touch:
			joy_touch = -1
			move_vector = Vector2.ZERO
			move_changed.emit(move_vector)
			stick_control.queue_redraw()
	elif event is InputEventScreenDrag and event.index == joy_touch:
		_update_stick(_stick_local_position(event))

func _stick_local_position(event: InputEvent) -> Vector2:
	var local_event := stick_control.make_input_local(event)
	return local_event.position

func _update_stick(point: Vector2) -> void:
	var local := point - stick_control.size * 0.5
	var raw := local / 62.0
	move_vector = Vector2.ZERO if raw.length() < 0.12 else raw.limit_length(1.0)
	move_changed.emit(move_vector)
	stick_control.queue_redraw()

func set_status(name: String, cash: float, reputation: float, fear: float, energy: float) -> void:
	status_label.text = "%s   $%d   REP %d   FEAR %d   ENERGY %d" % [name.to_upper(), int(cash), int(reputation), int(fear), int(energy)]

func set_mission(text: String) -> void:
	mission_label.text = "OBJECTIVE  " + text

func show_dialogue(speaker: String, line: String, choices: Array[Dictionary], callback: Callable) -> void:
	dialog_callback = callback
	dialogue_label.text = speaker + "\n" + line
	for child in choice_box.get_children(): child.queue_free()
	for option in choices:
		var b := Button.new()
		b.text = option["label"]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): hide_dialogue(); dialog_callback.call(option["id"]))
		choice_box.add_child(b)
	dialogue_panel.visible = true

func hide_dialogue() -> void:
	dialogue_panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		active_joypad = event.device
		match event.button_index:
			JOY_BUTTON_A: interact_pressed.emit()
			JOY_BUTTON_Y: switch_pressed.emit()
			JOY_BUTTON_X: recover_pressed.emit()
			JOY_BUTTON_START: pause_pressed.emit()
	if event is InputEventJoypadMotion:
		active_joypad = event.device
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E: interact_pressed.emit()
		elif event.keycode == KEY_TAB: switch_pressed.emit()
