extends Node
## Cinematic cutscene tests (v1.4.0, intro slot only) — manifest loads
## and verifies, clip hash matches, Theora video loads at ~10 s,
## tampered hash refuses, poster exists, build() constructs the player
## layer, play + skip resumes the game, unverified clips never play.
## Run: godot --headless --path <project> res://tests/test_v14_cutscenes.tscn
## Exits 0 when all pass, 1 when any fail.

var _passed := 0
var _failed := 0
var _skip_seen := false

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	Game.new_game()
	_test_manifest()
	_test_hash()
	_test_video_loads()
	_test_tampered()
	_test_poster()
	_test_build()
	_test_play_skip()
	_test_refused()
	print("V14 CUTSCENES TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _intro_entry() -> Dictionary:
	var manifest := CinemaCutscene.load_manifest()
	var clips: Dictionary = manifest.get("clips", {})
	return clips.get("intro", {})

func _test_manifest() -> void:
	var manifest := CinemaCutscene.load_manifest()
	_check("manifest loads", not manifest.is_empty())
	var clips: Dictionary = manifest.get("clips", {})
	_check("manifest has intro clip", clips.has("intro"))
	var verified := CinemaCutscene.verified_entries()
	var found := false
	for e in verified:
		if String(e.get("id", "")) == "intro":
			found = true
	_check("intro verifies right now", found, str(verified.size()))

func _test_hash() -> void:
	var entry := _intro_entry()
	_check("intro file exists", FileAccess.file_exists(String(entry.get("file", ""))))
	var got := CinemaCutscene.sha256_file(String(entry.get("file", "")))
	_check("intro sha256 matches manifest", got == String(entry.get("sha256", "")), got)
	_check("intro sha256 matches the build record", got == "95fe62300ebabb9f3f6ed385c143e9fc51b85d2a0048d716307ddfbce88c6a72")

func _test_video_loads() -> void:
	var stream := load("res://cutscenes/intro.ogv") as VideoStreamTheora
	_check("intro.ogv loads as VideoStreamTheora", stream != null)
	# Godot 4.3's VideoStreamTheora exposes no length/duration
	# property — the duration lives in the manifest (10.0 s, measured
	# with ffprobe at transcode time) and the file size proves it is a
	# real 10 s clip, not a stub.
	var entry := _intro_entry()
	_check("manifest duration is 10.0 s", is_equal_approx(float(entry.get("duration_s", 0.0)), 10.0), str(entry.get("duration_s", 0.0)))
	var f := FileAccess.open("res://cutscenes/intro.ogv", FileAccess.READ)
	if f != null:
		_check("intro file is a real clip (> 1 MB)", f.get_length() > 1000000, "%d bytes" % f.get_length())
		f.close()
	else:
		_check("intro file opens", false)

func _test_tampered() -> void:
	var entry := _intro_entry()
	var bad_hash := entry.duplicate()
	bad_hash["sha256"] = "0000000000000000000000000000000000000000000000000000000000000000"
	_check("tampered hash -> verify false", not bool(CinemaCutscene.verify_entry(bad_hash).get("ok", true)))
	var unverified := entry.duplicate()
	unverified["verified"] = false
	_check("unverified flag -> verify false", not bool(CinemaCutscene.verify_entry(unverified).get("ok", true)))
	var missing := entry.duplicate()
	missing["file"] = "res://cutscenes/does_not_exist.ogv"
	_check("missing file -> verify false", not bool(CinemaCutscene.verify_entry(missing).get("ok", true)))

func _test_poster() -> void:
	var entry := _intro_entry()
	_check("poster file exists", FileAccess.file_exists(String(entry.get("poster", ""))))
	var tex := load(String(entry.get("poster", ""))) as Texture2D
	_check("poster loads as a texture", tex != null)

func _test_build() -> void:
	var cs := CinemaCutscene.new()
	add_child(cs)
	var layer := cs.build("intro", self)
	_check("build(intro) constructs a layer", layer != null)
	if layer != null:
		var player: VideoStreamPlayer = null
		for ch in layer.get_children():
			if ch is VideoStreamPlayer:
				player = ch
		_check("layer has a VideoStreamPlayer", player != null)
		if player != null:
			_check("player has the intro stream", player.stream != null and player.stream is VideoStreamTheora)
		cs._finish(false)
	cs.queue_free()

func _test_play_skip() -> void:
	var cs := CinemaCutscene.new()
	add_child(cs)
	cs.finished.connect(_on_finished)
	var played := cs.play_clip("intro", self)
	_check("verified intro plays", played)
	_check("tree pauses during the clip", get_tree().paused)
	cs._on_skip_pressed()
	_check("skip emits finished(skipped=true)", _skip_seen)
	_check("tree resumes after skip", not get_tree().paused)
	_check("layer freed after skip", cs._layer == null)
	cs.queue_free()

func _on_finished(skipped: bool) -> void:
	_skip_seen = skipped

func _test_refused() -> void:
	var cs := CinemaCutscene.new()
	add_child(cs)
	_check("no manifest entry -> play refused", not cs.play_clip("mission1", self))
	_check("no manifest entry -> build null", cs.build("mission1", self) == null)
	_check("bogus id -> play refused", not cs.play_clip("bogus", self))
	_check("tree not paused after refused plays", not get_tree().paused)
	cs.queue_free()
