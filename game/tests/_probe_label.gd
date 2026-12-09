extends Node

func _ready() -> void:
	var l := Label3D.new()
	print("PROBE billboard=%s no_depth_test=%s double_sided=%s pixel_size=%s font_size=%s" % [str(l.billboard), str(l.no_depth_test), str(l.double_sided), str(l.pixel_size), str(l.font_size)])
	var font: Font = ThemeDB.fallback_font
	for t in ["Check Cashing", "CPD 10TH DISTRICT", "Botánica San Lázaro", "Little Village", "CHECK CASHING", "CELL PHONES"]:
		var s72 := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 72)
		var s64 := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64)
		print("PROBE text='%s' w72=%.1f w64=%.1f" % [t, s72.x, s64.x])
	get_tree().quit(0)
