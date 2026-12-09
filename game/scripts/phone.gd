class_name PhoneSystem
extends RefCounted
## The 2015 smartphone (GDD §14): calls, texts, maps, money, camera.
## A phone that can do everything can also betray you: it can be lost,
## stolen, cracked, taken at booking, tracked, and read. Battery and data
## are real limits. Payphones are still the most anonymous call in the game.

static func open_phone() -> Dictionary:
	var c := Game.active_char()
	if not bool(c["phone"]["has_phone"]):
		return {"ok": false, "msg": "No phone. It was taken at booking, lost, or never bought. Payphones still work."}
	if float(c["phone"]["battery"]) <= 0.0:
		return {"ok": false, "msg": "Phone is dead. Charge it at home, the gym, or a cafe."}
	return {"ok": true, "msg": "Phone open."}

static func call_contact(contact_name: String) -> Dictionary:
	var c := Game.active_char()
	if not bool(c["phone"]["contacts"].has(contact_name)):
		return {"ok": false, "msg": "No such contact. Contacts are earned — meet people first."}
	c["phone"]["battery"] = clampf(float(c["phone"]["battery"]) - 2.0, 0.0, 100.0)
	var reply := ""
	match contact_name:
		"Rosa":
			reply = "Rosa: \"Mijo, the store is busy. You coming in today?\""
		"Don Mateo":
			reply = "Don Mateo: \"The street talks. Come sit and I'll tell you what it said.\""
		"Sal":
			reply = "Sal: \"Bond money? I know everybody's business. That's the job.\""
		_:
			reply = "%s: \"Hey. What's up?\"" % contact_name
	Game.phone_add_text(contact_name, reply)
	return {"ok": true, "msg": reply}

static func check_incoming_call() -> Dictionary:
	# Incoming calls from NPCs/mission contacts. Returns {} when no call
	# is due (main polls it once a minute). Rosa tips after mission
	# stage 2 (once); Don Mateo warns at heat >= 3 (once per episode);
	# a crew tip when a search is active (once per search).
	var c := Game.active_char()
	if int(c.get("mission_stage", 0)) >= 2 and not bool(c["flags"].get("rosa_call_done", false)):
		c["flags"]["rosa_call_done"] = true
		return {"from": "rosa", "from_name": "Rosa", "text": "Mijo, I have a job tip for you — come by the taqueria when you can."}
	if int(c.get("heat", 0)) >= 3 and not bool(c["flags"].get("mateo_call_done", false)):
		c["flags"]["mateo_call_done"] = true
		return {"from": "don_mateo", "from_name": "Don Mateo", "text": "The police are asking about you. Lay low, and don't answer to anyone you don't know."}
	if String(c.get("search_zone", "")) != "" and not bool(c["flags"].get("crew_call_done", false)):
		c["flags"]["crew_call_done"] = true
		return {"from": "sal", "from_name": "Sal", "text": "The search is hot around here. I know a way through — ask me about it."}
	return {}

static func answer_call(from_id: String) -> Dictionary:
	# Answering is a real game event: battery -2, a bond nudge, a
	# logged call, and a real effect per caller.
	var c := Game.active_char()
	c["phone"]["battery"] = clampf(float(c["phone"]["battery"]) - 2.0, 0.0, 100.0)
	var name := GameData.npc_display_name(from_id)
	var msg := ""
	match from_id:
		"rosa":
			Game.bond("rosa", "friend", 5)
			msg = "Rosa: 'Good — the morning shift is yours if you want it. Come by and eat first.'"
		"don_mateo":
			c["flags"]["mateo_tip"] = true
			msg = "Don Mateo: 'The cops watch the canal at night. Take the alleys, not the avenue.'"
		"sal":
			msg = "Sal: 'When the search is hot, lay low in the library or a safehouse — the heat decays faster indoors.'"
		_:
			msg = "%s: 'Hey. What's up?'" % name
	Game.log_call(name, msg, true)
	return {"ok": true, "msg": msg}

static func decline_call(from_id: String) -> void:
	var name := GameData.npc_display_name(from_id)
	Game.log_call(name, "Declined the call.", false)

static func send_text(contact_name: String, text: String) -> Dictionary:
	var c := Game.active_char()
	if not bool(c["phone"]["contacts"].has(contact_name)):
		return {"ok": false, "msg": "No such contact."}
	c["phone"]["battery"] = clampf(float(c["phone"]["battery"]) - 1.0, 0.0, 100.0)
	Game.phone_add_text("You -> " + contact_name, text)
	return {"ok": true, "msg": "Text sent. What you wrote can be read later — by a partner, a rival, or at booking."}

static func incoming_texts_for_state() -> void:
	# Ambient texts generated from the real game state (job offers, warnings,
	# family). Called when the day changes or a big event happens.
	var c := Game.active_char()
	if Game.chapter() >= 3 and not bool(c["flags"].get("offer_text_sent", false)):
		c["flags"]["offer_text_sent"] = true
		Game.phone_add_text("Unknown", "Heard you're reliable. A foreman's job opens next week. Or a business, cheap, if you got the cash. — A friend")
	if int(c["heat"]) >= 3 and not bool(c["flags"].get("heat_text_sent", false)):
		c["flags"]["heat_text_sent"] = true
		Game.phone_add_text("Don Mateo", "Lay low. The police are asking about you on the block.")
	if String(c["job"]) != "" and int(c["shifts_worked"]) == 0 and not bool(c["flags"].get("first_shift_text_sent", false)):
		c["flags"]["first_shift_text_sent"] = true
		Game.phone_add_text("Rosa", "Your first shift is tomorrow. Don't be late — I notice.")

static func districts_list() -> Array:
	var out := []
	for key in GameData.DISTRICTS:
		var d: Dictionary = GameData.DISTRICTS[key]
		out.append({"id": key, "name": d["name"], "sub": d["sub"], "current": key == String(Game.world["district"])})
	return out

static func travel_to(district_id: String) -> Dictionary:
	if not GameData.DISTRICTS.has(district_id):
		return {"ok": false, "msg": "No such district."}
	if district_id == String(Game.world["district"]):
		return {"ok": false, "msg": "You're already there."}
	var c := Game.active_char()
	if float(c["cash"]) < GameData.CTA_FARE:
		return {"ok": false, "msg": "CTA fare is $%.2f. You have $%.2f." % [GameData.CTA_FARE, float(c["cash"])]}
	# Chapter gates: districts open as the story opens them.
	var gates := {"pilsen": 1, "north_lawndale": 2, "loop": 2, "south_side": 3, "west_side": 3, "hyde_park": 4, "cicero": 4}
	if gates.has(district_id) and Game.chapter() < int(gates[district_id]):
		return {"ok": false, "msg": "That district opens in Chapter %d." % int(gates[district_id])}
	Game.spend(GameData.CTA_FARE, "CTA fare", {"district": district_id})
	Game.world["district"] = district_id
	Game.advance_time(30.0)
	Game.ledger_append("TRAVEL", {"character": Game.active, "district": district_id, "fare": GameData.CTA_FARE})
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Pink Line to %s. $%.2f fare, 30 minutes." % [GameData.DISTRICTS[district_id]["name"], GameData.CTA_FARE]}
