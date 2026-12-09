class_name CinemaCutscene
extends Node
## Intro movie slot (v1.4.0, demoted from the full cutscene plan):
## ONE pre-rendered clip at New Game, skippable, TITAN-ledger-verified.
## An unverified clip never plays. Live AI rendering inside the game is
## not possible on the A17 — this is a pre-rendered clip, played back;
## the playable world gets its movie look from art + light + behavior,
## not from video. The clip is Ogg Theora (.ogv): Godot 4.3's
## VideoStreamPlayer cannot play mp4, so the generated mp4 was
## transcoded with ffmpeg (960x540, Theora q6 / Vorbis q3).
##
## Governance: the manifest (res://data/cutscenes.json) carries each
## clip's prompt, generator, date, sha256, and a verified flag. A clip
## plays only when the manifest entry is verified AND the file's sha256
## matches AND Game registered CUTSCENE_VERIFIED for it in the ledger
## at new_game. A tampered file, a missing file, or an unverified entry
## refuses to play — the game just continues to the normal flow.

signal finished(skipped: bool)

const MANIFEST_PATH := "res://data/cutscenes.json"

var _clip_id := ""
var _layer: CanvasLayer = null
var _player: VideoStreamPlayer = null
var _grace := 0.0
var _done := false

## Load and parse the manifest. Returns {} when the file is missing or
## not valid JSON — callers treat that as "no verified clips".
static func load_manifest() -> Dictionary:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return {}
	var text := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}

## sha256 of a file's bytes (HashingContext — String.sha256_text only
## hashes text, and a video is binary).
static func sha256_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	while not f.eof_reached():
		var chunk := f.get_buffer(65536)
		if chunk.is_empty():
			break
		ctx.update(chunk)
	f.close()
	return ctx.finish().hex_encode()

## Verify one manifest clip entry. Returns {"ok": bool, "reason": String}.
## A clip is playable only when: it has a file + sha256 + verified flag,
## the file exists, and the file's hash matches the manifest.
static func verify_entry(entry: Dictionary) -> Dictionary:
	var clip_id := String(entry.get("id", ""))
	if clip_id == "":
		return {"ok": false, "reason": "manifest entry without id"}
	if not bool(entry.get("verified", false)):
		return {"ok": false, "reason": "clip %s not marked verified" % clip_id}
	var file := String(entry.get("file", ""))
	var want := String(entry.get("sha256", ""))
	if file == "" or want == "":
		return {"ok": false, "reason": "clip %s missing file or hash" % clip_id}
	if not FileAccess.file_exists(file):
		return {"ok": false, "reason": "clip file missing: " + file}
	var got := sha256_file(file)
	if got != want:
		return {"ok": false, "reason": "clip %s hash mismatch (tampered or re-encoded)" % clip_id}
	return {"ok": true, "reason": ""}

## All manifest clips that verify right now (used by Game.new_game to
## write CUTSCENE_VERIFIED ledger entries). Returns the entry dicts.
static func verified_entries() -> Array:
	var manifest := load_manifest()
	var clips: Dictionary = manifest.get("clips", {})
	var out: Array = []
	for clip_id in clips:
		var entry: Dictionary = clips[clip_id]
		if bool(verify_entry(entry).get("ok", false)):
			out.append(entry)
	return out

## Build the player UI for a clip without starting playback (headless
## tests use this: construction + wiring, no decode). Returns the
## CanvasLayer, or null when the clip does not verify.
func build(clip_id: String, parent: Node) -> CanvasLayer:
	var manifest := load_manifest()
	var clips: Dictionary = manifest.get("clips", {})
	if not clips.has(clip_id):
		return null
	var entry: Dictionary = clips[clip_id]
	if not bool(verify_entry(entry).get("ok", false)):
		return null
	_clip_id = clip_id
	_layer = CanvasLayer.new()
	_layer.layer = 100
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(_layer)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(bg)
	var poster_path := String(entry.get("poster", ""))
	if poster_path != "" and ResourceLoader.exists(poster_path):
		var poster := TextureRect.new()
		poster.texture = load(poster_path) as Texture2D
		poster.set_anchors_preset(Control.PRESET_FULL_RECT)
		poster.stretch_mode = TextureRect.STRETCH_SCALE
		poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_layer.add_child(poster)
	_player = VideoStreamPlayer.new()
	_player.stream = load(String(entry.get("file", ""))) as VideoStream
	# Godot 4.3's VideoStreamPlayer has NO expand_mode — it stretches
	# to its rect. Letterbox by hand: a centered 16:9 rect over the
	# black background, so a tall phone shows bars, not a stretch.
	_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := parent.get_viewport().get_visible_rect().size
	if vp.x > 0.0 and vp.y > 0.0:
		var vtop := (vp.y - vp.x * 9.0 / 16.0) * 0.5
		_player.offset_left = 0.0
		_player.offset_right = 0.0
		_player.offset_top = vtop
		_player.offset_bottom = -vtop
	_player.finished.connect(_on_video_finished)
	_layer.add_child(_player)
	var skip := Button.new()
	skip.text = "SKIP ▸"
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position = Vector2(-140, -64)
	skip.size = Vector2(120, 48)
	skip.pressed.connect(_on_skip_pressed)
	_layer.add_child(skip)
	return _layer

## Play a verified clip. Returns false (and plays nothing) when the
## clip does not verify — the caller continues the normal flow.
## While the clip plays the game tree is paused (the player node runs
## on PROCESS_MODE_ALWAYS so input + video keep working).
func play_clip(clip_id: String, parent: Node) -> bool:
	if build(clip_id, parent) == null:
		return false
	_grace = 0.5
	_done = false
	get_tree().paused = true
	_player.play()
	return true

func _process(delta: float) -> void:
	if _grace > 0.0:
		_grace -= delta

func _unhandled_input(event: InputEvent) -> void:
	if _done or _grace > 0.0 or _player == null:
		return
	var skip := false
	if event is InputEventKey and event.pressed and not event.echo:
		skip = true
	elif event is InputEventJoypadButton and event.pressed:
		skip = true
	elif event is InputEventScreenTouch and event.pressed:
		skip = true
	elif event is InputEventMouseButton and event.pressed:
		skip = true
	if skip:
		_finish(true)

func _on_skip_pressed() -> void:
	_finish(true)

func _on_video_finished() -> void:
	_finish(false)

func _finish(skipped: bool) -> void:
	if _done:
		return
	_done = true
	if _player != null:
		_player.stop()
	if get_tree() != null:
		get_tree().paused = false
	finished.emit(skipped)
	if _layer != null:
		_layer.queue_free()
		_layer = null
