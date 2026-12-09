extends Node
class_name GtaCameraJuice

@export var camera: Camera3D

var _shake_trauma: float = 0.0
var _noise: = FastNoiseLite.new()
var _time: float = 0.0

func _ready() -> void :
	if camera == null and get_parent() is Camera3D:
		camera = get_parent() as Camera3D
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 18.0

func add_trauma(amount: float) -> void :
	_shake_trauma = clamp(_shake_trauma + amount, 0.0, 1.0)

func _process(delta: float) -> void :
	if camera == null:
		return

	_time += delta * 24.0
	if _shake_trauma > 0.0:
		var shake: = _shake_trauma * _shake_trauma
		var offset_x: = _noise.get_noise_2d(_time, 0.0) * 0.08 * shake
		var offset_y: = _noise.get_noise_2d(0.0, _time) * 0.08 * shake
		var roll: = _noise.get_noise_2d(_time, 10.0) * deg_to_rad(2.2) * shake

		camera.position = Vector3(offset_x, offset_y, 0.0)
		camera.rotation.z = roll
		_shake_trauma = max(_shake_trauma - delta * 1.8, 0.0)
	else:
		camera.position = camera.position.lerp(Vector3.ZERO, clamp(20.0 * delta, 0.0, 1.0))
		camera.rotation.z = lerp(camera.rotation.z, 0.0, clamp(20.0 * delta, 0.0, 1.0))
