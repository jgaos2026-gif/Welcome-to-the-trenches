class_name GtaSkyController
extends Node

# v1.2: the ONE authority for sun, moon, sky, ambient, fog and post settings.
# Driven only by the GAME clock (Game.date_parts) through set_game_time().
# Nothing else in the game may write the Sun, the Moon or the WorldEnvironment.
# Changes are eased over a couple of seconds so there are never hard pops.
# (v1.1.2 bug: main._sync_real_time wrote the REAL device clock here every second
# while the minute tick wrote the game clock -> day/night flipping on the phone.)

@export var environment_node: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var moon_light: DirectionalLight3D = null

const EASE_RATE: = 1.6          # 1/s, exponential ease toward the target time
const DARK_EASE_RATE: = 0.8     # 1/s, weather darkness ease

var weather_darkness: = 0.0     # eased value actually shown
var target_weather_darkness: = 0.0
var target_time: = 8.0
var writes: = 0                 # how many times lighting was written (tests)
var _easing: = false

@export_range(0.0, 24.0, 0.05) var time_of_day: float = 8.0:
	set(value):
		time_of_day = fposmod(value, 24.0)
		if not _easing:
			target_time = time_of_day
		update_lighting()

@export var auto_advance: bool = false
@export var hours_per_real_minute: float = 0.5

func _ready() -> void :
	apply_static_settings()
	update_lighting()

# Settings that never change at runtime. GL Compatibility on Mali does not support
# SSAO/SSR/SDFGI/volumetric fog, and glow is a full-screen multi-pass blur that
# pumps brightness on emissive signs -> all off. One stable shadow setup.
func apply_static_settings() -> void :
	var is_mobile: = OS.has_feature("mobile") or OS.has_feature("android")
	if is_mobile:
		Engine.max_fps = 60
	if environment_node != null and environment_node.environment != null:
		var env: = environment_node.environment
		env.glow_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.ssr_enabled = false
		env.sdfgi_enabled = false
		env.volumetric_fog_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.0
		env.tonemap_white = 6.0
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = 0.0035
		env.fog_sky_affect = 0.25
		env.fog_aerial_perspective = 0.0
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.02
		env.adjustment_saturation = 1.05
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if is_mobile else Environment.REFLECTION_SOURCE_BG
	if sun_light != null:
		sun_light.visible = true
		sun_light.shadow_enabled = true
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun_light.directional_shadow_split_1 = 0.25
		sun_light.directional_shadow_blend_splits = false
		sun_light.directional_shadow_max_distance = 55.0
		sun_light.directional_shadow_fade_start = 0.8
		sun_light.directional_shadow_pancake_size = 20.0
		sun_light.shadow_bias = 0.04
		sun_light.shadow_normal_bias = 1.4
		sun_light.shadow_blur = 1.0
	if moon_light != null:
		moon_light.shadow_enabled = false

func set_game_time(hours: float, instant: bool = false) -> void :
	target_time = fposmod(hours, 24.0)
	if instant:
		time_of_day = target_time

func set_weather_darkness(d: float, instant: bool = false) -> void :
	target_weather_darkness = clampf(d, 0.0, 0.6)
	if instant:
		weather_darkness = target_weather_darkness
		update_lighting()

static func wrap_delta(from_h: float, to_h: float) -> float:
	var d: = fposmod(to_h - from_h + 12.0, 24.0) - 12.0
	return d

func _process(delta: float) -> void :
	if auto_advance:
		target_time = fposmod(target_time + (hours_per_real_minute / 60.0) * delta, 24.0)
	var changed: = false
	var dt: = wrap_delta(time_of_day, target_time)
	if absf(dt) > 0.0005:
		var step: = dt * (1.0 - exp(-EASE_RATE * delta))
		# cap at 3 game-hours per real second so a sleep skip is a quick fade, never a pop
		var cap: = 3.0 * delta
		step = clampf(step, -cap, cap)
		if absf(dt - step) < 0.0005:
			step = dt
		_easing = true
		time_of_day = time_of_day + step
		_easing = false
		changed = false  # setter already updated lighting
	var dd: = target_weather_darkness - weather_darkness
	if absf(dd) > 0.001:
		weather_darkness += dd * (1.0 - exp(-DARK_EASE_RATE * delta))
		changed = true
	if changed:
		update_lighting()

func day_factor_at(h: float) -> float:
	var elev: = sin((h - 6.0) / 12.0 * PI)
	return clampf(elev * 1.4 + 0.1, 0.0, 1.0)

func update_lighting() -> void :
	if sun_light == null:
		return
	writes += 1
	var elev: = sin((time_of_day - 6.0) / 12.0 * PI)
	var pitch: = deg_to_rad(-12.0 - clampf(elev, 0.0, 1.0) * 50.0)
	# continuous yaw (east in the morning -> west in the evening), no 12:00 jump
	var yaw: = deg_to_rad(lerpf(-60.0, 60.0, clampf((time_of_day - 5.0) / 14.0, 0.0, 1.0)))
	sun_light.rotation = Vector3(pitch, yaw, 0.0)

	var day_factor: = clampf(elev * 1.4 + 0.1, 0.0, 1.0)
	var golden_factor: = clampf(1.0 - absf(elev - 0.2) * 2.2, 0.0, 1.0) * clampf(elev * 6.0 + 0.3, 0.0, 1.0)

	var night_col: = Color(0.45, 0.55, 0.85)
	var golden_col: = Color(1.0, 0.74, 0.48)
	var day_col: = Color(1.0, 0.96, 0.9)
	var sun_col: = night_col.lerp(day_col, day_factor).lerp(golden_col, golden_factor * 0.55)
	sun_light.light_color = sun_col
	# sun never toggles visibility; at night it fades to a dim moon-like key light
	sun_light.light_energy = lerpf(0.08, 1.7, day_factor) * (1.0 - weather_darkness * 0.6)
	sun_light.shadow_opacity = lerpf(0.35, 0.85, day_factor)

	if moon_light != null:
		var night_factor: = 1.0 - day_factor
		moon_light.light_energy = 0.25 * night_factor * night_factor
		moon_light.visible = moon_light.light_energy > 0.005
		moon_light.rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(140.0), 0.0)

	if environment_node and environment_node.environment:
		var env: = environment_node.environment
		# ambient is the fill light for faces the sun does not hit: keep it generous so
		# shadow-side walls show their texture instead of going black.
		var amb_day: = Color(0.62, 0.66, 0.74)
		var amb_night: = Color(0.30, 0.34, 0.50)
		env.ambient_light_color = amb_night.lerp(amb_day, day_factor).lerp(Color(0.75, 0.6, 0.5), golden_factor * 0.3).darkened(weather_darkness * 0.35)
		env.ambient_light_energy = lerpf(0.55, 1.0, day_factor) * (1.0 - weather_darkness * 0.3)
		env.fog_light_color = Color(0.72, 0.74, 0.8).lerp(golden_col, golden_factor * 0.5).lerp(Color(0.1, 0.12, 0.2), 1.0 - day_factor)
		env.fog_density = 0.0035 + weather_darkness * 0.006
		env.adjustment_brightness = lerpf(1.08, 1.0, day_factor)

		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat: = env.sky.sky_material as ProceduralSkyMaterial
			var day_top: = Color(0.22, 0.42, 0.72)
			var dusk_top: = Color(0.16, 0.16, 0.36)
			var night_top: = Color(0.02, 0.03, 0.08)
			var day_hor: = Color(0.72, 0.78, 0.85)
			var dusk_hor: = Color(0.9, 0.55, 0.3)
			var night_hor: = Color(0.08, 0.1, 0.18)
			var top: = night_top.lerp(day_top, day_factor).lerp(dusk_top, golden_factor * 0.5)
			var hor: = night_hor.lerp(day_hor, day_factor).lerp(dusk_hor, golden_factor * 0.6)
			var grey: = weather_darkness
			sky_mat.sky_top_color = top.lerp(Color(0.4, 0.42, 0.45) * day_factor, grey * 0.8)
			sky_mat.sky_horizon_color = hor.lerp(Color(0.55, 0.56, 0.58) * day_factor, grey * 0.8)
			sky_mat.ground_horizon_color = hor.darkened(0.4)
			sky_mat.ground_bottom_color = Color(0.12, 0.11, 0.12) * (0.3 + day_factor * 0.7)
			sky_mat.sun_angle_max = 20.0
