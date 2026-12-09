extends Node
class_name GtaGraphicsController

@export var environment_node: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var high_quality_preset: bool = true:
	set(value):
		high_quality_preset = value
		apply_preset()

func _ready() -> void:
	apply_preset()

## v1.3.0 brightness setting: same live read as the sky controller —
## Game.settings["brightness"], 0.7–1.5, default 1.0. The pause-menu
## slider calls apply_preset() after Game.set_brightness(); every
## apply_preset() re-reads, so no restart is needed.
func _brightness() -> float:
	if get_tree() == null:
		return 1.0
	var game := get_tree().root.get_node_or_null("Game")
	if game == null:
		return 1.0
	return clampf(float(game.settings.get("brightness", 1.0)), 0.7, 1.5)

func apply_preset() -> void:
	if environment_node == null or environment_node.environment == null:
		return

	var env := environment_node.environment

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	# v1.3.0 darkness fix: exposure 1.05 -> 1.15, times the brightness
	# setting. v1.4.0 cinema push: the contrast/saturation grade is
	# real now (adjustments on, contrast 1.06, saturation 1.12).
	env.tonemap_exposure = 1.15 * _brightness()
	env.tonemap_white = 6.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12

	# v1.4.0 cinema push: stronger filmic bloom (0.15 -> 0.18) and
	# deeper fog (0.0018 -> 0.0022, aerial perspective 0.4 -> 0.55),
	# still GL Compatibility — no Lumen, no SSR, no volumetric fog,
	# no depth of field here.
	env.glow_enabled = true
	env.glow_intensity = 0.38
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 1.15

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 0.0022
	env.fog_aerial_perspective = 0.55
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
