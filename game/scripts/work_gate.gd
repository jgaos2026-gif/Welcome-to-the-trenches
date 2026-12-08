extends RefCounted
class_name TrenchesWorkGate

## Whether a resident hands the player paid work, decided from what that resident
## believes. Nothing about the offer is stored. It is recomputed from the ledger
## every time it is read, so a scalar like "he likes me now" can never outlive the
## evidence that produced it.
##
## The soft-lock rule, and the reason this is a decision instead of a flag:
## closing the transaction must never close the conversation. Tony holds the only
## paid work on this map, so refusing him outright could wall a player out of the
## economy with no route back that the game tells them about. Every refusal here
## names the act that reopens it, and that act (being decent where he can see it)
## is a choice the player already has in the same dialogue box.
##
## The gate is deliberately asymmetric between hearsay and a sighting. A rumour
## changes the terms of the deal. Only what he watched himself takes it away.

const CLAIM_ROUGH := "player_acted_rough"
const CLAIM_DECENT := "player_acted_decent"

## A belief too faint to be spoken is too faint to change a price.
## CALIBRATION DEBT: inherited from GREETING_CONFIDENCE_FLOOR, not measured.
const WARY_CONFIDENCE_FLOOR := 0.35
## CALIBRATION DEBT: both rates are guesses. One clear shift is worth about a
## third of the first-day mission reward; a wary shift is half of that. Nothing
## has measured whether a player reads half pay as consequence or as punishment.
const FULL_RATE := 12.0
const WARY_RATE := 6.0

const CODE_CLEAR := "CLEAR"
const CODE_NO_LEDGER := "NO_LEDGER"
const CODE_HEARSAY := "WARY_HEARSAY"
const CODE_WITNESSED_HARM := "REFUSED_WITNESSED_HARM"
const CODE_REOPENED := "CLEARED_BY_LATER_DECENCY"

## Returns {code, rate, rough_tick, decent_tick}. `ledger` may be null: a scene
## built without beliefs keeps the plain economy rather than silently refusing
## every offer, which would be the worse failure.
static func decide(ledger, npc_id: String, tick: int) -> Dictionary:
	if ledger == null:
		return {"code": CODE_NO_LEDGER, "rate": FULL_RATE, "rough_tick": -1, "decent_tick": -1}

	if ledger.has_witnessed(npc_id, CLAIM_ROUGH, tick):
		var rough_at: int = ledger.witness_tick(npc_id, CLAIM_ROUGH, tick)
		var decent_at: int = ledger.witness_tick(npc_id, CLAIM_DECENT, tick)
		# Strictly later. Kindness that came before the harm does not buy it back,
		# and a tie fails closed: at the same tick there is no order to appeal to,
		# so the harm stands.
		if decent_at <= rough_at:
			return {"code": CODE_WITNESSED_HARM, "rate": 0.0, "rough_tick": rough_at, "decent_tick": decent_at}
		return {"code": CODE_REOPENED, "rate": FULL_RATE, "rough_tick": rough_at, "decent_tick": decent_at}

	var heard: Dictionary = ledger.belief_for(npc_id, CLAIM_ROUGH, tick)
	var confidence := float(heard.get("confidence", 0.0))
	var supporting := int(heard.get("supporting_records", 0))
	if supporting > 0 and confidence >= WARY_CONFIDENCE_FLOOR:
		return {"code": CODE_HEARSAY, "rate": WARY_RATE, "rough_tick": -1, "decent_tick": -1}

	return {"code": CODE_CLEAR, "rate": FULL_RATE, "rough_tick": -1, "decent_tick": -1}
