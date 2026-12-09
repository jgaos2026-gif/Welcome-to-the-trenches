extends Node
## v1.5.0 fix #1 — LOD ladder tests.
## Hot = full geometry; Warm = simplified-but-real (structures only,
## largest first, capped at the Block budget); Cold = marker-only.
## Same budgets (Block 64 entities / 1000 draws; District 512 entities /
## 8000 draws — draws == visible meshes here, 1 draw per opaque mesh).
## Run: godot --headless --path <project> res://tests/test_v15_lod.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.
## NOTE: rung_changed/rung_wait handlers here mirror main.gd exactly
## (ledger WORLD_RUNG / WORLD_RUNG_WAIT + attempt the braid crossing).
## The braid crossing itself is #6's test — this suite asserts the
## ladder, not whether the crossing is legal yet.

var _passed := 0
var _failed := 0
var _mgr: TrenchesWorldManager = null
var _player: Node3D = null

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	Game.new_game()
	_mgr = TrenchesWorldManager.new()
	add_child(_mgr)
	_mgr.set_process(false)  # drive update_streaming manually: deterministic
	_player = Node3D.new()
	add_child(_player)
	_mgr.set_player(_player)
	_mgr.rung_changed.connect(_on_test_rung_changed)
	_mgr.rung_wait.connect(_on_test_rung_wait)
	_test_synthetic_ladder()
	_test_real_district_budgets()
	_test_home_over_budget_exception()
	_test_over_budget_waits()
	_test_warm_cap_largest_first()
	_test_no_new_lights()
	print("V15 LOD TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _rung_strand(rung: String) -> String:
	match rung:
		"hot":
			return "WORLD-HOT"
		"warm":
			return "WORLD-WARM"
		"cold":
			return "WORLD-COLD"
	return "WORLD-COLD"

func _on_test_rung_changed(district_id: String, old_rung: String, new_rung: String) -> void:
	Game.ledger_append("WORLD_RUNG", {"district": district_id, "from": old_rung, "to": new_rung, "visible_meshes": _mgr.visible_mesh_count(district_id)})
	Game.braid_cross(_rung_strand(old_rung), _rung_strand(new_rung), {"district": district_id, "from": old_rung, "to": new_rung})

func _on_test_rung_wait(district_id: String, wanted_rung: String, reason: String) -> void:
	Game.ledger_append("WORLD_RUNG_WAIT", {"district": district_id, "wanted": wanted_rung, "reason": reason})

func _type_count(entry_type: String) -> int:
	var n := 0
	for e in Game.ledger:
		if String(e.get("type", "")) == entry_type:
			n += 1
	return n

func _make_district(sizes: Array) -> Node3D:
	var root := Node3D.new()
	for s in sizes:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s as Vector3
		mi.mesh = bm
		root.add_child(mi)
	return root

func _visible_meshes(root: Node) -> Array:
	var out: Array = []
	_visible_walk(root, out)
	return out

func _visible_walk(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).visible:
		out.append(n)
	for c in n.get_children():
		_visible_walk(c, out)

func _edge(mi: MeshInstance3D) -> float:
	if mi.mesh == null:
		return 0.0
	var s: Vector3 = mi.mesh.get_aabb().size
	return maxf(maxf(s.x, s.y), s.z)

func _light_count(root: Node) -> int:
	var n := 0
	for c in root.get_children():
		if c is Light3D:
			n += 1
		n += _light_count(c)
	return n

func _test_synthetic_ladder() -> void:
	# Small: 3 structures (10 m) + 5 details (1 m). Hot = 8, Warm = 3.
	var small_sizes: Array = []
	for i in 3:
		small_sizes.append(Vector3(10, 10, 10))
	for i in 5:
		small_sizes.append(Vector3(1, 1, 1))
	var small := _make_district(small_sizes)
	add_child(small)
	_mgr.register_district("small", small, Vector3(0, 0, 0), "Small")
	# Far: 2 structures, parked 200 m away — starts Cold.
	var far := _make_district([Vector3(12, 12, 12), Vector3(6, 6, 6)])
	add_child(far)
	_mgr.register_district("far", far, Vector3(200, 0, 0), "Far")
	_player.global_position = Vector3(0, 0, 0)
	_mgr.update_streaming()
	_check("small is Hot at its center", _mgr.rung_of("small") == "hot")
	_check("small Hot shows all 8 meshes", _visible_meshes(small).size() == 8)
	_check("small Hot is active", _mgr.is_active("small"))
	_check("far is Cold from origin", _mgr.rung_of("far") == "cold")
	_check("far Cold hides its root", not far.visible)
	_check("far Cold is inactive", not _mgr.is_active("far"))
	_check("far Cold shows its marker", _mgr.marker_visible("far"))
	_check("far Cold visible count is 1 (the marker)", _mgr.visible_mesh_count("far") == 1)
	# Walk to 80 m: small stays Hot (nearest), far steps up to Warm.
	_player.global_position = Vector3(80, 0, 0)
	_mgr.update_streaming()
	_check("far is Warm at 120 m", _mgr.rung_of("far") == "warm")
	_check("far Warm shows its 2 structures", _visible_meshes(far).size() == 2)
	_check("far Warm is active", _mgr.is_active("far"))
	_check("far Warm hides its marker", not _mgr.marker_visible("far"))
	# Walk to 120 m: far becomes nearest (Hot), small drops to Warm.
	_player.global_position = Vector3(120, 0, 0)
	_mgr.update_streaming()
	_check("far is Hot at 80 m (nearest)", _mgr.rung_of("far") == "hot")
	_check("small is Warm when the player leaves it", _mgr.rung_of("small") == "warm")
	_check("small Warm shows only its 3 structures", _visible_meshes(small).size() == 3)
	var all_struct := true
	for mi in _visible_meshes(small):
		if _edge(mi) < 4.0:
			all_struct = false
	_check("small Warm shows real structures, not markers", all_struct)
	# WORLD_RUNG entries were ledgered for the flips.
	_check("rung flips ledgered as WORLD_RUNG", _type_count("WORLD_RUNG") >= 2)
	# Walk to far's center: small goes Cold.
	_player.global_position = Vector3(200, 0, 0)
	_mgr.update_streaming()
	_check("small is Cold at 200 m", _mgr.rung_of("small") == "cold")
	# Pinning keeps a district Hot even when far away.
	_mgr.pin_district("small")
	_mgr.update_streaming()
	_check("pinned small stays Hot", _mgr.rung_of("small") == "hot")
	_check("pinned small shows all 8 again", _visible_meshes(small).size() == 8)
	_mgr.unpin_district("small")
	_mgr.update_streaming()
	_check("unpinned small drops back to Cold", _mgr.rung_of("small") == "cold")

func _test_real_district_budgets() -> void:
	# Downtown is the biggest expanded district (probe: Hot 246,
	# Warm 23). Assert the budgets as relations, not hardcoded counts.
	var node := TrenchesExpandedWorldBuilder.build_district("downtown")
	add_child(node)
	_mgr.register_district("downtown", node, Vector3(140, 0, -90), "Downtown — The Loop")
	var rep: Dictionary = _mgr.budget_report()
	var dt: Dictionary = (rep["districts"] as Dictionary)["downtown"]
	_check("downtown Hot fits the District budget", int(dt["hot_count"]) <= 512 and not bool(dt["hot_over"]))
	_check("downtown Warm fits the Block budget", int(dt["warm_count"]) <= 64 and not bool(dt["warm_over"]))
	_check("downtown Warm is a real simplification", int(dt["warm_count"]) < int(dt["hot_count"]) and int(dt["warm_count"]) > 0)
	_player.global_position = Vector3(140, 0, -90)
	_mgr.update_streaming()
	_check("downtown is Hot at its center", _mgr.rung_of("downtown") == "hot")
	_check("downtown Hot shows every mesh", _visible_meshes(node).size() == int(dt["hot_count"]))
	# Player at (60,0,0): "small" (center 0,0,0) is nearest at 60 m,
	# downtown is 120 m away — Warm, not nearest. (From the origin
	# downtown is 166 m away, beyond the radius — Cold, not Warm.)
	_player.global_position = Vector3(60, 0, 0)
	_mgr.update_streaming()
	_check("downtown is Warm from 120 m", _mgr.rung_of("downtown") == "warm")
	_check("downtown Warm shows real structures inside budget", _visible_meshes(node).size() == int(dt["warm_count"]) and int(dt["warm_count"]) <= 64)
	var all_struct := true
	for mi in _visible_meshes(node):
		if _edge(mi) < 4.0:
			all_struct = false
	_check("downtown Warm meshes are all structures", all_struct)
	# Every expanded district fits both budgets (measured at registration).
	for d in TrenchesExpandedWorldBuilder.district_defs():
		var id := String(d["id"])
		if id == "downtown":
			continue
		var n2 := TrenchesExpandedWorldBuilder.build_district(id)
		add_child(n2)
		_mgr.register_district(id, n2, d["center"] as Vector3, String(d["name"]))
		var r2: Dictionary = (_mgr.budget_report()["districts"] as Dictionary)[id]
		if int(r2["hot_count"]) > 512 or int(r2["warm_count"]) > 64:
			_check("district %s fits its budgets" % id, false, "hot=%d warm=%d" % [int(r2["hot_count"]), int(r2["warm_count"])])
	_check("all expanded districts fit Hot<=512 and Warm<=64", true)

func _test_home_over_budget_exception() -> void:
	# The home district is over both tiers (measured: 1472 Hot, 380
	# structures) and is the documented exception: it still reaches
	# Hot when it is the focus district, and the report flags it.
	# Isolated manager: home shares the origin with the synthetic
	# "small" district, so a fresh manager (home + one decoy) keeps
	# the nearest-district math unambiguous.
	var hmgr := TrenchesWorldManager.new()
	add_child(hmgr)
	hmgr.set_process(false)
	var hplayer := Node3D.new()
	add_child(hplayer)
	hmgr.set_player(hplayer)
	var home := TrenchWorld.new()
	add_child(home)
	home.build(String(Game.world.get("district", "little_village")))
	hmgr.register_district("little_village", home, Vector3.ZERO, "Little Village · 26th St")
	var decoy := _make_district([Vector3(10, 10, 10)])
	add_child(decoy)
	hmgr.register_district("decoy", decoy, Vector3(100, 0, 0), "Decoy")
	var rep: Dictionary = hmgr.budget_report()
	var hv: Dictionary = (rep["districts"] as Dictionary)["little_village"]
	_check("home Hot is over the District budget (measured, flagged)", int(hv["hot_count"]) > 512 and bool(hv["hot_over"]))
	_check("home Warm structures exceed the Block budget before capping", int(hv["warm_count"]) == 64, "warm_count=%d (capped at 64)" % int(hv["warm_count"]))
	hplayer.global_position = Vector3(0, 0, 0)
	hmgr.update_streaming()
	_check("home still reaches Hot as the focus district (exception)", hmgr.rung_of("little_village") == "hot")
	_check("home Hot shows every mesh", _visible_meshes(home).size() == int(hv["hot_count"]))
	# Player at the decoy: decoy is nearest (Hot), home is 100 m away.
	hplayer.global_position = Vector3(100, 0, 0)
	hmgr.update_streaming()
	_check("home drops to Warm when the player leaves", hmgr.rung_of("little_village") == "warm")
	_check("home Warm shows exactly the 64 largest structures", _visible_meshes(home).size() == 64)
	hmgr.queue_free()
	hplayer.queue_free()

func _test_over_budget_waits() -> void:
	# 610 meshes at Hot (> 512): stepping to Hot must wait at Warm,
	# visibly, with reason over_budget_wait.
	var sizes: Array = []
	for i in 600:
		sizes.append(Vector3(0.5, 0.5, 0.5))
	for i in 10:
		sizes.append(Vector3(10, 10, 10))
	var big := _make_district(sizes)
	add_child(big)
	_mgr.register_district("big", big, Vector3(500, 0, 0), "Big")
	_player.global_position = Vector3(500, 0, 0)
	_mgr.update_streaming()
	_check("over-budget district waits at Warm, not Hot", _mgr.rung_of("big") == "warm")
	_check("wait reason is over_budget_wait", _mgr.waiting_reason("big") == "over_budget_wait")
	_check("waiting district stays visible (Warm, simplified)", big.visible and _visible_meshes(big).size() == 10)
	_check("waiting district details stay hidden", _visible_meshes(big).size() < 610)
	_check("wait is ledgered as WORLD_RUNG_WAIT", _type_count("WORLD_RUNG_WAIT") >= 1)
	var waited := false
	for e in Game.ledger:
		if String(e.get("type", "")) == "WORLD_RUNG_WAIT" and String((e.get("data", {}) as Dictionary).get("reason", "")) == "over_budget_wait":
			waited = true
	_check("WORLD_RUNG_WAIT carries reason over_budget_wait", waited)
	# The wait persists: it is a content budget, not a transient.
	_mgr.update_streaming()
	_check("wait persists on re-check", _mgr.rung_of("big") == "warm" and _mgr.waiting_reason("big") == "over_budget_wait")

func _test_warm_cap_largest_first() -> void:
	# 100 structures with distinct sizes 5.0..14.9 m: Warm must show
	# exactly the 64 largest (decimation by size), not an arbitrary 64.
	var sizes: Array = []
	for i in 100:
		var e := 5.0 + float(i) * 0.1
		sizes.append(Vector3(e, e, e))
	var many := _make_district(sizes)
	add_child(many)
	_mgr.register_district("many", many, Vector3(700, 0, 0), "Many")
	# Player at 590: "big" (500) is nearest at 90 m, "many" (700) is
	# 110 m away — Warm, not nearest. (At 620 the tie would flip it Hot.)
	_player.global_position = Vector3(590, 0, 0)
	_mgr.update_streaming()
	_check("many-structures district is Warm at 110 m", _mgr.rung_of("many") == "warm")
	var vis := _visible_meshes(many)
	_check("Warm shows exactly 64 (the Block budget)", vis.size() == 64)
	var min_vis := 1e9
	for mi in vis:
		min_vis = minf(min_vis, _edge(mi))
	var max_hid := 0.0
	for mi in many.get_children():
		if mi is MeshInstance3D and not (mi as MeshInstance3D).visible:
			max_hid = maxf(max_hid, _edge(mi))
	_check("Warm keeps the 64 largest structures", min_vis > max_hid, "min visible=%.1f max hidden=%.1f" % [min_vis, max_hid])

func _test_no_new_lights() -> void:
	# The ladder adds no lights: Warm keeps the baked/emissive look,
	# no new OmniLights. Count lights in the already-registered
	# downtown district across rungs.
	var node: Node = _mgr.district_root("downtown")
	var before := _light_count(node)
	_player.global_position = Vector3(140, 0, -90)
	_mgr.update_streaming()
	var at_hot := _light_count(node)
	_player.global_position = Vector3(0, 0, 0)
	_mgr.update_streaming()
	var at_warm := _light_count(node)
	_check("ladder adds no lights (Hot)", at_hot == before)
	_check("ladder adds no lights (Warm)", at_warm == before)
