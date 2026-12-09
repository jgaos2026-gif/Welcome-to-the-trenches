extends Node
## v1.3.0 Task C probe: the four new expanded-city districts
## (Humboldt Park, Pilsen, Back of the Yards, Wicker Park).
## Run: godot --headless --path <project> res://tests/test_v13_city.tscn
## Exits 0 when all pass, 1 when any fail.
## HONEST LIMIT: headless geometry + registration checks only — FPS with
## the bigger city, and whether the new districts feel right on foot or
## in a car, still need John's on-device check.

var _passed := 0
var _failed := 0

const OLD_IDS: Array = ["north_avenue", "south_avenue", "east_industrial",
	"west_blocks", "waterfront", "highway", "airport", "downtown",
	"lakefront", "lake_shore_drive"]
const NEW_IDS: Array = ["humboldt_park", "pilsen", "back_of_the_yards", "wicker_park"]
# Old map bounds (max |x| / |z| of the 10 old district centers).
const OLD_MAX_X := 270.0
const OLD_MAX_Z := 175.0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _def_by_id(defs: Array, did: String) -> Dictionary:
	for d in defs:
		if String(d["id"]) == did:
			return d
	return {}

func _mesh_count(node: Node) -> int:
	var n := 0
	if node is MeshInstance3D:
		n += 1
	for ch in node.get_children():
		n += _mesh_count(ch)
	return n

func _label_texts(node: Node) -> Array:
	var out: Array = []
	if node is Label3D:
		out.append(String((node as Label3D).text))
	for ch in node.get_children():
		out.append_array(_label_texts(ch))
	return out

func _ready() -> void:
	var defs: Array = TrenchesExpandedWorldBuilder.district_defs()

	# ---- Part A: the defs (10 old + 4 new, nothing removed). ----
	_check("city: 14 districts (10 old + 4 new)", defs.size() == 14, "got %d" % defs.size())
	for oid in OLD_IDS:
		_check("city: old district still defined: %s" % oid, not _def_by_id(defs, oid).is_empty())
	var new_max_x := 0.0
	var new_max_z := 0.0
	for nid in NEW_IDS:
		var d: Dictionary = _def_by_id(defs, nid)
		_check("city: new district defined: %s" % nid, not d.is_empty())
		if d.is_empty():
			continue
		var c: Vector3 = d["center"] as Vector3
		var r: float = float(d.get("radius", 140.0))
		_check("city: %s has a valid center" % nid, c != Vector3.ZERO)
		_check("city: %s has a valid radius" % nid, r > 0.0)
		_check("city: %s has a name" % nid, String(d.get("name", "")).length() > 0)
		new_max_x = maxf(new_max_x, absf(c.x))
		new_max_z = maxf(new_max_z, absf(c.z))
		# No new core overlaps an old core (nearest old center >= 80 m).
		var nearest := 1e9
		for od in defs:
			if String(od["id"]) == nid:
				continue
			if NEW_IDS.has(String(od["id"])):
				continue
			nearest = minf(nearest, c.distance_to(od["center"] as Vector3))
		_check("city: %s sits clear of old cores (>=80m)" % nid, nearest >= 80.0, "nearest %.1f" % nearest)
	# The world bounds grew: Wicker Park pushes max |z| 175 -> 195.
	_check("city: bounds grew (max |z| %s > old %s)" % [str(new_max_z), str(OLD_MAX_Z)],
		new_max_z > OLD_MAX_Z or new_max_x > OLD_MAX_X)
	_check("city: new max |z| is 195 (Wicker Park)", is_equal_approx(new_max_z, 195.0), "got %s" % str(new_max_z))

	# ---- Part B: each new district builds real geometry + a stash. ----
	var all_ids: Array = []
	for nid in NEW_IDS:
		var root := TrenchesExpandedWorldBuilder.build_district(nid)
		add_child(root)
		_check("build: %s returns a Node3D" % nid, root is Node3D)
		_check("build: %s is named District_%s" % [nid, nid], String(root.name) == "District_" + nid)
		var meshes := _mesh_count(root)
		_check("build: %s has buildings/streets (>=15 meshes)" % nid, meshes >= 15, "got %d" % meshes)
		var labels := _label_texts(root)
		var dname := String(_def_by_id(defs, nid).get("name", ""))
		var named := false
		for t in labels:
			if dname.to_upper() in String(t).to_upper():
				named = true
		_check("build: %s labels itself on the map" % nid, named)
		var inters: Array = TrenchesExpandedWorldBuilder.district_interactables.get(nid, [])
		_check("build: %s registers interactables" % nid, not inters.is_empty())
		var stash_ok := false
		var phone_ok := false
		# Stash data ids use the district's short name (humboldt /
		# pilsen / yards / wicker), not the full district id.
		var want_stash: String = {"humboldt_park": "stash_humboldt", "pilsen": "stash_pilsen",
			"back_of_the_yards": "stash_yards", "wicker_park": "stash_wicker"}[nid]
		for it in inters:
			all_ids.append(String(it["id"]))
			if String(it["kind"]) == "collectible" and String(it.get("data", {}).get("id", "")) == want_stash:
				stash_ok = true
			if String(it["id"]) == "payphone_" + nid:
				phone_ok = true
		_check("build: %s has its stash collectible" % nid, stash_ok)
		_check("build: %s has its payphone" % nid, phone_ok)
	# Stash ids: stash_humboldt / stash_pilsen / stash_yards /
	# stash_wicker (short names, not the full district ids).
	var seen: Dictionary = {}
	var dup := false
	for iid in all_ids:
		if seen.has(iid):
			dup = true
		seen[iid] = true
	_check("build: no duplicate interactable ids across new districts", not dup)

	# ---- Part C: streaming — new districts activate by distance. ----
	var mgr := TrenchesWorldManager.new()
	add_child(mgr)
	var player := Node3D.new()
	add_child(player)
	mgr.set_player(player)
	for nid in NEW_IDS:
		var node := get_node("District_" + nid) as Node3D
		var d: Dictionary = _def_by_id(defs, nid)
		mgr.register_district(nid, node, d["center"] as Vector3, String(d["name"]))
	_check("stream: manager holds 4 new districts", mgr.district_ids().size() == 4)
	player.global_position = Vector3(-140, 0, -90)
	mgr.update_streaming()
	_check("stream: Humboldt Park active at its center", mgr.is_active("humboldt_park"))
	_check("stream: Wicker Park sleeps from Humboldt Park", not mgr.is_active("wicker_park"))
	player.global_position = Vector3(140, 0, -195)
	mgr.update_streaming()
	_check("stream: Wicker Park active at its center", mgr.is_active("wicker_park"))
	_check("stream: Humboldt Park sleeps from Wicker Park", not mgr.is_active("humboldt_park"))
	_check("stream: current district is wicker_park", mgr.current_district() == "wicker_park")
	mgr.queue_free()
	player.queue_free()

	# ---- Part D: the 26th St opening flow is untouched. ----
	Game.new_game()
	var world := TrenchWorld.new()
	add_child(world)
	world.build("little_village")
	_check("26th: builds as little_village", world.district_id == "little_village")
	_check("26th: player spawns at (-34, 0, 0)", world.player_spawn == Vector3(-34, 0, 0))
	var payphone := false
	var gate := false
	for it in world.interactables:
		if String(it["id"]) == "payphone":
			payphone = true
		if String(it["id"]) == "gate":
			gate = true
	_check("26th: opening payphone still present", payphone)
	_check("26th: Little Village Arch gate still present", gate)
	_check("26th: Rosa spawns at (-60, 0, -7.5)",
		world.npc_spawns.get("rosa", Vector3.ZERO) == Vector3(-60, 0, -7.5))
	_check("26th: home interactable still present",
		world.interactables.any(func(it: Dictionary) -> bool: return String(it["id"]) == "home"))
	world.queue_free()

	print("V13 CITY TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
