extends Node
# v1.3 tests: one block per module + end-to-end integration chains over the Bus.
var _passed: = 0
var _failed: = 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	_t_weather()
	_t_timeline()
	_t_braid_knot()
	_t_braid_loopback()
	_t_braid_crossing()
	_t_braid_rebuild()
	_t_word_determinism()
	_t_word_independence()
	_t_word_contested()
	_t_outfit_heat()
	_t_standing_fear()
	_t_territory()
	_t_payday()
	_t_wage_raise()
	_t_npc_brain()
	_t_governor()
	_t_save_sections()
	_t_migration_v12()
	_t_content_fallback()
	_t_modules_small()
	_t_integration_robbery_chain()
	_t_titan_bricks()
	_t_titan_spine()
	_t_input_map()
	print("V13 TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _fresh() -> void:
	Game.new_game()
	Bus.clear_history()

func _types() -> Array:
	var out: Array = []
	for e in Game.ledger:
		out.append(String(e["type"]))
	return out

func _count_type(t: String) -> int:
	return _types().count(t)

# ---------------------------------------------------------------- weather / time
func _t_weather() -> void:
	_fresh()
	_check("game calendar: June 1, 2015 is a Monday (weekday 1)", int(Game.game_calendar()["weekday"]) == 1 and int(Game.game_calendar()["month"]) == 6)
	_check("game season in June is summer (not the device's December)", Game.game_season() == "summer")
	var snow: = false
	seed(1234)
	for i in range(400):
		Game.roll_weather()
		if String(Game.world["weather"]) == "snow":
			snow = true
	_check("400 June weather rolls never give snow", not snow)
	Game.set_weather("snow")
	_check("set_weather('snow') refused in June", String(Game.world["weather"]) != "snow")
	Game.world["weather"] = "snow"
	Game.roll_weather()
	_check("stale snow from an old save is cleared in summer", String(Game.world["weather"]) != "snow")
	var fired: = Game.check_real_date_events()
	_check("no 'snow' date event in June", not fired.has("snow"))
	_check("snow is plausible in January", Game.weather_allowed("snow", 1) and not Game.weather_allowed("snow", 7))

# ---------------------------------------------------------------- timeline port
func _t_timeline() -> void:
	var t: = TrenchTimeline.new()
	var a: = t.append("marcus", {"robbed": "taqueria", "who": "marcus", "n": 3, "ok": true}, "rob")
	var b: = t.append("renee", {"heard": "robbery"}, "")
	_check("timeline hash matches the Python prototype (entry 0)", String(a["id"]) == "eefeef6a1dd4df6d36a5a507b8fed75039086fa2960267269a980e53d9d39996", String(a["id"]))
	_check("timeline hash matches the Python prototype (entry 1)", String(b["id"]) == "af37cffd7b960c4e159a3aaccbb106f20577b3b2e51a6afae5f30feb3a23dc23")
	_check("timeline verifies", bool(TrenchTimeline.verify_chain(t.entries)["ok"]))
	var bad: = t.jump_back(String(a["id"]), "renee", {"who": "renee"}, "flashback lie")
	_check("contradictory jump_back is quarantined", not bool(bad["ok"]) and t.quarantine.size() == 1 and t.entries.size() == 2)
	var good: = t.jump_back(String(a["id"]), "renee", {"who": "marcus", "seen_by": "rosa"}, "what really happened")
	_check("consistent jump_back commits", bool(good["ok"]) and t.entries.size() == 3)
	var br: = t.branch(String(a["id"]), "renee", {"run": "mobius"}, "second pass")
	_check("branch verifies independently", bool(t.verify_all()["ok"]) and (br["entries"] as Array).size() == 2)
	var tam: Array = t.entries.duplicate(true)
	tam[0]["facts"]["who"] = "nobody"
	_check("timeline tamper detected", not bool(TrenchTimeline.verify_chain(tam)["ok"]))

# ---------------------------------------------------------------- braid
func _t_braid_knot() -> void:
	_fresh()
	Game.ledger_append("RENT_MISSED", {"character": "marcus", "amount": 120.0, "home": "room"})
	var open: = TrenchBraid.open_strands(TrenchBraid.state(), "marcus")
	_check("missed rent opens a knot", open.size() == 1 and String(open[0]["kind"]) == "knot")
	Game.ledger_append("RENT_PAID", {"character": "marcus", "amount": 120.0, "home": "room"})
	var s: Dictionary = open[0]
	_check("paying a tier-2 knot moves it to closing until it loops back", String(s["status"]) == "closing")
	Game.advance_time(1500.0)
	_check("after its callback fires the knot is closed", String(s["status"]) == "closed")
	_fresh()
	Game.ledger_append("RENT_MISSED", {"character": "marcus", "amount": 120.0, "home": "room"})
	Game.world["minutes"] = int(Game.world["minutes"]) + 8 * 1440
	Game.advance_time(1.0)
	_check("past-due knot writes KNOT_BROKEN", _count_type("KNOT_BROKEN") == 1)

func _t_braid_loopback() -> void:
	var b: = TrenchBraid.empty_state()
	var e: = {"seq": 1, "type": "SHOP_ROBBED", "data": {"character": "marcus", "business": "pawn", "amount": 50.0, "gm": 0}, "entry_hash": "x1"}
	TrenchBraid.apply_entry(b, e, false)
	var s: Dictionary = b["strands"].values()[0]
	_check("robbery opens a tier-3 thread with a scheduled callback", int(s["tier"]) == 3 and (s["callbacks"] as Array).size() == 1)
	TrenchBraid._try_close(s, 10)
	_check("loop-back rule: tier-3 cannot close without a fired callback", String(s["status"]) != "closed")
	var cb: = {"seq": 2, "type": "BRAID_CALLBACK", "data": {"strand": String(s["id"]), "event": String(s["callbacks"][0]["event"]), "flip": false}}
	TrenchBraid.apply_entry(b, cb, false)
	_check("after the callback fires it can close", String(s["status"]) == "closed")

func _t_braid_crossing() -> void:
	_fresh()
	Game.ledger_append("WITNESS_REMEMBERS", {"character": "renee", "npc": "rosa", "crime": "none"})
	var before: = _count_type("BRAID_CROSSING")
	Game.ledger_append("SHOP_ROBBED", {"character": "marcus", "business": "taqueria", "amount": 80.0})
	_check("Marcus robbing Rosa crosses Renee's thread exactly once", _count_type("BRAID_CROSSING") - before == 1, str(_count_type("BRAID_CROSSING")))
	_check("crossing entries do not recurse", _count_type("BRAID_CROSSING") == 1)

func _t_braid_rebuild() -> void:
	_fresh()
	Game.ledger_append("RENT_MISSED", {"character": "marcus", "amount": 120.0, "home": "room"})
	Game.ledger_append("WITNESS_REMEMBERS", {"character": "renee", "npc": "rosa", "crime": "x"})
	Game.ledger_append("SHOP_ROBBED", {"character": "marcus", "business": "taqueria", "amount": 80.0})
	Game.ledger_append("JAIL_SERVED", {"character": "marcus", "charge": "robbery"})
	Game.advance_time(40.0 * 1440.0)
	var live: = JSON.stringify(Game.world["braid"]["strands"], "", true)
	var rebuilt: = JSON.stringify(TrenchBraid.rebuild_from_ledger(Game.ledger)["strands"], "", true)
	_check("rebuild_from_ledger equals the live braid", live == rebuilt)
	_check("a callback fired from the other side (Mobius flip)", (Game.world["braid"]["flips"] as Array).size() >= 1)

# ---------------------------------------------------------------- street word
func _word_run() -> Array:
	Game.world["word"] = StreetWord.empty_state()
	var r: = StreetWord.create("marcus", "robbed_store", "little_village", {"who": "marcus", "outfit": "grey hoodie", "car": "blue"}, "rosa", 5, 3, 600)
	StreetWord.state()["last_tick"] = 600
	StreetWord.tick(600 + 48 * 60)
	var hs: Array = (r["holders"] as Dictionary).keys()
	hs.sort()
	return [hs, JSON.stringify(r["details"])]

func _t_word_determinism() -> void:
	_fresh()
	var a: = _word_run()
	var b: = _word_run()
	_check("Street Word is deterministic over 48 ticks", JSON.stringify(a) == JSON.stringify(b))
	_check("the rumour travelled", (a[0] as Array).size() >= 3, str(a[0]))

func _t_word_independence() -> void:
	_fresh()
	var r: = StreetWord.create("marcus", "x", "little_village", {"who": "marcus"}, "marta", 1, 1, 0)
	for h in ["carmen", "lupe"]:
		r["holders"][h] = 1
		(r["backers"] as Array).append(h)
	StreetWord._update_state(r)
	_check("3 backers who are friends do not make it solid", String(r["state"]) == "liquid", String(r["state"]))
	var r2: = StreetWord.create("marcus", "x", "little_village", {"who": "marcus"}, "tony", 2, 1, 0)
	for h in ["ellis", "mr_johnson"]:
		r2["holders"][h] = 1
		(r2["backers"] as Array).append(h)
	StreetWord._update_state(r2)
	_check("3 independent backers make it solid", String(r2["state"]) == "solid")
	var r3: = StreetWord.create("marcus", "x", "little_village", {"who": "marcus"}, "chuy", 3, 1, 0)
	r3["holders"]["don_mateo"] = 1
	(r3["backers"] as Array).append("don_mateo")
	StreetWord._update_state(r3)
	_check("one trusted backer (Don Mateo) solidifies it", String(r3["state"]) == "solid")

func _t_word_contested() -> void:
	_fresh()
	Game.active_char()["favors"] = 2
	var r: = StreetWord.create("marcus", "robbed_store", "little_village", {"who": "marcus"}, "tony", 7, 3, 0)
	var res: = StreetWord.counter(String(r["id"]), "beto", "unknown")
	var c2: Dictionary = res["counter"]
	_check("a counter-rumour makes both contested", String(r["state"]) == "contested" and String(c2["state"]) == "contested")
	for h in ["ellis", "padre_luis"]:
		c2["holders"][h] = 1
		(c2["backers"] as Array).append(h)
	StreetWord._update_state(c2)
	_check("2 more independent backers resolve it", String(c2["state"]) == "solid" and String(r["state"]) == "faded")
	var sq: = StreetWord.squash(String(c2["id"]), "ellis")
	_check("squash spends a favour and removes the holder", bool(sq["ok"]) and not (c2["holders"] as Dictionary).has("ellis") and int(Game.active_char()["favors"]) == 1)

# ---------------------------------------------------------------- outfit heat
func _t_outfit_heat() -> void:
	_fresh()
	var c: = Game.active_char()
	_check("outfit heat starts Clean (HUD hidden)", OutfitHeat.state_for(OutfitHeat.value(c)) == "clean" and OutfitHeat.label_for(0.0) == "")
	Game.record_crime("robbery", true, [], {"business": "pawn"})
	var v1: = OutfitHeat.value(c)
	_check("a witnessed crime logs the outfit (amber 1-50)", OutfitHeat.state_for(v1) == "logged" and OutfitHeat.label_for(v1) == "OUTFIT LOGGED", str(v1))
	Game.record_crime("robbery", true, [], {"business": "pawn", "loud": true})
	_check("a loud second one goes Match Alert (51-100)", OutfitHeat.state_for(OutfitHeat.value(c)) == "match")
	var r0: = Game.police_detection_radius()
	Bus.publish("los_broken", {"character": "marcus", "seconds": 10.0})
	_check("breaking line of sight decays it", OutfitHeat.value(c) < 65.0 + 0.1 and OutfitHeat.value(c) > 0.0)
	_check("police see further while the outfit is logged", r0 > 25.0)
	Game.change_outfit("worker", "store")
	_check("changing clothes at a store clears it", OutfitHeat.value(c) == 0.0)

# ---------------------------------------------------------------- standing / fear / territory
func _t_standing_fear() -> void:
	_fresh()
	Game.current_district = "little_village"
	Game.shops["pawn"]["cash"] = 100.0
	Game.shops["pawn"]["open"] = true
	Game.rob_shop("pawn", true, "loud")
	var lv: = TrenchStanding.standing_in("marcus", "little_village")
	var pil: = TrenchStanding.standing_in("marcus", "pilsen")
	_check("a loud robbery raises Fear in the current district", int(lv["fear"]) == 6, str(lv))
	_check("…and only there", int(pil["fear"]) == 0)
	_check("every fear change is written with a reason", _count_type("FEAR_CHANGED") == 1)
	Bus.publish("fight_result", {"character": "marcus", "won": false})
	_check("losing a fight costs fear", int(TrenchStanding.standing_in("marcus", "little_village")["fear"]) == 2)

func _t_territory() -> void:
	_fresh()
	_check("territory states: 60 Contested, 61 Controlled, 90 Fortified", TrenchStanding.territory_state(60) == "Contested" and TrenchStanding.territory_state(61) == "Controlled" and TrenchStanding.territory_state(90) == "Fortified")
	TrenchStanding.territory()["little_village"] = 62
	TrenchStanding.shift_territory("little_village", -3, "test")
	_check("crossing a threshold publishes district_shift", Bus.count("district_shift") == 1 and _count_type("DISTRICT_SHIFT") == 1)
	_check("Pilsen territory tracked separately", int(TrenchStanding.territory()["pilsen"]) == 15)

# ---------------------------------------------------------------- economy
func _t_payday() -> void:
	_fresh()
	var c: = Game.active_char()
	c["skills"]["strength"] = 3
	Game.take_job("warehouse")
	var cash0: = float(c["cash"])
	Game.finish_shift("warehouse", 4, 4)
	_check("payroll shift Monday does not pay cash yet", float(c["cash"]) == cash0 and float(c["owed_wages"]) == 72.0, str(c["owed_wages"]))
	Game.world["minutes"] = 4 * 1440 + 16 * 60
	Game.advance_time(30.0)
	_check("not paid before Friday 17:00", float(c["cash"]) == cash0)
	Game.advance_time(60.0)
	_check("paid Friday at 17:00", float(c["cash"]) == cash0 + 72.0 and _count_type("PAYDAY") == 1)
	_check("small-shop jobs still pay cash at the end of the shift", not TrenchEconomy.is_payroll("rosa_store"))

func _t_wage_raise() -> void:
	_fresh()
	var job: = GameData.job_by_id("discos_counter")
	_check("minimum-wage job pays $8.25 in June 2015", TrenchEconomy.effective_wage(job) == 8.25)
	Game.world["minutes"] = 29 * 1440 + 23 * 60
	Game.advance_time(120.0)
	_check("WAGE_RAISE fires on July 1, 2015", _count_type("WAGE_RAISE") == 1 and Game.date_parts()["month"] == 7)
	Game.advance_time(3000.0)
	_check("…exactly once", _count_type("WAGE_RAISE") == 1)
	_check("then it pays $10.00", TrenchEconomy.effective_wage(job) == 10.0)
	_check("one boss cuts an hour instead", TrenchEconomy.effective_hours(GameData.job_by_id(GameData.WAGE_RAISE_HOUR_CUT)) == int(GameData.job_by_id(GameData.WAGE_RAISE_HOUR_CUT)["shift_hours"]) - 1)

# ---------------------------------------------------------------- npc brain
func _t_npc_brain() -> void:
	_fresh()
	var p: = NpcBrain.profile("rosa")
	_check("named profile has name, job, routine, relationships, memory", String(p["name"]) == "Rosa" and String(p["job"]) != "" and (p["routine"] as Array).size() > 0 and (p["talks_to"] as Array).size() > 0 and p.has("memory"))
	_check("every named character has a profile", NpcBrain.all_ids().size() >= 20)
	_check("routine: Rosa is at the taqueria at 10:00", NpcBrain.where_now("rosa", 10) == "taqueria")
	_check("neutral greeting in the morning", String(NpcBrain.reaction("marta", "marcus", {"hour": 9})["reaction"]) == "greet")
	OutfitHeat.add(Game.active_char(), 60.0, "test")
	_check("high outfit heat makes people nervous", String(NpcBrain.reaction("marta", "marcus", {"hour": 9})["reaction"]) == "nervous")
	var w: = String(NpcBrain.reaction("chuy", "marcus", {"weapon_out": true})["reaction"])
	_check("a weapon makes people flee or call police", w == "flee" or w == "call_police")
	Game.note_witness("rosa", "robbery")
	_check("profile memory reads the ledger", (NpcBrain.profile("rosa")["memory"] as Array).size() >= 1)

# ---------------------------------------------------------------- governor
func _t_governor() -> void:
	var s: = BctGovernor.tier_settings("survival")
	_check("Survival turns extras off (shadows kept short, 15 m, so tier drops do not pop)", float(s["shadow_dist"]) <= 15.0 and int(s["shadow_splits"]) == 1 and not bool(s["post_fx"]) and not bool(s["normal_maps"]) and not bool(s["fake_ao"]))
	var b: = BctGovernor.tier_settings("balanced")
	_check("Balanced: no grain/vignette pass", not bool(b["post_fx"]) and not bool(b["grain"]))
	_check("tiers shrink the crowd", int(BctGovernor.tier_settings("ultra")["crowd"]) > int(b["crowd"]) and int(b["crowd"]) > int(s["crowd"]))
	var g: = BctGovernor.new()
	g.tier = "high"
	g.step(-1, "test")
	_check("governor steps down one tier", g.tier == "balanced")
	var rep: = g.report()
	_check("thermal and battery are reported unavailable, never invented", String(rep["thermal"]) == "unavailable" and String(rep["battery"]) == "unavailable")
	g.free()

# ---------------------------------------------------------------- saves
func _t_save_sections() -> void:
	_fresh()
	Game.ledger_append("RENT_MISSED", {"character": "marcus", "amount": 120.0, "home": "room"})
	Game.pay(40.0, "t")
	var sv: = Game.save_game()
	_check("v2 save writes", bool(sv["ok"]))
	var f: = FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	var parsed: Dictionary = JSON.parse_string(f.get_as_text())
	f = null
	_check("save has per-section hashes", (parsed["sections"] as Dictionary).has("braid") and (parsed["sections"] as Dictionary).has("district:pilsen"))
	parsed["world"]["braid"]["strands"] = {"str_999": {"id": "str_999", "status": "open", "owner": "marcus", "kind": "knot", "tier": 4, "subject": "x", "label": "forged", "touches": [], "callbacks": [], "due_min": -1, "opened_seq": 0, "source": "X"}}
	var res: = Game.load_from_data(parsed)
	_check("tampered braid section: game continues", bool(res["ok"]))
	_check("…braid quarantined and rebuilt from the ledger", not (Game.world["braid"]["strands"] as Dictionary).has("str_999") and _count_type("SECTION_RESTORED") == 1)
	_check("…cash intact", float(Game.active_char()["cash"]) == 540.0)
	parsed["ledger"][1]["data"]["amount"] = 9999.0
	var res2: = Game.load_from_data(parsed)
	_check("tampered ledger still rejects the whole save", not bool(res2["ok"]))

func _t_migration_v12() -> void:
	_fresh()
	Game.ledger_append("RENT_MISSED", {"character": "marcus", "amount": 120.0, "home": "room"})
	Game.active_char()["rep"] = 12
	var data: = {"version": 1, "bricks": {}, "saved_at": 0, "active": Game.active, "characters": Game.characters.duplicate(true),
		"ledger": Game.ledger.duplicate(true), "shops": Game.shops.duplicate(true), "world": Game.world.duplicate(true), "jail": Game.jail.duplicate(true),
		"settings": Game.settings.duplicate(true), "legacy_echoes": [], "records": Game.records.duplicate(true)}
	(data["world"] as Dictionary).erase("braid")
	(data["world"] as Dictionary).erase("word")
	(data["world"] as Dictionary).erase("territory")
	data["world"]["rumors"] = [{"target": "pawn", "true": false, "strength": 1, "at": 0}]
	for cid in data["characters"]:
		(data["characters"][cid] as Dictionary).erase("standing")
		(data["characters"][cid] as Dictionary).erase("outfit_heat")
		(data["characters"][cid] as Dictionary).erase("owed_wages")
	data["save_hash"] = TrenchesLedger.hash_text(TrenchesLedger.canonical_json(data))
	var res: = Game.load_from_data(JSON.parse_string(JSON.stringify(data)))
	_check("a v1.2-shaped save loads", bool(res["ok"]), String(res.get("msg", "")))
	_check("…migrates (MIGRATED written, braid rebuilt)", _count_type("MIGRATED") == 1 and TrenchBraid.open_strands(TrenchBraid.state(), "marcus").size() == 1)
	_check("…old rumours become faded Word records", String((Game.world["word"]["rumors"] as Array)[0]["state"]) == "faded")
	_check("…global rep seeds Little Village standing", int(TrenchStanding.standing_in("marcus", "little_village")["rep"]) == 12)
	_check("…and the chain verifies", TrenchesLedger.verify_chain(Game.ledger))

func _t_content_fallback() -> void:
	_fresh()
	var c: = Game.active_char()
	c["outfit"] = "dlc_lowrider_jacket"
	(c["owned_outfits"] as Array).append("dlc_lowrider_jacket")
	c["car"] = "pack:lowrider/impala64"
	c["cash"] = 777.0
	Game._sanitize_content()
	_check("missing outfit falls back to the base fit", String(c["outfit"]) == "street" and not (c["owned_outfits"] as Array).has("dlc_lowrider_jacket"))
	_check("missing content is parked, not deleted", (c["parked_content"] as Array).size() == 2 and String(c["car"]) == "")
	_check("cash is never touched", float(c["cash"]) == 777.0)

func _t_modules_small() -> void:
	_check("objective step 0 targets the Arch", String(TrenchObjective.step_for(0)["target"]) == "gate")
	var gold: = TrenchCinematic.grade_for_hour(17.3)
	var night: = TrenchCinematic.grade_for_hour(23.0)
	_check("colour grade: warm golden hour, cool night", gold.r > gold.b and night.b > night.r)
	_check("realism: road texture maps to the asphalt normal map", TrenchRealism.NORMAL_FOR["road_26th"] == "asphalt_01")
	_check("bus documents its events", Bus.EVENTS.has("crime_committed") and Bus.EVENTS.has("district_shift") and Bus.EVENTS.has("payday"))

# ---------------------------------------------------------------- integration
# robbery -> witnesses -> Street Word rumour -> heat rise -> NPCs nervous -> territory
# shift -> Ledger entries -> saved/loaded intact
func _t_integration_robbery_chain() -> void:
	_fresh()
	Game.current_district = "little_village"
	TrenchStanding.territory()["little_village"] = 62
	Game.shops["taqueria"]["cash"] = 200.0
	Game.shops["taqueria"]["open"] = true
	var res: = Game.rob_shop("taqueria", true, "loud")
	_check("chain: robbery happened", bool(res["ok"]))
	_check("chain: crime_committed went over the bus", Bus.count("crime_committed") == 1)
	var word: Array = Game.world["word"]["rumors"]
	_check("chain: witnesses started a rumour (holder Rosa)", word.size() == 1 and (word[0]["holders"] as Dictionary).has("rosa") and _count_type("WORD_BORN") == 1)
	_check("chain: wanted heat and outfit heat rose", int(Game.active_char()["heat"]) > 0 and OutfitHeat.value(Game.active_char()) >= 40.0)
	_check("chain: NPCs are nervous around you", String(NpcBrain.reaction("marta", "marcus", {"hour": 14})["reaction"]) == "nervous")
	_check("chain: territory shifted to Contested", TrenchStanding.territory_state(int(TrenchStanding.territory()["little_village"])) == "Contested" and Bus.count("district_shift") == 1)
	_check("chain: braid opened a robbery strand", TrenchBraid.open_strands(TrenchBraid.state(), "marcus").size() >= 1)
	Game.advance_time(24.0 * 60.0)
	_check("chain: the rumour spread over a game day", (word[0]["holders"] as Dictionary).size() >= 2 and String(word[0]["state"]) != "gas")
	_check("chain: owner charges you more", Game.price_modifier("taqueria") > 1.05)
	var open_rows: = LedgerApp.rows_for("Open", "marcus")
	var word_rows: = LedgerApp.rows_for("Word", "marcus")
	var year_rows: = LedgerApp.rows_for("Year", "marcus")
	_check("Ledger app: Open tab lists the robbery strand", String(open_rows[0]["title"]).find("store") >= 0, str(open_rows))
	_check("Ledger app: Word tab shows the rumour with a state chip and the truth", String(word_rows[0]["title"]).begins_with("[") and String(word_rows[0]["sub"]).find("Truth") >= 0)
	_check("Ledger app: Year tab has the robbery", str(year_rows).find("Hit a store") >= 0 and year_rows.size() <= LedgerApp.MAX_ROWS)
	var snap_braid: = JSON.stringify(Game.world["braid"], "", true)
	var snap_word: = JSON.stringify(Game.world["word"], "", true)
	var snap_terr: = JSON.stringify(Game.world["territory"], "", true)
	var snap_oh: = OutfitHeat.value(Game.active_char())
	var n_ledger: = Game.ledger.size()
	_check("chain: save", bool(Game.save_game()["ok"]))
	Game.new_game()
	var l: = Game.load_game()
	_check("chain: load", bool(l["ok"]), String(l.get("msg", "")))
	_check("chain: braid intact after load", JSON.stringify(Game.world["braid"], "", true) == snap_braid)
	_check("chain: Street Word intact after load", JSON.stringify(Game.world["word"], "", true) == snap_word)
	_check("chain: territory + outfit heat intact", JSON.stringify(Game.world["territory"], "", true) == snap_terr and OutfitHeat.value(Game.active_char()) == snap_oh)
	_check("chain: ledger intact and verified", Game.ledger.size() == n_ledger + 1 and TrenchesLedger.verify_chain(Game.ledger))

func _t_titan_bricks() -> void:
	var b: = TitanClipBricks.new()
	var r: Dictionary = b.load_from_dir("res://data/clip_bricks")
	_check("titan: bricks load from data dir", int(r["loaded"]) == 3 and not bool(r["fallback"]), str(r))
	var m: = TitanClipBricks.new()
	var r2: Dictionary = m.load_from_dir("res://no_such_brick_dir")
	_check("titan: missing brick dir falls back, no crash", bool(r2["ok"]) and bool(r2["fallback"]) and m.brick_ids().size() == 3)
	_check("titan: invalid declaration rejected", TitanClipBricks.validate_declaration({"id": "x"}) != "")
	_check("titan: brick may not permit human gate", TitanClipBricks.validate_declaration({"id": "x", "name": "x", "version": 1, "permits": ["PUBLISH"], "prohibits": [], "caps": {}, "owner_gates": []}).begins_with("brick must not"))
	_check("titan: prohibit wins", not bool(b.permits("SAVE_EDIT")["ok"]))

func _t_titan_spine() -> void:
	_fresh()
	var s: TitanSpine = Game.titan_spine
	_check("titan: Game wires spine", s != null)
	_check("titan: hustle committed", bool(Game.titan_gate("HUSTLE", {"hustle": "hustle_furniture"})["ok"]))
	_check("titan: decision on Bus", Bus.count("titan_decision") >= 1)
	_check("titan: human gate refused", not bool(Game.titan_gate("PUBLISH")["ok"]))
	_check("titan: over cap refused", not bool(Game.titan_gate("MONEY_SPEND", {"amount": 99999.0})["ok"]))
	_check("titan: NaN amount refused", not bool(Game.titan_gate("MONEY_SPEND", {"amount": NAN})["ok"]))
	_check("titan: unknown kind refused", not bool(Game.titan_gate("FLY_TO_MOON")["ok"]))
	var cp: = Game.titan_checkpoint()
	_check("titan: checkpoint verifies", s.verify_checkpoint(cp, TrenchesLedger.head_hash(Game.ledger), Game.ledger.size()))
	_check("titan: tampered checkpoint fails", not s.verify_checkpoint(cp, "deadbeef", Game.ledger.size()))
	# refused hustle must not move cash: swap in a spine whose bricks permit nothing for HUSTLE
	var c: = Game.active_char()
	var before: = float(c["cash"])
	var empty: = TitanClipBricks.new()
	empty.bricks = [{"id": "street", "permits": ["CRIME"], "prohibits": [], "caps": {}, "owner_gates": []}]
	Game.titan_spine = TitanSpine.new(empty)
	var res: Dictionary = Missions.do_hustle("hustle_furniture")
	_check("titan: refused hustle keeps cash", not bool(res.get("ok", true)) and is_equal_approx(float(c["cash"]), before), str(res))
	Game.titan_spine = s

func _t_input_map() -> void:
	var need: = {"move_up": true, "jump": true, "interact": true, "sprint": true, "phone": true, "aim": true, "fire": true, "gas": true, "brake": true, "cycle_prev": true, "cycle_next": true, "pause_game": true, "map_open": true, "dpad_phone": true, "map_quick": true, "inventory": true, "weapon_swap": true}
	for a in need.keys():
		_check("input: action %s exists" % a, InputMap.has_action(a))
	var joy: = {"jump": JOY_BUTTON_A, "interact": JOY_BUTTON_B, "sprint": JOY_BUTTON_X, "phone": JOY_BUTTON_Y, "cycle_prev": JOY_BUTTON_LEFT_SHOULDER, "cycle_next": JOY_BUTTON_RIGHT_SHOULDER, "pause_game": JOY_BUTTON_START, "map_open": JOY_BUTTON_BACK, "dpad_phone": JOY_BUTTON_DPAD_UP, "map_quick": JOY_BUTTON_DPAD_RIGHT, "inventory": JOY_BUTTON_DPAD_DOWN, "weapon_swap": JOY_BUTTON_DPAD_LEFT}
	for a in joy.keys():
		var ok: = false
		if InputMap.has_action(a):
			for ev in InputMap.action_get_events(a):
				if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == joy[a]:
					ok = true
		_check("input: %s mapped to joypad button" % a, ok)
	for a in ["aim", "fire", "gas", "brake"]:
		var ok2: = false
		if InputMap.has_action(a):
			for ev in InputMap.action_get_events(a):
				if ev is InputEventJoypadMotion:
					ok2 = true
		_check("input: %s mapped to trigger axis" % a, ok2)
	var pad: = TouchGamepad.new()
	_check("touch pad: hides when joypad connected", pad.should_hide(1) and not pad.should_hide(0))
	_check("touch pad: face diamond has 4 labelled buttons", pad.FACE.size() == 4)
	pad.free()
