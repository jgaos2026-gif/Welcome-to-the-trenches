extends Node
## P2/P3 regression probe (2026-12-08 micro-patch).
## P2: NPC name labels must sit on their own layer (y 3.3 / 3.9) above the
##     street-sign band (y 2.6), and street signs must clear the shopfront
##     face (z ±5.8, not ±7.2 where the building swallowed the text).
## P3: the desktop action-button column must sit fully inside the viewport
##     (right edge <= viewport width - 8, bottom edge <= height - 8).
## P1: the inventory must contain no raw BBCode text anywhere (the
##     "[color=#d9b879]CARRYING[/color]" string does not exist in this
##     codebase; this check pins that it stays that way).
## Run: godot --headless --path <project> res://tests/test_p123_probe.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _find_action_col(hud: CanvasLayer) -> VBoxContainer:
	var root: Control = hud.get("root")
	for ch in root.get_children():
		if ch is VBoxContainer and ch.anchor_left == 1.0 and ch.anchor_top == 1.0:
			return ch
	return null

func _ready() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var main_inst := packed.instantiate()
	add_child(main_inst)
	var hud: CanvasLayer = main_inst.get("hud_node")
	var world: Node3D = main_inst.get("world_node")
	await get_tree().process_frame
	# ---- P3: action column inside the viewport (desktop 1280x720) ----
	var vp_size := get_viewport().get_visible_rect().size
	var col := _find_action_col(hud)
	_check("P3 action column exists", col != null)
	if col != null:
		var r := col.get_global_rect()
		print("P123 PROBE: viewport %s col rect %s (min size %s)" % [vp_size, r, col.get_combined_minimum_size()])
		_check("P3 column right edge inside viewport", r.end.x <= vp_size.x - 7.0, "right=%.1f vp=%.1f" % [r.end.x, vp_size.x])
		_check("P3 column bottom edge inside viewport", r.end.y <= vp_size.y - 7.0, "bottom=%.1f vp=%.1f" % [r.end.y, vp_size.y])
		_check("P3 column left edge on screen", r.position.x >= 0.0, "left=%.1f" % r.position.x)
		_check("P3 column top edge on screen", r.position.y >= 0.0, "top=%.1f" % r.position.y)
		# Headless reports a square viewport, so also assert the content
		# budget directly: the pinned column must fit a 720-high
		# desktop canvas (8 px margins top + bottom).
		_check("P3 column content fits a 720-high desktop canvas", r.size.y + 16.0 <= 720.0, "h=%.1f" % r.size.y)
	# ---- P1: inventory text has no raw BBCode ----
	main_inst.call("start_new_game")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check("P2/P3 world booted after New game", bool(main_inst.get("_world_booted")))
	if hud.has_method("open_inventory"):
		hud.call("open_inventory")
		var bad := ""
		for l in hud.get("inventory_list").get_children():
			if l is Label and "[" in l.text:
				bad = l.text
		_check("P1 inventory has no raw BBCode text", bad == "", bad)
		hud.call("close_panels")
	# ---- P2: label layers in the built world ----
	var npc_label_ys: Array = []
	var sign_ys: Array = []
	var sign_zs: Array = []
	# NPCs are children of main (main.gd add_child), signs are children
	# of the world node — walk both.
	for n in main_inst.get_children():
		if n is TrenchNPC:
			var lab: Label3D = n.get("_label")
			if lab != null:
				npc_label_ys.append(float(lab.position.y))
	for n in world.get_children():
		if n is Label3D:
			var t := String(n.text)
			# Street-name band only — STOP is its own sign (y 2.9, on
			# the stop-sign post at z 7.35), not a street name.
			if t in ["S Kedzie Ave", "W 26th St", "Payphone"]:
				sign_ys.append(float(n.position.y))
				sign_zs.append(float(n.position.z))
	print("P123 PROBE: npc label ys %s sign ys %s sign zs %s" % [npc_label_ys, sign_ys, sign_zs])
	_check("P2 NPC labels exist", not npc_label_ys.is_empty())
	var min_npc_y := 99.0
	for y in npc_label_ys:
		min_npc_y = minf(min_npc_y, float(y))
	# 3.29, not 3.3: Label3D y is float32 (3.29999995).
	_check("P2 every NPC name at y >= 3.3 (above sign band)", min_npc_y >= 3.29, "min=%.2f" % min_npc_y)
	var max_sign_y := 0.0
	for y in sign_ys:
		max_sign_y = maxf(max_sign_y, float(y))
	_check("P2 street signs stay at y <= 2.6", max_sign_y <= 2.61, "max=%.2f" % max_sign_y)
	_check("P2 name/sign layers separated by >= 0.6 m", min_npc_y - max_sign_y >= 0.6, "gap=%.2f" % (min_npc_y - max_sign_y))
	var buried := false
	for z in sign_zs:
		if absf(float(z)) > 7.0:
			buried = true
	_check("P2 no street sign behind the shopfront face (|z| <= 7.0)", not buried, "zs=%s" % str(sign_zs))
	print("P123 PROBE TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
