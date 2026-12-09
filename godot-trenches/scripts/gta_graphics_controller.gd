extends Node
class_name GtaGraphicsController

@export var environment_node: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var high_quality_preset: bool = true:
	set(value):
		high_quality_preset = value
		apply_preset()

func _ready() -> void :
	apply_preset()

func apply_preset() -> void :
	if environment_node == null or environment_node.environment == null:
		return

	var env: = environment_node.environment

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.5

	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.15

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 0.0018
	env.fog_aerial_perspective = 0.35
	env.fog_light_color = Color(0.95, 0.78, 0.62)

	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6

	env.ssr_enabled = high_quality_preset
	env.ssr_max_steps = 48 if high_quality_preset else 24
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0

	env.volumetric_fog_enabled = high_quality_preset
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_anisotropy = 0.65

	if sun_light:
		sun_light.shadow_enabled = true
		sun_light.light_color = Color(1.0, 0.86, 0.68)
		sun_light.light_energy = 2.4
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.shadow_bias = 0.04
		sun_light.shadow_normal_bias = 0.35
