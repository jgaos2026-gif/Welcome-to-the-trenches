class_name PredictiveHints
extends RefCounted





























static func _severity(stars: int, detection: float, loot: float) -> String:
	if stars >= 5 or detection >= 0.9:
		return "CRITICAL"
	if stars >= 3 or detection >= 0.7:
		return "URGENT"
	if stars >= 1 or loot > 0.0:
		return "ACTION"
	return "INFO"

static func forecast_branches(detection: float, stars: int, clues: Array, heist_label: String, heist_target: String, search_here: bool, masked: bool) -> Array:



	var intercept: = int(maxf(4.0, 35.0 - float(stars) * 5.0 - float(clues.size()) * 3.0))
	var lay_low_outcome: = "Search goes cold"
	var lay_low_consequence: = "Heat decays 1 per 3 quiet hours; clues shed over time."
	if not search_here:
		lay_low_outcome = "You stay off the radar"
		lay_low_consequence = "No active search here — keep it that way."
	var fight_consequence: = "Police intercept in ~%ds; +1 star, arrest risk." % intercept
	if detection >= 0.7:
		fight_consequence = "Police are already close (~%ds out); arrest likely if you stay." % intercept
	return [
		{"choice": "Lay low", "outcome": lay_low_outcome, "consequence": lay_low_consequence}, 
		{"choice": "Stay loud", "outcome": "Police converge", "consequence": fight_consequence}, 
		{"choice": "Hit %s" % heist_target, "outcome": "Heist viability %s" % heist_label, "consequence": "Loot goes unfenced first — fence it for clean cash (cut grows with heat)."}, 
	]

static func current_hint(current_district: String, min_police_dist: float, crouching: bool) -> Dictionary:
	var c: = Game.active_char()
	var stars: = Game.wanted_stars()
	var clues: Array = c.get("clues", [])
	var masked: = bool(c.get("masked", false))
	var search_here: = String(c.get("search_zone", "")) != "" and String(c.get("search_zone", "")) == current_district

	var detection: = 0.25
	if crouching:
		detection -= 0.15
	if bool(c["weapons"].get("silencer", false)):
		detection -= 0.1
	if min_police_dist < 12.0 and not crouching:
		detection += 0.45
	elif min_police_dist < 6.0:
		detection += 0.3
	if search_here:
		detection += 0.15
	detection = clampf(detection, 0.02, 0.99)

	var intercept_eta_sec: = maxf(4.0, 35.0 - float(stars) * 5.0 - float(clues.size()) * 3.0)

	var evasion: = "Keep moving & break line-of-sight."
	if clues.has("plate"):
		evasion = "Swap the car — your plate was seen."
	elif clues.has("outfit") and not masked:
		evasion = "Change outfit / mask up before the next camera."
	elif clues.has("face") and not masked:
		evasion = "Mask up — your face was seen."
	elif clues.has("cctv"):
		evasion = "Leave %s & lay low until the search goes cold." % String(c.get("search_zone", "the zone"))

	var stealth_viability: = clampf(0.85 - detection * 0.6 + (0.1 if masked else 0.0), 0.05, 0.95)


	var best_id: = ""
	var best_name: = "—"
	var best_cash: = 0.0
	for bid in Game.shops:
		var shop: Dictionary = Game.shops[bid]
		if not bool(shop.get("open", true)):
			continue
		if float(shop.get("cash", 0.0)) > best_cash:
			best_cash = float(shop.get("cash", 0.0))
			best_id = bid
			best_name = String(GameData.business_by_id(bid).get("name", bid))
	var heist_score: = stealth_viability * clampf(0.5 + best_cash / 600.0, 0.5, 1.0)
	var heist_label: = "LOW"
	if heist_score > 0.6:
		heist_label = "HIGH"
	elif heist_score > 0.35:
		heist_label = "MED"

	return {
		"detection_probability_10s": snappedf(detection, 0.01), 
		"police_intercept_eta_sec": snappedf(intercept_eta_sec, 0.1), 
		"active_heat_clues": clues.size(), 
		"recommended_evasion": evasion, 
		"stealth_viability": snappedf(stealth_viability, 0.01), 
		"heat_level": int(c["heat"]), 
		"wanted_stars": stars, 
		"heist_viability": heist_label, 
		"heist_target": best_id, 
		"heist_target_name": best_name, 
		"heist_till": best_cash, 
		"search_here": search_here, 


		"confidence": "estimate", 
		"severity": _severity(stars, detection, float(c.get("loot", 0.0))), 
		"forecast": forecast_branches(detection, stars, clues, heist_label, best_name, search_here, masked), 
	}
