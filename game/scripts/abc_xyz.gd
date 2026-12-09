class_name AbcXyz
extends RefCounted
## ABC×XYZ cognition (John's model, pinned definition).
## A = self, B = other, C = relationship.
## X = native view, Y = opposition/inverted view, Z = whole-system synthesis.
## Ω = the missing-factor register: what is absent, unmeasured, assumed,
## or capable of making X/Y/Z all wrong.
##
## Every NPC decision produces a trace: A/B/C values, X/Y/Z views, Ω gaps.
## Traces are small dicts, computed on decision events only, never per
## frame. Deterministic: same input always yields the same trace (no randf,
## no clock), so the ledger can prove what an NPC "thought" and when.
##
## BeliefLedger provenance (the rule this module never breaks):
## only direct observation becomes witnessed fact; hearsay is scaled by
## trust and is NEVER read back as fact. assess() keeps the provenance
## field exactly as observed — it never upgrades hearsay to witnessed.

## Assess one decision. subject keys (all optional except actor):
##   actor: String — who decides
##   other: String — who the decision is about
##   relationship: Dictionary {friend: int, enemy: int}
##   observation: String — "witnessed" | "hearsay" | "inferred"
##   trust: float — 0..1 source trust for hearsay; -1 = unmeasured
##   context: String — what happened, in plain words
##   facts: Array[String] — witnessed facts the decision rests on
##   unknowns: Array[String] — what the actor does not know
## Returns the trace: {a, b, c, x, y, z, omega, decision, confidence,
## provenance}.
static func assess(subject: Dictionary) -> Dictionary:
	var actor := String(subject.get("actor", ""))
	var other := String(subject.get("other", ""))
	# Relationship is a {friend, enemy} dict; a malformed value (e.g. a
	# bare string from a new caller) degrades to neutral, never aborts
	# the assessment — the cognition module must not crash the game.
	var rel_raw: Variant = subject.get("relationship", {})
	var rel: Dictionary = rel_raw if rel_raw is Dictionary else {}
	var friend := int(rel.get("friend", 0))
	var enemy := int(rel.get("enemy", 0))
	var observation := String(subject.get("observation", "inferred"))
	var trust := float(subject.get("trust", -1.0))
	var context := String(subject.get("context", ""))
	var facts: Array = subject.get("facts", [])
	var unknowns: Array = subject.get("unknowns", [])

	var stance := "neutral"
	if enemy >= 50:
		stance = "hostile"
	elif friend >= 50:
		stance = "warm"

	var x := ""
	var y := ""
	var z := ""
	if observation == "witnessed":
		x = "I saw it myself: " + context
		y = "Maybe I misread what I saw."
		z = "Act on what I saw, and only on what I saw."
	elif observation == "hearsay":
		x = "I heard it: " + context
		y = "Maybe the story is wrong, or the teller is."
		z = "Stay wary. Hearsay is not fact, whatever I feel."
	else:
		x = "It looks like: " + context
		y = "Maybe it means the opposite of what it looks like."
		z = "Watch and wait. Do not commit on a guess."

	var decision := "watch"
	var confidence := 0.4
	if observation == "witnessed":
		confidence = 0.9
		decision = "hostile" if stance == "hostile" else "remember"
	elif observation == "hearsay":
		var w := rumor_weight(trust if trust >= 0.0 else 0.0, 1)
		confidence = clampf(w, 0.0, 1.0)
		if w >= 0.7:
			decision = "act_as_if"
		elif w >= 0.3:
			decision = "wary"
		else:
			decision = "dismiss"

	# Ω: the missing-factor register. Everything the actor does not
	# know, plus the gaps this module itself can see. Capped at 4 so
	# a trace stays small enough to ledger cheaply.
	var omega: Array = []
	for u in unknowns:
		var s := String(u)
		if s != "" and not omega.has(s):
			omega.append(s)
	if observation != "witnessed" and not omega.has("no direct observation"):
		omega.append("no direct observation")
	if observation == "hearsay" and trust < 0.0 and not omega.has("source trust unmeasured"):
		omega.append("source trust unmeasured")
	if other == "" and not omega.has("other unknown"):
		omega.append("other unknown")
	while omega.size() > 4:
		omega.remove_at(omega.size() - 1)

	return {
		"a": {"actor": actor, "context": context},
		"b": {"other": other, "friend": friend, "enemy": enemy},
		"c": {"stance": stance, "friend": friend, "enemy": enemy},
		"x": x,
		"y": y,
		"z": z,
		"omega": omega,
		"decision": decision,
		"confidence": clampf(confidence, 0.0, 1.0),
		"provenance": observation,
		"facts": facts,
	}

## Ω records (v1.5.0 #2): every MIND-OMEGA record carries the blocked
## crossing ID and the witness-set that would resolve it. The mapping
## is pure (gap text + event + actor + other + target_is_shop) so it is
## deterministic and unit-testable without Game state.
##
## Witness-set entry shapes (all checkable by Game against the ledger
## or current world state — a VALIDATED receipt, never hearsay):
##   {"kind": "amends", "fact": "<npc_id>"} — an AMENDS_MADE ledger
##       entry for that npc (the player made amends face-to-face).
##   {"kind": "crime", "fact": "<crime_id>"} — a WITNESS_REMEMBERS
##       ledger entry for that crime (someone saw it firsthand).
##   {"kind": "shop_state", "fact": "<shop_id>", "state": "open"} —
##       the shop's real state, proven by a SHOP_REOPENED/SHOP_OPENED
##       ledger entry or by current world state (shop_is_open).
## An empty witness-set means no witness can resolve the gap (it names
## an absence or a future, e.g. "the next crossing") — the record still
## carries the (empty) set, never a missing key.
static func omega_blocked_crossing(gap: String, event_type: String) -> String:
	match gap:
		"whether the player will strike again":
			return "MIND-PROPOSE|SPINE-ADMIT"
		"whether the rumor is true", "whether anyone believes it", "whether it backfires", "no direct observation", "whether anyone saw it":
			return "MIND-WITNESS|LEDGER-WITNESS"
		"source trust unmeasured":
			return "MIND-HEARSAY|MIND-WITNESS"
		"the shot the director does not have":
			return "CINEMA-CUT|MIND-OMEGA"
		_:
			if event_type == "rumor":
				return "MIND-WITNESS|LEDGER-WITNESS"
			return "MIND-OMEGA|LEDGER-COLD"

static func omega_witness_set(gap: String, event_type: String, actor: String, other: String, target_is_shop: bool) -> Array:
	if gap == "whether the player will strike again":
		if actor != "":
			return [{"kind": "amends", "fact": actor}]
		return []
	if gap == "whether anyone saw it":
		if other != "":
			return [{"kind": "crime", "fact": other}]
		return []
	if event_type == "rumor" and target_is_shop and other != "":
		# Every gap in a rumor trace about a shop is about the rumor's
		# truth: someone must SEE the shop's real state.
		return [{"kind": "shop_state", "fact": other, "state": "open"}]
	return []

static func omega_record_for_gap(gap: String, event_type: String, actor: String, other: String, target_is_shop: bool) -> Dictionary:
	return {
		"blocked_crossing": omega_blocked_crossing(gap, event_type),
		"witness_set": omega_witness_set(gap, event_type, actor, other, target_is_shop),
	}

## Hearsay weight: trust × strength, 0..1. Trust 0 (or unmeasured) means
## the rumor carries no weight at all. Hearsay never becomes witnessed.
static func rumor_weight(trust: float, strength: int) -> float:
	if trust < 0.0:
		trust = 0.0
	return clampf(trust * float(maxi(strength, 0)), 0.0, 1.0)

## Gang reaction decision for one NPC. ctx keys: turf (bool), heat (int),
## enemy (int), truce (bool). Returns a full trace (provenance "inferred"
## unless ctx says otherwise — a gang member's read of turf is a read,
## not a witnessed fact).
static func gang_reaction(npc_id: String, ctx: Dictionary) -> Dictionary:
	var truce := bool(ctx.get("truce", false))
	var turf := bool(ctx.get("turf", false))
	var heat := int(ctx.get("heat", 0))
	var enemy := int(ctx.get("enemy", 0))
	var subject := {
		"actor": npc_id,
		"other": "player",
		"relationship": {"friend": 0, "enemy": enemy},
		"observation": String(ctx.get("observation", "inferred")),
		"context": String(ctx.get("context", "turf read")),
		"facts": ctx.get("facts", []),
		"unknowns": ctx.get("unknowns", []),
	}
	var trace := assess(subject)
	if truce:
		trace["decision"] = "stand_down"
		trace["z"] = "Truce holds. Stand down, whatever the turf says."
	elif turf and heat >= 3:
		trace["decision"] = "chase"
		trace["z"] = "Our ground, heat up. Chase."
	else:
		trace["decision"] = "patrol"
		trace["z"] = "Not worth a chase. Patrol."
	return trace

## Shopkeeper pricing mood: the stored mood for a business, -0.05..+0.05.
## Fresh businesses have no mood (0.0) — prices are unchanged until a
## decision event moves the mood. Deterministic given the moods dict.
static func mood_delta(moods: Dictionary, business_id: String) -> float:
	return clampf(float(moods.get(business_id, 0.0)), -0.05, 0.05)

## Nudge a shopkeeper's mood after a decision event. Witnessed crime at
## their shop sours them (+0.05, prices up); kindness softens them
## (-0.05, prices down); a rumor about the shop sours them a little
## (+0.02). Stores the new mood in the dict and returns it.
static func nudge_mood(moods: Dictionary, business_id: String, event: String) -> float:
	var m := float(moods.get(business_id, 0.0))
	if event == "witnessed_crime":
		m += 0.05
	elif event == "kindness":
		m -= 0.05
	elif event == "rumor":
		m += 0.02
	m = clampf(m, -0.05, 0.05)
	moods[business_id] = m
	return m
