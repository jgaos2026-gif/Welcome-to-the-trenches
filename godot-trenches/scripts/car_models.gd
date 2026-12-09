class_name TrenchesCarModels
extends RefCounted

# v1.2: real car models (Kenney "Car Kit", CC0) in place of the v1.1 box cars.
# All cars share ONE shader material per paint colour (colormap atlas + a paint
# region), so many cars cost few material switches. Wheels are separate nodes and
# spin with the car's speed. Physics/collision stay on TrenchCar (car.gd) untouched.

const DIR: = "res://models/cars/"
const COLORMAP: = "res://models/cars/Textures/colormap.png"
# paint region of each model in the 8x4 colormap atlas: [col, row]; [-1,-1] = fixed livery
const PAINT_CELL: = {
	"sedan": [6, 1], "sedan-sports": [6, 1], "suv": [3, 1], "suv-luxury": [4, 1], "van": [7, 1], 
	"hatchback-sports": [3, 1], "truck": [3, 1], "taxi": [-1, -1], "police": [-1, -1], 
	"delivery": [-1, -1], "ambulance": [-1, -1], 
}
# real-world length (m) each model is scaled to
const LENGTH: = {
	"sedan": 4.6, "sedan-sports": 4.4, "suv": 4.8, "suv-luxury": 4.9, "van": 5.0, "hatchback-sports": 4.1, 
	"truck": 5.4, "taxi": 4.7, "police": 4.9, "delivery": 5.6, "ambulance": 5.8, 
}

const HEIGHT: = {
	"sedan": 1.45, "sedan-sports": 1.35, "hatchback-sports": 1.4, "suv": 1.7, "suv-luxury": 1.75, "taxi": 1.65, 
	"police": 1.6, "van": 2.0, "truck": 1.95, "delivery": 2.4, "ambulance": 2.5, 
}

const SHADER_CODE: = """
shader_type spatial;
render_mode cull_back;
uniform sampler2D colormap : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 paint : source_color = vec4(0.6, 0.1, 0.1, 1.0);
uniform vec4 rect = vec4(-1.0, -1.0, -1.0, -1.0);
void fragment() {
	vec4 c = texture(colormap, UV);
	vec3 col = c.rgb;
	float is_paint = 0.0;
	if (UV.x >= rect.x && UV.x < rect.z && UV.y >= rect.y && UV.y < rect.w) {
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		col = paint.rgb * (0.45 + l * 0.85);
		is_paint = 1.0;
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.62, 0.28, is_paint);
	METALLIC = mix(0.05, 0.45, is_paint);
	SPECULAR = 0.5;
}
"""

static var _scenes: = {}
static var _shader: Shader = null
static var _mats: = {}
static var _cmap: Texture2D = null

static func model_for(car_id: String, is_police: bool = false) -> String:
	if is_police:
		return "police"
	match car_id:
		"tired_sedan", "street_sedan":
			return "sedan"
		"taxi":
			return "taxi"
	var keys: = ["sedan", "suv", "van", "hatchback-sports", "sedan-sports", "suv-luxury", "truck"]
	return keys[abs(hash(car_id)) % keys.size()]

static func material(model: String, paint: Color) -> ShaderMaterial:
	var cell: Array = PAINT_CELL.get(model, [-1, -1])
	var key: = "%s_%s" % [str(cell), paint.to_html(false)]
	if _mats.has(key):
		return _mats[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	if _cmap == null and ResourceLoader.exists(COLORMAP):
		_cmap = load(COLORMAP)
	var m: = ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("colormap", _cmap)
	m.set_shader_parameter("paint", paint)
	if int(cell[0]) >= 0:
		m.set_shader_parameter("rect", Vector4(float(cell[0]) / 8.0, float(cell[1]) / 4.0, float(cell[0] + 1) / 8.0, float(cell[1] + 1) / 4.0))
	else:
		m.set_shader_parameter("rect", Vector4(-1, -1, -1, -1))
	_mats[key] = m
	return m

static func _scene(model: String) -> PackedScene:
	if _scenes.has(model):
		return _scenes[model]
	var p: = DIR + model + ".glb"
	var ps: PackedScene = null
	if ResourceLoader.exists(p):
		ps = load(p) as PackedScene
	_scenes[model] = ps
	return ps

static func _apply_mat(n: Node, mat: Material, shadows: bool) -> void :
	if n is MeshInstance3D:
		var mi: = n as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_apply_mat(ch, mat, shadows)

# Builds the visual car and returns the root Node3D (front of the car faces -Z like TrenchCar).
static func instance(model: String, paint: Color, shadows: bool = true) -> Node3D:
	var ps: = _scene(model)
	if ps == null:
		return null
	var inst: = ps.instantiate() as Node3D
	var root: = Node3D.new()
	root.name = "CarModel"
	root.add_child(inst)
	# Kenney cars face +Z; game cars drive toward -Z
	inst.rotation.y = PI
	var want_len: float = float(LENGTH.get(model, 4.6))
	var bb: = _aabb(inst, Transform3D.IDENTITY)
	var s: = want_len / maxf(bb.size.z, 0.5)
	var want_w: = 2.15 if model in ["delivery", "ambulance", "truck"] else 1.95
	var want_h: float = float(HEIGHT.get(model, 1.5))
	var sx: = want_w / maxf(bb.size.x, 0.3)
	var sy: = want_h / maxf(bb.size.y, 0.3)
	inst.scale = Vector3(sx, sy, s)
	inst.position.y = - bb.position.y * sy
	# Kenney proportions are cartoony; the body is squashed to real dimensions, but the
	# wheels are moved out from under that non-uniform scale so they stay round and can spin.
	for w in _find_wheels(inst):
		var wn: = w as Node3D
		var p: Vector3 = inst.transform * wn.position
		wn.owner = null
		wn.get_parent().remove_child(wn)
		root.add_child(wn)
		wn.position = p
		wn.rotation = Vector3(0, PI, 0)
		wn.scale = Vector3(sx, sy, sy)
	_apply_mat(root, material(model, paint), shadows)
	for w in _find_wheels(root):
		if w is MeshInstance3D:
			(w as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("wheels", _find_wheels(root))
	root.set_meta("model", model)
	return root

static func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out: = AABB()
	var first: = true
	var here: = xf
	if n is Node3D:
		here = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = here * (n as MeshInstance3D).mesh.get_aabb()
		first = false
	for ch in n.get_children():
		var a: = _aabb(ch, here)
		if a.size == Vector3.ZERO:
			continue
		out = a if first else out.merge(a)
		first = false
	return out

static func _find_wheels(n: Node) -> Array:
	var out: Array = []
	for ch in n.get_children():
		if String(ch.name).begins_with("wheel"):
			out.append(ch)
		out.append_array(_find_wheels(ch))
	return out

static func spin_wheels(model_root: Node3D, distance_delta: float) -> void :
	if model_root == null or not model_root.has_meta("wheels"):
		return
	var r: = 0.36
	for w in model_root.get_meta("wheels"):
		if is_instance_valid(w):
			(w as Node3D).rotate_object_local(Vector3.RIGHT, distance_delta / r)

static func repaint(model_root: Node3D, paint: Color) -> void :
	if model_root == null:
		return
	var model: = String(model_root.get_meta("model", "sedan"))
	_apply_mat(model_root, material(model, paint), true)
