class_name TrenchEconomy
extends RefCounted
# v1.3 economy events (2015-true).
# - Payday Friday: payroll jobs (warehouse, office, airport, patrol) bank the shift into
#   owed_wages; the check comes Friday 17:00 game time (PAYDAY). Small-shop jobs and
#   hustles stay cash in hand. A no-show still forfeits the shift.
# - July 1, 2015: Chicago minimum wage $8.25 -> $10.00 (WAGE_RAISE, once). Minimum-wage
#   jobs pay $8.25 before it. One boss (data: WAGE_RAISE_HOUR_CUT) cuts an hour instead,
#   and the block talks about it (a Street Word rumour).
# Game days: June 1, 2015 = day 0 = Monday, so Friday = day % 7 == 4.

const FRIDAY: = 4
const PAY_HOUR: = 17

static func is_payroll(job_id: String) -> bool:
	return job_id in GameData.PAYROLL_JOBS

static func effective_wage(job: Dictionary) -> float:
	var w: = float(job.get("wage", 0.0))
	if String(job.get("id", "")) in GameData.MIN_WAGE_JOBS:
		return GameData.MIN_WAGE_AFTER if bool(Game.world.get("wage_raise_done", false)) else GameData.MIN_WAGE_BEFORE
	return w

static func effective_hours(job: Dictionary) -> int:
	var h: = int(job.get("shift_hours", 4))
	if bool(Game.world.get("wage_raise_done", false)) and String(job.get("id", "")) == GameData.WAGE_RAISE_HOUR_CUT:
		return maxi(1, h - 1)
	return h

static func next_payday_min(minutes_now: int) -> int:
	var day: = minutes_now / 1440
	var d: = day
	while d % 7 != FRIDAY or d * 1440 + PAY_HOUR * 60 <= minutes_now:
		d += 1
	return d * 1440 + PAY_HOUR * 60

static func register(bus: Node) -> void:
	bus.subscribe("time_advanced", func(d: Dictionary) -> void: tick(int(d["before"]), int(d["now"])))

static func tick(before: int, now_min: int) -> void:
	if not bool(Game.world.get("wage_raise_done", false)) and now_min >= GameData.WAGE_RAISE_MINUTES:
		_wage_raise()
	# every Friday 17:00 crossed in (before, now]
	var pd: = next_payday_min(before)
	while pd <= now_min:
		_payday(pd)
		pd = next_payday_min(pd)

static func _payday(at_min: int) -> void:
	for cid in Game.characters:
		var c: Dictionary = Game.characters[cid]
		var owed: = float(c.get("owed_wages", 0.0))
		if owed <= 0.0:
			continue
		c["owed_wages"] = 0.0
		c["cash"] = float(c["cash"]) + owed
		Game.ledger_append("PAYDAY", {"character": cid, "amount": owed, "at": at_min, "cash_after": c["cash"]})
		Bus.publish("payday", {"character": cid, "amount": owed})
		if cid == Game.active:
			Game.emit_signal("toast", "Payday. $%.2f on the check." % owed)

static func _wage_raise() -> void:
	Game.world["wage_raise_done"] = true
	var raised: Array = []
	for j in GameData.MIN_WAGE_JOBS:
		if String(j) != GameData.WAGE_RAISE_HOUR_CUT:
			raised.append(j)
	Game.ledger_append("WAGE_RAISE", {"date": "2015-07-01", "from": GameData.MIN_WAGE_BEFORE, "to": GameData.MIN_WAGE_AFTER, "jobs": raised, "hours_cut": GameData.WAGE_RAISE_HOUR_CUT})
	Bus.publish("wage_raise", {"jobs_raised": raised, "hours_cut_job": GameData.WAGE_RAISE_HOUR_CUT})
	# the boss who cut hours becomes block talk
	var job: = GameData.job_by_id(GameData.WAGE_RAISE_HOUR_CUT)
	var biz: = String(job.get("business", ""))
	StreetWord.create("block", "cut_hours_after_raise", "little_village", {"who": "unknown", "boss": biz}, "don_mateo", -1, 1, int(Game.world.get("minutes", 0)))
	Game.emit_signal("toast", "July 1: Chicago minimum wage is $10.00 now. Not every boss is happy about it.")

# called by Game.finish_shift: returns true when the money was banked for Friday instead
static func bank_shift(c: Dictionary, job_id: String, gross: float) -> bool:
	if not is_payroll(job_id):
		return false
	c["owed_wages"] = float(c.get("owed_wages", 0.0)) + gross
	Game.ledger_append("WAGES_OWED", {"character": String(c.get("id", "")), "job": job_id, "amount": gross, "payday_at": next_payday_min(int(Game.world.get("minutes", 0)))})
	return true
