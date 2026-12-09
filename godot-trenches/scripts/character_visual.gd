class_name TrenchesCharacterVisual
extends Node3D

# v1.2: rigged, animated people (Quaternius "Ultimate Modular Men/Women", CC0) in place
# of the v1.1 capsule bodies. Each model ships Idle / Walk / Run / Death / Punch / Gun
# animations. Outfit, skin and hair colours are re-tinted per character so the same
# few models give a varied street. Collision, AI and labels stay on the owner node.

const DIR: = "res://models/characters/"
const MALE: = ["m_casual_hoodie", "m_casual2", "m_worker", "m_punk", "m_suit"]
const FEMALE: = ["f_casual", "f_formal", "f_worker", "f_punk"]
const SKIN_MATS: = ["skin"]
const KEEP_MATS: = ["eye", "eyes", "eyebrows", "eyebrow", "black", "white", "teeth", "mouth"]

static var _scenes: = {}
static var _mat_cache: = {}

var anim: AnimationPlayer = null
var model_name: = ""
var _cur: = ""
var _locked: = 0.0
var _anim_names: = {}
var _meshes: Array = []
var _orig: = {}
var _mats: = {}
var hot_range: = 45.0

static func pick_model(id: String, female: bool, role: String = "") -> String:
	var r: = role.to_lower()
	var h: int = abs(hash(id))
	if female:
		if r.find("owner") >= 0 or r.find("mother") >= 0 or r.find("aunt") >= 0:
			return "f_formal" if h % 2 == 0 else "f_casual"
		return FEMALE[h % FEMALE.size()]
	if r.find("mechanic") >= 0 or r.find("foreman") >= 0 or r.find("worker") >= 0:
		return "m_worker"
	if r.find("bondsman") >= 0 or r.find("boss") >= 0 or r.find("police") >= 0:
		return "m_suit"
	if r.find("gang") >= 0:
		return ["m_casual_hoodie", "m_punk", "m_casual2"][h % 3]
	return MALE[h % MALE.size()]

static func _scene(name: String) -> PackedScene:
	if _scenes.has(name):
		return _scenes[name]
	var ps: PackedScene = null
	var p: = DIR + name + ".gltf"
	if ResourceLoader.exists(p):
		ps = load(p) as PackedScene
	_scenes[name] = ps
	return ps

static func _tinted(src: Material, col: Color, key: String) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m: Material = src.duplicate() if src != null else StandardMaterial3D.new()
	if m is StandardMaterial3D:
		var sm: = m as StandardMaterial3D
		sm.albedo_color = col
		sm.roughness = 0.85
		# v1.3.1 nicer character materials (all tiers, no extra passes): skin a little
		# softer/glossier with a warm rim, hair with a sheen, cloth matte with a faint rim
		# so figures read against dark streets at night.
		if key.contains("|skin|"):
			sm.roughness = 0.62
			sm.rim_enabled = true
			sm.rim = 0.22
			sm.rim_tint = 0.65
		elif key.contains("|hair|"):
			sm.roughness = 0.5
			sm.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			sm.metallic_specular = 0.7
		else:
			sm.roughness = 0.9
			sm.rim_enabled = true
			sm.rim = 0.12
			sm.rim_tint = 0.4
	_mat_cache[key] = m
	return m

# outfit: main clothing colour; skin; hair. Returns false if the model could not load.
func setup(p_model: String, outfit: Color, skin: Color, hair: Color, shadows: bool, height: float = 1.78) -> bool:
	model_name = p_model
	var ps: = _scene(p_model)
	if ps == null:
		return false
	var inst: = ps.instantiate() as Node3D
	inst.name = "Model"
	add_child(inst)
	inst.rotation.y = PI  # Quaternius faces +Z, game forward is -Z
	_meshes = []
	_collect(inst, _meshes)
	var aabb: = AABB()
	var first: = true
	for mi in _meshes:
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		aabb = a if first else aabb.merge(a)
		first = false
	var h: = maxf(aabb.size.y, 0.1)
	# imported glTF skinned meshes sit under a scaled armature; measure via the skeleton-space AABB
	var s: = height / h if h > 0.5 and h < 400.0 else 1.0
	if h >= 400.0 or h <= 0.5:
		s = 1.0
	inst.scale = Vector3.ONE * s
	var outfit_done: = false
	for mi in _meshes:
		var m: = mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 60.0
		m.visibility_range_end_margin = 6.0
		if m.mesh == null:
			continue
		for si in range(m.mesh.get_surface_count()):
			var src: = m.mesh.surface_get_material(si)
			var nm: = String(src.resource_name if src != null else "").to_lower()
			if nm in SKIN_MATS:
				m.set_surface_override_material(si, _tinted(src, skin, "%s|%s|skin|%s" % [p_model, nm, skin.to_html()]))
			elif nm.begins_with("hair"):
				m.set_surface_override_material(si, _tinted(src, hair, "%s|%s|hair|%s" % [p_model, nm, hair.to_html()]))
			elif nm in KEEP_MATS:
				pass
			elif not outfit_done:
				outfit_done = true
				m.set_surface_override_material(si, _tinted(src, outfit, "%s|%s|fit|%s" % [p_model, nm, outfit.to_html()]))
	# v1.2 perf: collapse the per-colour surfaces into one vertex-coloured draw per character
	_orig = {}
	_mats = {}
	for mi in _meshes:
		var m: = mi as MeshInstance3D
		if m.mesh == null:
			continue
		_orig[m] = m.mesh
		var ml: Array = []
		for si in range(m.mesh.get_surface_count()):
			var o: = m.get_surface_override_material(si)
			ml.append(o if o != null else m.mesh.surface_get_material(si))
		_mats[m] = ml
	_remerge()
	anim = _find_anim(inst)
	if anim != null:
		for full in anim.get_animation_list():
			var short: = String(full).get_slice("|", String(full).get_slice_count("|") - 1).to_lower()
			_anim_names[short] = full
			if short in ["idle", "walk", "run", "idle_neutral", "idle_gun", "run_shoot"]:
				var a: = anim.get_animation(full)
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR
		play("idle")
	return true

func _collect(n: Node, out: Array) -> void :
	if n is MeshInstance3D:
		out.append(n)
	for ch in n.get_children():
		_collect(ch, out)

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for ch in n.get_children():
		var a: = _find_anim(ch)
		if a != null:
			return a
	return null

func has_anim(short: String) -> bool:
	return _anim_names.has(short)

func play(short: String, blend: float = 0.2, speed: float = 1.0) -> void :
	if anim == null or not _anim_names.has(short):
		return
	if _cur == short:
		anim.speed_scale = speed
		return
	_cur = short
	anim.play(_anim_names[short], blend)
	anim.speed_scale = speed

# one-shot action (punch, shoot, hit): holds for its length, then motion resumes
func action(short: String) -> void :
	if anim == null or not _anim_names.has(short):
		return
	_cur = ""
	play(short, 0.08)
	var a: = anim.get_animation(_anim_names[short])
	_locked = a.length if a != null else 0.5

func set_motion(speed: float, delta: float = 0.016) -> void :
	if _locked > 0.0:
		_locked -= delta
		return
	# v1.3: playback rate follows ground speed so feet don't slide; the 4 m/s default
	# pace uses the run cycle slowed down (a jog), sprint 7 m/s plays it at 1.35x,
	# and a light push on the stick walks.
	if speed > 2.6:
		play("run", 0.25, clampf(speed / 5.2, 0.7, 1.35))
	elif speed > 0.25:
		play("walk", 0.25, clampf(speed / 1.4, 0.5, 1.8))
	else:
		play("idle", 0.25)

func set_down(down: bool) -> void :
	if down:
		_locked = 9999.0
		_cur = ""
		play("death", 0.15)
	else:
		_locked = 0.0
		_cur = ""
		play("idle", 0.2)

func set_outfit(col: Color) -> void :
	for mi in _meshes:
		var m: = mi as MeshInstance3D
		var om: Mesh = _orig.get(m)
		if om == null:
			continue
		for si in range(om.get_surface_count()):
			var src: = om.surface_get_material(si)
			var nm: = String(src.resource_name if src != null else "").to_lower()
			if not (nm in SKIN_MATS) and not nm.begins_with("hair") and not (nm in KEEP_MATS):
				_mats[m][si] = _tinted(src, col, "%s|%s|fit|%s" % [model_name, nm, col.to_html()])
				_remerge()
				return

func _remerge() -> void :
	TrenchesPerfLOD.merge_character(_meshes, _orig, _mats)

# HOT tier: freeze animation work for far characters (they are tiny or culled anyway)
func set_far(far: bool) -> void :
	if anim != null:
		anim.active = not far
