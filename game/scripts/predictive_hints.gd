class_name PredictiveHints
extends RefCounted
## Predictive hints for Welcome to the Trenches (v1.1).
## Adapted from the Relay City paste's PredictiveEngine.evaluate_strands:
## the same math (detection probability, police intercept ETA, evasion
## priority, stealth viability), re-pointed at Trenches state — Game's
## heat/clues/wanted stars, the nearest police NPC, the player's crouch
## and mask, and the richest open shop for heist viability.
## Differences from the paste, on purpose:
##  - No partner-sync/crew bonus: Trenches is single-player (Marcus OR
##    Renee), there is no crew-sync stat.
##  - No ledger entry per evaluation: a prediction is a FORECAST, not a
##    fact. Writing one to the braided ledger every 0.5 s would spam the
##    chain with guesses. Predictions guide; they never decide.
##  - Trenches addition: +0.15 detection when the active search zone is
##    the district the player is standing in right now.
##  - Silencer term: the silencer is real now (Iron & Lead, $150) — a
##    fitted silencer lowers detection by 0.10.
## GOVERNANCE LAW (JGA AVA Governance System — AVA's rules, applied to
## hints): hints are READ-ONLY against committed state, never invented, never
## presented as fact when they are guesses. Every hint carries
## confidence "estimate" and a severity (Owner Pager levels: INFO / ACTION /
## URGENT / CRITICAL). ORION (Strategic Command — think 3 moves ahead) is the
## forecast: each hint lists the next three branches in the Predictive
## Decision Tree's branch/outcome structure — a choice, the named outcome,
## and its consequence. The player/owner is the final authority: the game
## never takes an irreversible story step from a prediction.
## Cheap on purpose (a few floats) and throttled by the caller: main.gd
## only evaluates it when heat > 0, a search is active, or loot is held,
## so calm play costs nothing.

static func _severity(stars: int, detection: float, loot: float) -> String:
	if stars >= 5 or detection >= 0.90:
		return "CRITICAL"
	if stars >= 3 or detection >= 0.70:
		return "URGENT"
	if stars >= 1 or loot > 0.0:
		return "ACTION"
	return "INFO"

static func forecast_branches(detection: float, stars: int, clues: Array, heist_label: String, heist_target: String, search_here: bool, masked: bool) -> Array:
	# ORION 3-move lookahead in the Predictive Decision Tree's branch /
	# outcome structure: each branch is a choice, its named outcome, and
	# its consequence. All three are estimates — never facts.
	var intercept := int(maxf(4.0, 35.0 - float(stars) * 5.0 - float(clues.size()) * 3.0))
	var lay_low_outcome := "Search goes cold"
	var lay_low_consequence := "Heat decays 1 per 3 quiet hours; clues shed over time."
	if not search_here:
		lay_low_outcome = "You stay off the radar"
		lay_low_consequence = "No active search here — keep it that way."
	var fight_consequence := "Police intercept in ~%ds; +1 star, arrest risk." % intercept
	if detection >= 0.70:
		fight_consequence = "Police are already close (~%ds out); arrest likely if you stay." % intercept
	return [
		{"choice": "Lay low", "outcome": lay_low_outcome, "consequence": lay_low_consequence},
		{"choice": "Stay loud", "outcome": "Police converge", "consequence": fight_consequence},
		{"choice": "Hit %s" % heist_target, "outcome": "Heist viability %s" % heist_label, "consequence": "Loot goes unfenced first — fence it for clean cash (cut grows with heat)."},
	]

static func current_hint(current_district: String, min_police_dist: float, crouching: bool) -> Dictionary:
	var c := Game.active_char()
	var stars := Game.wanted_stars()
	var clues: Array = c.get("clues", [])
	var masked := bool(c.get("masked", false))
	var search_here := String(c.get("search_zone", "")) != "" and String(c.get("search_zone", "")) == current_district

	var detection := 0.25
	if crouching:
		detection -= 0.15
	if bool(c["weapons"].get("silencer", false)):
		detection -= 0.10
	if min_police_dist < 12.0 and not crouching:
		detection += 0.45
	elif min_police_dist < 6.0:
		detection += 0.30
	if search_here:
		detection += 0.15
	detection = clampf(detection, 0.02, 0.99)

	var intercept_eta_sec := maxf(4.0, 35.0 - float(stars) * 5.0 - float(clues.size()) * 3.0)

	var evasion := "Keep moving & break line-of-sight."
	if clues.has("plate"):
		evasion = "Swap the car — your plate was seen."
	elif clues.has("outfit") and not masked:
		evasion = "Change outfit / mask up before the next camera."
	elif clues.has("face") and not masked:
		evasion = "Mask up — your face was seen."
	elif clues.has("cctv"):
		evasion = "Leave %s & lay low until the search goes cold." % String(c.get("search_zone", "the zone"))

	var stealth_viability := clampf(0.85 - detection * 0.6 + (0.1 if masked else 0.0), 0.05, 0.95)

	# Heist viability: the richest OPEN shop, weighed by stealth.
	var best_id := ""
	var best_name := "—"
	var best_cash := 0.0
	for bid in Game.shops:
		var shop: Dictionary = Game.shops[bid]
		if not bool(shop.get("open", true)):
			continue
		if float(shop.get("cash", 0.0)) > best_cash:
			best_cash = float(shop.get("cash", 0.0))
			best_id = bid
			best_name = String(GameData.business_by_id(bid).get("name", bid))
	var heist_score := stealth_viability * clampf(0.5 + best_cash / 600.0, 0.5, 1.0)
	var heist_label := "LOW"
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
		# Governance: a forecast is an ESTIMATE, never a fact; severity is
		# the Owner Pager level; forecast is ORION's 3-move lookahead.
		"confidence": "estimate",
		"severity": _severity(stars, detection, float(c.get("loot", 0.0))),
		"forecast": forecast_branches(detection, stars, clues, heist_label, best_name, search_here, masked),
	}
