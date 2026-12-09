class_name PolicePursuit
extends Node
# v1.3.1 police response tied to Outfit Heat. When the active character's outfit heat
# reaches the red "MATCH ALERT" band (Crimson, value > 50) patrol cars are dispatched from
# the street network behind the player and chase along the streets (A* on StreetGraph),
# then straight in when close. Break line of sight (buildings block the ray) for
# LOSE_AFTER seconds, or get > LOSE_DIST away, and they lose you: heat drops, Bus
# "pursuit_lost". Stay boxed in within CATCH_DIST for CATCH_AFTER seconds = stopped:
# fine + "pursuit_caught". Genre mechanic only; original code, Kenney police car model.

const CRIMSON: = 50.0
const MAX_UNITS: = 2
const SPEED: = 17.0
const LOSE_AFTER: = 6.0
const LOSE_DIST: = 140.0
const CATCH_DIST: = 5.0
const CATCH_AFTER: = 2.5
const FINE: = 50.0

var main: Node = null
var units: Array = []          # {node, path, idx, repath}
var active: = false
var no_los_t: = 0.0
var near_t: = 0.0
var _cooldown: = 0.0
var _blink: = 0.0

static func should_pursue(heat: float) -> bool:
	return heat > CRIMSON

# pure: update the "lost them" timer; returns [new_timer, lost?]
static func step_lose(timer: float, any_los: bool, nearest_dist: float, dt: float) -> Array:
	if nearest_dist > LOSE_DIST:
		return [timer, true]
	var t: = 0.0 if any_los else timer + dt
	return [t, t >= LOSE_AFTER]

static func step_catch(timer: float, nearest_dist: float, dt: float) -> Array:
	var t: = timer + dt if nearest_dist < CATCH_DIST else 0.0
	return [t, t >= CATCH_AFTER]

func _target() -> Node3D:
	if main == null:
		return null
	var car = main.get("current_car")
	if car != null and is_instance_valid(car):
		return car
	return main.get("player_node")

func _process(delta: float) -> void:
	if main == null or Game.paused or bool(main.get("menu_open")):
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	var heat: = OutfitHeat.value(Game.active_char())
	if bool(main.get("_in_interior")):
		return
	if not active and should_pursue(heat) and _cooldown <= 0.0:
		start()
	if active:
		tick(delta)

func start() -> void:
	var tgt: = _target()
	if tgt == null:
		return
	active = true
	no_los_t = 0.0
	near_t = 0.0
	var g: StreetGraph = main.gps.graph if main.get("gps") != null else StreetGraph.build_default()
	var tp: = Vector2(tgt.global_position.x, tgt.global_position.z)
	# spawn on street nodes 50-110 m away
	var cands: = []
	for i in g.nodes.size():
		var d: = (g.nodes[i] as Vector2).distance_to(tp)
		if d > 50.0 and d < 110.0:
			cands.append(i)
	if cands.is_empty():
		cands.append(g.nearest_node(tp + Vector2(70, 0)))
	for k in mini(MAX_UNITS, cands.size()):
		var n: int = cands[(k * 7) % cands.size()]
		var p2: Vector2 = g.nodes[n]
		units.append({"node": _make_unit(Vector3(p2.x, 0.0, p2.y)), "path": PackedVector2Array(), "idx": 1, "repath": 0.0})
	Game.emit_signal("toast", "Dispatch matched your outfit. Patrol cars are coming — break line of sight.")
	Bus.publish("pursuit_started", {"units": units.size(), "heat": OutfitHeat.value(Game.active_char())})

func _make_unit(pos: Vector3) -> Node3D:
	var root: = Node3D.new()
	root.name = "PatrolUnit"
	var model: Node3D = TrenchesCarModels.instance(TrenchesCarModels.model_for("sedan", true), Color(0.1, 0.1, 0.12), true)
	if model != null:
		root.add_child(model)
	else:
		var mi: = MeshInstance3D.new()
		var bm: = BoxMesh.new()
		bm.size = Vector3(1.9, 1.3, 4.4)
		mi.mesh = bm
		mi.position.y = 0.7
		root.add_child(mi)
	for side in [-1, 1]:
		var lb: = MeshInstance3D.new()
		var b: = BoxMesh.new()
		b.size = Vector3(0.45, 0.14, 0.25)
		lb.mesh = b
		var m: = StandardMaterial3D.new()
		m.albedo_color = Color(1, 0.1, 0.1) if side < 0 else Color(0.15, 0.3, 1)
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 3.0
		lb.material_override = m
		lb.position = Vector3(0.3 * side, 1.62, 0.0)
		lb.name = "Bar%d" % side
		root.add_child(lb)
	main.add_child(root)
	root.global_position = pos
	return root

func tick(delta: float) -> void:
	var tgt: = _target()
	if tgt == null:
		return
	var tpos: = tgt.global_position
	var any_los: = false
	var nearest: = INF
	_blink += delta
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for u in units:
		var n: Node3D = u["node"]
		if not is_instance_valid(n):
			continue
		var d: = n.global_position.distance_to(tpos)
		nearest = minf(nearest, d)
		# chase along streets, straight in when close
		u["repath"] = float(u["repath"]) - delta
		if float(u["repath"]) <= 0.0 and main.get("gps") != null:
			u["path"] = main.gps.graph.route(Vector2(n.global_position.x, n.global_position.z), Vector2(tpos.x, tpos.z))
			u["idx"] = 1
			u["repath"] = 1.5
			# skip route points already behind the unit (it is between them on the street)
			var pth: PackedVector2Array = u["path"]
			var here: = Vector2(n.global_position.x, n.global_position.z)
			while int(u["idx"]) < pth.size() - 1:
				var i0: int = u["idx"]
				var on_seg: = here.distance_to(Geometry2D.get_closest_point_to_segment(here, pth[i0], pth[i0 + 1])) < 5.0
				if (on_seg and here.distance_to(pth[i0 + 1]) <= pth[i0].distance_to(pth[i0 + 1]) + 0.5) or here.distance_to(pth[i0]) < 3.0:
					u["idx"] = i0 + 1
				else:
					break
		var goal: = Vector2(tpos.x, tpos.z)
		var path: PackedVector2Array = u["path"]
		if d > 25.0 and path.size() > int(u["idx"]):
			goal = path[int(u["idx"])]
			if Vector2(n.global_position.x, n.global_position.z).distance_to(goal) < 3.0:
				u["idx"] = int(u["idx"]) + 1
		var cur: = Vector2(n.global_position.x, n.global_position.z)
		var dir: = goal - cur
		if dir.length() > 0.5 and d > CATCH_DIST * 0.6:
			var stepv: = dir.normalized() * minf(SPEED * delta, dir.length())
			n.global_position += Vector3(stepv.x, 0.0, stepv.y)
			n.rotation.y = atan2(-dir.x, -dir.y)
		# line of sight
		var q: = PhysicsRayQueryParameters3D.create(n.global_position + Vector3(0, 1.4, 0), tpos + Vector3(0, 1.2, 0))
		q.collision_mask = 1
		var ex: = []
		if tgt is CollisionObject3D:
			ex.append((tgt as CollisionObject3D).get_rid())
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty() and d < LOSE_DIST:
			any_los = true
		var on: = int(_blink * 6.0) % 2 == 0
		for side in [-1, 1]:
			var bar: = n.get_node_or_null("Bar%d" % side) as MeshInstance3D
			if bar != null:
				(bar.material_override as StandardMaterial3D).emission_energy_multiplier = 4.0 if (on == (side < 0)) else 0.3
	var lr: = step_lose(no_los_t, any_los, nearest, delta)
	no_los_t = lr[0]
	var cr: = step_catch(near_t, nearest, delta)
	near_t = cr[0]
	if bool(cr[1]):
		caught()
	elif bool(lr[1]):
		lost()

func lost() -> void:
	OutfitHeat.add(Game.active_char(), -30.0, "lost_patrol")
	Game.emit_signal("toast", "You lost them. Change the look before the next block.")
	Bus.publish("pursuit_lost", {})
	stop(20.0)

func caught() -> void:
	var c: = Game.active_char()
	c["cash"] = maxf(0.0, float(c.get("cash", 0.0)) - FINE)
	OutfitHeat.add(c, -60.0, "stopped_by_patrol")
	Game.emit_signal("toast", "Boxed in. They wrote you up: -$%d and your look is on file." % int(FINE))
	Bus.publish("pursuit_caught", {"fine": FINE})
	stop(45.0)

func stop(cooldown: float = 0.0) -> void:
	for u in units:
		if is_instance_valid(u["node"]):
			(u["node"] as Node3D).queue_free()
	units.clear()
	active = false
	_cooldown = cooldown
