class_name StreetWord
extends RefCounted
# v1.3 Street Word: gossip over the named cast. Gas -> Liquid -> Solid, Contested, Faded.
# Deterministic (seeded per rumour + hop), ticked once per 60 game minutes, no per-frame
# work. Keeps WHAT HAPPENED (truth_seq -> ledger entry) separate from WHAT THE BLOCK
# BELIEVES (details, which can distort one hop at a time).

const MAX_LIVE: = 100
const TICK_MIN: = 60
const FADE_MIN: = 10 * 1440
const TRUSTED: = ["don_mateo", "rosa"]
const POLICE_FRIENDLY: = ["officer_ruiz"]
const OUTFITS_PALETTE: = ["grey hoodie", "black hoodie", "white tee", "red jacket", "work jacket", "blue windbreaker"]
const CAR_PALETTE: = ["blue", "black", "silver", "white", "red", "green"]

static func empty_state() -> Dictionary:
	return {"rumors": [], "seq": 0, "last_tick": -1}

static func state() -> Dictionary:
	if not Game.world.has("word") or not (Game.world["word"] is Dictionary):
		Game.world["word"] = empty_state()
	return Game.world["word"]

static func graph() -> Dictionary:
	return GameData.SOCIAL_GRAPH

static func awake(npc_id: String, hour: int) -> bool:
	var n: = AvaLite.schedule_note(npc_id, hour)
	return n != "asleep" and n != "heading home"

static func create(about: String, act: String, where: String, details: Dictionary, first_holder: String, truth_seq: int, tier: int, minutes_now: int) -> Dictionary:
	var w: = state()
	if int(w["last_tick"]) < 0:
		w["last_tick"] = minutes_now
	w["seq"] = int(w["seq"]) + 1
	var r: = {"id": "w_%d" % int(w["seq"]), "truth_seq": truth_seq, "about": about, "act": act, "where": where,
		"details": details.duplicate(true), "true_details": details.duplicate(true), "state": "gas",
		"holders": {first_holder: 0}, "parents": {first_holder: ""}, "backers": [first_holder],
		"born_min": minutes_now, "last_hop_min": minutes_now, "tier": tier, "hops": 0, "tipped": false,
		"contest_base": -1}
	(w["rumors"] as Array).append(r)
	_cap()
	_update_state(r)
	return r

static func _cap() -> void:
	var rs: Array = state()["rumors"]
	while rs.size() > MAX_LIVE:
		var drop: = -1
		for i in range(rs.size()):
			if String(rs[i]["state"]) == "faded":
				drop = i
				break
		rs.remove_at(drop if drop >= 0 else 0)

static func friends(a: String, b: String) -> bool:
	for pair in GameData.SOCIAL_FRIENDS:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	var ea: = String(GameData.SOCIAL_EMPLOYER.get(a, ""))
	if ea != "" and ea == String(GameData.SOCIAL_EMPLOYER.get(b, "")):
		return true
	# a player-built friendship (friend >= 50) also links them through the player
	return false

static func independent_count(backers: Array) -> int:
	var chosen: Array = []
	for b in backers:
		var ok: = true
		for c in chosen:
			if friends(String(b), String(c)):
				ok = false
				break
		if ok:
			chosen.append(b)
	return chosen.size()

static func _update_state(r: Dictionary) -> void:
	var st: = String(r["state"])
	if st == "faded":
		return
	if (r["holders"] as Dictionary).size() < 2 and st != "contested":
		return
	var ind: = independent_count(r["backers"])
	var trusted: = false
	for t in TRUSTED:
		if (r["backers"] as Array).has(t):
			trusted = true
	if st == "contested":
		if ind >= int(r.get("contest_base", 0)) + 2:
			r["state"] = "solid"
			for o in state()["rumors"]:
				if o != r and int(o["truth_seq"]) == int(r["truth_seq"]) and String(o["state"]) == "contested":
					o["state"] = "faded"
		return
	if ind >= 3 or trusted:
		r["state"] = "solid"
	elif (r["holders"] as Dictionary).size() >= 2:
		r["state"] = "liquid"

static func _rng(r: Dictionary, hop: int) -> RandomNumberGenerator:
	var g: = RandomNumberGenerator.new()
	g.seed = hash(String(r["id"]) + str(hop))
	return g

static func _distort(r: Dictionary, g: RandomNumberGenerator) -> void:
	var d: Dictionary = r["details"]
	match g.randi() % 3:
		0:
			d["who"] = "unknown" if String(d.get("who", "")) != "unknown" else ("renee" if String(r["about"]) == "marcus" else "marcus")
		1:
			d["outfit"] = OUTFITS_PALETTE[g.randi() % OUTFITS_PALETTE.size()]
		2:
			d["car"] = CAR_PALETTE[g.randi() % CAR_PALETTE.size()]

static func hop_once(r: Dictionary, minutes_now: int) -> void:
	if String(r["state"]) == "faded" or String(r["state"]) == "solid" and int(r["hops"]) > 40:
		return
	var hour: = (minutes_now / 60) % 24
	var holders: Dictionary = r["holders"]
	var names: Array = holders.keys()
	names.sort()
	r["hops"] = int(r["hops"]) + 1
	var g: = _rng(r, int(r["hops"]))
	var spread: = false
	for h in names:
		if not awake(String(h), hour):
			continue
		var nbrs: Array = (graph().get(h, []) as Array).duplicate()
		if nbrs.is_empty():
			continue
		var n_pass: = 1 + (g.randi() % 2)
		for _i in range(n_pass):
			var nb: = String(nbrs[g.randi() % nbrs.size()])
			if holders.has(nb) or not awake(nb, hour):
				continue
			holders[nb] = int(holders[h]) + 1
			r["parents"][nb] = h
			(r["backers"] as Array).append(nb)
			spread = true
			if g.randf() < 0.2:
				_distort(r, g)
	if spread:
		r["last_hop_min"] = minutes_now
	_update_state(r)

static func tick(minutes_now: int) -> void:
	var w: = state()
	if int(w["last_tick"]) < 0:
		w["last_tick"] = minutes_now
		return
	var steps: = mini(48, (minutes_now - int(w["last_tick"])) / TICK_MIN)
	for s in range(steps):
		var t: = int(w["last_tick"]) + (s + 1) * TICK_MIN
		for r in w["rumors"]:
			if String(r["state"]) in ["gas", "liquid", "contested", "solid"]:
				hop_once(r, t)
			if String(r["state"]) != "faded" and t - int(r["last_hop_min"]) > FADE_MIN:
				r["state"] = "liquid" if int(r["tier"]) >= 3 else "faded"
				if int(r["tier"]) >= 3:
					r["last_hop_min"] = t
			_effects(r)
	if steps > 0:
		w["last_tick"] = int(w["last_tick"]) + steps * TICK_MIN

static func names_player(r: Dictionary, cid: String) -> bool:
	return String(r["details"].get("who", "")) == cid

static func _effects(r: Dictionary) -> void:
	if String(r["state"]) != "solid" or bool(r.get("tipped", false)):
		return
	for p in POLICE_FRIENDLY:
		if (r["holders"] as Dictionary).has(p) and names_player(r, Game.active):
			r["tipped"] = true
			Game.add_clue("tip")
			Game.ledger_append("WORD_TIP", {"character": Game.active, "rumor": String(r["id"])})
			return

# +10..25% at businesses whose owner holds a solid rumour naming the player (unless friend).
static func price_bump(owner_npc: String, cid: String) -> float:
	if owner_npc == "":
		return 0.0
	var bump: = 0.0
	for r in state()["rumors"]:
		if String(r["state"]) == "solid" and (r["holders"] as Dictionary).has(owner_npc) and names_player(r, cid):
			bump = maxf(bump, 0.1 + 0.05 * float(mini(3, int(r["tier"]))))
	if bump > 0.0 and int(Game.rel(owner_npc).get("friend", 0)) >= 50:
		return 0.0
	return bump

static func refuses_job(owner_npc: String, cid: String) -> bool:
	for r in state()["rumors"]:
		if String(r["state"]) == "solid" and int(r["tier"]) >= 3 and (r["holders"] as Dictionary).has(owner_npc) and names_player(r, cid):
			return true
	return false

static func about_player(cid: String) -> Array:
	var out: Array = []
	for r in state()["rumors"]:
		if String(r["about"]) == cid or names_player(r, cid):
			out.append(r)
	return out

static func freshest_held_by(npc_id: String) -> Dictionary:
	var best: Dictionary = {}
	for r in state()["rumors"]:
		if String(r["state"]) in ["liquid", "solid", "contested"] and (r["holders"] as Dictionary).has(npc_id):
			if best.is_empty() or int(r["last_hop_min"]) > int(best["last_hop_min"]):
				best = r
	return best

static func line_for(npc_id: String, r: Dictionary) -> String:
	var who: = String(r["details"].get("who", "unknown"))
	var who_s: = "some guy" if who == "unknown" else who.capitalize()
	var outfit: = String(r["details"].get("outfit", ""))
	var act: = String(r["act"]).replace("_", " ")
	var tail: = " In a %s." % outfit if outfit != "" else ""
	match npc_id:
		"don_mateo":
			return "The block says %s — %s.%s I don't repeat lies." % [who_s, act, tail]
		"rosa":
			return "People come in talking. %s, %s.%s Not in front of my store." % [who_s, act, tail]
		"mother":
			return "Mija, people are saying %s did a %s. Tell me it's not true." % [who_s, act]
	return "You hear? %s. %s.%s" % [who_s, act.capitalize(), tail]

# --- player actions ---------------------------------------------------------------
static func squash(rumor_id: String, holder: String) -> Dictionary:
	var c: = Game.active_char()
	if int(c.get("favors", 0)) < 1:
		return {"ok": false, "msg": "Squashing it costs a favour. You have none."}
	for r in state()["rumors"]:
		if String(r["id"]) == rumor_id and (r["holders"] as Dictionary).has(holder):
			c["favors"] = int(c["favors"]) - 1
			var remove: = [holder]
			var changed: = true
			while changed:
				changed = false
				for h in (r["parents"] as Dictionary).keys():
					if not remove.has(h) and remove.has(String(r["parents"][h])):
						remove.append(h)
						changed = true
			for h in remove:
				(r["holders"] as Dictionary).erase(h)
				(r["parents"] as Dictionary).erase(h)
				(r["backers"] as Array).erase(h)
			if (r["holders"] as Dictionary).is_empty():
				r["state"] = "faded"
			Game.ledger_append("WORD_SQUASHED", {"character": Game.active, "rumor": rumor_id, "removed": remove.size()})
			return {"ok": true, "msg": "%s stops telling it. %d fewer mouths." % [GameData.npc_display_name(holder), remove.size()]}
	return {"ok": false, "msg": "They're not carrying that one."}

static func counter(rumor_id: String, planted_with: String, alt_who: String = "unknown") -> Dictionary:
	for r in state()["rumors"]:
		if String(r["id"]) == rumor_id:
			var d: Dictionary = (r["details"] as Dictionary).duplicate()
			d["who"] = alt_who
			var c2: = create(String(r["about"]), String(r["act"]), String(r["where"]), d, planted_with, int(r["truth_seq"]), int(r["tier"]), int(Game.world["minutes"]))
			c2["true_details"] = r["true_details"]
			c2["state"] = "contested"
			c2["contest_base"] = independent_count(c2["backers"])
			r["state"] = "contested"
			r["contest_base"] = independent_count(r["backers"])
			Game.ledger_append("WORD_COUNTERED", {"character": Game.active, "rumor": rumor_id, "counter": String(c2["id"])})
			return {"ok": true, "msg": "Another version is out there now. Contested.", "counter": c2}
	return {"ok": false, "msg": "No such rumour."}

static func own_it(rumor_id: String) -> Dictionary:
	for r in state()["rumors"]:
		if String(r["id"]) == rumor_id:
			r["details"] = (r["true_details"] as Dictionary).duplicate(true)
			r["state"] = "solid"
			var c: = Game.active_char()
			c["respect"] = int(c.get("respect", 0)) + 5
			Game.ledger_append("WORD_OWNED", {"character": Game.active, "rumor": rumor_id})
			return {"ok": true, "msg": "You said it out loud. Respect +5. Now everybody knows the real version."}
	return {"ok": false, "msg": "No such rumour."}

# migration: v1.1/v1.2 world["rumors"] (old shape) -> faded Word records
static func migrate_old(old: Array, minutes_now: int) -> void:
	for o in old:
		if o is Dictionary:
			var r: = create("unknown", "talk", "little_village", {"who": "unknown", "target": String(o.get("target", ""))}, "don_mateo", -1, 0, minutes_now)
			r["state"] = "faded"

# --- bus wiring ------------------------------------------------------------------
static func register(bus: Node) -> void:
	bus.subscribe("crime_committed", func(d: Dictionary) -> void: on_crime(d))
	bus.subscribe("time_advanced", func(d: Dictionary) -> void: tick_and_publish(int(d["now"])))

static func on_crime(d: Dictionary) -> void:
	if not bool(d.get("witnessed", false)):
		return
	var ws: Array = d.get("witnesses", [])
	if ws.is_empty():
		return
	var tier: = 3 if String(d.get("crime", "")) in ["robbery", "assault", "murder", "carjack"] else 1
	var details: = {"who": String(d.get("character", "marcus")), "outfit": String(d.get("outfit", "")), "car": String(d.get("car", ""))}
	var r: = create(String(d.get("character", "marcus")), String(d.get("crime", "crime")), String(d.get("district", "little_village")),
		details, String(ws[0]), int(d.get("truth_seq", -1)), tier, int(Game.world.get("minutes", 0)))
	for i in range(1, ws.size()):
		var w: = String(ws[i])
		if not (r["holders"] as Dictionary).has(w):
			r["holders"][w] = 0
			r["parents"][w] = ""
			(r["backers"] as Array).append(w)
	_update_state(r)
	Game.ledger_append("WORD_BORN", {"rumor": String(r["id"]), "about": String(r["about"]), "act": String(r["act"]), "holder": String(ws[0]), "truth_seq": int(r["truth_seq"])})
	Bus.publish("rumor_spread", {"rumor_id": String(r["id"]), "state": String(r["state"]), "about": String(r["about"]), "holders": (r["holders"] as Dictionary).size()})

static func tick_and_publish(now_min: int) -> void:
	var before: = {}
	for r in state()["rumors"]:
		before[String(r["id"])] = [String(r["state"]), (r["holders"] as Dictionary).size()]
	tick(now_min)
	for r in state()["rumors"]:
		var b: Array = before.get(String(r["id"]), ["", 0])
		if String(r["state"]) != String(b[0]) or (r["holders"] as Dictionary).size() != int(b[1]):
			Bus.publish("rumor_spread", {"rumor_id": String(r["id"]), "state": String(r["state"]), "about": String(r["about"]), "holders": (r["holders"] as Dictionary).size()})
			if String(r["state"]) == "solid" and String(b[0]) != "solid":
				Game.ledger_append("WORD_SOLID", {"rumor": String(r["id"]), "about": String(r["about"]), "who": String(r["details"].get("who", ""))})
				Bus.publish("rumor_solid", {"rumor_id": String(r["id"]), "about": String(r["about"]), "details": r["details"]})
