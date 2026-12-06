extends CanvasLayer
class_name TrenchesGameMenu

signal save_requested

var map_button: Button
var inventory_button: Button
var panel: PanelContainer
var title_label: Label
var body_label: RichTextLabel
var map_canvas: MapCanvas
var active_view := ""
var current_position := Vector3.ZERO
var current_markers: Array[Dictionary] = []
var current_items: Array = []

class MapCanvas extends Control:
	var player_position := Vector3.ZERO
	var markers: Array[Dictionary] = []

	func set_state(position: Vector3, points: Array[Dictionary]) -> void:
		player_position = position
		markers = points
		queue_redraw()

	func _draw() -> void:
		var area := Rect2(Vector2.ZERO, size)
		draw_rect(area, Color(0.055, 0.075, 0.075, 0.98), true)
		var road := Color(0.22, 0.24, 0.23)
		var sidewalk := Color(0.42, 0.39, 0.32)
		var center_y := size.y * 0.5
		draw_rect(Rect2(0, center_y - 22, size.x, 44), road, true)
		draw_rect(Rect2(0, center_y - 27, size.x, 5), sidewalk, true)
		draw_rect(Rect2(0, center_y + 22, size.x, 5), sidewalk, true)
		for i in range(1, 10):
			var x := size.x * float(i) / 10.0
			draw_line(Vector2(x, center_y - 1), Vector2(x + 14, center_y - 1), Color(0.82, 0.72, 0.48), 2.0)
		for i in range(1, 5):
			var y := size.y * float(i) / 5.0
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.19, 0.22, 0.20, 0.55), 1.0)
		var font := ThemeDB.fallback_font
		var scale_x := size.x / 100.0
		var scale_y := size.y / 54.0
		for point in markers:
			var world_pos: Vector3 = point.get("position", Vector3.ZERO)
			var p := Vector2((world_pos.x + 50.0) * scale_x, (world_pos.z + 27.0) * scale_y)
			draw_circle(p, 5.0, Color(0.86, 0.63, 0.29))
			draw_string(font, p + Vector2(8, -5), str(point.get("name", "Landmark")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.91, 0.82))
		var player_p := Vector2((player_position.x + 50.0) * scale_x, (player_position.z + 27.0) * scale_y)
		draw_circle(player_p, 7.0, Color(0.28, 0.78, 0.95))
		draw_arc(player_p, 11.0, 0, TAU, 24, Color(0.75, 0.91, 0.98), 2.0)
		draw_string(font, Vector2(12, size.y - 10), "WEST 26TH STREET  •  LITTLE VILLAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.82, 0.78, 0.68))

func _ready() -> void:
	layer = 20
	_build()

func _build() -> void:
	map_button = _make_button("MAP", Vector2(22, 104), Vector2(92, 48))
	inventory_button = _make_button("BAG", Vector2(22, 160), Vector2(92, 48))
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-230, -180)
	panel.size = Vector2(460, 360)
	panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.06, 0.97)
	style.border_color = Color(0.78, 0.60, 0.32)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	title_label = Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 21)
	title_label.add_theme_color_override("font_color", Color(0.91, 0.75, 0.48))
	header.add_child(title_label)
	var close := Button.new()
	close.text = "CLOSE"
	close.pressed.connect(hide_panel)
	header.add_child(close)
	map_canvas = MapCanvas.new()
	map_canvas.custom_minimum_size = Vector2(420, 260)
	map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(map_canvas)
	body_label = RichTextLabel.new()
	body_label.fit_content = true
	body_label.scroll_active = true
	body_label.custom_minimum_size = Vector2(0, 250)
	body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_label.visible = false
	column.add_child(body_label)
	map_button.pressed.connect(show_map)
	inventory_button.pressed.connect(show_inventory)

func _make_button(caption: String, pos: Vector2, button_size: Vector2) -> Button:
	var b := Button.new()
	b.text = caption
	b.position = pos
	b.size = button_size
	b.add_theme_font_size_override("font_size", 15)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.12, 0.92)
	style.border_color = Color(0.78, 0.60, 0.32)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	b.add_theme_stylebox_override("normal", style)
	add_child(b)
	return b

func update_world(position: Vector3, markers: Array[Dictionary]) -> void:
	current_position = position
	current_markers = markers
	if active_view == "MAP" and is_instance_valid(map_canvas):
		map_canvas.set_state(current_position, current_markers)

func update_inventory(items: Array) -> void:
	current_items = items.duplicate(true)
	if active_view == "BAG":
		_render_inventory()

func show_map() -> void:
	active_view = "MAP"
	title_label.text = "LITTLE VILLAGE  |  MAP"
	map_canvas.visible = true
	body_label.visible = false
	map_canvas.set_state(current_position, current_markers)
	panel.visible = true

func show_inventory() -> void:
	active_view = "BAG"
	title_label.text = "PERSONAL INVENTORY"
	map_canvas.visible = false
	body_label.visible = true
	_render_inventory()
	panel.visible = true

func _render_inventory() -> void:
	var lines := "[color=#d9b879]CARRYING[/color]\n"
	if current_items.is_empty():
		lines += "\nNo items collected yet. Items and equipment will appear here when acquired."
	else:
		for item in current_items:
			if item is Dictionary:
				lines += "\n• %s  [color=#b7b7a9]x%s[/color]" % [str(item.get("name", item.get("id", "Unknown item"))), str(item.get("quantity", 1))]
			else:
				lines += "\n• " + str(item)
	body_label.text = lines

func hide_panel() -> void:
	panel.visible = false
	active_view = ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED and is_instance_valid(panel):
		panel.position = Vector2(-230, -180)
