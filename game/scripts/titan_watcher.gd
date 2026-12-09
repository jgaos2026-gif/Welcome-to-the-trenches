class_name TitanWatcher
extends RefCounted
## TITAN Watcher Agent (v1.4.0) — a deterministic rules-based agent built
## into TITAN's governance layer. It watches the game through the ledger /
## event bus: player actions, NPC decisions, ledger entries, and cutscene
## triggers, as they happen — and for what it watches it writes structured
## ABC×XYZ assessments (A/B/C, X/Y/Z, Ω) for Game to ledger.
##
## HONEST LIMIT, stated here and in the build report: this agent is a
## deterministic rules-based agent built into the engine (structured
## assessments by construction). It is NOT a live LLM inside the game —
## the A17 cannot run an LLM live in-game, and the sovereignty rule is
## 100% sovereign with no cloud dependency for the core, so there are no
## cloud model calls. A real language-model watcher would be a separate
## step (on-device small model or cloud), not this build.
##
## What the watcher does with its assessments:
## - feeds the cinema director (which camera/cutscene beat fits the
##   moment: "quiet" / "wide" / "close" / "chase")
## - feeds NPC decision weights via area intents (which NPCs gather,
##   disperse, or hold — consumed one-shot at their next retarget)
## - flags Ω gaps (things the game does not know) for the ledger
##
## What it NEVER does (BeliefLedger rules): its assessments are
## observations only, never authoritative facts by themselves; only
## direct observation becomes witnessed fact. The watcher never writes
## the ledger's verified entries itself (Game ledgers what it returns),
## never moves money, never sets charges.
##
## v1.5.0 #5 — the self-reference loop is broken two ways:
## (1) NONCE LANE: every assessment the watcher produces is stamped
## with its OWN proposer id (WATCHER_PROPOSER, "titan_watcher") and a
## monotonic nonce from its OWN lane. It never borrows an NPC's lane:
## NPC ids have separate lanes in _lanes, and the watcher never draws
## from them. Two assessments never share a nonce; a watcher nonce
## never equals an NPC lane's nonce for the same proposer (they are
## different proposers by construction).
## (2) SAME-TICK EXCLUSION: the watcher never assesses its own
## crossings from the same tick. Its write-back crossing (MIND-OMEGA x
## LEDGER-COLD) is stamped from_watcher=true with the tick it was
## written in (Game stamps it); observe_crossing() refuses such a
## crossing when the tick matches — or when no tick is given
## (fail-closed: without a tick it cannot prove the crossing is older).
## A refused crossing produces no assessment, consumes no nonce, and
## counts in same_tick_exclusions. In a LATER tick the same crossing
## is history, not self-reference, and may be assessed.
##
## Cost: event-only. The watcher has no _process, no _physics_process,
## no timers. It runs only when Game calls observe() on a decision
## event. assessments/intents are small dicts.

## The watcher's own proposer id — its nonce lane. Never an NPC id.
const WATCHER_PROPOSER := "titan_watcher"

var assessments: Array = []
var flagged_gaps: Dictionary = {}
var npc_intents: Dictionary = {}
var consumed_intents: Dictionary = {}
var director_beat := "quiet"
var observations := 0
var same_tick_exclusions := 0
var _area_intent: Dictionary = {}
## Nonce lanes, proposer id -> last nonce issued on that lane.
## The watcher draws ONLY from WATCHER_PROPOSER's lane; NPC lanes
## exist so the separation is checkable (lane_nonce("rosa") stays 0
## no matter how many assessments the watcher writes).
var _lanes: Dictionary = {}

func reset() -> void:
	assessments.clear()
	flagged_gaps.clear()
	npc_intents.clear()
	consumed_intents.clear()
	_area_intent = {}
	director_beat = "quiet"
	observations = 0
	same_tick_exclusions = 0
	_lanes.clear()

## Next nonce on a proposer's lane (monotonic, starts at 1).
func next_nonce(proposer_id: String) -> int:
	var n := int(_lanes.get(proposer_id, 0)) + 1
	_lanes[proposer_id] = n
	return n

## Last nonce issued on a proposer's lane (0 = none yet).
func lane_nonce(proposer_id: String) -> int:
	return int(_lanes.get(proposer_id, 0))

## Observe one decision event. data keys: actor, other, relationship,
## observation ("witnessed"|"hearsay"|"inferred"), trust, context, facts,
## unknowns, position (Vector3), gang (String), minutes (int).
## Returns the assessment trace (with "event", "director_beat", and
## "new_omega_gaps" added). Game ledgers the trace; the watcher itself
## writes nothing to the ledger.
func observe(event_type: String, data: Dictionary) -> Dictionary:
	observations += 1
	var trace: Dictionary = AbcXyz.assess(data)
	trace["event"] = event_type
	# v1.5.0 #5: the assessment runs on the watcher's OWN nonce lane.
	# The observed actor is recorded in the trace (A/B) but the
	# proposer is always the watcher — it never borrows an NPC lane.
	trace["proposer"] = WATCHER_PROPOSER
	trace["nonce"] = next_nonce(WATCHER_PROPOSER)
	var decision := String(trace.get("decision", "watch"))

	# Cinema director: which beat fits this moment.
	if decision in ["hostile", "chase"]:
		director_beat = "chase"
	elif decision in ["remember", "act_as_if"]:
		director_beat = "close"
	elif decision in ["wary", "watch"]:
		director_beat = "wide"
	else:
		director_beat = "quiet"
	trace["director_beat"] = director_beat

	# Ω gaps: flag each gap once per session; report the new ones so
	# Game can ledger OMEGA_GAP entries for them.
	var new_gaps: Array = []
	for gap in (trace.get("omega", []) as Array):
		var g := String(gap)
		if not flagged_gaps.has(g):
			flagged_gaps[g] = true
			new_gaps.append(g)
	trace["new_omega_gaps"] = new_gaps

	# NPC movement intent (area-level, resolved per NPC on demand):
	# a witnessed crime or a gang going hostile gathers that gang and
	# disperses everyone else; a plain crime disperses the crowd.
	var pos: Vector3 = data.get("position", Vector3.ZERO)
	var gang := String(data.get("gang", ""))
	var minutes := int(data.get("minutes", 0))
	if event_type in ["witness", "gang_hostile"] and gang != "":
		_area_intent = {"mode": "gather", "position": pos, "gang": gang, "until": minutes + 30}
	elif event_type == "crime":
		_area_intent = {"mode": "disperse", "position": pos, "gang": "", "until": minutes + 30}

	assessments.append(trace)
	return trace

## Travel the braid: read one ledgered crossing and write a structured
## ABC×XYZ assessment of it. The crossing's two strands are the A and B
## of the assessment; the crossing itself is the C (the relationship).
## The assessment is an observation only (provenance "inferred", and
## Game ledgers it with provenance "observation") — never a witnessed
## fact. The watcher never assesses its own assessment crossings:
## Game calls this only for real crossings (the assessment crossing
## itself is ledgered with assess=false), so the walk always ends.
## v1.5.0 #5: that rule is now enforced HERE, not only by the call
## site. A crossing stamped from_watcher=true is refused when the
## tick matches the tick it was written in — or when no tick is given
## (fail-closed). The refusal returns {} and counts in
## same_tick_exclusions; it consumes no nonce and no observation.
func observe_crossing(crossing: Dictionary, tick: int = -1) -> Dictionary:
	var cdata: Dictionary = crossing.get("data", {})
	if bool(cdata.get("from_watcher", false)):
		var written_tick := int(cdata.get("tick", -1))
		if tick == -1 or written_tick == -1 or written_tick == tick:
			same_tick_exclusions += 1
			return {}
	var a := String(crossing.get("a", ""))
	var b := String(crossing.get("b", ""))
	var rule := String(crossing.get("rule", ""))
	var data := {
		"actor": a,
		"other": b,
		"relationship": {"friend": 0, "enemy": 0},
		"observation": "inferred",
		"trust": 0.8,
		"context": "braid crossing %s x %s (%s)" % [a, b, rule],
		"facts": [rule, a, b],
		"unknowns": _crossing_unknowns(a, b),
	}
	var trace := observe("braid_crossing", data)
	# The beat follows the crossing: a cut frames its subject close,
	# a witness is close, a quarantine holds quiet, everything else
	# is a wide establishing read of the braid.
	var kind_a := TitanBraid.strand_kind(a)
	var kind_b := TitanBraid.strand_kind(b)
	if kind_a == "CUT" or kind_b == "CUT":
		director_beat = "close"
	elif kind_a == "QUARANTINE" or kind_b == "QUARANTINE":
		director_beat = "quiet"
	elif kind_a == "WITNESS" or kind_b == "WITNESS":
		director_beat = "close"
	else:
		director_beat = "wide"
	trace["director_beat"] = director_beat
	return trace

## What the watcher does NOT know about a crossing (its Ω). Deterministic.
func _crossing_unknowns(a: String, b: String) -> Array:
	var out: Array = []
	var kinds := [TitanBraid.strand_kind(a), TitanBraid.strand_kind(b)]
	if "HEARSAY" in kinds:
		out.append("whether the rumor is true")
	if "OMEGA" in kinds:
		out.append("what is missing from this crossing")
	if "CUT" in kinds:
		out.append("the shot the director does not have")
	if out.is_empty():
		out.append("the next crossing")
	return out

## The cinema director's current beat suggestion.
func beat() -> String:
	return director_beat

## Resolve the live area intent for one NPC, one-shot: the first
## retarget after the event consumes it for that NPC. Gang members of
## the event's gang gather toward the event; everyone else disperses
## away from it. Returns {} when there is no fresh intent for this NPC.
func area_intent_for(npc_id: String, npc_gang: String, npc_pos: Vector3, minutes: int) -> Dictionary:
	if _area_intent.is_empty():
		return {}
	if minutes > int(_area_intent.get("until", 0)):
		return {}
	if consumed_intents.has(npc_id):
		return {}
	consumed_intents[npc_id] = true
	var mode := String(_area_intent.get("mode", "disperse"))
	var event_pos: Vector3 = _area_intent.get("position", Vector3.ZERO)
	var event_gang := String(_area_intent.get("gang", ""))
	if mode == "gather" and npc_gang != "" and npc_gang == event_gang:
		return {"mode": "gather", "target": event_pos}
	# Disperse: walk away from the event, 20 m, clamped to the street.
	var away: Vector3 = npc_pos - event_pos
	away.y = 0.0
	if away.length() < 0.5:
		away = Vector3(1, 0, 0)
	away = away.normalized() * 20.0
	var target := npc_pos + away
	target.z = clampf(target.z, -6.5, 6.5)
	return {"mode": "disperse", "target": target}
