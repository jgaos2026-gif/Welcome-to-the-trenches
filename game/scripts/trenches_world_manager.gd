class_name TrenchesWorldManager
extends Node
## District streaming + LOD ladder for the expanded map (v1.1 layer,
## ladder added v1.5.0).
## Districts activate/deactivate by distance to the player (or the car
## while driving). Three rungs, same budgets:
##   Hot  = full geometry (every mesh). The focus district (nearest, or
##          pinned while the player is inside an interior).
##   Warm = simplified-but-real: structures only (meshes whose longest
##          edge is >= STRUCTURE_EDGE), largest first, capped at the
##          Block entity budget. Real geometry, NOT markers. Neighbour
##          districts inside the streaming radius.
##   Cold = marker-only: one slim stand-in pillar at the district
##          center. Far districts. (The void-horizon rule, Gate 1.5.)
## Checked every CHECK_INTERVAL seconds; the toggle walks a subtree only
## when a district actually flips rungs, so the check itself is cheap.
## The home district (26th St + interiors) can be PINNED while the player
## is inside an interior, so the room never unloads under them.
## Emits district_changed when the nearest district changes (after the
## first assignment — no toast spam on load). Main turns it into a small
## "Welcome to <district>" callout. Emits rung_changed on every rung
## flip (main ledgers it + attempts the braid crossing) and rung_wait
## when a district wants a rung it cannot have (over budget).

signal district_changed(district_id: String, display_name: String)
signal rung_changed(district_id: String, old_rung: String, new_rung: String)
signal rung_wait(district_id: String, wanted_rung: String, reason: String)

const STREAM_RADIUS := 140.0
const CHECK_INTERVAL := 0.25

## LOD ladder budgets — the streaming budget is the hard ceiling
## (engine/world/city.py, engine/memory/titan_memory_tiers.py):
## Block tier 8 MiB / 64 entities / 1000 draws; District tier 64 MiB /
## 512 entities / 8000 draws. In GDScript the enforced proxy is the
## visible MeshInstance3D count: 1 draw per visible mesh for these
## opaque districts (no extra passes), so draws == entities here. MiB
## is NOT measurable in GDScript (Godot exposes no per-mesh memory
## query), so the MiB tier is documented, not enforced — the entity
## cap is the binding constraint and it is enforced.
const STRUCTURE_EDGE := 4.0
const DISTRICT_ENTITY_BUDGET := 512
const BLOCK_ENTITY_BUDGET := 64
const DISTRICT_DRAW_BUDGET := 8000
const BLOCK_DRAW_BUDGET := 1000

## Home exception (measured Dec 9, 2026, probe_lod_counts — not
## assumed): little_village is the hand-built core — 1472 meshes at
## Hot, 380 structures at Warm — far over both tiers. Gating it would
## make the game unplayable (the player starts there). It is always
## permitted Hot when it is the focus district; its over-budget status
## is REPORTED by budget_report() and asserted by tests/test_v15_lod.gd,
## never hidden. Every other district is gated by the budgets.
const HOME_DISTRICT_ID := "little_village"

## Rung names. "active" (is_active) means Hot or Warm — loaded,
## processing, collidable. Cold is inactive (marker only).
const RUNG_HOT := "hot"
const RUNG_WARM := "warm"
const RUNG_COLD := "cold"

var player: Node3D = null
var _districts: Dictionary = {}
var _current_district := ""
var _timer := 0.0
var _marker_mat: StandardMaterial3D = null

func register_district(district_id: String, root: Node3D, center: Vector3, display_name: String, radius: float = STREAM_RADIUS) -> void:
	# Per-district radius: the highway + airport are long districts, so
	# they stream with a wider radius (200 m) than a street block.
	_districts[district_id] = {"root": root, "center": center, "name": display_name, "active": true, "pinned": false, "radius": radius, "rung": "", "waiting": "", "hot_count": 0, "warm_count": 0, "marker": null}
	_make_marker(district_id, center)
	# Boot rung is Hot for every district (v1.4.0 behavior: everything
	# visible at boot); the first update_streaming tick sorts out the
	# real rungs. No rung_changed emission for the boot assignment.
	_apply_rung(district_id, RUNG_HOT)

func pin_district(district_id: String) -> void:
	if _districts.has(district_id):
		_districts[district_id]["pinned"] = true
		_apply_rung(district_id, RUNG_HOT)

func unpin_district(district_id: String) -> void:
	if _districts.has(district_id):
		_districts[district_id]["pinned"] = false

func is_active(district_id: String) -> bool:
	return bool(_districts.get(district_id, {}).get("active", false))

func district_ids() -> Array:
	return _districts.keys()

func current_district() -> String:
	return _current_district

func rung_of(district_id: String) -> String:
	return String(_districts.get(district_id, {}).get("rung", ""))

func waiting_reason(district_id: String) -> String:
	return String(_districts.get(district_id, {}).get("waiting", ""))

func district_display_name(district_id: String) -> String:
	return String(_districts.get(district_id, {}).get("name", district_id))

func marker_visible(district_id: String) -> bool:
	var m = _districts.get(district_id, {}).get("marker")
	return is_instance_valid(m) and (m as MeshInstance3D).visible

func district_root(district_id: String) -> Node:
	return _districts.get(district_id, {}).get("root")

func visible_mesh_count(district_id: String) -> int:
	if not _districts.has(district_id):
		return 0
	var d: Dictionary = _districts[district_id]
	match String(d.get("rung", "")):
		RUNG_HOT:
			return int(d.get("hot_count", 0))
		RUNG_WARM:
			return int(d.get("warm_count", 0))
		RUNG_COLD:
			return 1  # the marker
	return 0

## Per-district budget report: hot/warm counts vs the tiers, over flags,
## and the visible totals. Used by tests; the home district is flagged
## over_budget here (measured), never silently passed.
func budget_report() -> Dictionary:
	var per: Dictionary = {}
	var total_visible := 0
	for did in _districts:
		var d: Dictionary = _districts[did]
		var hot_c := int(d.get("hot_count", 0))
		var warm_c := int(d.get("warm_count", 0))
		per[did] = {
			"hot_count": hot_c,
			"warm_count": warm_c,
			"hot_over": hot_c > DISTRICT_ENTITY_BUDGET,
			"warm_over": warm_c > BLOCK_ENTITY_BUDGET,
			"rung": String(d.get("rung", "")),
			"waiting": String(d.get("waiting", "")),
			"visible": visible_mesh_count(did),
		}
		total_visible += visible_mesh_count(did)
	return {"districts": per, "total_visible_meshes": total_visible,
		"district_entity_budget": DISTRICT_ENTITY_BUDGET,
		"block_entity_budget": BLOCK_ENTITY_BUDGET}

func set_player(p: Node3D) -> void:
	player = p

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for did in _districts:
			var m = _districts[did].get("marker")
			if is_instance_valid(m):
				(m as Node).queue_free()

func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_INTERVAL
	update_streaming()

func update_streaming() -> void:
	if player == null:
		return
	var pp: Vector3 = player.global_position
	var nearest := ""
	var nearest_d := 1e9
	for did in _districts:
		var d: Dictionary = _districts[did]
		var dist: float = pp.distance_to(d["center"] as Vector3)
		if dist < nearest_d:
			nearest_d = dist
			nearest = did
	for did in _districts:
		var d: Dictionary = _districts[did]
		var dist: float = pp.distance_to(d["center"] as Vector3)
		var want: String
		if bool(d["pinned"]) or did == nearest:
			want = RUNG_HOT
		elif dist <= float(d.get("radius", STREAM_RADIUS)):
			want = RUNG_WARM
		else:
			want = RUNG_COLD
		if want != String(d.get("rung", "")):
			_apply_rung(did, want)
	if nearest != "" and nearest != _current_district:
		var first := _current_district == ""
		_current_district = nearest
		if not first:
			district_changed.emit(nearest, String(_districts[nearest]["name"]))

## Classify a district subtree into structures (longest edge >=
## STRUCTURE_EDGE) and details (smaller). Recomputed on every rung
## application, so a world rebuild (world_node.build() clears and
## rebuilds the subtree, e.g. after CTA travel) can never leave stale
## mesh references behind. Uses the mesh LOCAL aabb size: builders
## never scale parents, so local == global size here.
func _classify(root: Node) -> Dictionary:
	var structures: Array = []
	var details: Array = []
	_classify_walk(root, structures, details)
	# Warm shows structures largest-first, capped at the Block budget.
	# The cap is what makes Warm always fit its budget, even for the
	# home district (380 structures -> the 64 largest masses).
	structures.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool: return _longest_edge(a) > _longest_edge(b))
	var warm: Array = structures.slice(0, BLOCK_ENTITY_BUDGET)
	return {"structures": structures, "details": details, "warm": warm,
		"hot_count": structures.size() + details.size(), "warm_count": warm.size()}

func _classify_walk(node: Node, structures: Array, details: Array) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if _longest_edge(mi) >= STRUCTURE_EDGE:
			structures.append(mi)
		else:
			details.append(mi)
	for child in node.get_children():
		_classify_walk(child, structures, details)

func _longest_edge(mi: MeshInstance3D) -> float:
	if mi.mesh == null:
		return 0.0
	var s: Vector3 = mi.mesh.get_aabb().size
	var sc: Vector3 = mi.scale
	return maxf(maxf(s.x * sc.x, s.y * sc.y), s.z * sc.z)

func _make_marker(district_id: String, center: Vector3) -> void:
	if _marker_mat == null:
		_marker_mat = StandardMaterial3D.new()
		_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_marker_mat.albedo_color = Color(0.35, 0.42, 0.55)
	var marker := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(4.0, 14.0, 4.0)
	marker.mesh = bm
	marker.material_override = _marker_mat
	marker.name = "LodMarker_" + district_id
	marker.visible = false
	var root: Node = _districts[district_id]["root"]
	var parent: Node = root.get_parent() if root != null else null
	if parent == null:
		parent = self
	parent.add_child(marker)
	marker.global_position = center + Vector3(0, 7, 0)
	_districts[district_id]["marker"] = marker

func _apply_rung(district_id: String, rung: String) -> void:
	var d: Dictionary = _districts[district_id]
	var root_node: Node = d["root"]
	var cls: Dictionary = {"structures": [], "details": [], "warm": [], "hot_count": 0, "warm_count": 0}
	if root_node != null:
		cls = _classify(root_node)
	var hot_count: int = int(cls["hot_count"])
	var warm_meshes: Array = cls["warm"]
	d["hot_count"] = hot_count
	d["warm_count"] = int(cls["warm_count"])
	# Budget gate on stepping UP to Hot. A district whose full geometry
	# exceeds the District tier waits at Warm (visible, simplified)
	# with reason over_budget_wait — it never pops in over budget.
	# Warm is capped at the Block budget by construction, so it never
	# waits. The home district is the documented exception (see
	# HOME_DISTRICT_ID): it is always permitted Hot as the focus.
	var effective := rung
	var waiting := ""
	if rung == RUNG_HOT and hot_count > DISTRICT_ENTITY_BUDGET and district_id != HOME_DISTRICT_ID:
		effective = RUNG_WARM
		waiting = "over_budget_wait"
	var old_rung := String(d.get("rung", ""))
	var old_waiting := String(d.get("waiting", ""))
	d["rung"] = effective
	d["waiting"] = waiting
	d["active"] = effective != RUNG_COLD
	var root: Node = d["root"]
	var marker = d.get("marker")
	if root != null:
		if effective == RUNG_COLD:
			root.visible = false
			root.set_process(false)
			root.set_physics_process(false)
			_set_subtree_collision(root, false)
			# Mesh flags are left as-is while hidden; the next step-up
			# (Hot/Warm) sets them explicitly.
		else:
			root.visible = true
			root.set_process(true)
			root.set_physics_process(true)
			_set_subtree_collision(root, true)
			if effective == RUNG_HOT:
				for mi in (cls["structures"] as Array) + (cls["details"] as Array):
					(mi as MeshInstance3D).visible = true
			else:  # Warm: structures (capped) only; details hide.
				for mi in warm_meshes:
					(mi as MeshInstance3D).visible = true
				for mi in cls["details"] as Array:
					(mi as MeshInstance3D).visible = false
				for mi in cls["structures"] as Array:
					if mi not in warm_meshes:
						(mi as MeshInstance3D).visible = false
	if is_instance_valid(marker):
		(marker as MeshInstance3D).visible = (effective == RUNG_COLD)
	if waiting != "" and waiting != old_waiting:
		rung_wait.emit(district_id, rung, waiting)
	if old_rung != "" and old_rung != effective:
		rung_changed.emit(district_id, old_rung, effective)

func _set_subtree_collision(node: Node, active: bool) -> void:
	for child in node.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not active
		elif child is CollisionPolygon3D:
			(child as CollisionPolygon3D).disabled = not active
		_set_subtree_collision(child, active)
