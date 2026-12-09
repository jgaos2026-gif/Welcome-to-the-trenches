extends Node3D
class_name TrenchesWaterSystem

@export var water_size: Vector2 = Vector2(260.0, 260.0)
@export var subdivisions: int = 48
@export var shallow_color: Color = Color(0.06, 0.24, 0.28, 0.86)
@export var deep_color: Color = Color(0.02, 0.08, 0.14, 0.96)
@export var wave_speed_1: Vector2 = Vector2(0.035, 0.022)
@export var wave_speed_2: Vector2 = Vector2(-0.028, 0.041)
@export var wave_height: float = 0.08

var _mesh_instance: MeshInstance3D
var _material: StandardMaterial3D
var _normal_1: NoiseTexture2D
var _normal_2: NoiseTexture2D
var _uv_offset_1: Vector2 = Vector2.ZERO
var _uv_offset_2: Vector2 = Vector2.ZERO

func _ready() -> void:
	_build_water_mesh()
	_build_water_material()

func _build_water_mesh() -> void:
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "WaterSurface"

	var plane := PlaneMesh.new()
	plane.size = water_size
	plane.subdivide_width = subdivisions
	plane.subdivide_depth = subdivisions
	_mesh_instance.mesh = plane
	add_child(_mesh_instance)

func _build_water_material() -> void:
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = shallow_color.lerp(deep_color, 0.45)
	_material.metallic = 0.15
	_material.roughness = 0.08
	_material.clearcoat_enabled = true
	_material.clearcoat = 1.0
	_material.clearcoat_roughness = 0.05

	var n1 := FastNoiseLite.new()
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n1.frequency = 0.045
	_normal_1 = NoiseTexture2D.new()
	_normal_1.noise = n1
	_normal_1.seamless = true
	_normal_1.as_normal_map = true
	_normal_1.bump_strength = 0.55

	var n2 := FastNoiseLite.new()
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR
	n2.frequency = 0.09
	_normal_2 = NoiseTexture2D.new()
	_normal_2.noise = n2
	_normal_2.seamless = true
	_normal_2.as_normal_map = true
	_normal_2.bump_strength = 0.35

	_material.normal_enabled = true
	_material.normal_texture = _normal_1
	_material.detail_enabled = true
	_material.detail_blend_mode = 2  # DETAIL_BLEND_MODE_MIX (MUL=0, ADD=1,
	# MIX=2). The named constant is not exposed to GDScript in 4.3, so the
	# integer is used; the value is the documented enum order.
	_material.detail_albedo = _normal_2
	_material.detail_normal = _normal_2

	_mesh_instance.material_override = _material

func _process(delta: float) -> void:
	if _material == null:
		return

	_uv_offset_1 += wave_speed_1 * delta
	_uv_offset_2 += wave_speed_2 * delta

	_material.uv1_offset = Vector3(_uv_offset_1.x, _uv_offset_1.y, 0.0)
	_material.uv2_offset = Vector3(_uv_offset_2.x, _uv_offset_2.y, 0.0)

	var t := Time.get_ticks_msec() * 0.001
	_mesh_instance.position.y = sin(t * 1.4) * wave_height
