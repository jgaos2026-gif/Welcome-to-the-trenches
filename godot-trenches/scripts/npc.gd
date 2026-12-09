class_name TrenchNPC
extends CharacterBody3D




signal talked_to(npc)
signal boss_down(npc)

var npc_id: = ""
var display_name: = "Neighbor"
var role: = ""
var is_named: = false
var is_police: = false
var is_pedestrian: = false
var gang_id: = ""
var is_enemy: = false
var is_boss: = false
var health: = 100
var voice: = "male"
var bleeding: = false
var _bleed_rate: = 0.0
var _bleed_accum: = 0.0
var _flinch_timer: = 0.0
var _twitch_timer: = 0.0
var _trail_timer: = 0.0
static var effects: TrenchesEffects = null
var state: = "idle"
var _stuck_time: = 0.0
var stuck_recoveries: = 0
var home_pos: = Vector3.ZERO
var work_pos: = Vector3.ZERO
var walk_target: = Vector3.ZERO
var walk_speed: = 1.2
var anchored: = false
var _retarget_timer: = 0.0
var _recover_timer: = 0.0
var _fade_timer: = 0.0
var _anim_time: = 0.0
var _enemy_cooldown: = 0.0
var _mesh: MeshInstance3D
var _head: MeshInstance3D
var _label: Label3D
var _area: Area3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: MeshInstance3D
var _leg_r: MeshInstance3D
var _vis: TrenchesCharacterVisual = null
var _vis_ok: = false

# v1.2: pedestrians keep to the sidewalk they are on (v1.1 let them wander into traffic)
func _sidewalk_z(z: float) -> float:
	if absf(global_position.x) > 100.0 or absf(global_position.z) > 30.0:
		return z  # other districts: keep v1.1 behaviour
	var side: = signf(global_position.z) if absf(global_position.z) > 0.5 else (signf(z) if z != 0.0 else 1.0)
	return side * clampf(absf(z), 4.7, 7.0)

func _go_down() -> void :
	# v1.2: rigged models play their Death animation; the v1.1 fallback tips the capsule over
	if _vis_ok:
		_vis.set_down(true)
	else:
		rotation = Vector3(0, rotation.y, 1.5708)

func _build_visual(p_id: String, p_role: String, color: Color, p_police: bool) -> void :
	var keep: = [_label]
	var female: = voice == "female"
	var model: = TrenchesCharacterVisual.pick_model(p_id, female, "police" if p_police else p_role)
	var outfit: = Color(0.1, 0.15, 0.42) if p_police else color
	var hairs: = [Color(0.08, 0.06, 0.05), Color(0.2, 0.12, 0.07), Color(0.32, 0.2, 0.1), Color(0.55, 0.55, 0.55)]
	var hair: Color = hairs[abs(hash(p_id + "h")) % 3] if npc_id != "don_mateo" else hairs[3]
	_vis = TrenchesCharacterVisual.new()
	_vis.name = "Visual"
	add_child(_vis)
	_vis_ok = _vis.setup(model, outfit, _skin_tone(p_id), hair, false, 1.78)
	if not _vis_ok:
		_vis.queue_free()
		_vis = null
		return
	for ch in get_children():
		if ch is MeshInstance3D or (ch is Node3D and ch != _vis and not (ch is Label3D) and not (ch is CollisionShape3D) and not (ch is Area3D)):
			if not (ch in keep) and ch != _vis:
				(ch as Node3D).visible = false
	# cheap blob shadow instead of a real shadow per NPC (keeps the shadow pass small)
	var blob: = MeshInstance3D.new()
	blob.name = "Blob"
	var q: = QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.orientation = PlaneMesh.FACE_Y
	blob.mesh = q
	blob.material_override = _blob_mat()
	blob.position = Vector3(0, 0.025, 0)
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.visibility_range_end = 30.0
	add_child(blob)

static var _blob: StandardMaterial3D = null
static func _blob_mat() -> StandardMaterial3D:
	if _blob == null:
		var img: = Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in range(64):
			for x in range(64):
				var d: = Vector2(x - 31.5, y - 31.5).length() / 32.0
				img.set_pixel(x, y, Color(0, 0, 0, clampf(1.0 - d, 0.0, 1.0) * 0.55))
		img.generate_mipmaps()
		_blob = StandardMaterial3D.new()
		_blob.albedo_texture = ImageTexture.create_from_image(img)
		_blob.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob.render_priority = -1
	return _blob

func set_gang(gid: String) -> void :



	gang_id = gid
	var g: = GameData.gang_by_id(gid)
	if not g.is_empty() and _mesh != null and not is_police:
		(_mesh.material_override as StandardMaterial3D).albedo_color = g["color"]
		if _vis_ok:
			_vis.set_outfit(g["color"])
	var rels: Dictionary = Game.active_char().get("relationships", {})
	var r: Dictionary = rels.get(npc_id, {})
	is_enemy = int(r.get("enemy", 0)) >= 50 or (String(Game.active_char().get("gang", "")) != "" and String(Game.active_char().get("gang", "")) != gid)
	if Game.has_truce(gid):
		is_enemy = false

func set_boss() -> void :

	is_boss = true
	health = 300
	scale = scale * Vector3(1.15, 1.12, 1.15)

func setup(p_id: String, p_name: String, p_role: String, color: Color, p_named: bool, p_police: bool, p_home: Vector3, p_work: Vector3) -> void :
	npc_id = p_id
	display_name = p_name
	role = p_role
	is_named = p_named
	is_police = p_police
	is_pedestrian = not p_named and not p_police



	match p_id:
		"rosa", "marta", "lupe", "carmen":
			voice = "female"
		"don_mateo":
			voice = "old"
		_:
			var hv: int = abs(hash(npc_id)) % 10
			voice = "female" if hv < 4 else ("kid" if hv == 4 else ("old" if hv == 5 else "male"))
	home_pos = p_home
	work_pos = p_work
	global_position = p_work if p_work != Vector3.ZERO else p_home


	var hvar: = 0.92 + float(abs(hash(npc_id)) % 17) / 100.0
	var wvar: = 0.9 + float(abs(hash(npc_id)) % 21) / 100.0
	if p_police:
		hvar = maxf(hvar, 1.02)
		wvar = maxf(wvar, 1.02)
	scale = Vector3(wvar, hvar, wvar)


	_mesh = MeshInstance3D.new()
	var cap: = CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.1
	_mesh.mesh = cap
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.15, 0.45) if p_police else color
	_mesh.material_override = mat
	_mesh.position = Vector3(0, 1.15, 0)
	add_child(_mesh)
	var pants: = Color(0.15, 0.16, 0.2) if not p_police else Color(0.1, 0.15, 0.45)
	for side in [-1.0, 1.0]:
		var leg: = MeshInstance3D.new()
		var lb: = BoxMesh.new()
		lb.size = Vector3(0.16, 0.7, 0.18)
		leg.mesh = lb
		var lmat: = StandardMaterial3D.new()
		lmat.albedo_color = pants
		leg.material_override = lmat
		leg.position = Vector3(0.14 * side, 0.35, 0)
		add_child(leg)
		var shoe: = MeshInstance3D.new()
		var sb: = BoxMesh.new()
		sb.size = Vector3(0.18, 0.1, 0.32)
		shoe.mesh = sb
		var smat: = StandardMaterial3D.new()
		smat.albedo_color = Color(0.08, 0.08, 0.09)
		shoe.material_override = smat
		shoe.position = Vector3(0.14 * side, 0.05, 0.06)
		add_child(shoe)
		if side < 0.0:
			_leg_l = leg
		else:
			_leg_r = leg
	for side in [-1.0, 1.0]:
		var pivot: = Node3D.new()
		pivot.position = Vector3(0.42 * side, 1.55, 0)
		add_child(pivot)
		var arm: = MeshInstance3D.new()
		var ab: = BoxMesh.new()
		ab.size = Vector3(0.13, 0.65, 0.15)
		arm.mesh = ab
		var amat: = StandardMaterial3D.new()
		amat.albedo_color = _skin_tone(npc_id) if not p_police else Color(0.1, 0.15, 0.45)
		arm.material_override = amat
		arm.position = Vector3(0, -0.32, 0)
		pivot.add_child(arm)
		if side < 0.0:
			_arm_l = pivot
		else:
			_arm_r = pivot




	var skin: = _skin_tone(npc_id)
	var head: = MeshInstance3D.new()
	var sph: = SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	head.mesh = sph
	var hmat: = StandardMaterial3D.new()
	hmat.albedo_color = skin
	head.material_override = hmat
	head.position = Vector3(0, 1.85, 0)
	add_child(head)
	_head = head
	_add_face(skin, p_police)

	if npc_id == "don_mateo":
		_add_hat("brim", Color(0.45, 0.35, 0.2))
	elif p_police:
		_add_hat("cap", Color(0.08, 0.12, 0.35))
	elif npc_id == "ellis":
		_add_hat("band", Color(0.75, 0.15, 0.15))

	_label = Label3D.new()
	_label.text = p_name
	_label.font_size = 48
	_label.pixel_size = 0.01
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, 2.25, 0)
	_label.modulate = Color(1, 1, 1, 0.9)
	_label.position = Vector3(0, 2.15, 0)
	_label.outline_size = 8
	_label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	add_child(_label)
	_build_visual(p_id, p_role, color, p_police)

	var shape: = CollisionShape3D.new()
	var capsule: = CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	collision_layer = 4
	collision_mask = 1
	_area = Area3D.new()
	var ashape: = CollisionShape3D.new()
	ashape.shape = capsule
	ashape.position = Vector3(0, 0.9, 0)
	_area.add_child(ashape)
	_area.collision_layer = 4
	_area.collision_mask = 0
	add_child(_area)
	_pick_walk_target()

func _skin_tone(npc_id: String) -> Color:

	var tones: Array = [
		Color(0.92, 0.76, 0.62), 
		Color(0.85, 0.65, 0.5), 
		Color(0.72, 0.52, 0.38), 
		Color(0.58, 0.4, 0.28), 
		Color(0.42, 0.3, 0.22), 
	]
	return tones[abs(hash(npc_id)) % tones.size()] as Color

func _add_face(skin: Color, is_police: bool) -> void :


	var dark: = StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.06)
	for ex in [-0.08, 0.08]:
		var eye: = MeshInstance3D.new()
		var es: = SphereMesh.new()
		es.radius = 0.025
		es.height = 0.05
		eye.mesh = es
		eye.material_override = dark
		eye.position = Vector3(ex, 1.89, -0.2)
		add_child(eye)
	var nose: = MeshInstance3D.new()
	var nb: = BoxMesh.new()
	nb.size = Vector3(0.04, 0.06, 0.05)
	nose.mesh = nb
	var nose_mat: = StandardMaterial3D.new()
	nose_mat.albedo_color = skin.darkened(0.15)
	nose.material_override = nose_mat
	nose.position = Vector3(0, 1.83, -0.22)
	add_child(nose)
	var mouth: = MeshInstance3D.new()
	var mb: = BoxMesh.new()
	mb.size = Vector3(0.09, 0.015, 0.02)
	mouth.mesh = mb
	var mmat: = StandardMaterial3D.new()
	mmat.albedo_color = Color(0.45, 0.2, 0.18)
	mouth.material_override = mmat
	mouth.position = Vector3(0, 1.76, -0.21)
	add_child(mouth)
	if is_police:
		return
	var hair: = MeshInstance3D.new()
	var hs: = SphereMesh.new()
	hs.radius = 0.23
	hs.height = 0.3
	hair.mesh = hs
	var hair_mat: = StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.08, 0.06, 0.05) if abs(hash(npc_id)) % 3 != 0 else Color(0.3, 0.22, 0.14)
	hair.material_override = hair_mat
	hair.position = Vector3(0, 1.97, 0.03)
	hair.scale = Vector3(1.0, 0.7, 1.0)
	add_child(hair)

func _add_hat(kind: String, color: Color) -> void :
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = color
	if kind == "brim":
		var brim: = MeshInstance3D.new()
		var bc: = CylinderMesh.new()
		bc.top_radius = 0.34
		bc.bottom_radius = 0.34
		bc.height = 0.05
		brim.mesh = bc
		brim.material_override = mat
		brim.position = Vector3(0, 2.02, 0)
		add_child(brim)
		var dome: = MeshInstance3D.new()
		var ds: = SphereMesh.new()
		ds.radius = 0.16
		ds.height = 0.22
		dome.mesh = ds
		dome.material_override = mat
		dome.position = Vector3(0, 2.06, 0)
		add_child(dome)
	elif kind == "cap":
		var cap: = MeshInstance3D.new()
		var cc: = CylinderMesh.new()
		cc.top_radius = 0.23
		cc.bottom_radius = 0.24
		cc.height = 0.12
		cap.mesh = cc
		cap.material_override = mat
		cap.position = Vector3(0, 2.04, 0)
		add_child(cap)
		var brim: = MeshInstance3D.new()
		var bb: = BoxMesh.new()
		bb.size = Vector3(0.3, 0.03, 0.18)
		brim.mesh = bb
		brim.material_override = mat
		brim.position = Vector3(0, 2.0, 0.28)
		add_child(brim)
	else:
		var band: = MeshInstance3D.new()
		var bc: = CylinderMesh.new()
		bc.top_radius = 0.235
		bc.bottom_radius = 0.235
		bc.height = 0.07
		band.mesh = bc
		band.material_override = mat
		band.position = Vector3(0, 1.92, 0)
		add_child(band)

func _update_label_fade() -> void :


	if _label == null:
		return
	var cam: = get_viewport().get_camera_3d()
	if cam == null:
		return
	var dist: = global_position.distance_to(cam.global_position)
	if _vis_ok:
		_vis.set_far(dist > TrenchesStreetKit.HOT_RANGE)
	# v1.2: named cast shows names up to 14 m, gang/police 10 m, pedestrians only 6 m
	var max_d: = 14.0 if is_named else (10.0 if (is_police or gang_id != "") else 6.0)
	if dist > max_d:
		_label.visible = false
	else:
		_label.visible = true
		_label.modulate = Color(1, 1, 1, clampf((max_d - dist) / (max_d * 0.4), 0.0, 1.0))

func _face_player_if_near(delta: float) -> void :

	var scene: = get_tree().current_scene
	if scene == null:
		return
	var player: = scene.get("player_node") as Node3D
	if player == null:
		return
	var pd: = player.global_position - global_position
	if pd.length() >= 6.0:
		return
	pd.y = 0.0
	if pd.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2( - pd.x, - pd.z), clampf(delta * 6.0, 0.0, 1.0))

func _pick_walk_target() -> void :

	var base: = work_pos if work_pos != Vector3.ZERO else home_pos
	walk_target = base + Vector3(randf_range(-15.0, 15.0), 0, randf_range(-2.0, 2.0))
	walk_target.z = _sidewalk_z(walk_target.z)

func _physics_process(delta: float) -> void :
	_update_label_fade()



	if bleeding and state not in ["dead", "unconscious"]:
		_bleed_accum += _bleed_rate * delta
		var lost: = int(_bleed_accum)
		if lost > 0:
			_bleed_accum -= float(lost)
			health -= lost
		if health <= 0:
			bleeding = false
			if is_named or is_police:
				state = "unconscious"
				_recover_timer = 120.0
				_go_down()
				_twitch_timer = 2.0
				Game.emit_signal("toast", "%s bled out and went down." % display_name)
			else:
				state = "dead"
				_fade_timer = 10.0
				_go_down()
				_twitch_timer = 2.0
				Game.emit_signal("toast", "A pedestrian bled out. That's murder — the whole city will hear about it.")
			return
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = 0.5
			if effects != null:
				effects.blood_trail(global_position)

	if _flinch_timer > 0.0:
		_flinch_timer -= delta
		if _mesh != null:
			_mesh.position.z = randf_range(-0.08, 0.08) * (_flinch_timer / 0.5)

	if state == "crawl":
		_walk_toward(home_pos, delta)
		_animate_limbs(delta, false)
		if _arm_r != null:
			_arm_r.rotation.x = 1.2
		return
	if state in ["dead", "unconscious"]:
		_handle_down_state(delta)
		return
	if anchored:

		velocity = Vector3.ZERO
		_animate_limbs(delta, false)
		_face_player_if_near(delta)
		return
	_anim_time += delta
	var player: Node3D = get_tree().current_scene.get("player_node") if get_tree().current_scene != null else null
	if is_police:
		_police_update(delta, player)
		_animate_limbs(delta, state == "chase" or state == "walk")
		return
	if is_enemy and not is_police:
		_enemy_update(delta, player)
		_animate_limbs(delta, state == "chase" or state == "walk")
		return

	if _react(delta, player):
		_animate_limbs(delta, true)
		return
	var hour: int = Game.date_parts()["hour"]
	var anchor: = work_pos
	if hour < 6 or hour >= 22:
		anchor = home_pos
	elif hour >= 17:
		anchor = (home_pos + work_pos) * 0.5
	_retarget_timer -= delta
	if global_position.distance_to(walk_target) < 1.0 or _retarget_timer <= 0.0:
		_retarget_timer = randf_range(4.0, 9.0)
		walk_target = anchor + Vector3(randf_range(-12.0, 12.0), 0, randf_range(-2.0, 2.0))
		walk_target.z = _sidewalk_z(walk_target.z)
	_walk_toward(walk_target, delta)
	_animate_limbs(delta, state == "walk")

# v1.3 NPC reactions (NpcBrain): greet / ignore / nervous / flee / call police, with a
# short bark over the head. Checked once a second near the player; barks rate-limited.
var _react_timer: = 0.0
var _bark_cooldown: = 0.0
var _flee_timer: = 0.0
var _bark: Label3D = null
var _bark_timer: = 0.0
static var _police_call_cooldown_until: = 0

func _say(line: String) -> void:
	if _bark == null:
		_bark = Label3D.new()
		_bark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bark.font_size = 44
		_bark.pixel_size = 0.008
		_bark.outline_size = 10
		_bark.modulate = Color(1, 0.96, 0.85)
		_bark.position = Vector3(0, 2.35, 0)
		_bark.no_depth_test = true
		add_child(_bark)
	_bark.text = line
	_bark.visible = true
	_bark_timer = 2.8

func _react(delta: float, player: Node3D) -> bool:
	if _bark_timer > 0.0:
		_bark_timer -= delta
		if _bark_timer <= 0.0 and _bark != null:
			_bark.visible = false
	_bark_cooldown = maxf(0.0, _bark_cooldown - delta)
	if _flee_timer > 0.0 and player != null:
		_flee_timer -= delta
		var away: = global_position - player.global_position
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3(1, 0, 0)
		_walk_toward(global_position + away.normalized() * 4.0, delta)
		velocity = velocity.normalized() * 3.6
		move_and_slide()
		return true
	_react_timer -= delta
	if _react_timer > 0.0 or player == null or not (is_named or is_pedestrian):
		return false
	_react_timer = 1.0
	var dist: = global_position.distance_to(player.global_position)
	if dist > 6.0:
		return false
	var wpn: = String(player.get("current_weapon")) if player.get("current_weapon") != null else "none"
	var armed: = wpn != "none" and String(GameData.WEAPONS.get(wpn, {}).get("kind", "")) == "gun"
	var res: = NpcBrain.reaction(npc_id, Game.active, {"weapon_out": armed, "hour": int(Game.date_parts()["hour"]), "distance": dist})
	var kind: = String(res["reaction"])
	if kind in ["flee", "call_police"]:
		_flee_timer = 5.0
		if kind == "call_police" and int(Game.world.get("minutes", 0)) >= _police_call_cooldown_until:
			_police_call_cooldown_until = int(Game.world.get("minutes", 0)) + 60
			Game.add_heat(1, "%s called the police" % display_name)
			Game.emit_signal("toast", "%s is on the phone with 911." % display_name)
		_say(String(res["line"]))
		Bus.publish("npc_reaction", {"npc": npc_id, "reaction": kind, "line": String(res["line"])})
		return true
	if _bark_cooldown <= 0.0 and dist < 4.0:
		_bark_cooldown = 14.0
		_say(String(res["line"]))
		Bus.publish("npc_reaction", {"npc": npc_id, "reaction": kind, "line": String(res["line"])})
	if kind == "nervous" and dist < 3.0:
		_flee_timer = 1.5
		return true
	return false

func _animate_limbs(delta: float, walking: bool) -> void :
	if _vis_ok:
		if state in ["dead", "unconscious"]:
			return
		var hs: = Vector2(velocity.x, velocity.z).length()
		_vis.set_motion(hs if walking or state == "chase" else 0.0, delta)
		return
	if _arm_l == null:
		return
	if walking:
		_mesh.position.y = 1.15
		if _head != null:
			_head.position.y = 1.85
		var s: = sin(_anim_time * 7.0) * 0.55
		_arm_l.rotation.x = s
		_arm_r.rotation.x = - s
		_leg_l.rotation.x = - s * 0.7
		_leg_r.rotation.x = s * 0.7
	else:
		var bob: = sin(_anim_time * 2.0) * 0.015
		_mesh.position.y = 1.15 + bob
		if _head != null:
			_head.position.y = 1.85 + bob
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))

func _walk_toward(target: Vector3, delta: float) -> void :
	var dir: Vector3 = target - global_position
	dir.y = 0.0
	if dir.length() < 0.3:
		velocity = Vector3.ZERO
		state = "idle"
		return
	state = "walk"
	dir = dir.normalized()
	velocity = dir * walk_speed
	rotation.y = atan2( - dir.x, - dir.z)
	var before: = global_position
	move_and_slide()
	# v1.3 bug sweep: NPCs used to keep walking into a wall until their 4-9 s retarget.
	# If we moved less than a fifth of what we asked for, count it; 0.6 s stuck -> new target.
	if global_position.distance_to(before) < walk_speed * delta * 0.2:
		_stuck_time += delta
		if _stuck_time > 0.6:
			_stuck_time = 0.0
			_retarget_timer = 0.0
			walk_target = global_position + Vector3(randf_range(-6.0, 6.0), 0, -signf(dir.z) * randf_range(1.0, 3.0))
			stuck_recoveries += 1
	else:
		_stuck_time = 0.0

func _enemy_update(delta: float, player: Node3D) -> void :



	_enemy_cooldown -= delta
	if player == null:
		_walk_toward(walk_target, delta)
		return

	if Game.has_truce(gang_id):
		is_enemy = false
		state = "idle"
		return
	var on_their_turf: = Game.turf_holder(Game.current_district) == gang_id
	var heat: = int(Game.active_char()["heat"])
	if not on_their_turf and heat < 3:

		_retarget_timer -= delta
		if global_position.distance_to(walk_target) < 1.0 or _retarget_timer <= 0.0:
			_retarget_timer = randf_range(5.0, 10.0)
			_pick_walk_target()
		_walk_toward(walk_target, delta)
		return
	state = "chase"
	var dir: Vector3 = player.global_position - global_position
	dir.y = 0.0
	if dir.length() < 1.6:
		velocity = Vector3.ZERO
		if _enemy_cooldown <= 0.0:
			_enemy_cooldown = 2.0
			var c: = Game.active_char()
			var hp: = int(c["skills"]["health"])
			c["skills"]["health"] = maxi(5, hp - 5)
			Game.emit_signal("toast", "Jumped by %s! Health %d." % [display_name, int(c["skills"]["health"])])
			Game.add_heat(0, "jumped")
		return
	_walk_toward(player.global_position, delta)
	velocity = velocity * 1.7

func _police_update(delta: float, player: Node3D) -> void :
	var heat: = int(Game.active_char()["heat"])



	var detect_r: = Game.police_detection_radius()
	if player != null and global_position.distance_to(player.global_position) > detect_r:
		if heat < 2:
			pass
		else:

			state = "walk"
			_walk_toward(walk_target, delta)
			return
	if player == null or heat < 2:

		_retarget_timer -= delta
		if global_position.distance_to(walk_target) < 1.0 or _retarget_timer <= 0.0:
			_retarget_timer = randf_range(5.0, 10.0)
			_pick_walk_target()
		_walk_toward(walk_target, delta)
		return

	state = "chase"
	var dir: Vector3 = player.global_position - global_position
	dir.y = 0.0
	if dir.length() < 1.6:

		velocity = Vector3.ZERO
		if heat >= 2:
			var crimes: = ["shoplift", "pickpocket", "car_theft", "robbery", "assault"]
			var worst: = "shoplift"
			for lg in Game.ledger:
				if String(lg.get("type", "")) == "CRIME":
					var cid: String = lg["data"].get("crime", "shoplift")
					if crimes.find(cid) > crimes.find(worst):
						worst = cid
			JailSystem.arrest(worst)
			Game.emit_signal("toast", "Busted. The police take you in.")
			state = "idle"
		return
	_walk_toward(player.global_position, delta * 1.0)
	velocity = velocity * 1.9

func _handle_down_state(delta: float) -> void :

	if _twitch_timer > 0.0:
		_twitch_timer -= delta
		if _mesh != null:
			_mesh.position.x = randf_range(-0.05, 0.05)
			_mesh.position.y = 1.15 + randf_range(-0.03, 0.03)
		if _twitch_timer <= 0.0 and _mesh != null:
			_mesh.position = Vector3(0, 1.15, 0)
	if state == "unconscious":
		_recover_timer -= delta
		if _recover_timer <= 0.0:
			state = "idle"
			health = 60
			bleeding = false
			rotation = Vector3.ZERO
			if _vis_ok:
				_vis.set_down(false)
			else:
				_mesh.visible = true
			Game.emit_signal("toast", "%s gets back up, shaken." % display_name)
	elif state == "dead":
		_fade_timer -= delta
		if _fade_timer <= 0.0:
			queue_free()

func take_damage(amount: int, _attacker: Node3D) -> Dictionary:



	if state in ["dead", "unconscious"]:
		return {"down": false, "killed": false}



	if health - amount <= 0 and Game.is_story_protected(npc_id):
		var blocked: Dictionary = Game.attempt_paradox(npc_id, "kill")
		return {"down": false, "killed": false, "blocked": true, "msg": String(blocked.get("msg", ""))}
	health -= amount

	_flinch_timer = 0.25 if amount < 40 else 0.5
	if _vis_ok and health > 0:
		_vis.action("hitrecieve")
	if health <= 0:
		if is_named or is_police:



			state = "unconscious"
			_recover_timer = 120.0
			_go_down()
			_twitch_timer = 2.0
			Game.emit_signal("toast", "%s is down. The block saw it." % display_name)
			if is_boss:


				emit_signal("boss_down", self)
			return {"down": true, "killed": false}
		state = "dead"
		_fade_timer = 10.0
		_go_down()
		_twitch_timer = 2.0
		Game.emit_signal("toast", "A pedestrian is down. That's murder — the whole city will hear about it.")
		return {"down": true, "killed": true}



	if health < 50:
		bleeding = true
		_bleed_rate = 1.0 + float(amount) / 50.0
	if health < 25:
		state = "crawl"
		walk_speed = 0.5
		_pick_walk_target()
		return {"down": false, "killed": false, "crawling": true}

	state = "flee"
	_pick_walk_target()
	walk_speed = 3.0
	return {"down": false, "killed": false}

func talk_line() -> String:
	return AvaLite.greeting(npc_id, Game.active_char())

func is_interactable() -> bool:
	return state not in ["dead", "unconscious", "chase"]
