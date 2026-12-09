class_name RealTime
extends RefCounted
## Real date + time for Welcome to the Trenches (John, 23:29 CST).
## The world's calendar + clock follow the DEVICE'S REAL DATE/TIME
## (local time, no server — the offline rule stands). DATE drives
## holidays, seasons, events, vendor stock, radio mentions, NPC
## schedules. TIME OF DAY drives the sun/moon, the sky, the lamps,
## shop hours, NPC schedules.
##
## STORY vs WORLD: story missions keep their summer-2015 dates; the
## ambient world (seasons, holidays, weather, schedules, vendors, radio)
## follows the real date. Where they conflict, the world wins for ambient
## content and the story keeps its dates.
##
## ROBUSTNESS: device clock changes are handled by capping event repeats
## — one firing per real date (Game.real_event_fired /
## Game.mark_real_event_fired). Time zones: local device time only.
## Offline: the local clock only. The last-played date is persisted in
## the save (world["last_real_date"]) so the game can greet a returning
## player and run daily/weekly content.

static func now() -> Dictionary:
	var d := Time.get_datetime_dict_from_system()
	return {"year": int(d["year"]), "month": int(d["month"]), "day": int(d["day"]), "hour": int(d["hour"]), "minute": int(d["minute"]), "weekday": int(d["weekday"])}

static func date_str(d: Dictionary = {}) -> String:
	if d.is_empty():
		d = now()
	return "%04d-%02d-%02d" % [int(d["year"]), int(d["month"]), int(d["day"])]

static func season(d: Dictionary = {}) -> String:
	if d.is_empty():
		d = now()
	match int(d["month"]):
		12, 1, 2:
			return "winter"
		3, 4, 5:
			return "spring"
		6, 7, 8:
			return "summer"
		_:
			return "fall"

static func easter_date(year: int) -> Dictionary:
	# Gregorian Computus (the algorithm for Easter Sunday).
	var a := year % 19
	var b := year / 20
	var c := year % 100
	var dd := b / 4
	var e := b % 4
	var f := (b + 8) / 25
	var g := (b - f + 1) / 3
	var h := (19 * a + b - dd - g + 15) % 30
	var i := c / 4
	var k := c % 4
	var l := (32 + 2 * e + 2 * i - h - k) % 7
	var m := (a + 11 * h + 22 * l) / 451
	var month := (h + l - 7 * m + 114) / 31
	var day := ((h + l - 7 * m + 114) % 31) + 1
	return {"month": month, "day": day}

static func thanksgiving_day(year: int) -> int:
	# The 4th Thursday of November. Nov 1's weekday (0=Sunday in
	# Time's weekday? Godot's weekday is 0=Sunday..6=Saturday).
	var first := Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict({"year": year, "month": 11, "day": 1, "hour": 0, "minute": 0, "second": 0}))
	var wd := int(first["weekday"])  # 0 = Sunday
	var thursday_offset := (4 - wd + 7) % 7  # days from Nov 1 to the first Thursday
	return 1 + thursday_offset + 21  # the 4th Thursday

static func holiday(d: Dictionary = {}) -> String:
	if d.is_empty():
		d = now()
	var m := int(d["month"])
	var day := int(d["day"])
	if m == 12 and day == 25:
		return "christmas"
	if m == 12 and day == 31:
		return "new_years_eve"
	if m == 1 and day == 1:
		return "new_years"
	if m == 10 and day == 31:
		return "halloween"
	if m == 11 and day == thanksgiving_day(int(d["year"])):
		return "thanksgiving"
	if m == 7 and day == 4:
		return "july4"
	if m == 2 and day == 14:
		return "valentines"
	if m == 3 and day == 17:
		return "st_patricks"
	var e := easter_date(int(d["year"]))
	if m == int(e["month"]) and day == int(e["day"]):
		return "easter"
	return ""

static func is_weekend(d: Dictionary = {}) -> bool:
	if d.is_empty():
		d = now()
	# Godot weekday: 0 = Sunday, 6 = Saturday.
	return int(d["weekday"]) == 0 or int(d["weekday"]) == 6

static func is_sunday(d: Dictionary = {}) -> bool:
	if d.is_empty():
		d = now()
	return int(d["weekday"]) == 0

static func event_key(d: Dictionary, event: String) -> String:
	# One firing per real date (the anti-farm cap).
	return "%s:%s" % [date_str(d), event]

static func greeting(d: Dictionary = {}) -> String:
	# The returning-player greeting (uses the last-played date from the save).
	if d.is_empty():
		d = now()
	var h := holiday(d)
	var s := season(d)
	match h:
		"christmas":
			return "Merry Christmas. 26th St is lit up — snow, lights, and Rosa's table."
		"new_years":
			return "Happy New Year. What's the resolution this time?"
		"halloween":
			return "Halloween on 26th. The block is out in costume — and so are the rivals."
		"july4":
			return "July 4th. Fireworks over the lake tonight."
		"thanksgiving":
			return "Thanksgiving. Rosa's cooking for the whole block."
		_:
			match s:
				"winter":
					return "Winter on 26th. Cold, quiet, and the lake is grey."
				"spring":
					return "Spring. The block is waking up."
				"summer":
					return "Summer on 26th. Hot, loud, and alive."
				_:
					return "Fall on 26th. Leaves on the sidewalk, Halloween coming."
