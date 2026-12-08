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

# --- persistence ------------------------------------------------------------

const STATE_SCHEMA := 1

## Serialisable form of the whole ledger. The sequence counters travel with the
## records on purpose: a restored ledger that forgets how far each NPC had
## counted will mint an id that a stored provenance pointer already refers to,
## which is how a belief starts pointing at the wrong event.
func to_state() -> Dictionary:
	return {
		"schema": STATE_SCHEMA,
		"capacity": capacity,
		"sequence_by_npc": _sequence_by_npc.duplicate(true),
		"records": _records.duplicate(true),
	}

## All or nothing. Every record is validated and rebuilt into canonical types
## before a single one is committed, because a half-loaded ledger would report a
## partial history as if it were the whole one.
func restore_state(state: Variant) -> bool:
	if not state is Dictionary:
		return _refuse_restore("belief state must be a dictionary")
	var schema := int(state.get("schema", -1))
	if schema != STATE_SCHEMA:
		return _refuse_restore("belief state schema %d is not %d" % [schema, STATE_SCHEMA])

	var raw_records: Variant = state.get("records", [])
	if not raw_records is Array:
		return _refuse_restore("belief state records must be an array")
	var raw_sequence: Variant = state.get("sequence_by_npc", {})
	if not raw_sequence is Dictionary:
		return _refuse_restore("belief state sequence map must be a dictionary")

	var restored_capacity := int(state.get("capacity", capacity))
	if restored_capacity < 1:
		return _refuse_restore("belief state capacity must be at least 1")
	if raw_records.size() > restored_capacity:
		return _refuse_restore("belief state holds %d records but its capacity is %d" % [raw_records.size(), restored_capacity])

	var candidate: Array = []
	var seen_ids := {}
	for raw in raw_records:
		var normalised: Variant = _normalise_record(raw)
		if normalised is String:
			return _refuse_restore(str(normalised))
		var record: Dictionary = normalised
		if seen_ids.has(record["id"]):
			return _refuse_restore("belief state repeats the id %s" % record["id"])
		seen_ids[record["id"]] = true
		candidate.append(record)

	var sequence: Dictionary = {}
	for raw_npc in raw_sequence.keys():
		var npc_key := str(raw_npc)
		sequence[npc_key] = int(raw_sequence[raw_npc])
		if int(sequence[npc_key]) < 0:
			return _refuse_restore("sequence for %s is negative" % npc_key)

	# A rewound counter re-issues an id that a stored provenance pointer already
	# refers to. Refuse the load rather than let two events share one id.
	for record in candidate:
		var minted := _sequence_in_id(str(record["id"]), str(record["npc_id"]))
		if minted < 0:
			continue
		if int(sequence.get(str(record["npc_id"]), 0)) < minted:
			return _refuse_restore("sequence for %s is behind the ids it already minted" % record["npc_id"])

	_records = candidate
	_sequence_by_npc = sequence
	capacity = restored_capacity
	return true

## Highest tick any stored record was written at. A restored clock sitting behind
## this would compute negative elapsed time and hand the block a belief that
## never decays, so the caller must never restore a clock below it.
func latest_tick() -> int:
	var latest := 0
	for record in _records:
		latest = maxi(latest, int(record["tick"]))
	return latest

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

## Tick of the newest live direct observation behind a claim, or -1 when the
## resident holds none. "Do I have evidence" and "when did I get it" are different
## questions: a caller deciding whether decency came after a harm needs the order,
## not just the presence. Hearsay is never reported here; it has no witness.
func witness_tick(npc_id: String, claim: String, tick: int) -> int:
	var newest := -1
	for record in _records:
		if record["npc_id"] != npc_id or record["claim"] != claim:
			continue
		if int(record["source"]) != BeliefSource.DIRECT_OBSERVATION:
			continue
		if decayed(record, tick) < FORGET_CONFIDENCE_FLOOR:
			continue
		newest = maxi(newest, int(record["tick"]))
	return newest

## Aggregated, decayed view of one claim. An unknown claim comes back with
## source UNKNOWN and no provenance, never with a placeholder source.
##
## Two pieces of evidence are reported separately on purpose. `confidence` and
## `provenance_event_id` describe the strongest record held, which may be a
## rumour. `witness_confidence` and `witness_event_id` describe the strongest
## live direct observation, and they are the only pair a testimony may rest on:
## a fresh rumour must never lend its confidence to a half-remembered sighting,
## because then an NPC testifies as an eyewitness to an event a teller handed
## them. The two events are allowed to differ; they are different evidence.
func belief_for(npc_id: String, claim: String, tick: int) -> Dictionary:
	var best := 0.0
	var best_source := BeliefSource.UNKNOWN
	var witnessed := false
	var event_id := ""
	var npc_source := ""
	var witness_conf := 0.0
	var witness_event := ""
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
			if live > witness_conf:
				witness_conf = live
				witness_event = record["event_id"]

	if supporting == 0:
		return {
			"claim": claim, "confidence": 0.0, "best_source": BeliefSource.UNKNOWN,
			"is_witnessed_fact": false, "provenance_event_id": "", "provenance_npc_id": "",
			"witness_confidence": 0.0, "witness_event_id": "", "supporting_records": 0,
		}

	return {
		"claim": claim, "confidence": best, "best_source": best_source,
		"is_witnessed_fact": witnessed, "provenance_event_id": event_id,
		"provenance_npc_id": npc_source,
		"witness_confidence": witness_conf, "witness_event_id": witness_event,
		"supporting_records": supporting,
	}

## An NPC may act on a belief; only a witnessed fact may be testified to as one.
## The floor applies to the eyewitness evidence itself, never to hearsay that
## happens to sit above it, and a belief that carries no witness evidence at all
## is refused rather than read as zero-confidence hearsay that might pass.
func may_testify_as_witness(belief: Dictionary) -> bool:
	return float(belief.get("witness_confidence", 0.0)) >= TESTIMONY_CONFIDENCE_FLOOR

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

func _refuse_restore(reason: String) -> bool:
	push_error("BeliefLedger refused restore: " + reason)
	return false

## JSON gives back numbers as floats, so a record read off disk is rebuilt with
## explicit types and then put through the same validator a live write goes
## through. Returns the clean record, or a String describing the problem.
func _normalise_record(raw: Variant) -> Variant:
	if not raw is Dictionary:
		return "belief record must be a dictionary"
	for key in ["id", "npc_id", "claim", "event_id", "source_npc_id", "location_id", "summary", "confidence", "tick", "source", "retention"]:
		if not raw.has(key):
			return "belief record is missing %s" % key

	var source := int(raw["source"])
	if source < BeliefSource.DIRECT_OBSERVATION or source > BeliefSource.UNKNOWN:
		return "belief record has source %d outside the enum" % source
	if source == BeliefSource.UNKNOWN:
		return "a record with no known source is not a belief; refusing to load it as one"
	var retention := int(raw["retention"])
	if retention < BeliefRetention.TRANSIENT or retention > BeliefRetention.DURABLE:
		return "belief record has retention %d outside the enum" % retention

	var record := {
		"id": str(raw["id"]),
		"npc_id": str(raw["npc_id"]),
		"claim": str(raw["claim"]),
		"event_id": str(raw["event_id"]),
		"source": source,
		"source_npc_id": str(raw["source_npc_id"]),
		"confidence": float(raw["confidence"]),
		"tick": int(raw["tick"]),
		"location_id": str(raw["location_id"]),
		"retention": retention,
		"summary": str(raw["summary"]),
	}
	var problem := _validate(record)
	if problem != "":
		return problem
	return record

## Parses the counter out of "<npc>:belief:<n>". Anything else is not one of our
## ids, and -1 says so instead of guessing.
func _sequence_in_id(record_id: String, npc_id: String) -> int:
	var prefix := npc_id + ":belief:"
	if not record_id.begins_with(prefix):
		return -1
	var tail := record_id.substr(prefix.length())
	if tail.is_empty() or not tail.is_valid_int():
		return -1
	return int(tail)
