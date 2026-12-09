extends Node
## v1.3.0 lighting probe: night readability + brightness setting +
## mobile-path guards.
## Run: godot --headless --path <project> res://tests/test_v13_lighting.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.
## HONEST LIMIT: headless has no GPU and no phone, so this verifies the
## NUMBERS the renderer will use (ambient energy, exposure, fog color,
## shadow splits, MSAA, SSAO/SSR/volumetric flags), not what John's
## eyes see on the A17. Night visibility on his phone is still an
## on-device check.
## NOTE on the night check: the sky controller multiplies the brightness
## setting INTO ambient_light_energy inside update_lighting(), so the
## stored ambient_light_energy already IS ambient x brightness — the
## check reads the stored value, and a second check proves the ratio
## tracks the setting (1.3x brightness -> 1.3x ambient).

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	# Normalize first: whatever a previous run left in the settings
	# file, this probe measures from brightness 1.0.
	Game.set_brightness(1.0)

	# ---- Rig: one env in real game order (graphics controller, then
	# mobile adapter forced to the phone branch, then sky controller),
	# plus a second env for the desktop adapter branch. ----
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.fog_enabled = true
	var sun := DirectionalLight3D.new()
	var moon := DirectionalLight3D.new()
	add_child(we)
	add_child(sun)
	add_child(moon)

	var gfx := GtaGraphicsController.new()
	gfx.environment_node = we
	gfx.sun_light = sun
	add_child(gfx)
	var adapter := GtaMobileGraphicsAdapter.new()
	adapter.environment_node = we
	adapter.sun_light = sun
	adapter.force_mobile = true
	add_child(adapter)
	var sky := GtaSkyController.new()
	sky.environment_node = we
	sky.sun_light = sun
	sky.moon_light = moon
	add_child(sky)

	var env := we.environment

	# ---- Constants: the v1.3.0 night floor. ----
	_check("night: ambient floor is 0.85", is_equal_approx(GtaSkyController.AMBIENT_ENERGY_NIGHT, 0.85))
	_check("night: ambient day is still 0.9", is_equal_approx(GtaSkyController.AMBIENT_ENERGY_DAY, 0.9))

	# ---- Brightness setting: default, clamp, missing-key fallback. ----
	_check("brightness: default is 1.0", is_equal_approx(Game.brightness(), 1.0))
	Game.settings.erase("brightness")
	_check("brightness: missing key falls back to 1.0", is_equal_approx(Game.brightness(), 1.0))
	Game.set_brightness(1.0)
	Game.set_brightness(2.0)
	_check("brightness: clamps high to 1.5", is_equal_approx(Game.brightness(), 1.5))
	Game.set_brightness(0.1)
	_check("brightness: clamps low to 0.7", is_equal_approx(Game.brightness(), 0.7))
	Game.set_brightness(1.0)

	# ---- Night visibility at 22:00 (brightness 1.0). ----
	sky.time_of_day = 22.0
	_check("night 22:00: ambient energy >= 0.7", env.ambient_light_energy >= 0.7, "(got %.3f)" % env.ambient_light_energy)
	_check("night 22:00: ambient energy is 0.85", is_equal_approx(env.ambient_light_energy, 0.85), "(got %.3f)" % env.ambient_light_energy)
	_check("night 22:00: sun night floor is 0.4", is_equal_approx(sun.light_energy, 0.4), "(got %.3f)" % sun.light_energy)
	_check("night 22:00: moon energy is 0.55", is_equal_approx(moon.light_energy, 0.55), "(got %.3f)" % moon.light_energy)
	_check("night 22:00: moon is visible", moon.visible)
	_check("night 22:00: ambient color lightened (r >= 0.45)", env.ambient_light_color.r >= 0.45, "(got %.2f)" % env.ambient_light_color.r)
	_check("night 22:00: fog color lifted, not black (r >= 0.25)", env.fog_light_color.r >= 0.25, "(got %.2f)" % env.fog_light_color.r)
	_check("night 22:00: ambient source stays COLOR", env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR)

	# ---- Night visibility at 02:00 (brightness 1.0). ----
	sky.time_of_day = 2.0
	_check("night 02:00: ambient energy >= 0.7", env.ambient_light_energy >= 0.7, "(got %.3f)" % env.ambient_light_energy)
	_check("night 02:00: ambient energy is 0.85", is_equal_approx(env.ambient_light_energy, 0.85), "(got %.3f)" % env.ambient_light_energy)
	_check("night 02:00: moon energy is 0.55", is_equal_approx(moon.light_energy, 0.55), "(got %.3f)" % moon.light_energy)
	_check("night 02:00: fog color lifted, not black (r >= 0.25)", env.fog_light_color.r >= 0.25, "(got %.2f)" % env.fog_light_color.r)

	# ---- Day sanity: the lift did not flatten day into night. ----
	sky.time_of_day = 12.0
	_check("day 12:00: ambient is 0.9", is_equal_approx(env.ambient_light_energy, 0.9), "(got %.3f)" % env.ambient_light_energy)
	_check("day 12:00: sun is 2.0", is_equal_approx(sun.light_energy, 2.0), "(got %.3f)" % sun.light_energy)
	_check("day 12:00: moon is off", not moon.visible and is_equal_approx(moon.light_energy, 0.0))

	# ---- Exposure: graphics controller + mobile adapter, ACES kept. ----
	_check("exposure: graphics controller sets 1.15", is_equal_approx(env.tonemap_exposure, 1.15), "(got %.3f)" % env.tonemap_exposure)
	_check("exposure: >= 1.1", env.tonemap_exposure >= 1.1)
	_check("exposure: tonemap is still ACES", env.tonemap_mode == Environment.TONE_MAPPER_ACES)
	_check("exposure: mobile adapter keeps 1.15 (not 1.08)", is_equal_approx(env.tonemap_exposure, 1.15))

	# ---- Brightness applies live, both directions, both controllers. ----
	sky.time_of_day = 22.0
	Game.set_brightness(1.3)
	sky.update_lighting()
	gfx.apply_preset()
	adapter.apply_platform_profile()
	_check("brightness 1.3: night ambient rises to 1.105", is_equal_approx(env.ambient_light_energy, 0.85 * 1.3), "(got %.3f)" % env.ambient_light_energy)
	_check("brightness 1.3: ambient tracks the setting (ratio 1.3)", is_equal_approx(env.ambient_light_energy / 0.85, 1.3))
	_check("brightness 1.3: exposure rises to 1.495", is_equal_approx(env.tonemap_exposure, 1.15 * 1.3), "(got %.3f)" % env.tonemap_exposure)
	Game.set_brightness(0.7)
	sky.update_lighting()
	gfx.apply_preset()
	adapter.apply_platform_profile()
	_check("brightness 0.7: night ambient falls to 0.595", is_equal_approx(env.ambient_light_energy, 0.85 * 0.7), "(got %.3f)" % env.ambient_light_energy)
	_check("brightness 0.7: exposure falls to 0.805", is_equal_approx(env.tonemap_exposure, 1.15 * 0.7), "(got %.3f)" % env.tonemap_exposure)
	Game.set_brightness(1.0)
	sky.update_lighting()
	gfx.apply_preset()
	adapter.apply_platform_profile()

	# ---- Brightness persists across reload and across a new game. ----
	Game.set_brightness(1.3)
	Game._load_persisted_settings()
	_check("brightness: 1.3 survives a settings reload", is_equal_approx(Game.brightness(), 1.3))
	Game.set_brightness(1.3)
	Game.new_game()
	_check("brightness: 1.3 survives new_game()", is_equal_approx(Game.brightness(), 1.3))
	Game.set_brightness(1.0)
	Game._load_persisted_settings()
	_check("brightness: restore to 1.0 persists", is_equal_approx(Game.brightness(), 1.0))

	# ---- Mobile path: desktop-only passes OFF, 2-split shadows. ----
	_check("mobile: SSAO off", not env.ssao_enabled)
	_check("mobile: SSR off", not env.ssr_enabled)
	_check("mobile: volumetric fog off", not env.volumetric_fog_enabled)
	_check("mobile: sun shadows stay 2-split", sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	# v1.4.0 cinema push: mobile glow is 0.38 now (was 0.32 in v1.3.0).
	_check("mobile: glow is 0.38", is_equal_approx(env.glow_intensity, 0.38))
	_check("mobile: depth fog still on", env.fog_enabled)

	# ---- Desktop adapter branch: the passes I did not touch stay on. ----
	var we2 := WorldEnvironment.new()
	we2.environment = Environment.new()
	var sun2 := DirectionalLight3D.new()
	add_child(we2)
	add_child(sun2)
	var adapter2 := GtaMobileGraphicsAdapter.new()
	adapter2.environment_node = we2
	adapter2.sun_light = sun2
	adapter2.force_mobile = false
	add_child(adapter2)
	_check("desktop: SSAO on", we2.environment.ssao_enabled)
	_check("desktop: SSR on", we2.environment.ssr_enabled)
	_check("desktop: volumetric fog on", we2.environment.volumetric_fog_enabled)
	_check("desktop: sun shadows stay 4-split", sun2.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	_check("desktop: exposure is 1.15 too", is_equal_approx(we2.environment.tonemap_exposure, 1.15))
	adapter2.queue_free()
	we2.queue_free()
	sun2.queue_free()

	# ---- Project render settings: MSAA 3D stays 0 (v1.2.2 launch fix),
	# MSAA 2D stays 1, aniso stays 8. ----
	_check("render: MSAA 3D is 0 (v1.2.2 launch fix)", int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) == 0)
	_check("render: MSAA 2D is 1", int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_2d")) == 1)
	_check("render: anisotropic filtering is 8x", int(ProjectSettings.get_setting("rendering/textures/default_filters/anisotropic_filtering_level")) == 8)

	# ---- Materials: night-read lift, filmic values untouched. ----
	var asphalt_mat := Textures.wet_asphalt_mat()
	_check("material: wet asphalt albedo lifted (>= 0.6)", asphalt_mat.albedo_color.r >= 0.6, "(got %.2f)" % asphalt_mat.albedo_color.r)
	_check("material: wet asphalt roughness still 0.18", is_equal_approx(asphalt_mat.roughness, 0.18))
	_check("material: wet asphalt clearcoat still 0.55", is_equal_approx(asphalt_mat.clearcoat, 0.55))
	_check("material: car paint metallic still 0.85", is_equal_approx(Textures.car_paint_mat(Color(0.8, 0.1, 0.1)).metallic, 0.85))
	_check("material: car paint roughness still 0.15", is_equal_approx(Textures.car_paint_mat(Color(0.8, 0.1, 0.1)).roughness, 0.15))

	print("V1.3 LIGHTING TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
