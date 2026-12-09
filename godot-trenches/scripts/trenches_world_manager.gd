class_name TrenchesWorldManager
extends Node












signal district_changed(district_id: String, display_name: String)

const STREAM_RADIUS: = 140.0
const CHECK_INTERVAL: = 0.25

var player: Node3D = null
var _districts: Dictionary = {}
var _current_district: = ""
var _timer: = 0.0

func register_district(district_id: String, root: Node3D, center: Vector3, display_name: String, radius: float = STREAM_RADIUS) -> void :


	_districts[district_id] = {"root": root, "center": center, "name": display_name, "active": true, "pinned": false, "radius": radius}
	_apply_active(district_id, true)

func pin_district(district_id: String) -> void :
	if _districts.has(district_id):
		_districts[district_id]["pinned"] = true
		_apply_active(district_id, true)

func unpin_district(district_id: String) -> void :
	if _districts.has(district_id):
		_districts[district_id]["pinned"] = false

func is_active(district_id: String) -> bool:
	return bool(_districts.get(district_id, {}).get("active", false))

func district_ids() -> Array:
	return _districts.keys()

func current_district() -> String:
	return _current_district

func set_player(p: Node3D) -> void :
	player = p

func _process(delta: float) -> void :
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = CHECK_INTERVAL
	update_streaming()

func update_streaming() -> void :
	if player == null:
		return
	var pp: Vector3 = player.global_position
	if absf(pp.x) > 2000.0 or absf(pp.z) > 2000.0:
		return   # v1.3.1: inside a shop interior (3 km away) - keep the street district as is
	var nearest: = ""
	var nearest_d: = 1000000000.0
	for did in _districts:
		var d: Dictionary = _districts[did]
		var dist: float = pp.distance_to(d["center"] as Vector3)
		if dist < nearest_d:
			nearest_d = dist
			nearest = did
		var want: bool = bool(d["pinned"]) or dist <= float(d.get("radius", STREAM_RADIUS))
		if want != bool(d["active"]):
			_apply_active(did, want)
	if nearest != "" and nearest != _current_district:
		var first: = _current_district == ""
		_current_district = nearest
		if not first:
			district_changed.emit(nearest, String(_districts[nearest]["name"]))

func _apply_active(district_id: String, active: bool) -> void :
	var d: Dictionary = _districts[district_id]
	d["active"] = active
	var root: Node = d["root"]
	if root == null:
		return
	root.visible = active
	root.set_process(active)
	root.set_physics_process(active)
	_set_subtree_collision(root, active)

func _set_subtree_collision(node: Node, active: bool) -> void :
	for child in node.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not active
		elif child is CollisionPolygon3D:
			(child as CollisionPolygon3D).disabled = not active
		_set_subtree_collision(child, active)
