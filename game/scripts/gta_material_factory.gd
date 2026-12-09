extends Node
class_name GtaMaterialFactory

static func create_wet_asphalt_material(base_tint: Color = Color(0.08, 0.085, 0.095)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base_tint
	mat.metallic = 0.05
	# v1.2.1 UE5-look: kept in step with Textures.wet_asphalt_mat.
	mat.roughness = 0.18

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.06

	var noise_tex := NoiseTexture2D.new()
	noise_tex.noise = noise
	noise_tex.seamless = true
	noise_tex.as_normal_map = false

	var normal_tex := NoiseTexture2D.new()
	normal_tex.noise = noise
	normal_tex.seamless = true
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = 0.35

	mat.roughness_texture = noise_tex
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.55
	mat.clearcoat_roughness = 0.15
	return mat

static func create_car_paint_material(paint_color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = paint_color
	# v1.2.1 UE5-look: kept in step with Textures.car_paint_mat.
	mat.metallic = 0.85
	mat.roughness = 0.15
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.06
	return mat
