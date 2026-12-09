extends Node
class_name GtaMobileGraphicsAdapter

@export var environment_node: WorldEnvironment
@export var sun_light: DirectionalLight3D
@export var mobile_cap_fps: int = 60
# v1.2.1: test seam — the probe forces the mobile branch headless
# (OS.has_feature("mobile") is false in this VM). Production code
# never sets it; _ready leaves it false.
@export var force_mobile := false

func _ready() -> void:
	apply_platform_profile()

## v1.3.0 brightness setting: same live read as the sky/graphics
## controllers — Game.settings["brightness"], 0.7–1.5, default 1.0.
func _brightness() -> float:
	if get_tree() == null:
		return 1.0
	var game := get_tree().root.get_node_or_null("Game")
	if game == null:
		return 1.0
	return clampf(float(game.settings.get("brightness", 1.0)), 0.7, 1.5)

func apply_platform_profile() -> void:
	var is_mobile := force_mobile or OS.has_feature("mobile") or OS.has_feature("android")

	if is_mobile:
		Engine.max_fps = mobile_cap_fps
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

	if environment_node == null or environment_node.environment == null:
		return

	var env := environment_node.environment
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	# v1.3.0 darkness fix: exposure 1.08 -> 1.15, times the brightness
	# setting — the same lift as the graphics controller, on BOTH
	# branches. This adapter runs AFTER the graphics controller, so
	# leaving it at 1.08 would have silently undone the lift on phones.
	env.tonemap_exposure = 1.15 * _brightness()
	env.tonemap_white = 6.5

	# v1.4.0 cinema push: the color grade is real now — adjustments
	# enabled, contrast 1.06, saturation 1.12 (the v1.3.0 HUD comment
	# claimed a 1.08 grade the controllers never actually set).
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12

	# v1.4.0 cinema push: stronger filmic bloom on phones (0.32 ->
	# 0.38 intensity, 0.14 -> 0.18 bloom) and deeper fog (0.0016 ->
	# 0.0022 density, aerial perspective 0.55). Still no SSAO/SSR/
	# volumetric fog here — Forward+ only, and the A17 keeps 2-split
	# shadows and 2x MSAA so the frame rate survives the look.
	env.glow_enabled = true
	env.glow_intensity = 0.38
	env.glow_bloom = 0.18

	if is_mobile:
		env.ssao_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = false
		env.fog_enabled = true
		env.fog_density = 0.0022
		env.fog_aerial_perspective = 0.55
	else:
		env.ssao_enabled = true
		env.ssr_enabled = true
		env.volumetric_fog_enabled = true

	if sun_light:
		sun_light.shadow_enabled = true
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if is_mobile else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.shadow_bias = 0.05
		sun_light.shadow_normal_bias = 0.4
