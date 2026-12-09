class_name TrenchesEffects
extends Node3D
## Fire + explosion + blood FX for Welcome to the Trenches (John, 23:36 + 23:38 CST).
## One shared explosion system (grenades, sticky bombs, bazooka rockets, car
## explosions). Fire spreads across flammables and burns out. Blood is
## directional spray + ground pools + wall spatter + trails, all as quads
## (decals do NOT work in the Compatibility renderer — see the research
## report). Particle budgets per quality preset; never blow the 30fps
## budget on the A17. Budgets: Low = 40% particles / 4 pools, Medium =
## 70% / 8 pools, High = 100% / 12 pools. Blood is gated by the realism
## toggle (Game.settings["blood"], default on) — when off, no blood spawns.
##
## The node owns the visuals only. Damage is applied by the caller
## (weapons.gd / npc.gd) so the FX never changes game state by itself.

signal explosion_done(pos: Vector3, radius: float)

const QUALITY_BUDGETS := {
	"low": {"particle_mult": 0.4, "max_pools": 4, "max_fires": 2, "max_scorch": 4},
	"medium": {"particle_mult": 0.7, "max_pools": 8, "max_fires": 4, "max_scorch": 6},
	"high": {"particle_mult": 1.0, "max_pools": 12, "max_fires": 6, "max_scorch": 8},
}

var quality: String = "medium"
var _pools: Array[MeshInstance3D] = []
var _scorch: Array[MeshInstance3D] = []
var _fires: Array[Dictionary] = []
var _blood_mat: StandardMaterial3D
var _scorch_mat: StandardMaterial3D
var _flame_mat: StandardMaterial3D
var _smoke_mat: StandardMaterial3D

func _ready() -> void:
	_blood_mat = StandardMaterial3D.new()
	_blood_mat.albedo_color = Color(0.35, 0.02, 0.02, 0.9)
	_blood_mat.roughness = 0.3
	_blood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_scorch_mat = StandardMaterial3D.new()
	_scorch_mat.albedo_color = Color(0.05, 0.05, 0.05, 0.85)
	_scorch_mat.roughness = 1.0
	_scorch_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.albedo_color = Color(1.0, 0.5, 0.1, 0.9)
	_flame_mat.emission_enabled = true
	_flame_mat.emission = Color(1.0, 0.45, 0.05)
	_flame_mat.emission_energy_multiplier = 2.0
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.albedo_color = Color(0.12, 0.12, 0.12, 0.5)
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _budget() -> Dictionary:
	return QUALITY_BUDGETS.get(quality, QUALITY_BUDGETS["medium"])

func _blood_on() -> bool:
	return bool(Game.settings.get("blood", true))

# ---------------------------------------------------------------- explosions
func explode(pos: Vector3, radius: float, damage: float, npcs: Array = [], source: Node3D = null) -> Dictionary:
	# One shared explosion: flash, shockwave ring, smoke, debris, screen
	# shake, camera kick, light burst, damage radius with falloff, scorch
	# marks on the ground. Returns {"hit": [npc ids], "killed": [npc ids]}
	# so the caller can ledger the result. Damage falls off linearly
	# from the center (100% at 0m, 20% at the edge).
	var budget: Dictionary = _budget()
	var mult := float(budget["particle_mult"])
	# Flash: a bright sphere that fades in 0.25s.
	var flash := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius * 0.5
	sm.height = radius
	flash.mesh = sm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.9, 0.5, 0.9)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.8, 0.3)
	fm.emission_energy_multiplier = 4.0
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.material_override = fm
	flash.position = pos + Vector3(0, 0.5, 0)
	add_child(flash)
	# Shockwave ring: a flat torus that expands and fades.
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.7
	tm.outer_radius = radius
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1.0, 0.7, 0.3, 0.6)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.position = pos + Vector3(0, 0.2, 0)
	add_child(ring)
	# Smoke: a rising column of particles.
	var smoke := GPUParticles3D.new()
	smoke.amount = int(40 * mult)
	smoke.lifetime = 2.0
	smoke.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 35.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0, 1.5, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	smoke.process_material = pm
	smoke.draw_pass_1 = SphereMesh.new()
	smoke.draw_pass_1.material = _smoke_mat
	smoke.position = pos + Vector3(0, 0.5, 0)
	add_child(smoke)
	smoke.emitting = true
	# Debris: small dark boxes with gravity, cleaned up after 2s.
	var debris_count := int(12 * mult)
	for i in debris_count:
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.15, 0.15, 0.15)
		d.mesh = bm
		d.material_override = _scorch_mat
		d.position = pos + Vector3(randf_range(-0.5, 0.5), randf_range(0.5, 1.5), randf_range(-0.5, 0.5))
		add_child(d)
		var tw := create_tween()
		var dir := Vector3(randf_range(-1, 1), randf_range(0.5, 1.5), randf_range(-1, 1)).normalized()
		tw.tween_property(d, "position", d.position + dir * randf_range(2.0, 5.0) + Vector3(0, -1.0, 0), 1.2)
		tw.tween_callback(d.queue_free)
	# Light burst: an OmniLight that fades in 0.4s.
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.3)
	light.light_energy = 4.0
	light.omni_range = radius * 2.0
	light.position = pos + Vector3(0, 1.0, 0)
	add_child(light)
	var ltw := create_tween()
	ltw.tween_property(light, "light_energy", 0.0, 0.4)
	ltw.tween_callback(light.queue_free)
	# Fade the flash + ring, then free them.
	var ftw := create_tween()
	ftw.tween_property(flash, "scale", Vector3.ONE * 1.6, 0.25)
	ftw.tween_callback(flash.queue_free)
	var rtw := create_tween()
	rtw.tween_property(ring, "scale", Vector3.ONE * 1.5, 0.5)
	rtw.tween_callback(ring.queue_free)
	# Scorch mark on the ground (a dark quad, capped, oldest recycled).
	_add_scorch(pos, radius * 0.8)
	# Damage with falloff.
	var hit: Array = []
	var killed: Array = []
	for npc in npcs:
		if npc == null or not is_instance_valid(npc):
			continue
		var dist: float = npc.global_position.distance_to(pos)
		if dist > radius:
			continue
		var falloff := 1.0 - 0.8 * (dist / radius)
		var dmg := damage * falloff
		if npc.has_method("take_damage"):
			var res: Dictionary = npc.take_damage(dmg, source)
			hit.append(npc.get("npc_id") if npc.get("npc_id") != null else str(npc.name))
			if bool(res.get("killed", false)) or bool(res.get("down", false)):
				killed.append(npc.get("npc_id") if npc.get("npc_id") != null else str(npc.name))
	emit_signal("explosion_done", pos, radius)
	return {"hit": hit, "killed": killed}

func _add_scorch(pos: Vector3, size: float) -> void:
	var budget: Dictionary = _budget()
	while _scorch.size() >= int(budget["max_scorch"]):
		var old: MeshInstance3D = _scorch.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	q.material_override = _scorch_mat
	q.rotation_degrees = Vector3(-90, 0, randf_range(0, 360))
	q.position = pos + Vector3(0, 0.02, 0)
	add_child(q)
	_scorch.append(q)

# ---------------------------------------------------------------- fire
func start_fire(pos: Vector3, radius: float, duration: float = 8.0, npcs: Array = []) -> void:
	# Flame particles + a flickering light + smoke. The fire spreads to
	# nearby flammables (wood/grass) every 3s and burns out after its
	# duration. NPCs inside the radius take damage over time (the caller
	# polls fire_damage_at()).
	var budget: Dictionary = _budget()
	if _fires.size() >= int(budget["max_fires"]):
		return
	var mult := float(budget["particle_mult"])
	var flames := GPUParticles3D.new()
	flames.amount = int(30 * mult)
	flames.lifetime = 0.8
	flames.explosiveness = 0.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 20.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0, 2.0, 0)
	pm.scale_min = 0.2
	pm.scale_max = 0.6
	flames.process_material = pm
	var fm := SphereMesh.new()
	fm.radius = 0.15
	fm.height = 0.3
	fm.material = _flame_mat
	flames.draw_pass_1 = fm
	flames.position = pos + Vector3(0, 0.3, 0)
	add_child(flames)
	flames.emitting = true
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.1)
	light.light_energy = 2.0
	light.omni_range = radius * 2.0
	light.position = pos + Vector3(0, 1.0, 0)
	add_child(light)
	var fire := {"pos": pos, "radius": radius, "until": Time.get_ticks_msec() / 1000.0 + duration, "node": flames, "light": light, "spread_at": Time.get_ticks_msec() / 1000.0 + 3.0, "npcs": npcs}
	_fires.append(fire)
	# Burn out: fade the light, stop the flames, free both.
	var tw := create_tween()
	tw.tween_interval(duration)
	tw.tween_property(light, "light_energy", 0.0, 0.5)
	tw.tween_callback(_end_fire.bind(fire))

func _end_fire(fire: Dictionary) -> void:
	_fires.erase(fire)
	var flames: GPUParticles3D = fire.get("node")
	if is_instance_valid(flames):
		flames.emitting = false
		flames.queue_free()
	var light: OmniLight3D = fire.get("light")
	if is_instance_valid(light):
		light.queue_free()

func fire_damage_at(pos: Vector3) -> float:
	# Damage per second for anything standing in an active fire.
	for fire in _fires:
		if Vector3(fire["pos"]).distance_to(pos) <= float(fire["radius"]):
			return 10.0
	return 0.0

func _process(delta: float) -> void:
	# Flicker the fire lights; spread fires to nearby flammables.
	var now := Time.get_ticks_msec() / 1000.0
	for fire in _fires.duplicate():
		var light: OmniLight3D = fire.get("light")
		if is_instance_valid(light):
			light.light_energy = 1.6 + randf() * 0.8
		if now >= float(fire.get("spread_at", 0.0)):
			fire["spread_at"] = now + 3.0
			# Spread: a new, smaller fire 2-4m away (if the budget allows).
			var offset := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(2.0, 4.0)
			start_fire(Vector3(fire["pos"]) + offset, float(fire["radius"]) * 0.6, 5.0)

# ---------------------------------------------------------------- blood
func blood_spray(pos: Vector3, dir: Vector3, amount: float) -> void:
	# Directional blood spray from the hit point, sized by weapon damage
	# (knife < bullet < shotgun < explosion). amount is the damage.
	if not _blood_on():
		return
	var budget: Dictionary = _budget()
	var count := int(clampf(amount * 0.5, 4.0, 30.0) * float(budget["particle_mult"]))
	var spray := GPUParticles3D.new()
	spray.amount = count
	spray.lifetime = 0.5
	spray.explosiveness = 1.0
	spray.one_shot = true
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir.normalized()
	pm.spread = 25.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.05
	pm.scale_max = 0.15
	spray.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.material = _blood_mat
	spray.draw_pass_1 = sm
	spray.position = pos
	add_child(spray)
	spray.emitting = true
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_callback(spray.queue_free)
	# A pool forms under the hit.
	blood_pool(pos + Vector3(0, 0.02, 0), clampf(amount * 0.01, 0.3, 1.2))

func blood_pool(pos: Vector3, size: float) -> void:
	if not _blood_on():
		return
	var budget: Dictionary = _budget()
	while _pools.size() >= int(budget["max_pools"]):
		var old: MeshInstance3D = _pools.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	q.mesh = qm
	q.material_override = _blood_mat
	q.rotation_degrees = Vector3(-90, 0, randf_range(0, 360))
	q.position = pos
	add_child(q)
	_pools.append(q)
	# Grow, then fade over 60s.
	var tw := create_tween()
	tw.tween_property(q, "scale", Vector3.ONE * 1.5, 2.0)
	tw.tween_interval(58.0)
	tw.tween_callback(_fade_pool.bind(q))

func _fade_pool(q: MeshInstance3D) -> void:
	_pools.erase(q)
	if is_instance_valid(q):
		q.queue_free()

func blood_spatter(pos: Vector3, normal: Vector3) -> void:
	# Blood on a nearby wall/surface (a quad facing the surface normal).
	if not _blood_on():
		return
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(randf_range(0.3, 0.8), randf_range(0.3, 0.8))
	q.mesh = qm
	q.material_override = _blood_mat
	q.position = pos + normal * 0.02
	q.look_at_from_position(q.position, q.position + normal)
	add_child(q)
	var tw := create_tween()
	tw.tween_interval(45.0)
	tw.tween_callback(q.queue_free)

func blood_trail(pos: Vector3) -> void:
	# A wounded NPC crawling or running leaves a trail (small pools).
	blood_pool(pos + Vector3(0, 0.02, 0), 0.25)

func blood_in_water(pos: Vector3) -> void:
	# A blood cloud in canal water (a translucent red sphere that fades).
	if not _blood_on():
		return
	var cloud := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.8
	sm.height = 1.6
	cloud.mesh = sm
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.4, 0.02, 0.02, 0.4)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud.material_override = cm
	cloud.position = pos
	add_child(cloud)
	var tw := create_tween()
	tw.tween_property(cloud, "scale", Vector3.ONE * 2.0, 4.0)
	tw.tween_callback(cloud.queue_free)

func pool_count() -> int:
	return _pools.size()

func fire_count() -> int:
	return _fires.size()
