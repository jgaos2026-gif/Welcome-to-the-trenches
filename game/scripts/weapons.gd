class_name Weapons
extends RefCounted
## Weapons (generalized, John 23:36 + 23:38 CST): the full arsenal —
## pistols, SMGs, shotguns, rifles (AK variants), sniper, bazooka/RPG,
## grenades, sticky bombs, molotovs, swords (katana/machete) + knives +
## bats. Each weapon is a WeaponData record in GameData.WEAPONS; the
## player-owned instance's attachments + upgrades fold in via
## Game.weapon_stats(). NPCs use the same weapons and the same damage
## model — enemies with AKs/bazookas where appropriate.
##
## LOUDNESS/HEAT: loud weapons raise heat faster; suppressors reduce it;
## explosions raise it a lot. Loudness 0 = silent (no heat from noise),
## 1 = +1 heat if witnessed within 30m, 2 = +1 within 40m, 3 = +2 within
## 50m. Explosions: +2 heat, always heard.
##
## BLOOD + SCREAMS (23:38): a hit sprays blood (sized by damage) and the
## target screams (pitch-randomized, male/female/kid/old); a kill screams
## death. Bystanders who see violence scream and call the cops
## (scream_witness). All FX/SFX go through the scene's TrenchesEffects +
## TrenchesSFX nodes, set by main — if they are null (headless tests),
## the logic still runs and the visuals are skipped.
##
## The GAME system sets Heat; AVA never does. Shooting in public is
## witnessed by NPCs nearby.

static var effects: TrenchesEffects = null
static var sfx: TrenchesSFX = null
static var _sticky_bombs: Array = []

static func witnesses_present(shooter_pos: Vector3, npcs: Array, radius: float = 25.0) -> bool:
	for n in npcs:
		if n == null or not is_instance_valid(n):
			continue
		if String(n.get("state", "")) in ["dead", "unconscious"]:
			continue
		if n.global_position.distance_to(shooter_pos) <= radius:
			return true
	return false

static func nearest_named_witness(shooter_pos: Vector3, npcs: Array, radius: float = 25.0) -> Node3D:
	var best: Node3D = null
	var best_d := radius
	for n in npcs:
		if n == null or not is_instance_valid(n):
			continue
		if String(n.get("state", "")) in ["dead", "unconscious"]:
			continue
		if not bool(n.get("named", false)):
			continue
		var d: float = n.global_position.distance_to(shooter_pos)
		if d < best_d:
			best_d = d
			best = n
	return best

static func scream_witness(pos: Vector3, npcs: Array, radius: float = 30.0) -> Dictionary:
	# SCREAMS FEED THE WITNESS SYSTEM: people hear a scream, they call
	# the cops, heat rises. Named NPCs nearby become witnesses.
	var heard := 0
	var called := false
	for n in npcs:
		if n == null or not is_instance_valid(n):
			continue
		if String(n.get("state", "")) in ["dead", "unconscious"]:
			continue
		if n.global_position.distance_to(pos) > radius:
			continue
		heard += 1
		if bool(n.get("named", false)):
			Game.note_witness(String(n.get("npc_id", "")), "scream")
		if not called and randf() < 0.5:
			Game.add_heat(1, "scream heard — someone called it in")
			called = true
	return {"heard": heard, "called_cops": called}

static func aim_assist_target(shooter: Node3D, camera: Camera3D, npcs: Array) -> Node3D:
	# Nearest damageable NPC within 40m and 15 degrees of the aim, smallest
	# angle. The aim-assist magnet in player.gd pulls toward this target.
	var best: Node3D = null
	var best_angle := 15.0
	var fwd := -camera.global_transform.basis.z
	for n in npcs:
		if n == null or not is_instance_valid(n):
			continue
		if String(n.get("state", "")) in ["dead", "unconscious"]:
			continue
		var to_n: Vector3 = n.global_position + Vector3(0, 1.2, 0) - camera.global_position
		if to_n.length() > 40.0:
			continue
		var angle := rad_to_deg(fwd.angle_to(to_n.normalized()))
		if angle < best_angle:
			best_angle = angle
			best = n
	return best

static func try_shoot(shooter: Node3D, camera: Camera3D, npcs: Array, weapon_id: String = "pistol") -> Dictionary:
	var c := Game.active_char()
	var stats: Dictionary = Game.weapon_stats(weapon_id)
	if stats.is_empty():
		return {"ok": false, "msg": "No such weapon."}
	var slot: Dictionary = (c["weapons"] as Dictionary).get(weapon_id, {})
	if not bool(slot.get("owned", false)):
		return {"ok": false, "msg": "No %s. Buy one at a gun shop." % String(stats.get("name", weapon_id))}
	if String(stats.get("kind", "")) == "melee":
		return try_melee(shooter, npcs, weapon_id)
	if String(stats.get("kind", "")) == "throwable":
		return {"ok": false, "msg": "Throw it — don't shoot it."}
	if int(slot.get("mag", 0)) <= 0:
		if sfx != null:
			sfx.play_dry_fire(shooter.global_position)
		return {"ok": false, "msg": "Magazine empty — press R to reload."}
	slot["mag"] = int(slot["mag"]) - 1
	# Spread: the shot deviates by the weapon's spread (accuracy narrows it).
	var spread_rad := deg_to_rad(float(stats.get("spread_deg", 2.0)) * (1.0 - float(stats.get("accuracy", 0.5)) * 0.5))
	var dir := -camera.global_transform.basis.z
	dir = dir.rotated(camera.global_transform.basis.x, randf_range(-spread_rad, spread_rad))
	dir = dir.rotated(camera.global_transform.basis.y, randf_range(-spread_rad, spread_rad))
	var from := camera.global_position
	var to := from + dir * float(stats.get("range", 60.0))
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1 | 4 | 8  # world + NPCs + cars
	query.exclude = [shooter.get_rid()]
	var space := shooter.get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	var result := {"ok": true, "hit": false, "point": to, "target": null, "damage": 0, "weapon": weapon_id}
	if sfx != null:
		sfx.play_gunshot(weapon_id, shooter.global_position)
	if not hit.is_empty():
		result["point"] = hit["position"]
		var collider: Object = hit["collider"]
		if collider != null and collider.has_method("take_damage"):
			var dmg := float(stats.get("damage", 0))
			# Shotgun damage halves beyond 15m.
			if weapon_id in ["shotgun", "sawn_shotgun"] and from.distance_to(hit["position"]) > 15.0:
				dmg *= 0.5
			var res: Dictionary = collider.take_damage(dmg, shooter)
			if bool(res.get("blocked", false)):
				# The braid blocks a paradox kill — no damage, no crime.
				result["blocked"] = true
				return result
			result["hit"] = true
			result["target"] = collider
			result["damage"] = dmg
			# Blood + scream at the hit point, sized by the damage.
			if effects != null:
				effects.blood_spray(hit["position"], dir, dmg)
			if sfx != null and collider.has_method("get"):
				var voice := String(collider.get("voice")) if collider.get("voice") != null else "male"
				if bool(res.get("killed", false)):
					sfx.scream(collider.global_position, voice, "death")
				else:
					sfx.scream(collider.global_position, voice, "pain")
			# The bazooka / launcher explodes on impact (shared system).
			if String(stats.get("kind", "")) == "launcher":
				if effects != null:
					var blast: Dictionary = effects.explode(hit["position"], float(stats.get("blast_radius", 8.0)), float(stats.get("damage", 200.0)), npcs, shooter)
					result["blast"] = blast
				if sfx != null:
					sfx.play_explosion(hit["position"])
					sfx.scream(hit["position"], "male", "panic")
			# Witnesses: anyone nearby sees a gunshot.
			var witnessed := witnesses_present(shooter.global_position, npcs)
			if bool(res.get("killed", false)):
				Game.record_crime("murder", witnessed)
			elif bool(res.get("down", false)) or true:
				Game.record_crime("assault", witnessed)
			# The "weapon seen" clue + the nearest named witness remembers.
			var w := nearest_named_witness(shooter.global_position, npcs)
			if w != null:
				Game.add_clue("weapon")
				Game.note_witness(String(w.npc_id), "gunshot")
			# Bystanders scream when they see violence.
			if sfx != null and witnessed:
				for n in npcs:
					if n != null and is_instance_valid(n) and n != collider and String(n.get("state", "")) not in ["dead", "unconscious"]:
						if n.global_position.distance_to(shooter.global_position) <= 20.0 and randf() < 0.4:
							sfx.scream(n.global_position, String(n.get("voice")) if n.get("voice") != null else "female", "bystander")
							break
		elif collider != null:
			result["hit"] = true  # hit the world — a ricochet.
			if sfx != null and randf() < 0.3:
				sfx.play_ricochet(hit["position"])
	# Loudness / heat: a silenced shot raises no heat from the noise.
	# The silencer flag (pistol) or the suppressor attachment (any gun)
	# drops loudness by 2 (min 0).
	var loudness := int(stats.get("loudness", 1))
	var silenced := bool(c["weapons"].get("silencer", false)) or loudness <= 0
	result["silenced"] = silenced
	if not silenced:
		var heat_radius := 30.0 + 10.0 * float(loudness)
		if witnesses_present(shooter.global_position, npcs, heat_radius):
			var heat_gain := 1 if loudness < 3 else 2
			Game.add_heat(heat_gain, "gunshot heard")
			result["witnessed"] = true
	Game.emit_signal("state_changed")
	return result

static func try_reload(weapon_id: String = "pistol") -> Dictionary:
	var c := Game.active_char()
	var stats: Dictionary = Game.weapon_stats(weapon_id)
	if stats.is_empty():
		return {"ok": false, "msg": "No such weapon."}
	var slot: Dictionary = (c["weapons"] as Dictionary).get(weapon_id, {})
	if not bool(slot.get("owned", false)):
		return {"ok": false, "msg": "No %s." % String(stats.get("name", weapon_id))}
	if String(stats.get("kind", "")) in ["melee", "throwable", "launcher"]:
		return {"ok": false, "msg": "That doesn't reload."}
	var mag_size := int(stats.get("mag", 1))
	if int(slot.get("mag", 0)) >= mag_size:
		return {"ok": false, "msg": "Magazine already full."}
	if int(slot.get("reserve", 0)) <= 0:
		return {"ok": false, "msg": "No ammo. Buy an ammo box at a gun shop."}
	var need: int = mag_size - int(slot.get("mag", 0))
	var take: int = mini(need, int(slot.get("reserve", 0)))
	slot["mag"] = int(slot.get("mag", 0)) + take
	slot["reserve"] = int(slot.get("reserve", 0)) - take
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Reloaded. %d in the mag, %d in reserve." % [int(slot.get("mag", 0)), int(slot.get("reserve", 0))]}

static func try_melee(shooter: Node3D, npcs: Array, weapon_id: String = "knife") -> Dictionary:
	var c := Game.active_char()
	var stats: Dictionary = Game.weapon_stats(weapon_id)
	if stats.is_empty():
		return {"ok": false, "msg": "No such weapon."}
	var slot: Dictionary = (c["weapons"] as Dictionary).get(weapon_id, {})
	if not bool(slot.get("owned", false)):
		return {"ok": false, "msg": "No %s. Buy one at a gun shop." % String(stats.get("name", weapon_id))}
	var origin := shooter.global_position
	var fwd := -shooter.global_transform.basis.z
	var hit_any := false
	if sfx != null:
		sfx.play_melee_swing(origin)
	for n in npcs:
		if n == null or not is_instance_valid(n):
			continue
		if String(n.get("state", "")) in ["dead", "unconscious"]:
			continue
		var to_n: Vector3 = n.global_position - origin
		to_n.y = 0.0
		if to_n.length() > float(stats.get("range", 2.4)):
			continue
		var angle := rad_to_deg(fwd.angle_to(to_n.normalized()))
		if angle > float(stats.get("arc_deg", 70.0)) * 0.5:
			continue
		var res: Dictionary = n.take_damage(float(stats.get("damage", 25)), shooter)
		if bool(res.get("blocked", false)):
			return {"ok": true, "hit": false, "blocked": true, "msg": "The braid won't allow it."}
		hit_any = true
		if effects != null:
			effects.blood_spray(n.global_position + Vector3(0, 1.2, 0), fwd, float(stats.get("damage", 25)))
		if sfx != null:
			sfx.play_melee_impact(n.global_position)
			var voice := String(n.get("voice")) if n.get("voice") != null else "male"
			if bool(res.get("killed", false)):
				sfx.scream(n.global_position, voice, "death")
			else:
				sfx.scream(n.global_position, voice, "pain")
		if bool(res.get("killed", false)):
			Game.record_crime("murder", witnesses_present(origin, npcs))
		else:
			Game.record_crime("assault", witnesses_present(origin, npcs))
	if hit_any:
		Game.emit_signal("state_changed")
		return {"ok": true, "hit": true, "msg": "%s hit." % String(stats.get("name", weapon_id))}
	return {"ok": true, "hit": false, "msg": "Swung at air."}

static func try_knife(shooter: Node3D, npcs: Array) -> Dictionary:
	return try_melee(shooter, npcs, "knife")

static func throw_throwable(shooter: Node3D, weapon_id: String, target_pos: Vector3, npcs: Array) -> Dictionary:
	# Grenades (timed fuse 2.5s, blast 6m), sticky bombs (stick to a
	# surface/vehicle, timed 5s + remote detonation via
	# detonate_sticky_bombs), molotovs (fire spread). Consumes one from
	# the inventory stack (Game.throw_throwable does the ledger part).
	var thrown: Dictionary = Game.throw_throwable(weapon_id, target_pos)
	if not bool(thrown.get("ok", false)):
		return thrown
	var stats: Dictionary = Game.weapon_stats(weapon_id)
	if String(stats.get("kind", "")) == "throwable" and bool(stats.get("fire", false)):
		# Molotov: a fire starts at the target and spreads.
		if effects != null:
			effects.start_fire(target_pos, float(stats.get("blast_radius", 4.0)), 8.0, npcs)
		if sfx != null:
			sfx.play_fire_crackle(target_pos)
		Game.add_heat(1, "molotov fire")
		return {"ok": true, "msg": "Molotov shatters — fire spreads."}
	if bool(stats.get("sticky", false)):
		# Sticky bomb: sticks where it lands (a small box on the surface),
		# timed 5s + remote detonation.
		var bomb := {"pos": target_pos, "at": Time.get_ticks_msec() / 1000.0 + 5.0, "radius": float(stats.get("blast_radius", 7.0)), "damage": float(stats.get("damage", 150.0)), "npcs": npcs, "shooter": shooter}
		_sticky_bombs.append(bomb)
		if sfx != null:
			sfx.play_sticky_beep(target_pos)
		# Timed detonation.
		var tree := shooter.get_tree()
		tree.create_timer(5.0).timeout.connect(_detonate_one.bind(bomb))
		return {"ok": true, "msg": "Sticky bomb placed — 5 seconds, or detonate it yourself."}
	# Grenade: a timed fuse, then the shared explosion.
	var fuse := float(stats.get("fuse_s", 2.5))
	var tree2 := shooter.get_tree()
	tree2.create_timer(fuse).timeout.connect(_detonate_grenade.bind(target_pos, stats, npcs, shooter))
	return {"ok": true, "msg": "Grenade thrown — %.1fs fuse." % fuse}

static func _detonate_grenade(target_pos: Vector3, stats: Dictionary, npcs: Array, shooter: Node3D) -> void:
	if effects != null:
		effects.explode(target_pos, float(stats.get("blast_radius", 6.0)), float(stats.get("damage", 120.0)), npcs, shooter)
	if sfx != null:
		sfx.play_explosion(target_pos)
		sfx.scream(target_pos, "male", "panic")
	Game.add_heat(2, "explosion")
	Game.emit_signal("state_changed")

static func _detonate_one(bomb: Dictionary) -> void:
	if not _sticky_bombs.has(bomb):
		return  # already detonated remotely
	_sticky_bombs.erase(bomb)
	_detonate_grenade(Vector3(bomb["pos"]), {"blast_radius": float(bomb["radius"]), "damage": float(bomb["damage"])}, bomb["npcs"], bomb["shooter"])

static func has_placed_sticky() -> bool:
	return not _sticky_bombs.is_empty()

static func detonate_sticky_bombs() -> Dictionary:
	# Remote detonation: every placed sticky bomb goes off at once.
	var count := _sticky_bombs.size()
	for bomb in _sticky_bombs.duplicate():
		_detonate_one(bomb)
	return {"ok": true, "count": count, "msg": "Detonated %d sticky bomb(s)." % count}

static func weapon_label(c: Dictionary, weapon_id: String) -> String:
	var stats: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	if stats.is_empty():
		return "Unarmed"
	var slot: Dictionary = (c["weapons"] as Dictionary).get(weapon_id, {})
	if String(stats.get("kind", "")) == "throwable":
		var count := 0
		for it in c["inventory"]:
			if String(it) == weapon_id:
				count += 1
		return "%s x%d" % [String(stats.get("name", weapon_id)), count]
	if not bool(slot.get("owned", false)):
		return "%s — not owned" % String(stats.get("name", weapon_id))
	if String(stats.get("kind", "")) == "melee":
		return String(stats.get("name", weapon_id))
	return "%s %d/%d" % [String(stats.get("name", weapon_id)), int(slot.get("mag", 0)), int(slot.get("reserve", 0))]
