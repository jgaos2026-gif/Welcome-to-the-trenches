extends SceneTree
var main
var frame := 0
var t0 := 0
func _initialize():
	t0 = Time.get_ticks_msec()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	print("CHECK ready_ms=", Time.get_ticks_msec() - t0)
func _process(_d):
	frame += 1
	if frame == 1:
		print("CHECK frame1 start_panel_visible=", main.hud_node.start_panel.visible, " world_ready=", main._world_ready, " menu_open=", main.menu_open, " t_ms=", Time.get_ticks_msec()-t0)
		print("CHECK continue_btn_visible=", main.hud_node._cont_btn.visible, " save_exists=", root.get_node("Game").save_exists)
		var vb = main.hud_node._panel_vbox(main.hud_node.start_panel)
		print("CHECK child1_is_label_visible=", vb.get_child(1).visible)
		_go()
	if frame > 400:
		quit(0)
	return false
func _go():
	var t1 = Time.get_ticks_msec()
	main.hud_node._on_new_game()
	while not main._world_ready:
		await process_frame
	print("CHECK boot_world_ms=", Time.get_ticks_msec() - t1)
	await process_frame
	print("CHECK after_new_game menu_open=", main.menu_open, " start_panel_visible=", main.hud_node.start_panel.visible, " cash_marcus_renee=", root.get_node("Game").get("characters"))
	for i in 120:
		await process_frame
	print("CHECK ran_120_frames player_pos=", main.player_node.global_position)
	quit(0)
