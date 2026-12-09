extends Node
class_name GtaMobileGraphicsAdapter

@export var environment_node: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var mobile_cap_fps: int = 60

func _ready() -> void :
	apply_platform_profile()

func apply_platform_profile() -> void :
	var is_mobile: = OS.has_feature("mobile") or OS.has_feature("android")

	if is_mobile:
		Engine.max_fps = mobile_cap_fps
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

	if environment_node == null or environment_node.environment == null:
		return

	var env: = environment_node.environment
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05 if is_mobile else 1.08
	env.tonemap_white = 6.5

	env.glow_enabled = true
	env.glow_intensity = 0.28 if is_mobile else 0.35
	env.glow_bloom = 0.1

	if is_mobile:
		env.ssao_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = false
		env.fog_enabled = true
		env.fog_density = 0.0016
	else:
		env.ssao_enabled = true
		env.ssr_enabled = true
		env.volumetric_fog_enabled = true

	if sun_light:
		sun_light.shadow_enabled = true
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if is_mobile else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.shadow_bias = 0.05
		sun_light.shadow_normal_bias = 0.4
