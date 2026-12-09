class_name TrenchesWeather
extends RefCounted
## Weather (v1.1): clear / cloudy / rain / clearing, on top of the
## day/night sky. Cheap on mobile: rain is simple particles + a visual
## only (no audio dependency), clouds are sky darkening, NO volumetric
## anything. Rain makes the wet asphalt glossier and slightly reduces
## driving grip (0.85) — small, noticeable, not punishing.
## State lives in Game.world ("weather" / "weather_timer"); this class
## is the presenter: it applies the state to the sky, the rain particles
## and the road materials, and it advances the state on its own timer.

const STATES := ["clear", "cloudy", "rain", "clearing", "fog", "heatwave", "snow"]

var current := "clear"
var rain_particles: GPUParticles3D = null
var sky_controller: Node = null

func attach(sky: Node, particles: GPUParticles3D) -> void:
	sky_controller = sky
	rain_particles = particles
	apply()

func apply() -> void:
	# Rain (and snow, same particles, slower) is visible only while it
	# is raining/snowing; everything else is the sky controller's
	# darkness factor + the road's wet gloss. Fog darkens the sky too.
	if rain_particles != null:
		rain_particles.emitting = current == "rain" or current == "snow"
		if current == "snow":
			var pm := rain_particles.process_material as ParticleProcessMaterial
			pm.initial_velocity_min = 2.0
			pm.initial_velocity_max = 4.0
	if sky_controller != null and sky_controller.has_method("set_weather_darkness"):
		var d := Game.weather_darkness()
		if current == "fog":
			d = maxf(d, 0.35)
		sky_controller.set_weather_darkness(d)
	Textures.set_rain_wetness(1.0 if current == "rain" else 0.0)

func set_state(w: String) -> void:
	if w in STATES:
		current = w
		apply()

func roll() -> void:
	# Called from main on the game clock; Game owns the roll math.
	Game.roll_weather()
	current = String(Game.world.get("weather", "clear"))
	apply()

func grip_factor() -> float:
	return Game.weather_grip()

func label() -> String:
	return current.capitalize()
