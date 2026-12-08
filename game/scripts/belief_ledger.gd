extends RefCounted
class_name TrenchesBeliefLedger
## GDScript port of src/Trenches.Core/NPC/BeliefLedger.cs.
##
## The point of this file is a single rule: a belief remembers where it came from.
## A rumour can never become a witnessed fact by being repeated, by being held by
## enough people, or by time passing. Direct observation is the only source that
## can ever be testified to as fact, and decay is always computed on read against
## an explicit tick. No wall clock, no randomness, no I/O.
##
## Refusals: GDScript has no exceptions, so every write that breaks an invariant
## returns null and pushes an error. Tests assert on the null.
##
## Deviations from the C# reference, both deliberate and both tested:
##   1. Capacity refusal is atomic. The C# version appends, may evict, and only
##      then fails, which shrinks the ledger on a refused write. This one checks
##      feasibility first and refuses without touching committed records.
##   2. Records are Dictionaries. Same fields, same names as BeliefRecord.
## The constants are carried over unchanged, calibration debt and all.

enum BeliefSource { DIRECT_OBSERVATION = 0, HEARSAY = 1, INFERENCE = 2, UNKNOWN = 3 }
enum BeliefRetention { TRANSIENT = 0, STANDARD = 1, DURABLE = 2 }

const FORGET_CONFIDENCE_FLOOR := 0.05
const TESTIMONY_CONFIDENCE_FLOOR := 0.35

const TRANSIENT_HALF_LIFE_TICKS := 600.0
const STANDARD_HALF_LIFE_TICKS := 3600.0
const DURABLE_HALF_LIFE_TICKS := 86400.0

const MAX_INFERENCE_CONFIDENCE := 0.95
const TELLER_RELIABILITY_LOW := 0.30
const TELLER_RELIABILITY_SPAN := 0.60

var capacity: int
var _records: Array = []
var _sequence_by_npc := {}

func _init(ledger_capacity: int = 256) -> void:
	capacity = ledger_capacity
	if capacity < 1:
		push_error("BeliefLedger: capacity must be at least 1; clamped to 1.")
		capacity = 1

func count() -> int:
	return _records.size()

# --- writes -----------------------------------------------------------------

## Something the NPC perceived itself. Always recorded at full confidence.
func observe(npc_id: String, claim: String, event_id: String, tick: int, location_id: String,
		summary: String, retention: int = BeliefRetention.STANDARD) -> Variant:
	return _add({
		"id": _next_id(npc_id),
		"npc_id": npc_id,
		"claim": claim,
		"event_id": event_id,
		"source": BeliefSource.DIRECT_OBSERVATION,
		"source_npc_id": "",
		"confidence": 1.0,
		"tick": tick,
		"location_id": location_id,
		"retention": retention,
		"summary": summary,
	})

## A conclusion the NPC drew. Confidence must be supplied and stays below certainty.
func infer(npc_id: String, claim: String, event_id: String, tick: int, location_id: String,
		summary: String, confidence: float, retention: int = BeliefRetention.STANDARD) -> Variant:
	if not is_finite(confidence):
		return _refuse("an inference needs a finite confidence")
	if confidence > MAX_INFERENCE_CONFIDENCE:
		return _refuse("an inference cannot be recorded as near-certain; that is what observation is for")
	if confidence <= 0.0:
		return _refuse("an inference needs confidence above zero; a belief the NPC does not hold is not a belief")

	return _add({
		"id": _next_id(npc_id),
		"npc_id": npc_id,
		"claim": claim,
		"event_id": event_id,
		"source": BeliefSource.INFERENCE,
		"source_npc_id": "",
		"confidence": clampf(confidence, 0.0, 1.0),
		"tick": tick,
		"location_id": location_id,
		"retention": retention,
		"summary": summary,
	})

## Something another NPC said. The arriving confidence is the teller's own decayed
## confidence scaled by how much this NPC trusts them, and is strictly below the
## origin. A rumour never arrives at full confidence and is never stored as an
## observation, no matter how many times it is passed on.
func hear_from(npc_id: String, teller_ledger, teller_npc_id: String, claim: String, event_id: String,
		tick: int, location_id: String, summary: String, trust_in_teller: float,
		retention: int = BeliefRetention.STANDARD) -> Variant:
	if teller_ledger == null:
		return _refuse("hear_from needs the teller's ledger")
	if teller_npc_id.strip_edges() == "":
		return _refuse("hear_from needs the telling NPC as provenance")
	if teller_npc_id == npc_id:
		return _refuse("an NPC cannot tell itself a rumour")

	var origin: Dictionary = teller_ledger.belief_for(teller_npc_id, claim, tick)
	if int(origin["supporting_records"]) == 0 or int(origin["best_source"]) == BeliefSource.UNKNOWN:
		return _refuse("the teller holds no live belief in '%s'; there is nothing to pass on" % claim)

	var reliability := teller_reliability(trust_in_teller)
	var transferred: float = clampf(float(origin["confidence"]) * reliability, 0.0, 1.0)
	if transferred >= float(origin["confidence"]):
		transferred = maxf(0.0, float(origin["confidence"]) * 0.95)

	return _add({
		"id": _next_id(npc_id),
		"npc_id": npc_id,
		"claim": claim,
		"event_id": event_id,
		"source": BeliefSource.HEARSAY,
		"source_npc_id": teller_npc_id,
		"confidence": transferred,
		"tick": tick,
		"location_id": location_id,
		"retention": retention,
		"summary": summary,
	})

# --- reads ------------------------------------------------------------------

## True only when a live direct observation backs the claim. Hearsay cannot reach this state.
func has_witnessed(npc_id: String, claim: String, tick: int) -> bool:
	for record in _records:
		if record["npc_id"] != npc_id or record["claim"] != claim:
			continue
		if int(record["source"]) != BeliefSource.DIRECT_OBSERVATION:
			continue
		if decayed(record, tick) >= FORGET_CONFIDENCE_FLOOR:
			return true
	return false

## Aggregated, decayed view of one claim. An unknown claim comes back with
## source UNKNOWN and no provenance, never with a placeholder source.
func belief_for(npc_id: String, claim: String, tick: int) -> Dictionary:
	var best := 0.0
	var best_source := BeliefSource.UNKNOWN
	var witnessed := false
	var event_id := ""
	var npc_source := ""
	var supporting := 0

	for record in _records:
		if record["npc_id"] != npc_id or record["claim"] != claim:
			continue
		var live := decayed(record, tick)
		if live < FORGET_CONFIDENCE_FLOOR:
			continue
		supporting += 1
		if live > best:
			best = live
			best_source = int(record["source"])
			event_id = record["event_id"]
			npc_source = record["source_npc_id"]
		if int(record["source"]) == BeliefSource.DIRECT_OBSERVATION:
			witnessed = true

	if supporting == 0:
		return {
			"claim": claim, "confidence": 0.0, "best_source": BeliefSource.UNKNOWN,
			"is_witnessed_fact": false, "provenance_event_id": "", "provenance_npc_id": "",
			"supporting_records": 0,
		}

	return {
		"claim": claim, "confidence": best, "best_source": best_source,
		"is_witnessed_fact": witnessed, "provenance_event_id": event_id,
		"provenance_npc_id": npc_source, "supporting_records": supporting,
	}

## An NPC may act on a belief; only a witnessed fact may be testified to as one.
func may_testify_as_witness(belief: Dictionary) -> bool:
	return bool(belief.get("is_witnessed_fact", false)) \
		and float(belief.get("confidence", 0.0)) >= TESTIMONY_CONFIDENCE_FLOOR

## Every claim this NPC still holds above the forget floor, in sorted order.
func snapshot(npc_id: String, tick: int) -> Array:
	var claims: Array = []
	for record in _records:
		if record["npc_id"] != npc_id:
			continue
		if not claims.has(record["claim"]):
			claims.append(record["claim"])
	claims.sort()

	var result: Array = []
	for claim in claims:
		var belief := belief_for(npc_id, claim, tick)
		if int(belief["supporting_records"]) > 0:
			result.append(belief)
	return result

## Drops records that have decayed below the forget floor. Call on the sim tick,
## never on a timer. Durable records are dropped here too if nothing refreshed
## them; durability is about eviction pressure, not immortality.
func forget(npc_id: String, tick: int) -> int:
	var removed := 0
	for index in range(_records.size() - 1, -1, -1):
		var record = _records[index]
		if record["npc_id"] != npc_id:
			continue
		if decayed(record, tick) >= FORGET_CONFIDENCE_FLOOR:
			continue
		_records.remove_at(index)
		removed += 1
	return removed

## Deterministic decay: confidence halves every retention-class half-life.
static func decayed(record: Dictionary, tick: int) -> float:
	var elapsed := tick - int(record["tick"])
	if elapsed <= 0:
		return float(record["confidence"])
	var half_life := _half_life(int(record["retention"]))
	return clampf(float(record["confidence"]) * pow(0.5, float(elapsed) / half_life), 0.0, 1.0)

static func _half_life(retention: int) -> float:
	match retention:
		BeliefRetention.TRANSIENT:
			return TRANSIENT_HALF_LIFE_TICKS
		BeliefRetention.DURABLE:
			return DURABLE_HALF_LIFE_TICKS
		_:
			return STANDARD_HALF_LIFE_TICKS

## Trust is a 0..100 gauge; reliability is the 0.30..0.90 band it maps into.
static func teller_reliability(trust_in_teller: float) -> float:
	if not is_finite(trust_in_teller):
		push_error("BeliefLedger: trust_in_teller must be finite; treating as 0.")
		trust_in_teller = 0.0
	var trust := clampf(trust_in_teller, 0.0, 100.0)
	return TELLER_RELIABILITY_LOW + (trust / 100.0) * TELLER_RELIABILITY_SPAN

# --- internals --------------------------------------------------------------

func _add(record: Dictionary) -> Variant:
	var problem := _validate(record)
	if problem != "":
		return _refuse(problem)

	if not _has_room_for(record):
		return _refuse("belief ledger is over capacity with only durable records; raise the capacity rather than discarding committed state")

	_records.append(record)
	_evict_to_capacity()
	return record

func _validate(record: Dictionary) -> String:
	for key in ["id", "npc_id", "claim", "event_id"]:
		if str(record[key]).strip_edges() == "":
			return "%s is required" % key

	var confidence := float(record["confidence"])
	if not is_finite(confidence) or confidence < 0.0 or confidence > 1.0:
		return "confidence must be between 0 and 1"
	if int(record["tick"]) < 0:
		return "tick must not be negative"

	var source := int(record["source"])
	var source_npc := str(record["source_npc_id"])
	if source == BeliefSource.HEARSAY:
		if source_npc.strip_edges() == "":
			return "hearsay requires the telling NPC as provenance"
		if source_npc == str(record["npc_id"]):
			return "an NPC cannot tell itself a rumour"
	elif source_npc != "":
		return "only hearsay carries source_npc_id"

	if source == BeliefSource.DIRECT_OBSERVATION and confidence < 1.0:
		return "a direct observation is recorded at full confidence; decay is computed on read"

	return ""

## Feasibility check before anything is written: would a legal record survive?
func _has_room_for(record: Dictionary) -> bool:
	var required_removals := _records.size() + 1 - capacity
	if required_removals <= 0:
		return true
	var evictable := 0
	for existing in _records:
		if int(existing["retention"]) != BeliefRetention.DURABLE:
			evictable += 1
	if int(record["retention"]) != BeliefRetention.DURABLE:
		evictable += 1
	return evictable >= required_removals

func _evict_to_capacity() -> void:
	while _records.size() > capacity:
		var victim := -1
		for index in _records.size():
			if int(_records[index]["retention"]) == BeliefRetention.DURABLE:
				continue
			if victim < 0:
				victim = index
				continue
			if _is_older(_records[index], _records[victim]):
				victim = index
		if victim < 0:
			return
		_records.remove_at(victim)

func _is_older(a: Dictionary, b: Dictionary) -> bool:
	if int(a["tick"]) != int(b["tick"]):
		return int(a["tick"]) < int(b["tick"])
	return str(a["id"]) < str(b["id"])

func _next_id(npc_id: String) -> String:
	var next := int(_sequence_by_npc.get(npc_id, 0)) + 1
	_sequence_by_npc[npc_id] = next
	return "%s:belief:%d" % [npc_id, next]

func _refuse(reason: String) -> Variant:
	push_error("BeliefLedger refused: " + reason)
	return null
