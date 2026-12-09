extends Node3D
class_name ShopkeeperNPC

signal dialogue_opened(keeper_name: String, shop_title: String)
signal dialogue_closed()
signal option_selected(action_id: String, reward_or_note: String)

@export var keeper_name: String = "Doña Luz"
@export var shop_title: String = "PANADERIA LUZ"
@export var talk_radius: float = 2.6
@export var turn_speed: float = 8.0

@export var greeting_lines: PackedStringArray = [
	"Conchas just came out of the oven—warm and sweet.", 
	"Quiet afternoon on 26th today, though folks keep an eye out near the gangways."
]

@export var choice_entries: PackedStringArray = [
	"Grab a concha & coffee|buy_concha|Here you go—fresh pan dulce for the walk down 26th.", 
	"Ask about the block|street_tip|Past Disco 26 and the laundromat, the gangways cut straight through.", 
	"Step back|close|Alright, take care out there."
]

@export var player_body: CharacterBody3D
@export var dialogue_panel: Control
@export var speaker_label: Label
@export var body_label: Label
@export var choices_container: VBoxContainer

var is_talking: bool = false
var _line_index: int = 0

func _ready() -> void :
	if dialogue_panel:
		dialogue_panel.visible = false

func _process(delta: float) -> void :
	if player_body == null:
		return
	var dist: = global_position.distance_to(player_body.global_position)
	if dist <= talk_radius * 1.4:
		var to_player: = player_body.global_position - global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.001:
			var target_angle: = atan2( - to_player.x, - to_player.z)
			rotation.y = lerp_angle(rotation.y, target_angle, clamp(turn_speed * delta, 0.0, 1.0))

	if is_talking and dist > talk_radius * 1.8:
		close_dialogue()

func try_talk() -> bool:
	if player_body == null:
		return false
	if global_position.distance_to(player_body.global_position) > talk_radius:
		return false

	if not is_talking:
		open_dialogue()
		return true
	else:
		_advance_or_show_choices()
		return true

func open_dialogue() -> void :
	is_talking = true
	_line_index = 0
	if dialogue_panel:
		dialogue_panel.visible = true
	if speaker_label:
		speaker_label.text = keeper_name + " · " + shop_title
	_show_current_line()
	dialogue_opened.emit(keeper_name, shop_title)

func close_dialogue() -> void :
	is_talking = false
	_clear_choices()
	if dialogue_panel:
		dialogue_panel.visible = false
	dialogue_closed.emit()

func _show_current_line() -> void :
	_clear_choices()
	if body_label == null:
		return
	if greeting_lines.size() > 0:
		body_label.text = greeting_lines[mini(_line_index, greeting_lines.size() - 1)]
	else:
		body_label.text = "Need something?"

func _advance_or_show_choices() -> void :
	_line_index += 1
	if _line_index < greeting_lines.size():
		_show_current_line()
	else:
		_build_choices()

func _build_choices() -> void :
	_clear_choices()
	if choices_container == null:
		return
	for entry in choice_entries:
		var parts: = entry.split("|", false)
		var btn_text: = parts[0] if parts.size() > 0 else "Continue"
		var action_id: = parts[1] if parts.size() > 1 else "ok"
		var reply_text: = parts[2] if parts.size() > 2 else ""

		var btn: = Button.new()
		btn.text = btn_text
		btn.pressed.connect( func() -> void :
			_on_choice_pressed(action_id, reply_text)
		)
		choices_container.add_child(btn)

func _on_choice_pressed(action_id: String, reply_text: String) -> void :
	if action_id == "close":
		close_dialogue()
		return
	if body_label and reply_text != "":
		body_label.text = reply_text
	option_selected.emit(action_id, reply_text)

func _clear_choices() -> void :
	if choices_container == null:
		return
	for child in choices_container.get_children():
		child.queue_free()
