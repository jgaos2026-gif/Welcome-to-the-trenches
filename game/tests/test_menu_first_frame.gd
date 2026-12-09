extends Node
## v1.1.1 regression probe: the start menu must appear on the FIRST
## frame, before any world building. The v1.1 bug was that main.gd
## _ready() did the whole heavy boot synchronously, so the game sat on
## the Godot splash and the menu never appeared on the A17.
## Run: godot --headless --path <project> res://tests/test_menu_first_frame.tscn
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

func _ready() -> void:
	var packed := load("res://main.tscn") as PackedScene
	var t0 := Time.get_ticks_msec()
	var main_inst := packed.instantiate()
	# _ready() runs synchronously on add_child: the menu must already
	# be up before the first frame is drawn, and the world must NOT
	# have been built yet.
	add_child(main_inst)
	var ready_ms := Time.get_ticks_msec() - t0
	print("MENU PROBE: main _ready took %d ms" % ready_ms)
	var hud: CanvasLayer = main_inst.get("hud_node")
	var world: Node3D = main_inst.get("world_node")
	_check("menu_open is true after _ready", bool(main_inst.get("menu_open")))
	_check("world NOT booted after _ready", not bool(main_inst.get("_world_booted")))
	_check("start panel visible after _ready", hud.get("start_panel").visible)
	_check("start poster REMOVED — no start_bg node (v1.2.3)", hud.get("start_bg") == null)
	_check("start scrim REMOVED — no start_scrim node (v1.2.3)", hud.get("start_scrim") == null)
	_check("world has no built children before boot", world.get_child_count() == 0)
	# One frame: the menu must still be up and the world still unbuilt.
	await get_tree().process_frame
	_check("menu still up after 1 frame", bool(main_inst.get("menu_open")) and hud.get("start_panel").visible)
	_check("world still NOT booted after 1 frame", not bool(main_inst.get("_world_booted")))
	# v1.2.3 REMOVAL probe: the start poster (start_bg) and its scrim
	# are deleted outright — John's order Dec 8, 20:21 CST: "just take
	# out the picture from the start, I cant get passed it." The v1.2.1
	# layering fix (poster inside root below the panel) passed these
	# probes headless but still blocked him on the phone, so no
	# layering is trusted anymore: the nodes must not exist at all.
	# What remains pinned: nothing above the panel blocks a button.
	_check_menu_layering(hud)
	# The old get_child(1) bug hid the opening-words label whenever
	# there was no save (child 1 is the opening label, not Continue).
	# The label must be visible whenever the menu is up, and Continue
	# visibility must match Game.save_exists exactly.
	var vb: VBoxContainer = hud.get("start_panel").get_node("VBox")
	_check("opening-words label visible on the menu", vb.get_child(1).visible)
	var cont_btn: Button = hud.get("_start_continue_btn")
	_check("Continue visibility matches save_exists", cont_btn != null and cont_btn.visible == bool(Game.save_exists))
	# Now exercise the New game path: loading label shows, the boot
	# runs, the menu closes, the game starts with $500 each.
	main_inst.call("start_new_game")
	_check("loading label shows on New game", hud.get("_loading_label") != null and hud.get("_loading_label").visible)
	# start_new_game awaits two frames, then boots synchronously.
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check("world booted after New game", bool(main_inst.get("_world_booted")))
	_check("menu closed after New game", not bool(main_inst.get("menu_open")))
	_check("start panel hidden after New game", not hud.get("start_panel").visible)
	_check("loading label hidden after boot", hud.get("_loading_label") == null or not hud.get("_loading_label").visible)
	_check("marcus still starts with $500", float(Game.active_char()["cash"]) == 500.0)
	_check("renee still starts with $500", float(Game.characters["renee"]["cash"]) == 500.0)
	print("MENU FIRST FRAME TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _check_menu_layering(hud) -> void:
	var root: Control = hud.get("root")
	var panel: PanelContainer = hud.get("start_panel")
	var bg = hud.get("start_bg")
	var scrim = hud.get("start_scrim")
	var new_btn: Button = hud.get("_start_new_btn")
	# v1.2.3: the poster and scrim must not exist — not hidden, not
	# below the panel, GONE. hud.get() returns null for a member that
	# was never declared, so this also catches a re-added var.
	_check("start poster node does not exist", bg == null)
	_check("start scrim node does not exist", scrim == null)
	_check("no start_bg child anywhere in hud root", _find_named(root, "start_bg") == null)
	_check("no start_scrim child anywhere in hud root", _find_named(root, "start_scrim") == null)
	var blockers := _find_input_blockers(hud, new_btn)
	_check("nothing blocks the New game button", blockers.is_empty(), str(blockers))

func _find_named(n: Node, target: String) -> Node:
	if n.name == target:
		return n
	for c in n.get_children():
		var hit := _find_named(c, target)
		if hit != null:
			return hit
	return null

func _find_input_blockers(hud, btn: Button) -> Array:
	var found: Array = []
	var rect := btn.get_global_rect()
	var root: Control = hud.get("root")
	var panel: PanelContainer = hud.get("start_panel")
	var kids := root.get_children()
	var panel_idx := kids.find(panel)
	for i in range(panel_idx + 1, kids.size()):
		_collect_blocker(kids[i], rect, found)
	for c in hud.get_children():
		if c == root:
			continue
		_collect_blocker(c, rect, found)
	return found

func _collect_blocker(c, rect: Rect2, found: Array) -> void:
	if not (c is Control):
		return
	var ctl := c as Control
	if not ctl.is_visible_in_tree():
		return
	if ctl.mouse_filter != Control.MOUSE_FILTER_STOP:
		return
	if ctl.get_global_rect().intersects(rect):
		found.append(ctl.name + " (" + ctl.get_class() + ")")
