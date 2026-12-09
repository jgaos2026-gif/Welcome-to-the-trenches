extends Node
## Cinema look tests (v1.4.0) — the mobile adapter and the graphics
## controller both apply the pushed grade (glow 0.38, bloom 0.18, fog
## 0.0022, aerial perspective 0.55, adjustments on: contrast 1.06,
## saturation 1.12), and MSAA 3D stays 0 (the v1.2.2 launch fix).
## Run: godot --headless --path <project> res://tests/test_v14_cinema.tscn
## Exits 0 when all pass, 1 when any fail.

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
	_test_mobile_adapter()
	_test_controller()
	_test_msaa()
	print("V14 CINEMA TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _check_look(label: String, env: Environment) -> void:
	_check(label + ": glow 0.38", is_equal_approx(env.glow_intensity, 0.38), "got %.3f" % env.glow_intensity)
	_check(label + ": bloom 0.18", is_equal_approx(env.glow_bloom, 0.18), "got %.3f" % env.glow_bloom)
	_check(label + ": fog 0.0022", is_equal_approx(env.fog_density, 0.0022), "got %.5f" % env.fog_density)
	_check(label + ": aerial perspective 0.55", is_equal_approx(env.fog_aerial_perspective, 0.55), "got %.3f" % env.fog_aerial_perspective)
	_check(label + ": adjustments enabled", env.adjustment_enabled)
	_check(label + ": contrast 1.06", is_equal_approx(env.adjustment_contrast, 1.06), "got %.3f" % env.adjustment_contrast)
	_check(label + ": saturation 1.12", is_equal_approx(env.adjustment_saturation, 1.12), "got %.3f" % env.adjustment_saturation)

func _test_mobile_adapter() -> void:
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	var sun := DirectionalLight3D.new()
	add_child(we)
	add_child(sun)
	var adapter := GtaMobileGraphicsAdapter.new()
	adapter.environment_node = we
	adapter.sun_light = sun
	adapter.force_mobile = true
	add_child(adapter)
	adapter.apply_platform_profile()
	_check_look("mobile adapter", we.environment)
	_check("mobile: SSAO off", not we.environment.ssao_enabled)
	_check("mobile: sun shadows stay 2-split", sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
	adapter.queue_free()
	we.queue_free()
	sun.queue_free()

func _test_controller() -> void:
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	var sun := DirectionalLight3D.new()
	add_child(we)
	add_child(sun)
	var controller := GtaGraphicsController.new()
	controller.environment_node = we
	controller.sun_light = sun
	add_child(controller)
	controller.apply_preset()
	_check_look("graphics controller", we.environment)
	controller.queue_free()
	we.queue_free()
	sun.queue_free()

func _test_msaa() -> void:
	_check("MSAA 3D stays 0 (launch fix)", int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", -1)) == 0, str(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", -1)))
