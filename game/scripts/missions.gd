class_name Missions
extends RefCounted
## Mission chain for Welcome to the Trenches.
## Main chain (per character — each plays the opening separately, as in Demo 1.1):
##   0 gate -> 1 payphone -> 2 Rosa's job -> 3 Rosa's pay -> 4 buy Work Boots
##   -> 5 save -> 6 first full shift -> 7 pay rent -> 8 own a car or save $1000
##   -> 9 Chapter 2 event -> 10 Chapter 3 offer -> 11 Chapter 4 fall -> 12 New Year
## Side missions (hustles) are generated from the world state.

const MAIN_STAGES := [
	{"stage": 0, "id": "M01_GATE", "title": "Pass through the gate", "hint": "Walk west to the Little Village Arch and pass through the gate."},
	{"stage": 1, "id": "M01_PAYPHONE", "title": "Answer the payphone", "hint": "Walk east to the payphone by the Pink Line station."},
	{"stage": 2, "id": "M01_ROSA_JOB", "title": "Rosa's work", "hint": "Talk to Rosa at Taqueria El Sol and take her job."},
	{"stage": 3, "id": "M01_ROSA_PAY", "title": "Get paid by Rosa", "hint": "Talk to Rosa again to collect your $40."},
	{"stage": 4, "id": "M01_BOOTS", "title": "Buy Work Boots", "hint": "Buy Work Boots ($45) at Botas Norte."},
	{"stage": 5, "id": "M01_SAVE", "title": "Save your game", "hint": "Save (F key or Save button). Your progress is verified, never assumed."},
	{"stage": 6, "id": "M02_FIRST_SHIFT", "title": "Work a full shift", "hint": "Take a job at any business and finish a shift."},
	{"stage": 7, "id": "M02_RENT", "title": "Pay your rent", "hint": "Rent comes due every week. Pay it, or find a couch."},
	{"stage": 8, "id": "M03_WHEELS", "title": "Wheels or savings", "hint": "Buy a car ($2,500) or save $1,000."},
	{"stage": 9, "id": "M04_CH2_EVENT", "title": "Chapter 2 — Heat", "hint": "July: the heat wave and the crackdown. Be seen doing honest work — or don't."},
	{"stage": 10, "id": "M05_CH3_OFFER", "title": "Chapter 3 — The Offer", "hint": "August: the big offer comes from your Ledger. Check your phone."},
	{"stage": 11, "id": "M06_CH4_FALL", "title": "Chapter 4 — The Fall", "hint": "October: someone you trust is in trouble. What does it cost you to stand by them?"},
	{"stage": 12, "id": "M07_NEW_YEAR", "title": "Chapter 5 — New Year", "hint": "December: every debt, promise, record and reputation comes due on Jan 1."},
	{"stage": 13, "id": "M08_DONE", "title": "The year is written", "hint": "The Ledger reads your life back to you."},
]

static func stage_info(stage: int) -> Dictionary:
	for s in MAIN_STAGES:
		if int(s["stage"]) == stage:
			return s
	return MAIN_STAGES[MAIN_STAGES.size() - 1]

static func onboarding_hint(c: Dictionary) -> String:
	var ob: Dictionary = c["onboarding"]
	if not bool(ob["move"]):
		return "Step 1 — Move: walk with WASD / arrows or the left stick."
	if not bool(ob["look"]):
		return "Step 2 — Look: drag the right side of the screen (or move the mouse)."
	if not bool(ob["talk"]):
		return "Step 3 — Talk: walk up to someone and press E."
	if not bool(ob["job"]):
		return "Step 4 — Work: take Rosa's job at the taqueria."
	if not bool(ob["paid"]):
		return "Step 5 — Get paid: collect your $40 from Rosa."
	if not bool(ob["spent"]):
		return "Step 5 — Spend: buy something at a shop."
	if not bool(ob["saved"]):
		return "Step 5 — Save: press F. A verified save ends the mission."
	return "Mission 001 complete. The street is yours — find work, get paid, decide what the money is for."

static func check_stage_completion(stage: int) -> bool:
	var c := Game.active_char()
	match stage:
		6:
			return int(c["shifts_worked"]) >= 1
		7:
			return bool(c["flags"].get("rent_paid_once", false))
		8:
			return String(c["car"]) != "" or float(c["cash"]) >= 1000.0
		9:
			return Game.chapter() >= 3
		10:
			return Game.chapter() >= 4
		11:
			return Game.chapter() >= 5
		12:
			return Game.is_game_over()
	return false

static func advance_if_ready() -> void:
	var c := Game.active_char()
	var stage := int(c["mission_stage"])
	if stage >= 6 and check_stage_completion(stage):
		c["mission_stage"] = stage + 1
		Game.ledger_append("MISSION_COMPLETE", {"character": Game.active, "mission": stage_info(stage)["id"]})
		# Favors as currency (idea 3, first batch): every completed
		# mission earns one favor — the block owes you one.
		Game.earn_favor(1, "mission %s" % stage_info(stage)["id"])
		Game.emit_signal("toast", "Mission complete: %s (+1 favor)" % stage_info(stage)["title"])
		Game.emit_signal("state_changed")

# Side missions / hustles — generated, not scripted. Each pays cash on completion.
static func hustles_available() -> Array:
	var c := Game.active_char()
	var out := []
	out.append({"id": "hustle_furniture", "title": "Move furniture ($35)", "pay": 35.0, "desc": "Help a neighbor move a couch up three flights. Strength helps."})
	out.append({"id": "hustle_phones", "title": "Flip a phone ($50)", "pay": 50.0, "desc": "Buy low, sell fast. Needs $25 to start."})
	if String(c["car"]) != "":
		out.append({"id": "hustle_rides", "title": "Rides for cash ($28)", "pay": 28.0, "desc": "Drive people around the neighborhood. Fuel is on you."})
	if int(c["skills"]["strength"]) >= 4:
		out.append({"id": "hustle_daylabour", "title": "Day labour ($60)", "pay": 60.0, "desc": "A full day on a crew. Hard on the body."})
	# Side hustles with minigames (idea 15, first batch): cook a shift
	# at Rosa's, DJ a block party, run a food truck, babysit, shoot a
	# paid photo gig. Small cash + rep, through the same hustle path.
	out.append({"id": "hustle_cook", "title": "Cook a shift at Rosa's ($32)", "pay": 32.0, "desc": "Line work at the taqueria. Hot, fast, honest."})
	out.append({"id": "hustle_dj", "title": "DJ a block party ($45)", "pay": 45.0, "desc": "Your mixtape, the block's speakers. Rep climbs with the crowd."})
	out.append({"id": "hustle_foodtruck", "title": "Run the food truck ($55)", "pay": 55.0, "desc": "Serve the lunch rush off the truck. Needs $20 of stock."})
	out.append({"id": "hustle_babysit", "title": "Babysit on the block ($25)", "pay": 25.0, "desc": "Watch the little ones while their mom works a shift. The block notices."})
	out.append({"id": "hustle_photo", "title": "Paid photo gig ($40)", "pay": 40.0, "desc": "A client wants shots — murals, cars, the lakefront. Bring the camera."})
	return out

static func do_hustle(hustle_id: String) -> Dictionary:
	# TITAN v1.2.0: spine gate for side-mission (hustle) acceptance.
	# The pay/spend inside each hustle branch is gated separately by Game.
	var gate: Dictionary = Game.titan_gate("HUSTLE", {"hustle": hustle_id})
	if not bool(gate.get("ok", false)):
		return {"ok": false, "msg": "The spine refused the hustle (%s)." % String(gate.get("reason", ""))}
	var c := Game.active_char()
	match hustle_id:
		"hustle_furniture":
			Game.pay(35.0, "hustle furniture")
			c["needs"]["energy"] = clampf(float(c["needs"]["energy"]) - 20.0, 0.0, 100.0)
		"hustle_phones":
			if float(c["cash"]) < 25.0:
				return {"ok": false, "msg": "Needs $25 to start."}
			Game.spend(25.0, "hustle phones buy")
			Game.pay(50.0, "hustle phones sell")
		"hustle_rides":
			if float(c["fuel"]) < 1.0:
				return {"ok": false, "msg": "Not enough gas."}
			c["fuel"] = float(c["fuel"]) - 1.0
			Game.pay(28.0, "hustle rides")
		"hustle_daylabour":
			Game.pay(60.0, "hustle day labour")
			c["needs"]["energy"] = clampf(float(c["needs"]["energy"]) - 35.0, 0.0, 100.0)
			c["needs"]["hunger"] = clampf(float(c["needs"]["hunger"]) - 25.0, 0.0, 100.0)
		"hustle_cook":
			Game.pay(32.0, "hustle cook shift")
			c["needs"]["energy"] = clampf(float(c["needs"]["energy"]) - 15.0, 0.0, 100.0)
			c["rep"] = int(c["rep"]) + 1
		"hustle_dj":
			Game.pay(45.0, "hustle dj block party")
			c["rep"] = int(c["rep"]) + 2
		"hustle_foodtruck":
			if float(c["cash"]) < 20.0:
				return {"ok": false, "msg": "Needs $20 of stock."}
			Game.spend(20.0, "hustle food truck stock")
			Game.pay(55.0, "hustle food truck")
			c["rep"] = int(c["rep"]) + 1
		"hustle_babysit":
			Game.pay(25.0, "hustle babysit")
			c["rep"] = int(c["rep"]) + 2
			Game.bond("rosa", "friend", 2)
		"hustle_photo":
			Game.pay(40.0, "hustle photo gig")
			Game.phone_take_photo("Paid gig — the block")
			c["rep"] = int(c["rep"]) + 1
		_:
			return {"ok": false, "msg": "No such hustle."}
	Game.advance_time(120.0)
	c["paths"]["hustler"] = int(c["paths"]["hustler"]) + 1
	Game.ledger_append("HUSTLE", {"character": Game.active, "hustle": hustle_id})
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "Hustle done."}
