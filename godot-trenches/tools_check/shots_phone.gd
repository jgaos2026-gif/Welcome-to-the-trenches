extends SceneTree
# v1.3 phone check: 2340x1080 touch layout, Balanced tier, first-5-minutes walkthrough.
var main
var f := 0
var out := "/tmp/v13phone"
var step := 0
var wait := 0
var g
func _initialize():
	var e := OS.get_environment("SHOT_OUT")
	if e != "":
		out = e
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _shot(name: String):
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	var dc = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var gov = main.governor
	print("CHECK phone shot ", name, " dc=", dc, " tier=", gov.tier if gov else "-", " stage=", g.active_char()["mission_stage"], " fps=", Engine.get_frames_per_second())
func _process(_d):
	f += 1
	if f == 2:
		g = root.get_node("Game")
		g.settings["gfx_tier"] = "balanced"
	if f == 8:
		_shot("p0_menu")
		main.hud_node._on_new_game()
	if f < 12 or not main._world_ready:
		return false
	wait += 1
	match step:
		0:
			if main.governor:
				main.governor.set_manual("balanced")
			if wait == 6:
				_shot("p1_intro")
				step = 1; wait = 0
		1:
			if main.cinematic and main.cinematic.playing_intro and wait > 2:
				main.cinematic.end_intro()
			if wait == 12:
				_shot("p2_first_view")
				step = 2; wait = 0
		2:
			if wait == 1:
				var p = main.player_node
				p.global_position = Vector3(-88, 0, 0.5)
			if wait == 12:
				_shot("p3_at_arch")
				var it = {"kind": "gate", "data": {}}
				main._do_world_interact(it)
				step = 3; wait = 0
		3:
			if wait == 10:
				_shot("p4_new_objective")
				g.active_char()["mission_stage"] = 2
				var p = main.player_node
				for n in main.npcs:
					if is_instance_valid(n) and String(n.npc_id) == "rosa":
						p.global_position = n.global_position + Vector3(0, 0, 2.0)
				step = 4; wait = 0
		4:
			if wait == 12:
				_shot("p5_talk_rosa")
				step = 5; wait = 0
		5:
			if wait == 1:
				var car = main._nearest_car(400.0)
				if car:
					main.player_node.global_position = car.global_position + Vector3(2.2, 0, 0)
			if wait == 10:
				_shot("p6_near_car")
				var car2 = main._nearest_car(4.0)
				if car2:
					main._enter_car(car2)
				step = 6; wait = 0
		6:
			Input.action_press("move_up")
			if wait == 30:
				Input.action_release("move_up")
				_shot("p7_driving")
				print("CHECK gov ", main.governor.report())
				quit(0)
	return false
