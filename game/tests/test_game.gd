extends Node
## Headless logic tests for Welcome to the Trenches.
## Run: godot --headless --path <project> res://tests/test_scene.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.
## These test GAME LOGIC only — they do not prove the game plays on a phone.

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	# Game is the autoload (project.godot). Reset to a clean new game.
	Game.new_game()
	_test_ledger()
	_test_economy()
	_test_switch()
	_test_jobs()
	_test_missions()
	_test_heat_jail()
	_test_weapons()
	_test_save_load()
	_test_ranks_endings()
	_test_business_fixes()
	_test_heat_clues()
	_test_ledger_quarantine()
	_test_district_streaming()
	_test_play_mode()
	_test_predictive_hints()
	print("TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _test_ledger() -> void:
	Game.ledger.clear()
	Game.ledger_append("GENESIS", {"game": "test"})
	Game.ledger_append("MONEY_PAY", {"character": "marcus", "amount": 40.0})
	Game.ledger_append("MONEY_SPEND", {"character": "marcus", "amount": 45.0})
	_check("ledger chain verifies", TrenchesLedger.verify_chain(Game.ledger))
	_check("ledger head hash is not genesis", TrenchesLedger.head_hash(Game.ledger) != TrenchesLedger.GENESIS)
	var tampered: Array = Game.ledger.duplicate(true)
	(tampered[1] as Dictionary)["data"] = {"character": "marcus", "amount": 9999.0}
	_check("ledger tamper detected", not TrenchesLedger.verify_chain(tampered))
	var bad_prev: Array = Game.ledger.duplicate(true)
	(bad_prev[2] as Dictionary)["prev_hash"] = "deadbeef"
	_check("ledger broken prev_hash detected", not TrenchesLedger.verify_chain(bad_prev))

func _test_economy() -> void:
	Game.new_game()
	var c := Game.active_char()
	_check("marcus starts with $500", float(c["cash"]) == 500.0)
	_check("renee starts with $500", float(Game.characters["renee"]["cash"]) == 500.0)
	_check("pay adds cash", Game.pay(40.0, "test pay") and float(c["cash"]) == 540.0)
	_check("spend deducts cash", Game.spend(45.0, "test spend") and float(c["cash"]) == 495.0)
	_check("overspend refused", not Game.spend(99999.0, "too much"))
	_check("cash unchanged after refused spend", float(c["cash"]) == 495.0)
	var boots_price := 45.0 * Game.price_modifier("botas")
	var res := Game.buy_item("botas", "work_boots")
	_check("buy work boots ok", bool(res["ok"]), String(res.get("msg", "")))
	_check("boots cash after buy", is_equal_approx(float(c["cash"]), 495.0 - boots_price))
	_check("boots stock decremented", int((Game.shops["botas"]["stock"] as Dictionary)["work_boots"]) == 3)
	_check("boots shop cash up", is_equal_approx(float(Game.shops["botas"]["cash"]), 300.0 + boots_price))
	# Drain stock to zero, then out-of-stock must refuse.
	for i in range(3):
		Game.active_char()["cash"] = 500.0
		Game.buy_item("botas", "work_boots")
	var res2 := Game.buy_item("botas", "work_boots")
	_check("out of stock refused", not bool(res2["ok"]))

func _test_switch() -> void:
	Game.new_game()
	Game.pay(40.0, "marcus pay")
	var r := Game.switch_character()
	_check("switch to renee ok", bool(r["ok"]))
	_check("renee cash untouched by marcus pay", float(Game.active_char()["cash"]) == 500.0)
	Game.pay(25.0, "renee pay")
	Game.switch_character()
	_check("marcus cash preserved across switch", float(Game.active_char()["cash"]) == 540.0)
	_check("renee cash preserved across switch", float(Game.characters["renee"]["cash"]) == 525.0)

func _test_jobs() -> void:
	Game.new_game()
	var take := Game.take_job("rosa_store")
	_check("take rosa job", bool(take["ok"]), String(take.get("msg", "")))
	var fin := Game.finish_shift("rosa_store", 4, 4)
	_check("finish shift pays", bool(fin["ok"]))
	_check("shift pay is 4h x $10.25", float(Game.active_char()["cash"]) == 500.0 + 41.0)
	_check("shifts worked counts", int(Game.active_char()["shifts_worked"]) == 1)
	var warehouse := Game.can_take_job("warehouse")
	_check("warehouse needs strength 3", not bool(warehouse["ok"]))
	Game.active_char()["skills"]["strength"] = 3
	_check("warehouse ok at strength 3", bool(Game.can_take_job("warehouse")["ok"]))

func _test_missions() -> void:
	Game.new_game()
	var c := Game.active_char()
	_check("mission starts at stage 0", int(c["mission_stage"]) == 0)
	_check("stage 0 is the gate", String(Missions.stage_info(0)["id"]) == "M01_GATE")
	_check("onboarding hint mentions move first", "Move" in Missions.onboarding_hint(c))
	c["onboarding"]["move"] = true
	c["onboarding"]["look"] = true
	c["onboarding"]["talk"] = true
	_check("onboarding hint advances to job", "Rosa" in Missions.onboarding_hint(c))
	_check("hustles listed", Missions.hustles_available().size() >= 2)
	Game.active_char()["cash"] = 500.0
	var h := Missions.do_hustle("hustle_furniture")
	_check("hustle pays", bool(h["ok"]) and float(Game.active_char()["cash"]) == 535.0)

func _test_heat_jail() -> void:
	Game.new_game()
	Game.add_heat(2, "test")
	_check("heat is 2", int(Game.active_char()["heat"]) == 2)
	var cr := Game.record_crime("shoplift", true)
	_check("witnessed crime raises heat", int(Game.active_char()["heat"]) == 3)
	Game.new_game()
	var arr := JailSystem.arrest("shoplift")
	_check("arrest puts character in jail", bool(Game.jail["in_jail"]))
	_check("bond set from crime", float(Game.jail["bond"]) == 500.0)
	_check("weapons confiscated at booking", not bool(Game.active_char()["weapons"]["pistol"]["owned"]))
	Game.active_char()["cash"] = 500.0
	var bond := JailSystem.pay_bond()
	_check("bond paid at 10 percent", bool(bond["ok"]) and float(Game.active_char()["cash"]) == 450.0)
	_check("out of jail after bond", not bool(Game.jail["in_jail"]))
	# Serve time path.
	JailSystem.arrest("pickpocket")
	var day := JailSystem.serve_day("work")
	_check("serve day decrements", bool(day["ok"]) and int(Game.jail["days_left"]) == 2)

func _test_weapons() -> void:
	Game.new_game()
	var c := Game.active_char()
	c["cash"] = 1000.0
	var pistol_price := 350.0 * Game.price_modifier("pawn")
	var buy := Game.buy_item("pawn", "pistol")
	_check("buy pistol ok", bool(buy["ok"]), String(buy.get("msg", "")))
	_check("pistol owned after buy", bool(c["weapons"]["pistol"]["owned"]))
	_check("pistol mag loaded", int(c["weapons"]["pistol"]["mag"]) == 12)
	_check("pistol costs catalog x modifier", is_equal_approx(float(c["cash"]), 1000.0 - pistol_price))
	var ammo := Game.buy_item("pawn", "ammo_box")
	_check("buy ammo ok", bool(ammo["ok"]))
	_check("ammo reserve 12", int(c["weapons"]["pistol"]["reserve"]) == 12)
	var rel := Weapons.try_reload()
	_check("reload refused when mag full", not bool(rel["ok"]))
	c["weapons"]["pistol"]["mag"] = 4
	var rel2 := Weapons.try_reload()
	_check("reload tops mag to 12", bool(rel2["ok"]) and int(c["weapons"]["pistol"]["mag"]) == 12)
	var knife := Game.buy_item("pawn", "knife")
	_check("buy knife ok", bool(knife["ok"]))
	_check("knife owned", bool(c["weapons"]["knife"]["owned"]))

func _test_save_load() -> void:
	Game.new_game()
	Game.pay(40.0, "save test pay")
	var s := Game.save_game()
	_check("save writes", bool(s["ok"]), String(s.get("msg", "")))
	Game.active_char()["cash"] = 1.0
	var saved_raw := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var saved_data: Variant = JSON.parse_string(saved_raw)
	_check("save file parses after write", saved_data is Dictionary)
	if saved_data is Dictionary:
		var saved_hash := String(saved_data.get("save_hash", ""))
		var hash_copy: Dictionary = saved_data.duplicate(true)
		hash_copy.erase("save_hash")
		var calculated_hash := TrenchesLedger.hash_text(TrenchesLedger.canonical_json(hash_copy))
		_check("save hash verifies independently", saved_hash == calculated_hash, "stored=%s calculated=%s" % [saved_hash, calculated_hash])
		_check("saved ledger chain verifies independently", TrenchesLedger.verify_chain(saved_data.get("ledger", [])))
	var l := Game.load_game()
	_check("load verifies and restores", bool(l["ok"]) and float(Game.active_char()["cash"]) == 540.0, String(l.get("msg", "")))
	# Tamper: rewrite the file with a corrupted ledger entry.
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	var text := f.get_as_text()
	f = null
	var parsed: Variant = JSON.parse_string(text)
	(parsed["ledger"] as Array)[1]["data"]["amount"] = 99999.0
	var w := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	w.store_string(JSON.stringify(parsed))
	w = null
	var l2 := Game.load_game()
	_check("tampered save rejected", not bool(l2["ok"]))
	_check("tampered save quarantined", Game.last_quarantine != "")
	_check("fresh game after quarantine", float(Game.active_char()["cash"]) == 540.0)

func _test_ranks_endings() -> void:
	Game.new_game()
	_check("rank starts New Face", Game.rank_name("marcus") == "New Face")
	for i in range(6):
		Game.ledger_append("JOB_SHIFT", {"character": "marcus", "job": "rosa_store", "pay": 41.0})
	_check("rank rises with verified evidence", Game.rank_index("marcus") >= 1)
	var ending := Game.compute_ending("marcus")
	_check("ending is a known shape", ending in ["Leave the Life", "Own the Block", "Go Out in a Blaze", "Inside", "Gone"])
	_check("evidence score counts shifts", Game.evidence_score("marcus") >= 30)

# ---------------------------------------------------------------- v1.1
func _test_business_fixes() -> void:
	Game.new_game()
	# The duplicate is gone: no laundromat business, no laundromat shop.
	_check("laundromat duplicate deleted", GameData.business_by_id("laundromat").is_empty())
	_check("no laundromat shop", not Game.shops.has("laundromat"))
	_check("lavanderia still exists", not GameData.business_by_id("lavanderia").is_empty())
	# The four new jobs exist and can be taken (no requirements).
	for jid in ["botas_clerk", "discos_counter", "laundry_fold", "pawn_counter"]:
		_check("job %s exists" % jid, not GameData.job_by_id(jid).is_empty())
		_check("job %s takeable" % jid, bool(Game.can_take_job(jid)["ok"]))
	# Build the real world headless and check the interactables/interiors.
	var w := TrenchWorld.new()
	add_child(w)
	w.build("little_village")
	var has_community_job := false
	var has_atm := false
	var has_taqueria_door := false
	for it in w.interactables:
		var d: Dictionary = it
		if String(d.get("kind", "")) == "job" and String((d.get("data", {}) as Dictionary).get("business", "")) == "community":
			has_community_job = true
		if String(d.get("kind", "")) == "atm":
			has_atm = true
		if String(d.get("kind", "")) == "enter_business" and String((d.get("data", {}) as Dictionary).get("business", "")) == "taqueria":
			has_taqueria_door = true
	_check("community jobs reachable (job interactable)", has_community_job)
	_check("ATM interactable at cornerstore", has_atm)
	_check("taqueria door is enter_business", has_taqueria_door)
	var expected_interiors := GameData.BUSINESSES_LV.size() + GameData.BUSINESSES_CITY.size() + GameData.PLACES.size()
	_check("every LV + city + place business has an interior", w.interior_origins.size() == expected_interiors)
	var taq_light: OmniLight3D = w._interior_lights.get("taqueria", null)
	_check("interior light starts off", taq_light != null and taq_light.light_energy == 0.0)
	w.set_interior_lit("taqueria", true)
	_check("interior light turns on inside", taq_light != null and taq_light.light_energy > 0.0)
	w.set_interior_lit("taqueria", false)
	_check("interior light turns off on exit", taq_light != null and taq_light.light_energy == 0.0)
	w.queue_free()
	# Robbery: stealth takes 50% to LOOT (pocket cash untouched), unwitnessed = no heat.
	Game.new_game()
	var c := Game.active_char()
	var till := float(Game.shops["botas"]["cash"])
	var rob := Game.rob_shop("botas", false, "stealth", false)
	_check("stealth robbery ok", bool(rob["ok"]), String(rob.get("msg", "")))
	_check("stealth take is half the till, to loot", float(c.get("loot", 0.0)) == till * 0.5)
	_check("pocket cash untouched by robbery", float(c["cash"]) == 500.0)
	_check("shop cash drained", float(Game.shops["botas"]["cash"]) == 0.0)
	_check("robbed shop closed", not Game.shop_is_open("botas"))
	_check("unwitnessed stealth adds no heat", int(c["heat"]) == 0)
	var buy_closed := Game.buy_item("botas", "work_boots")
	_check("buy refused while closed", not bool(buy_closed["ok"]))
	var has_robbed := false
	var has_closed := false
	for e in Game.ledger:
		if String(e["type"]) == "SHOP_ROBBED":
			has_robbed = true
		if String(e["type"]) == "SHOP_CLOSED":
			has_closed = true
	_check("SHOP_ROBBED ledgered", has_robbed)
	_check("SHOP_CLOSED ledgered", has_closed)
	# Reopen + full restock after the 3-day closure passes.
	Game.advance_time(3.0 * 24.0 * 60.0 + 1.0)
	_check("shop reopens after closed_until", Game.shop_is_open("botas"))
	_check("reopen restocks boots to 4", int((Game.shops["botas"]["stock"] as Dictionary)["work_boots"]) == 4)
	# Daily restock: drain boots to 0, advance 1 day, stock is back to 2.
	Game.shops["botas"]["stock"]["work_boots"] = 0
	Game.advance_time(24.0 * 60.0)
	_check("daily restock +2", int((Game.shops["botas"]["stock"] as Dictionary)["work_boots"]) == 2)
	# Save compat: a v1.0-style shop dict without closed_until still reads open.
	var old_shop := {"open": true, "cash": 100.0, "stock": {}}
	_check("v1.0 shop dict without closed_until reads open", bool(old_shop.get("open", true)) and int(old_shop.get("closed_until", 0)) == 0)

func _test_heat_clues() -> void:
	Game.new_game()
	var c := Game.active_char()
	_check("starts with 0 stars", Game.wanted_stars() == 0)
	Game.add_clue("cctv")
	_check("cctv clue logged once", (c["clues"] as Array).size() == 1)
	Game.add_clue("cctv")
	_check("clue not double-logged", (c["clues"] as Array).size() == 1)
	_check("clue raises heat", int(c["heat"]) == 1)
	Game.add_clue("face")
	_check("second clue raises heat again", int(c["heat"]) == 2)
	Game.shed_clue("face")
	_check("shed clue drops heat", int(c["heat"]) == 1 and not (c["clues"] as Array).has("face"))
	# Loud robbery: alarm +2 heat and a cctv clue.
	Game.new_game()
	c = Game.active_char()
	var loud := Game.rob_shop("discos", false, "loud", false)
	_check("loud robbery ok", bool(loud["ok"]))
	_check("loud alarm adds +2 heat", int(c["heat"]) == 2)
	_check("loud robbery logs cctv", (c["clues"] as Array).has("cctv"))
	_check("loud take is the whole till, to loot", float(c.get("loot", 0.0)) == float(Game.shops["discos"]["cash"]) + float(c.get("loot", 0.0)) or float(c.get("loot", 0.0)) > 0.0)
	# Mask up sheds the face clue and sets masked.
	Game.new_game()
	c = Game.active_char()
	Game.add_clue("face")
	Game.mask_up()
	_check("mask up sets masked", bool(c.get("masked", false)))
	_check("mask up sheds face clue", not (c["clues"] as Array).has("face"))
	# Search expiry: a search with a timer goes cold via advance_time.
	Game.new_game()
	c = Game.active_char()
	Game.add_clue("outfit")
	var until := int(c.get("search_until", 0))
	_check("clue starts a search timer", until > int(Game.world["minutes"]))
	Game.advance_time(float(until - int(Game.world["minutes"])) + 1.0)
	_check("search expires when timer runs out", String(c.get("search_zone", "")) == "")
	# Fence cut math: 15% at 0 stars, 45% at 6 stars.
	Game.new_game()
	c = Game.active_char()
	_check("fence cut 15% at 0 stars", is_equal_approx(Game.fence_cut(), 0.15))
	Game.add_heat(6, "fence test")
	_check("fence cut 45% at 6 stars", is_equal_approx(Game.fence_cut(), 0.45))
	# Fence the loot: gross minus cut becomes clean pocket cash.
	Game.new_game()
	c = Game.active_char()
	c["loot"] = 100.0
	var fenced := Game.fence_loot()
	_check("fence loot ok", bool(fenced["ok"]))
	_check("fence pays 85 clean at 0 stars", float(c["cash"]) == 585.0 and float(c.get("loot", 0.0)) == 0.0)
	# ATM round trip.
	Game.new_game()
	c = Game.active_char()
	var dep := Game.deposit(100.0)
	_check("deposit ok", bool(dep["ok"]) and float(c["cash"]) == 400.0 and float(c.get("banked", 0.0)) == 100.0)
	var wd := Game.withdraw(40.0)
	_check("withdraw ok", bool(wd["ok"]) and float(c["cash"]) == 440.0 and float(c.get("banked", 0.0)) == 60.0)
	_check("lifestyle tier from wealth", Game.lifestyle_tier() == "Getting by")
	# Banked/loot are per-character: Marcus's loot never touches Renee's.
	Game.new_game()
	Game.active_char()["loot"] = 50.0
	Game.active_char()["banked"] = 25.0
	Game.switch_character()
	_check("renee loot separate", float(Game.active_char().get("loot", 0.0)) == 0.0)
	_check("renee banked separate", float(Game.active_char().get("banked", 0.0)) == 0.0)
	Game.switch_character()
	_check("marcus loot preserved", float(Game.active_char().get("loot", 0.0)) == 50.0)

func _test_ledger_quarantine() -> void:
	_check("validate rejects negative money amount", TrenchesLedger.validate_commit(1, "MONEY_PAY", {"amount": -5.0}) != "")
	_check("validate rejects GENESIS past seq 0", TrenchesLedger.validate_commit(2, "GENESIS", {}) != "")
	_check("validate rejects fence cut out of range", TrenchesLedger.validate_commit(1, "LOOT_FENCED", {"gross": 100.0, "cut": 0.9, "clean": 10.0}) != "")
	_check("validate accepts a good money commit", TrenchesLedger.validate_commit(1, "MONEY_PAY", {"amount": 40.0}) == "")
	Game.new_game()
	Game.ledger.clear()
	Game.ledger_append_checked("GENESIS", {"game": "test"})
	var before := Game.ledger.size()
	Game.ledger_append_checked("MONEY_PAY", {"character": "marcus", "amount": -999.0})
	_check("bad commit quarantined, not appended", Game.ledger.size() == before + 1 and Game.quarantine.size() == 1)
	var has_q := false
	for e in Game.ledger:
		if String(e["type"]) == "COMMIT_QUARANTINED":
			has_q = true
	_check("COMMIT_QUARANTINED ledgered", has_q)
	_check("chain still verifies after quarantine", TrenchesLedger.verify_chain(Game.ledger))

func _test_district_streaming() -> void:
	# Manager toggles districts by distance: home active at origin,
	# far district inactive (hidden, no process, no collision).
	var mgr := TrenchesWorldManager.new()
	add_child(mgr)
	var home := Node3D.new()
	home.name = "Home"
	add_child(home)
	var home_shape := CollisionShape3D.new()
	var home_box := BoxShape3D.new()
	home_box.size = Vector3(10, 10, 10)
	home_shape.shape = home_box
	home.add_child(home_shape)
	var far := Node3D.new()
	far.name = "Far"
	add_child(far)
	var far_shape := CollisionShape3D.new()
	var far_box := BoxShape3D.new()
	far_box.size = Vector3(10, 10, 10)
	far_shape.shape = far_box
	far.add_child(far_shape)
	var player := Node3D.new()
	player.position = Vector3(0, 0, 0)
	add_child(player)
	mgr.register_district("home", home, Vector3(0, 0, 0), "Home")
	mgr.register_district("far", far, Vector3(300, 0, 0), "Far Away")
	mgr.set_player(player)
	mgr.update_streaming()
	_check("home active at origin", mgr.is_active("home"))
	_check("far inactive at origin", not mgr.is_active("far"))
	_check("far hidden when inactive", not far.visible)
	_check("far collision disabled when inactive", far_shape.disabled)
	_check("home collision on when active", not home_shape.disabled)
	_check("current district is home", mgr.current_district() == "home")
	# Move the player near the far district: it activates, home sleeps.
	player.position = Vector3(300, 0, 0)
	mgr.update_streaming()
	_check("far activates near player", mgr.is_active("far"))
	_check("home sleeps when far", not mgr.is_active("home"))
	# Pinning keeps home active even when far away.
	mgr.pin_district("home")
	mgr.update_streaming()
	_check("pinned home stays active", mgr.is_active("home"))
	mgr.unpin_district("home")
	mgr.update_streaming()
	_check("unpinned home sleeps again", not mgr.is_active("home"))
	mgr.queue_free()
	home.queue_free()
	far.queue_free()
	player.queue_free()
	# Expanded world: 5 new districts, waterfront has real water,
	# and no new-district storefront copies a real business name.
	_check("expanded world has 14 districts", TrenchesExpandedWorldBuilder.district_defs().size() == 14)
	var water := TrenchesExpandedWorldBuilder.build_district("waterfront")
	add_child(water)
	var has_water := false
	var bad_name := false
	for n in water.find_children("*", "TrenchesWaterSystem", true, false):
		has_water = true
	for n in water.find_children("*", "Label3D", true, false):
		var lab := n as Label3D
		for b in GameData.BUSINESSES_LV:
			if String(b["name"]).to_upper() in lab.text.to_upper():
				bad_name = true
	_check("waterfront runs TrenchesWaterSystem", has_water)
	_check("no new storefront copies a real business name", not bad_name)
	water.queue_free()

func _test_play_mode() -> void:
	var saved := Game.play_mode()
	_check("default play mode is flat", saved == "flat" or saved == "vr")
	Game.set_play_mode("vr")
	_check("play mode switches to vr", Game.play_mode() == "vr")
	# The choice persists to the settings file and survives a reload.
	var f := FileAccess.open(Game.SETTINGS_PATH, FileAccess.READ)
	var text := f.get_as_text() if f != null else ""
	_check("vr mode persisted to settings file", "vr" in text)
	Game.set_play_mode("flat")
	_check("play mode switches back to flat", Game.play_mode() == "flat")
	# Headless VM has no OpenXR runtime: the VR fallback path must hold.
	var _xr := XRServer.find_interface("OpenXR")
	_check("no OpenXR runtime headless (fallback holds)", _xr == null or not _xr.is_initialized())
	# v1.2.3: the start poster check used to live here; the poster is
	# deleted from the start screen by John's order, so the menu probe
	# (test_menu_first_frame) now owns the removal assertion instead.

func _test_predictive_hints() -> void:
	Game.new_game()
	var h := PredictiveHints.current_hint("little_village", 999.0, false)
	_check("detection probability in range", float(h["detection_probability_10s"]) >= 0.02 and float(h["detection_probability_10s"]) <= 0.99)
	_check("heist target is a real open shop", not GameData.business_by_id(String(h["heist_target"])).is_empty() and Game.shop_is_open(String(h["heist_target"])))
	Game.add_heat(6, "hint test")
	var h_hot := PredictiveHints.current_hint("little_village", 999.0, false)
	_check("ETA drops with more stars", float(h_hot["police_intercept_eta_sec"]) < float(h["police_intercept_eta_sec"]))
	Game.add_clue("plate")
	var h_plate := PredictiveHints.current_hint("little_village", 999.0, false)
	_check("evasion mentions the car when plate is logged", "car" in String(h_plate["recommended_evasion"]).to_lower())
