class_name GtaSkyController
extends Node

# v1.3.0 darkness fix: the night floor was too low to read by — the
# game follows the device clock, so evening play IS night play, and
# 0.5 ambient + 0.15 sun + 0.35 moon crushed streets and faces to
# black. Night ambient 0.85, sun floor 0.4, moon 0.55, and a lighter
# night ambient color keep the scene readable at 22:00 and 02:00
# without washing out the cinema grade (ACES + contrast stay).
const AMBIENT_ENERGY_NIGHT := 0.85
const AMBIENT_ENERGY_DAY := 0.9
## 24-hour time-of-day lighting and golden-hour sky controller (v1.1).
## Adapted from the upgrade bundle's gta_sky_controller.gd with two fixes
## the bundle got wrong, found while wiring it to the game's clock:
##  1. The bundle's sun-angle formula put the sun OVERHEAD at 06:00 and
##     on the HORIZON at noon (elevation = -sin(angle) with
##     angle = (t-6)*15-90). Corrected here: elevation is 0 at 06:00/18:00
##     and 1 at noon, so the sun rises in the east, peaks at noon, and
##     sets in the west.
##  2. The bundle switched ambient to AMBIENT_SOURCE_SKY and dimmed it
##     hard at dusk, which would have broken the game's established dusk
##     look. This version keeps the scene's COLOR ambient and lerps its
##     color/energy instead, and biases everything toward golden hour:
##     warm sun and orange horizon through the play day, deep dusk after
##     18:00, dark blue night with the lamps on.
## The game's clock (Game.date_parts) drives time_of_day from main.gd.

@export var environment_node: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var moon_light: DirectionalLight3D = null
var weather_darkness := 0.0  # 0 = clear sky, 0.5 = heavy rain clouds

@export_range(0.0, 24.0, 0.05) var time_of_day: float = 8.0:
	set(value):
		time_of_day = fposmod(value, 24.0)
		update_lighting()

@export var auto_advance: bool = false
@export var hours_per_real_minute: float = 0.5

func _ready() -> void:
	update_lighting()

func _process(delta: float) -> void:
	if auto_advance:
		time_of_day += (hours_per_real_minute / 60.0) * delta

func set_weather_darkness(d: float) -> void:
	# Clouds darken the sky: sun + ambient drop, fog thickens.
	weather_darkness = clampf(d, 0.0, 0.6)
	update_lighting()

## v1.3.0 brightness setting: read live from Game.settings so the
## pause-menu slider can drive it without a restart. Defaults to 1.0
## when the autoload is absent (e.g. a bare probe scene) or the key
## is missing (a pre-v1.3.0 settings file). Clamped to the 0.7–1.5
## range Game.set_brightness() enforces.
func _brightness() -> float:
	if get_tree() == null:
		return 1.0
	var game := get_tree().root.get_node_or_null("Game")
	if game == null:
		return 1.0
	return clampf(float(game.settings.get("brightness", 1.0)), 0.7, 1.5)

func update_lighting() -> void:
	if sun_light == null:
		return

	# Corrected elevation: 0 at 06:00 and 18:00, 1 at noon, <0 at night.
	var elev := sin((time_of_day - 6.0) / 12.0 * PI)
	# Sun pitch: -5 deg at the horizon, -80 deg overhead. Yaw keeps the
	# sun in the south-west in the afternoon (the v1.0 dusk direction).
	var pitch := deg_to_rad(-5.0 - clampf(elev, 0.0, 1.0) * 75.0)
	var yaw := deg_to_rad(-35.0 if time_of_day < 12.0 else 35.0)
	sun_light.rotation = Vector3(pitch, yaw, 0.0)

	var day_factor := clampf(elev * 1.4 + 0.1, 0.0, 1.0)
	# Golden hour is wide on purpose: warm light from 08:00 to 18:00.
	var golden_factor := clampf(1.0 - absf(elev - 0.25) * 1.6, 0.0, 1.0)
	if elev < -0.05:
		golden_factor = 0.0

	var night_col := Color(0.22, 0.32, 0.65)
	var golden_col := Color(1.0, 0.68, 0.38)
	var day_col := Color(1.0, 0.96, 0.90)

	var sun_col := night_col.lerp(day_col, day_factor).lerp(golden_col, golden_factor * 0.65)
	sun_light.light_color = sun_col
	# Weather dims the sun (clouds) but never kills the night floor.
	# v1.3.0: night floor 0.15 -> 0.4 — the old floor left the sun a
	# rumor at night; the moon + ambient carry the read now.
	sun_light.light_energy = lerpf(0.4, 2.0, day_factor) * (1.0 - weather_darkness * 0.7)
	sun_light.visible = sun_light.light_energy > 0.02

	# Moon: opposite the sun — faint blue light while the sun is down.
	# v1.3.0: 0.35 -> 0.55, so moonlit streets keep a shape.
	if moon_light != null:
		var night_factor := 1.0 - day_factor
		moon_light.visible = night_factor > 0.5
		moon_light.light_energy = 0.55 * night_factor
		moon_light.rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(140.0), 0.0)

	if environment_node and environment_node.environment:
		var env := environment_node.environment
		# Keep the scene's COLOR ambient (the dusk look) and drive it.
		# Clouds dim it a little; night stays dark blue.
		# v1.3.0: night ambient color lightened (0.35,0.42,0.60) ->
		# (0.50,0.56,0.72) — the old blue was near-black on faces —
		# and the brightness setting multiplies the energy live.
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.55, 0.45, 0.42).lerp(Color(0.50, 0.56, 0.72), 1.0 - day_factor).darkened(weather_darkness * 0.5)
		env.ambient_light_energy = lerpf(AMBIENT_ENERGY_NIGHT, AMBIENT_ENERGY_DAY, day_factor) * (1.0 - weather_darkness * 0.4) * _brightness()
		if env.fog_enabled:
			# v1.3.0: night fog color lifted (0.12,0.14,0.24) ->
			# (0.30,0.34,0.46) so distance fog reads as haze at night
			# instead of a black wall swallowing the street.
			env.fog_light_color = sun_col.lerp(Color(0.30, 0.34, 0.46), 1.0 - day_factor)
			env.fog_density = 0.004 + weather_darkness * 0.004
		# Sky colors: warm orange horizon all day, deep blue at night.
		# v1.3.0: night sky lifted a touch so the sky itself is not
		# pitch black above the lamps (top 0.03->0.05, horizon
		# 0.10->0.16) — the night still reads as night.
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
			var day_top := Color(0.25, 0.45, 0.75)
			var dusk_top := Color(0.10, 0.09, 0.25)
			var night_top := Color(0.05, 0.06, 0.14)
			var day_hor := Color(0.95, 0.75, 0.55)
			var dusk_hor := Color(0.85, 0.45, 0.22)
			var night_hor := Color(0.16, 0.18, 0.30)
			var top := night_top.lerp(dusk_top, clampf(golden_factor + day_factor * 0.4, 0.0, 1.0)).lerp(day_top, clampf(day_factor - golden_factor * 0.5, 0.0, 1.0))
			var hor := night_hor.lerp(dusk_hor, clampf(golden_factor + day_factor * 0.4, 0.0, 1.0)).lerp(day_hor, clampf(day_factor - golden_factor * 0.5, 0.0, 1.0))
			sky_mat.sky_top_color = top
			sky_mat.sky_horizon_color = hor
			sky_mat.ground_horizon_color = hor.darkened(0.45)
