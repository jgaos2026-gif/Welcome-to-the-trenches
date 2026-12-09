class_name TrenchNPC
extends CharacterBody3D
## NPCs (GDD §15): named cast, neighbours, street population, police.
## Deterministic schedules + state machines carry the base life; AVA-Lite only
## proposes dialogue. NPCs never write the Ledger — only the GAME systems do.

signal talked_to(npc)
signal boss_down(npc)

var npc_id := ""
var display_name := "Neighbor"
var role := ""
var is_named := false
var is_police := false
var is_pedestrian := false
var gang_id := ""  # gang affiliation (v1.1): "" = unaffiliated
var is_enemy := false  # rival gang / grudge: hunts the player on its turf
var is_boss := false  # named gang boss: 300 health, big turf consequences
var health := 100
var voice := "male"  # male / female / kid / old — the scream voice (23:38 CST)
var bleeding := false  # wounded NPCs bleed out over time (23:38 CST)
var _bleed_rate := 0.0
var _bleed_accum := 0.0
var _flinch_timer := 0.0  # hit reaction: a quick jolt (23:38 CST)
var _twitch_timer := 0.0  # death: the body twitches, then stillness
var _trail_timer := 0.0  # blood trail while a wounded NPC moves
static var effects: TrenchesEffects = null  # set by main (blood trails)
var state := "idle"  # idle, walk, talk, flee, chase, crawl, unconscious, dead
var home_pos := Vector3.ZERO
var work_pos := Vector3.ZERO
var walk_target := Vector3.ZERO
var walk_speed := 1.2
var anchored := false  # true when placed inside an interior (no wandering)
var _retarget_timer := 0.0
var _recover_timer := 0.0
var _fade_timer := 0.0
var _anim_time := 0.0
var _move_blend := 0.0  # v1.4.0: limb-swing blend (0 idle, 1 walk, 1.5 chase), lerped per frame
var _prev_yaw := 0.0  # v1.4.0: turn-lean tracking
var _was_enemy := false  # v1.4.0: gang-hostility flip detection (trace once per flip)
var _enemy_cooldown := 0.0
var _mesh: MeshInstance3D
var _head: MeshInstance3D
var _label: Label3D
var _area: Area3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: MeshInstance3D
var _leg_r: MeshInstance3D

func set_gang(gid: String) -> void:
	# Gang colors on the body: members wear their gang's color. Enemy
	# status is the player's standing with them (rival gang, or a
	# personal grudge of 50+).
	gang_id = gid
	var g := GameData.gang_by_id(gid)
	if not g.is_empty() and _mesh != null and not is_police:
		(_mesh.material_override as StandardMaterial3D).albedo_color = g["color"]
	var rels: Dictionary = Game.active_char().get("relationships", {})
	var r: Dictionary = rels.get(npc_id, {})
	is_enemy = int(r.get("enemy", 0)) >= 50 or (String(Game.active_char().get("gang", "")) != "" and String(Game.active_char().get("gang", "")) != gid)
	if Game.has_truce(gid):
		is_enemy = false  # a truced gang is not hostile
	# v1.4.0 ABC×XYZ — a flip into hostility is a decision event: trace
	# it once per flip (never per frame) and let the Watcher assess it.
	# The NPC's own grudge is first-hand (A), so provenance is witnessed.
	if is_enemy and not _was_enemy:
		Game.abc_observe("gang_hostile", {
			"actor": npc_id, "other": Game.active,
			"relationship": {"friend": 0, "enemy": int(r.get("enemy", 0))},
			"observation": "witnessed",
			"context": "grudge hit 50 — went hostile toward the player",
			"gang": gid, "position": global_position,
			"facts": ["enemy 50+"], "unknowns": ["whether the player meant the slight"],
		})
	_was_enemy = is_enemy

func set_boss() -> void:
	# A named gang boss: 300 health, reads bigger, placed on their turf.
	is_boss = true
	health = 300
	scale = scale * Vector3(1.15, 1.12, 1.15)

func setup(p_id: String, p_name: String, p_role: String, color: Color, p_named: bool, p_police: bool, p_home: Vector3, p_work: Vector3) -> void:
	npc_id = p_id
	display_name = p_name
	role = p_role
	is_named = p_named
	is_police = p_police
	is_pedestrian = not p_named and not p_police
	# The scream voice (23:38 CST): the named cast by role, pedestrians
	# by a deterministic hash of the id (so the same NPC always sounds
	# like the same person).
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
	# Distinct silhouette per person (deterministic by id): height 0.92-1.08,
	# width 0.90-1.10. Police read taller and broader.
	var hvar := 0.92 + float(abs(hash(npc_id)) % 17) / 100.0
	var wvar := 0.90 + float(abs(hash(npc_id)) % 21) / 100.0
	if p_police:
		hvar = maxf(hvar, 1.02)
		wvar = maxf(wvar, 1.02)
	scale = Vector3(wvar, hvar, wvar)
	# Body: torso capsule (shirt color), legs (pants), arms (swing when walking).
	# Distinct clothing per person; no photographic faces, no real likenesses.
	_mesh = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.1
	_mesh.mesh = cap
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.10, 0.15, 0.45) if p_police else color
	_mesh.material_override = mat
	_mesh.position = Vector3(0, 1.15, 0)
	add_child(_mesh)
	var pants := Color(0.15, 0.16, 0.20) if not p_police else Color(0.10, 0.15, 0.45)
	for side in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.16, 0.7, 0.18)
		leg.mesh = lb
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = pants
		leg.material_override = lmat
		leg.position = Vector3(0.14 * side, 0.35, 0)
		add_child(leg)
		var shoe := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.18, 0.1, 0.32)
		shoe.mesh = sb
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.08, 0.08, 0.09)
		shoe.material_override = smat
		shoe.position = Vector3(0.14 * side, 0.05, 0.06)
		add_child(shoe)
		if side < 0.0:
			_leg_l = leg
		else:
			_leg_r = leg
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.42 * side, 1.55, 0)
		add_child(pivot)
		var arm := MeshInstance3D.new()
		var ab := BoxMesh.new()
		ab.size = Vector3(0.13, 0.65, 0.15)
		arm.mesh = ab
		var amat := StandardMaterial3D.new()
		amat.albedo_color = _skin_tone(npc_id) if not p_police else Color(0.10, 0.15, 0.45)
		arm.material_override = amat
		arm.position = Vector3(0, -0.32, 0)
		pivot.add_child(arm)
		if side < 0.0:
			_arm_l = pivot
		else:
			_arm_r = pivot
	# Head.
	# Skin tone: deterministic palette by npc_id (same tone on the face
	# and the arms). Faces are cheap primitives on the -Z face side:
	# eyes, nose, mouth, hair (hair skipped for police — the cap covers).
	var skin := _skin_tone(npc_id)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	head.mesh = sph
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = skin
	head.material_override = hmat
	head.position = Vector3(0, 1.85, 0)
	add_child(head)
	_head = head
	_add_face(skin, p_police)
	# Headwear: Don Mateo's brim hat, police cap, Ellis's headband.
	if npc_id == "don_mateo":
		_add_hat("brim", Color(0.45, 0.35, 0.20))
	elif p_police:
		_add_hat("cap", Color(0.08, 0.12, 0.35))
	elif npc_id == "ellis":
		_add_hat("band", Color(0.75, 0.15, 0.15))
	# Name label. P2: names sit on their own layer above the street-sign
	# band (y 2.6) so a name never draws over a sign; the +0.6 stagger
	# on odd-hash ids keeps two neighbouring NPCs' names apart too.
	_label = Label3D.new()
	_label.text = p_name
	_label.font_size = 48
	_label.pixel_size = 0.01
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var label_y := 3.3 + (0.6 if abs(hash(npc_id)) % 2 == 1 else 0.0)
	_label.position = Vector3(0, label_y, 0)
	_label.modulate = Color(1, 1, 1, 0.9)
	add_child(_label)
	# Collision body + raycast target area.
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	collision_layer = 4
	collision_mask = 1
	_area = Area3D.new()
	var ashape := CollisionShape3D.new()
	ashape.shape = capsule
	ashape.position = Vector3(0, 0.9, 0)
	_area.add_child(ashape)
	_area.collision_layer = 4
	_area.collision_mask = 0
	add_child(_area)
	_pick_walk_target()

func _skin_tone(npc_id: String) -> Color:
	# Deterministic skin-tone palette (5 tones), picked by npc_id hash.
	var tones: Array = [
		Color(0.92, 0.76, 0.62),
		Color(0.85, 0.65, 0.50),
		Color(0.72, 0.52, 0.38),
		Color(0.58, 0.40, 0.28),
		Color(0.42, 0.30, 0.22),
	]
	return tones[abs(hash(npc_id)) % tones.size()] as Color

func _add_face(skin: Color, is_police: bool) -> void:
	# Eyes, nose, mouth on the -Z face side; hair on top/back. Cheap
	# primitives, shared materials where possible.
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.06)
	for ex in [-0.08, 0.08]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.025
		es.height = 0.05
		eye.mesh = es
		eye.material_override = dark
		eye.position = Vector3(ex, 1.89, -0.20)
		add_child(eye)
	var nose := MeshInstance3D.new()
	var nb := BoxMesh.new()
	nb.size = Vector3(0.04, 0.06, 0.05)
	nose.mesh = nb
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = skin.darkened(0.15)
	nose.material_override = nose_mat
	nose.position = Vector3(0, 1.83, -0.22)
	add_child(nose)
	var mouth := MeshInstance3D.new()
	var mb := BoxMesh.new()
	mb.size = Vector3(0.09, 0.015, 0.02)
	mouth.mesh = mb
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.45, 0.20, 0.18)
	mouth.material_override = mmat
	mouth.position = Vector3(0, 1.76, -0.21)
	add_child(mouth)
	if is_police:
		return  # the cap covers the hair
	var hair := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.23
	hs.height = 0.30
	hair.mesh = hs
	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.08, 0.06, 0.05) if abs(hash(npc_id)) % 3 != 0 else Color(0.30, 0.22, 0.14)
	hair.material_override = hair_mat
	hair.position = Vector3(0, 1.97, 0.03)
	hair.scale = Vector3(1.0, 0.7, 1.0)
	add_child(hair)

func _add_hat(kind: String, color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if kind == "brim":
		var brim := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.34
		bc.bottom_radius = 0.34
		bc.height = 0.05
		brim.mesh = bc
		brim.material_override = mat
		brim.position = Vector3(0, 2.02, 0)
		add_child(brim)
		var dome := MeshInstance3D.new()
		var ds := SphereMesh.new()
		ds.radius = 0.16
		ds.height = 0.22
		dome.mesh = ds
		dome.material_override = mat
		dome.position = Vector3(0, 2.06, 0)
		add_child(dome)
	elif kind == "cap":
		var cap := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.23
		cc.bottom_radius = 0.24
		cc.height = 0.12
		cap.mesh = cc
		cap.material_override = mat
		cap.position = Vector3(0, 2.04, 0)
		add_child(cap)
		var brim := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.3, 0.03, 0.18)
		brim.mesh = bb
		brim.material_override = mat
		brim.position = Vector3(0, 2.0, 0.28)
		add_child(brim)
	else:  # headband
		var band := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.235
		bc.bottom_radius = 0.235
		bc.height = 0.07
		band.mesh = bc
		band.material_override = mat
		band.position = Vector3(0, 1.92, 0)
		add_child(band)

func _update_label_fade() -> void:
	# Name labels: full alpha under 12 m, fading to 0 at 25 m, hidden
	# past that — labels must never pile up into a jumble at distance.
	if _label == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var dist := global_position.distance_to(cam.global_position)
	if dist > 25.0:
		_label.visible = false
	else:
		_label.visible = true
		_label.modulate = Color(1, 1, 1, clampf((25.0 - dist) / 13.0, 0.0, 1.0))

func _face_player_if_near(delta: float) -> void:
	# Anchored NPCs (shopkeepers) face the player when near.
	var scene := get_tree().current_scene
	if scene == null:
		return
	var player := scene.get("player_node") as Node3D
	if player == null:
		return
	var pd := player.global_position - global_position
	if pd.length() >= 6.0:
		return
	pd.y = 0.0
	if pd.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-pd.x, -pd.z), clampf(delta * 6.0, 0.0, 1.0))

func _pick_walk_target() -> void:
	# Wander the sidewalks near work/home.
	var base := work_pos if work_pos != Vector3.ZERO else home_pos
	walk_target = base + Vector3(randf_range(-15.0, 15.0), 0, randf_range(-2.0, 2.0))
	walk_target.z = clampf(walk_target.z, -6.5, 6.5)

func _physics_process(delta: float) -> void:
	_update_label_fade()
	# Bleed-out (23:38 CST): a wounded NPC loses health over time and
	# can die from bleeding if untreated; a crawling or fleeing wounded
	# NPC leaves a blood trail.
	if bleeding and state not in ["dead", "unconscious"]:
		_bleed_accum += _bleed_rate * delta
		var lost := int(_bleed_accum)
		if lost > 0:
			_bleed_accum -= float(lost)
			health -= lost
		if health <= 0:
			bleeding = false
			if is_named or is_police:
				state = "unconscious"
				_recover_timer = 120.0
				rotation = Vector3(0, rotation.y, 1.5708)
				_twitch_timer = 2.0
				Game.emit_signal("toast", "%s bled out and went down." % display_name)
			else:
				state = "dead"
				_fade_timer = 10.0
				rotation = Vector3(0, rotation.y, 1.5708)
				_twitch_timer = 2.0
				Game.emit_signal("toast", "A pedestrian bled out. That's murder — the whole city will hear about it.")
			return
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = 0.5
			if effects != null:
				effects.blood_trail(global_position)
	# Hit reaction: a quick jolt (flinch) that decays.
	if _flinch_timer > 0.0:
		_flinch_timer -= delta
		if _mesh != null:
			_mesh.position.z = randf_range(-0.08, 0.08) * (_flinch_timer / 0.5)
	# A crawling NPC (health < 25) drags itself toward home, slow.
	if state == "crawl":
		_walk_toward(home_pos, delta)
		_animate_limbs(delta, false)
		if _arm_r != null:
			_arm_r.rotation.x = 1.2  # clutching the wound
		return
	if state in ["dead", "unconscious"]:
		_handle_down_state(delta)
		return
	if anchored:
		# Placed inside an interior (e.g. Rosa behind her counter): stand still.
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
	# Schedule: work in the day, home at night, street in the evening.
	var hour: int = Game.date_parts()["hour"]
	var anchor := work_pos
	if hour < 6 or hour >= 22:
		anchor = home_pos
	elif hour >= 17:
		anchor = (home_pos + work_pos) * 0.5
	_retarget_timer -= delta
	if global_position.distance_to(walk_target) < 1.0 or _retarget_timer <= 0.0:
		# v1.4.0: the Watcher drives movement intent — an NPC whose
		# gang was watched gathers toward the event, everyone else
		# disperses away from it. One-shot per event (take_npc_intent
		# consumes it for this NPC); otherwise the usual random target.
		var intent: Dictionary = Game.take_npc_intent(npc_id, gang_id, global_position)
		if not intent.is_empty():
			_retarget_timer = randf_range(4.0, 9.0)
			walk_target = Vector3(intent.get("target", global_position))
			walk_target.z = clampf(walk_target.z, -6.5, 6.5)
		else:
			_retarget_timer = randf_range(4.0, 9.0)
			walk_target = anchor + Vector3(randf_range(-12.0, 12.0), 0, randf_range(-2.0, 2.0))
			walk_target.z = clampf(walk_target.z, -6.5, 6.5)
	_walk_toward(walk_target, delta)
	_animate_limbs(delta, state == "walk")

func _animate_limbs(delta: float, walking: bool) -> void:
	if _arm_l == null:
		return
	# v1.4.0: movement blend — 0 idle, 1 walk, 1.5 chase — lerped at
	# 6/s so limbs ease in and out instead of snapping, and turn lean
	# from the yaw rate (clamped ±0.15 rad) so NPCs lean into turns.
	var want := 1.5 if state == "chase" else (1.0 if walking else 0.0)
	_move_blend = lerpf(_move_blend, want, clampf(delta * 6.0, 0.0, 1.0))
	var yaw_rate := 0.0
	if delta > 0.0001:
		yaw_rate = angle_difference(rotation.y, _prev_yaw) / delta
	_prev_yaw = rotation.y
	if _mesh != null:
		_mesh.rotation.z = clampf(-yaw_rate * 0.03, -0.15, 0.15)
	if walking:
		_mesh.position.y = 1.15
		if _head != null:
			_head.position.y = 1.85
		var s := sin(_anim_time * 7.0) * 0.55 * clampf(_move_blend, 0.0, 1.5)
		_arm_l.rotation.x = s
		_arm_r.rotation.x = -s
		_leg_l.rotation.x = -s * 0.7
		_leg_r.rotation.x = s * 0.7
	else:
		var bob := sin(_anim_time * 2.0) * 0.015
		_mesh.position.y = 1.15 + bob
		if _head != null:
			_head.position.y = 1.85 + bob
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))

func _walk_toward(target: Vector3, delta: float) -> void:
	var dir: Vector3 = target - global_position
	dir.y = 0.0
	if dir.length() < 0.3:
		velocity = Vector3.ZERO
		state = "idle"
		return
	state = "walk"
	dir = dir.normalized()
	velocity = dir * walk_speed
	# v1.4.0: smooth turn — ease toward the heading at 8/s instead of
	# snapping the facing on the frame the target changes.
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 8.0, 0.0, 1.0))
	move_and_slide()

func _enemy_update(delta: float, player: Node3D) -> void:
	# Rivals hunt the player on their own turf, or when the heat is up.
	# On the catch they jump you: -5 health per hit (2s cooldown, never
	# below 5 — they leave you on the ground, they don't kill you).
	_enemy_cooldown -= delta
	if player == null:
		_walk_toward(walk_target, delta)
		return
	# A truced gang never hunts the player, whatever the turf.
	if Game.has_truce(gang_id):
		is_enemy = false
		state = "idle"
		return
	var on_their_turf := Game.turf_holder(Game.current_district) == gang_id
	var heat := int(Game.active_char()["heat"])
	if not on_their_turf and heat < 3:
		# Not their ground and no heat: patrol like anyone else.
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
			var c := Game.active_char()
			var hp := int(c["skills"]["health"])
			c["skills"]["health"] = maxi(5, hp - 5)
			Game.emit_signal("toast", "Jumped by %s! Health %d." % [display_name, int(c["skills"]["health"])])
			Game.add_heat(0, "jumped")  # refreshes the heat clock, no stars
		return
	_walk_toward(player.global_position, delta)
	velocity = velocity * 1.7  # rivals run

func _police_update(delta: float, player: Node3D) -> void:
	var heat := int(Game.active_char()["heat"])
	# Detection radius: 25m, 15m in fog, modified by outfit tags
	# (banger +20%, formal -10%, worker -5%). Outside it, the police
	# cannot pick you out of the crowd even when the heat is up.
	var detect_r := Game.police_detection_radius()
	if player != null and global_position.distance_to(player.global_position) > detect_r:
		if heat < 2:
			pass
		else:
			# Out of sight: lose the trail, patrol instead of chasing.
			state = "walk"
			_walk_toward(walk_target, delta)
			return
	if player == null or heat < 2:
		# Patrol the street.
		_retarget_timer -= delta
		if global_position.distance_to(walk_target) < 1.0 or _retarget_timer <= 0.0:
			_retarget_timer = randf_range(5.0, 10.0)
			_pick_walk_target()
		_walk_toward(walk_target, delta)
		return
	# Respond: chase the player.
	state = "chase"
	var dir: Vector3 = player.global_position - global_position
	dir.y = 0.0
	if dir.length() < 1.6:
		# Caught: arrest.
		velocity = Vector3.ZERO
		if heat >= 2:
			var crimes := ["shoplift", "pickpocket", "car_theft", "robbery", "assault"]
			var worst := "shoplift"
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
	velocity = velocity * 1.9  # police run

func _handle_down_state(delta: float) -> void:
	# Death: the body twitches for 2s, then stillness (23:38 CST).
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
			_mesh.visible = true
			Game.emit_signal("toast", "%s gets back up, shaken." % display_name)
	elif state == "dead":
		_fade_timer -= delta
		if _fade_timer <= 0.0:
			queue_free()

func take_damage(amount: int, _attacker: Node3D) -> Dictionary:
	# Returns {"down": bool, "killed": bool, "blocked": bool}. Crime
	# recording is the CALLER's job (weapons/car systems) — this function
	# only changes NPC state.
	if state in ["dead", "unconscious"]:
		return {"down": false, "killed": false}
	# GRANDFATHER QUARANTINE (the time-travel packet): lethal damage to
	# a story-protected NPC is blocked by the braid — the attempt is
	# quarantined in the ledger and the player is told plainly.
	if health - amount <= 0 and Game.is_story_protected(npc_id):
		var blocked: Dictionary = Game.attempt_paradox(npc_id, "kill")
		return {"down": false, "killed": false, "blocked": true, "msg": String(blocked.get("msg", ""))}
	health -= amount
	# Hit reactions (23:38 CST): flinch on any hit, stagger on a big one.
	_flinch_timer = 0.25 if amount < 40 else 0.5
	if health <= 0:
		if is_named or is_police:
			# Named people and police fall unconscious — they recover, and the
			# assault is still on your record. (Killing a named character
			# would break the story chain; the Ledger remembers the assault.)
			state = "unconscious"
			_recover_timer = 120.0  # real seconds until they get back up
			rotation = Vector3(0, rotation.y, 1.5708)
			_twitch_timer = 2.0  # the body twitches, then stillness
			Game.emit_signal("toast", "%s is down. The block saw it." % display_name)
			if is_boss:
				# Beating a boss is a game event: main listens for it and
				# shifts territory + respect (Blue→Gold rank feed).
				emit_signal("boss_down", self)
			return {"down": true, "killed": false}
		state = "dead"
		_fade_timer = 10.0
		rotation = Vector3(0, rotation.y, 1.5708)
		_twitch_timer = 2.0
		Game.emit_signal("toast", "A pedestrian is down. That's murder — the whole city will hear about it.")
		return {"down": true, "killed": true}
	# Injury states (23:38 CST): wounded NPCs limp, clutch the wound,
	# bleed out over time, and can die from bleeding if untreated.
	# Health < 50: bleeding (1 + damage/50 per second). Health < 25: crawl.
	if health < 50:
		bleeding = true
		_bleed_rate = 1.0 + float(amount) / 50.0
	if health < 25:
		state = "crawl"
		walk_speed = 0.5
		_pick_walk_target()
		return {"down": false, "killed": false, "crawling": true}
	# Hurt: flee.
	state = "flee"
	_pick_walk_target()
	walk_speed = 3.0
	return {"down": false, "killed": false}

func talk_line() -> String:
	return AvaLite.greeting(npc_id, Game.active_char())

func is_interactable() -> bool:
	return state not in ["dead", "unconscious", "chase"]
