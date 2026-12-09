class_name TrenchCinematic
extends Node
# v1.3 "feel like a movie" layer.
# - Post overlay: ONE full-screen multiply pass = per-time-of-day colour grade (warm golden
#   hour, cool night) x soft vignette x light film grain. No screen-texture read, so it is
#   cheap on Mali. On only on Ultra/High AND when Settings > Cinematic mode is on.
# - Letterbox bars + caption for the opening and mission intros; slow fades.
# - Opening shot: a 7 s crane move down 26th Street that settles behind the player.
#   Tap anywhere to skip.
# - Depth of field: NOT available — Godot's GL Compatibility renderer (the only one that
#   runs on the A17 target here) has no DOF. Phone moments dim the scene instead.

signal intro_finished

const POST_SHADER: = """
shader_type canvas_item;
render_mode blend_mul, unshaded;
uniform vec3 grade : source_color = vec3(1.0);
uniform float vignette = 0.28;
uniform float grain = 0.035;
uniform float time_s = 0.0;
uniform float strength = 1.0;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233)) + time_s * 3.1) * 43758.5453); }
void fragment(){
	vec2 d = UV - 0.5;
	float v = 1.0 - vignette * smoothstep(0.25, 0.85, length(d * vec2(1.25, 1.0)) * 1.25);
	float g = 1.0 - grain * h(floor(FRAGCOORD.xy * 0.5));
	COLOR = vec4(mix(vec3(1.0), grade * v * g, strength), 1.0);
}
"""

var main: Node = null
var layer_post: CanvasLayer
var layer_top: CanvasLayer
var post: ColorRect
var post_mat: ShaderMaterial
var bar_top: ColorRect
var bar_bot: ColorRect
var fade_rect: ColorRect
var caption: Label
var sub_caption: Label
var intro_cam: Camera3D
var playing_intro: = false
var tier_post: = true
var tier_grain: = true
var _intro_t: = 0.0
var _intro_from: Transform3D
var _intro_to: Transform3D
var _intro_mid: Transform3D
var _prev_cam: Camera3D = null
var _last_stage: = -1
var _bars: = 0.0
var _bars_target: = 0.0
var _bars_hold: = 0.0
var _fade: = 0.0
var _fade_target: = 0.0
var _fade_speed: = 1.0
var _t: = 0.0

func _ready() -> void:
	layer_post = CanvasLayer.new()
	layer_post.layer = 0
	add_child(layer_post)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: = Shader.new()
	sh.code = POST_SHADER
	post_mat = ShaderMaterial.new()
	post_mat.shader = sh
	post.material = post_mat
	layer_post.add_child(post)
	layer_top = CanvasLayer.new()
	layer_top.layer = 5
	add_child(layer_top)
	bar_top = _bar()
	bar_bot = _bar()
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_top.add_child(fade_rect)
	caption = _label(34, Color(0.96, 0.92, 0.8))
	sub_caption = _label(20, Color(0.8, 0.82, 0.88))
	intro_cam = Camera3D.new()
	intro_cam.fov = 58.0
	add_child(intro_cam)
	_refresh_post()

func _bar() -> ColorRect:
	var r: = ColorRect.new()
	r.color = Color(0, 0, 0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_top.add_child(r)
	return r

func _label(sz: int, col: Color) -> Label:
	var l: = Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.0
	layer_top.add_child(l)
	return l

static func enabled() -> bool:
	return bool(Game.settings.get("cinematic", true))

func apply_tier(st: Dictionary) -> void:
	tier_post = bool(st.get("post_fx", false))
	tier_grain = bool(st.get("grain", false))
	if main != null and main.player_node != null:
		main.player_node.sway_enabled = bool(st.get("sway", true))
	_refresh_post()

# Tier changes ease the post pass in/out (~1 s) instead of popping it on one frame.
var _post_strength: = -1.0
var _grain_now: = 0.0
func _refresh_post() -> void:
	if _post_strength < 0.0:   # first apply: snap
		_post_strength = 1.0 if (enabled() and tier_post) else 0.0
		_grain_now = 0.035 if tier_grain else 0.0
	_apply_post_strength()

func _apply_post_strength() -> void:
	post.visible = _post_strength > 0.001
	post_mat.set_shader_parameter("strength", _post_strength)
	post_mat.set_shader_parameter("grain", _grain_now)

func _ease_post(delta: float) -> void:
	var target: = 1.0 if (enabled() and tier_post) else 0.0
	var gt: = 0.035 if tier_grain else 0.0
	if is_equal_approx(_post_strength, target) and is_equal_approx(_grain_now, gt):
		return
	_post_strength = move_toward(_post_strength, target, delta)
	_grain_now = move_toward(_grain_now, gt, delta * 0.035)
	_apply_post_strength()

# Colour grade by game hour: warm at golden hour, neutral midday, cool/blue at night
# (the orange sodium street lamps then read warmer against it).
static func grade_for_hour(h: float) -> Color:
	var noon: = Color(1.0, 0.99, 0.97)
	var gold: = Color(1.0, 0.9, 0.76)
	var night: = Color(0.82, 0.88, 1.0)
	var elev: = sin((h - 6.0) / 12.0 * PI)
	var day: = clampf(elev * 1.4 + 0.1, 0.0, 1.0)
	var golden: = clampf(1.0 - absf(elev - 0.2) * 2.2, 0.0, 1.0) * clampf(elev * 6.0 + 0.3, 0.0, 1.0)
	return night.lerp(noon, day).lerp(gold, golden * 0.8)

func _process(delta: float) -> void:
	_ease_post(delta)
	_t += delta
	if post.visible:
		var h: = float(Game.date_parts()["hour"]) + float(Game.date_parts()["minute"]) / 60.0
		if main != null and main.get("_sky_controller") != null:
			h = main._sky_controller.time_of_day
		post_mat.set_shader_parameter("grade", grade_for_hour(h))
		post_mat.set_shader_parameter("time_s", fmod(_t, 100.0))
	# letterbox
	if _bars_hold > 0.0:
		_bars_hold -= delta
		if _bars_hold <= 0.0:
			_bars_target = 0.0
	_bars = move_toward(_bars, _bars_target, delta * 1.6)
	var vp: = get_viewport().get_visible_rect().size
	var bh: = vp.y * 0.11 * _smooth(_bars)
	bar_top.position = Vector2(0, 0)
	bar_top.size = Vector2(vp.x, bh)
	bar_bot.position = Vector2(0, vp.y - bh)
	bar_bot.size = Vector2(vp.x, bh)
	var ca: = clampf(_bars * 1.4 - 0.4, 0.0, 1.0)
	caption.modulate.a = ca
	sub_caption.modulate.a = ca
	caption.position = Vector2(vp.x * 0.5 - caption.size.x * 0.5, vp.y - bh - 96)
	sub_caption.position = Vector2(vp.x * 0.5 - sub_caption.size.x * 0.5, vp.y - bh - 52)
	# fade
	_fade = move_toward(_fade, _fade_target, delta * _fade_speed)
	fade_rect.color.a = _smooth(_fade)
	if playing_intro:
		_step_intro(delta)
	elif main != null:
		var st: = int(Game.active_char().get("mission_stage", 0))
		if _last_stage >= 0 and st != _last_stage and enabled():
			var info: = Missions.stage_info(st)
			mission_card("NEW OBJECTIVE", String(info.get("title", "")))
		_last_stage = st

static func _smooth(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)

func mission_card(title: String, sub: String, hold: float = 2.6) -> void:
	caption.text = title
	sub_caption.text = sub
	_bars_target = 1.0
	_bars_hold = hold

func fade_out_in(seconds: float = 0.8) -> void:
	_fade = 1.0
	_fade_target = 0.0
	_fade_speed = 1.0 / maxf(0.1, seconds)

func fade_to(alpha: float, seconds: float) -> void:
	_fade_target = alpha
	_fade_speed = 1.0 / maxf(0.1, seconds)

# ------------------------------------------------------------------- opening shot
func play_intro() -> void:
	if main == null or main.player_node == null:
		intro_finished.emit()
		return
	var p: Node3D = main.player_node
	var fwd: = -p.global_transform.basis.z
	var pos: = p.global_position
	var high: = pos - fwd * 40.0 + Vector3(0, 16, 0)
	_intro_from = Transform3D(Basis(), high).looking_at(pos + fwd * 30.0, Vector3.UP)
	var mid_p: = pos - fwd * 14.0 + Vector3(3, 5.5, 0)
	_intro_mid = Transform3D(Basis(), mid_p).looking_at(pos + Vector3(0, 1.4, 0), Vector3.UP)
	var cam: Camera3D = main.active_camera() if main.has_method("active_camera") else null
	_prev_cam = cam
	_intro_to = cam.global_transform if cam != null else _intro_mid
	intro_cam.global_transform = _intro_from
	intro_cam.current = true
	_intro_t = 0.0
	playing_intro = true
	caption.text = "June 1, 2015 · Little Village, Chicago"
	var who: = String(Game.active_char().get("name", "Marcus"))
	sub_caption.text = "%s. $500 in your pocket. One summer to make it count." % who
	_bars = 1.0
	_bars_target = 1.0
	_bars_hold = 0.0
	_fade = 1.0
	_fade_target = 0.0
	_fade_speed = 0.7

const INTRO_LEN: = 7.0
func _step_intro(delta: float) -> void:
	_intro_t += delta
	var k: = clampf(_intro_t / INTRO_LEN, 0.0, 1.0)
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_intro_to = _prev_cam.global_transform
	var a: Transform3D
	if k < 0.6:
		a = _intro_from.interpolate_with(_intro_mid, _smooth(k / 0.6))
	else:
		a = _intro_mid.interpolate_with(_intro_to, _smooth((k - 0.6) / 0.4))
	intro_cam.global_transform = a
	if k >= 0.82:
		_bars_target = 0.0
	if k >= 1.0:
		end_intro()

func end_intro() -> void:
	if not playing_intro:
		return
	playing_intro = false
	intro_cam.current = false
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	_bars_target = 0.0
	_fade_target = 0.0
	intro_finished.emit()

func _unhandled_input(event: InputEvent) -> void:
	if playing_intro and _intro_t > 0.8 and (event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed):
		end_intro()
		get_viewport().set_input_as_handled()
