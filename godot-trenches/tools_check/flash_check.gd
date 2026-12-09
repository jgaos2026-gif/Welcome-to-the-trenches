extends SceneTree
# v1.2 flash regression check: renders frames while game time advances and the
# real-time sync runs (it is ~1 AM on the build machine clock), records mean luminance
# per frame and fails if any frame-to-frame jump is large.
var main
var f := 0
var start := -1
var lums: Array = []
const FRAMES := 150
func _initialize():
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func _lum() -> float:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.resize(64, 36, Image.INTERPOLATE_BILINEAR)
	var s := 0.0
	for y in 36:
		for x in 64:
			var c := img.get_pixel(x, y)
			s += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	return s / (64.0 * 36.0)
func _process(_d):
	f += 1
	if f == 3:
		var g = root.get_node("Game")
		g.settings["camera"] = "third"
		# v1.3: FLASH_MODE=fixed (default) -> intro off, governor fixed at the phone default
		# (Balanced). FLASH_MODE=auto -> intro on (measured after it ends), governor auto.
		if OS.get_environment("FLASH_MODE") != "auto":
			g.settings["cinematic"] = false
		main.hud_node._on_new_game()
	if not main._world_ready or f < 30:
		return false
	if main.cinematic != null and main.cinematic.playing_intro:
		return false
	if start < 0 and main.governor != null and OS.get_environment("FLASH_MODE") != "auto":
		main.governor.set_manual("balanced")
	if start < 0:
		start = f
		var hud = main.hud_node
		hud.visible = false
		main.player_node.global_position = Vector3(-50, 0, 0)
	var i := f - start
	if i < 3:
		return false   # settle: the frame rendered before this check's own setup (HUD on, camera elsewhere) is not gameplay
	# 1 game minute every 4 frames -> 60 game minutes over the run (08:xx -> 09:xx)
	if i % 3 == 0:
		root.get_node("Game").advance_time(1.0)
		main._on_minute_tick()
	if i % 10 == 0:
		main._sync_real_time()
	lums.append(_lum())
	if i >= FRAMES:
		var maxd := 0.0
		for k in range(1, lums.size()):
			maxd = maxf(maxd, absf(lums[k] - lums[k - 1]))
		var mn: float = lums.min()
		var mx: float = lums.max()
		print("FLASHCHECK frames=%d game_time=%s lum_min=%.4f lum_max=%.4f max_frame_delta=%.4f %s" % [lums.size(), root.get_node("Game").date_string(), mn, mx, maxd, ("PASS" if maxd < 0.03 and (mx - mn) < 0.12 else "FAIL")])
		if main.governor != null: print("GOV_CHANGES ", main.governor.changes, " start_frame=", start)
		var fa := FileAccess.open("/tmp/flash_lums.txt", FileAccess.WRITE)
		for v in lums: fa.store_line(str(v))
		quit(0)
	return false
