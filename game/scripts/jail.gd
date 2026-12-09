class_name JailSystem
extends RefCounted
## Cook County Jail — 2700 S. California Ave (GDD §11).
## Arrest is a place, not a screen: booking, bond, serving time, court,
## release — or a planned breakout that makes you a fugitive.
## The GAME system sets charges and sentences. AVA never rules on jail.

static func arrest(crime_id: String) -> Dictionary:
	var crime: Dictionary = GameData.CRIMES[crime_id]
	var c := Game.active_char()
	c["record"]["arrests"] = int(c["record"]["arrests"]) + 1
	c["in_jail"] = true
	Game.jail = {"in_jail": true, "days_left": int(crime["sentence_days"]), "charge": crime_id, "bond": float(crime["bond"]), "day_routine": 0}
	Game.ledger_append("ARREST", {"character": Game.active, "crime": crime_id, "bond": float(crime["bond"]), "sentence_days": int(crime["sentence_days"])})
	# Property goes in the bag: weapons are confiscated, phone is held.
	# v1.1: confiscate every weapon slot (keep the keys so the save stays
	# valid — an arrest must never delete a weapon slot from the character).
	c["weapons"] = {"pistol": {"owned": false, "mag": 0, "reserve": 0}, "shotgun": {"owned": false, "mag": 0, "reserve": 0}, "rifle": {"owned": false, "mag": 0, "reserve": 0}, "smg": {"owned": false, "mag": 0, "reserve": 0}, "knife": {"owned": false}, "bat": {"owned": false}, "silencer": false}
	c["phone"]["has_phone"] = false
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Arrested: %s. Bond $%.2f, %d days. Your property is in the bag." % [crime["name"], float(crime["bond"]), int(crime["sentence_days"])]}

static func pay_bond() -> Dictionary:
	var c := Game.active_char()
	var bond := float(Game.jail["bond"])
	var ten_percent := bond * 0.10
	if float(c["cash"]) < ten_percent:
		return {"ok": false, "msg": "Bond is 10%% through a bondsman: $%.2f. You have $%.2f." % [ten_percent, float(c["cash"])]}
	Game.spend(ten_percent, "bond", {"charge": Game.jail["charge"]})
	Game.jail["in_jail"] = false
	Game.jail["days_left"] = 0
	c["in_jail"] = false
	Game.ledger_append("BOND_PAID", {"character": Game.active, "amount": ten_percent, "charge": Game.jail["charge"]})
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Bond posted. You're out — for now. Court date is coming."}

static func serve_day(choice: String) -> Dictionary:
	var c := Game.active_char()
	if not bool(Game.jail["in_jail"]):
		return {"ok": false, "msg": "You're not in jail."}
	Game.jail["days_left"] = int(Game.jail["days_left"]) - 1
	c["record"]["jail_days"] = int(c["record"]["jail_days"]) + 1
	var note := ""
	match choice:
		"work":
			note = "Kitchen detail. The day passes. You earn a little respect inside."
			c["rep"] = int(c["rep"]) + 1
		"yard":
			note = "Yard time. You train. Strength holds."
			c["skills"]["strength"] = mini(10, int(c["skills"]["strength"]) + 1)
		"read":
			note = "You read in the library. Knowledge grows."
			c["skills"]["knowledge"] = mini(10, int(c["skills"]["knowledge"]) + 1)
		"plan":
			note = "You watch the routines. The yard's blind spot. The transport schedule."
			c["flags"]["breakout_ready"] = true
		_:
			note = "You keep your head down and do clean time."
	Game.advance_time(1440.0)
	Game.ledger_append("JAIL_DAY", {"character": Game.active, "choice": choice, "days_left": int(Game.jail["days_left"])})
	if int(Game.jail["days_left"]) <= 0:
		return release()
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Day served. %s %d days left." % [note, int(Game.jail["days_left"])]}

static func release() -> Dictionary:
	var c := Game.active_char()
	var charge: String = Game.jail["charge"]
	Game.jail = {"in_jail": false, "days_left": 0, "charge": "", "bond": 0.0, "day_routine": 0}
	c["in_jail"] = false
	c["phone"]["has_phone"] = true  # property bag returned on release
	c["record"]["convictions"].append(charge)
	Game.ledger_append("JAIL_SERVED", {"character": Game.active, "charge": charge})
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Released. You walk out the California Avenue gate with your property bag, your record, and a neighborhood that knows."}

static func breakout_attempt() -> Dictionary:
	var c := Game.active_char()
	if not bool(Game.jail["in_jail"]):
		return {"ok": false, "msg": "You're not in jail."}
	if not bool(c["flags"].get("breakout_ready", false)):
		return {"ok": false, "msg": "You need to plan first — spend days watching routines (choose 'Plan' while serving time)."}
	# Success needs planning + strength + a little luck. The risk is stated first.
	var odds := 0.35 + 0.05 * int(c["skills"]["strength"]) + 0.10
	var roll := randf()
	if roll < odds:
		Game.jail = {"in_jail": false, "days_left": 0, "charge": "", "bond": 0.0, "day_routine": 0}
		c["in_jail"] = false
		c["flags"]["fugitive"] = true
		c["heat"] = 5
		Game.ledger_append("BREAKOUT", {"character": Game.active, "success": true})
		Game.emit_signal("state_changed")
		return {"ok": true, "msg": "You're out — and now you're a fugitive. Your face is known, your home is watched. Recapture means the original time plus more."}
	Game.jail["days_left"] = int(Game.jail["days_left"]) + 30
	c["flags"]["breakout_ready"] = false
	Game.ledger_append("BREAKOUT", {"character": Game.active, "success": false})
	Game.emit_signal("state_changed")
	return {"ok": false, "msg": "Caught. Segregation, 30 more days, and a tighter regime. The story continues."}
