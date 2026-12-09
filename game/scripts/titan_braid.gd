class_name TitanBraid
extends RefCounted
## TITAN 66-strand braid (v1.4.0).
##
## Design: ~/workspace/goals/welcome-to-the-trenches-vr/files/
## titan-66-strand-braid-design-2026-12-09.md
##
## The heart of the game is 6 systems (SPINE the gate, LEDGER the
## record/memory, MIND the NPC cognition, CINEMA the director, WORLD
## the city streamer, PLAYER you/money/missions). The same 11
## strand-kinds run through each system (PROPOSE, ADMIT, COMMIT, HOT,
## WARM, COLD, WITNESS, HEARSAY, CUT, QUARANTINE, OMEGA). 6 x 11 = 66
## named strands. A crossing is a real event where two strands meet;
## every crossing is written to the ledger; the braid word (the order
## of crossings) IS the run of the game.
##
## HONEST LIMIT: the braid in the game is a structure built by
## construction — 66 named strands, defined crossings, ledgered
## events. The braid relation of BCT as a whole is still NOT proven
## (V7 proven as stated only). This module makes no claim about braid
## mathematics.
##
## RefCounted, no _process, no per-frame cost: crossings happen on
## decision events only. The TITAN Watcher travels the braid — it
## reads crossings as they are ledgered and writes ABCxXYZ
## assessments back as new crossings on the MIND strands (see
## game_state.gd braid_cross()).

const SYSTEMS: Array = ["SPINE", "LEDGER", "MIND", "CINEMA", "WORLD", "PLAYER"]
const KINDS: Array = ["PROPOSE", "ADMIT", "COMMIT", "HOT", "WARM", "COLD", "WITNESS", "HEARSAY", "CUT", "QUARANTINE", "OMEGA"]

## What each strand carries (one line, from the design file).
const DESCRIBE: Dictionary = {
	"SPINE-PROPOSE": "A transition offered to the gate",
	"SPINE-ADMIT": "Validation: shape, nonce, proposer registered",
	"SPINE-COMMIT": "Durable commit + signed receipt",
	"SPINE-HOT": "The current transition being decided",
	"SPINE-WARM": "Last-seen nonces per lane (durable, restored on startup)",
	"SPINE-COLD": "The gate's own entry chain (entry_hash = sha256(prev || canonical(core)))",
	"SPINE-WITNESS": "Receipts verified by a second party (no self-certification)",
	"SPINE-HEARSAY": "Unverified claims offered to the gate — refused, never committed",
	"SPINE-CUT": "Nothing — cuts never touch the gate (visual only)",
	"SPINE-QUARANTINE": "Discards ledgered as evidence; bad states held apart",
	"SPINE-OMEGA": "What the gate cannot see (metadata-only sub-tick edits, local restore blindness — known limits)",
	"LEDGER-PROPOSE": "An event offered to the evidence ledger",
	"LEDGER-ADMIT": "Evidence refs must resolve against the ledger (H-08)",
	"LEDGER-COMMIT": "Hash-chained event recorded, head moves",
	"LEDGER-HOT": "The newest events, the live head",
	"LEDGER-WARM": "Recent history the game still consults",
	"LEDGER-COLD": "The full hash chain back to GENESIS, verifiable",
	"LEDGER-WITNESS": "Witnessed facts with valid receipts",
	"LEDGER-HEARSAY": "Rumors recorded with no receipt, never trusted",
	"LEDGER-CUT": "Sequence runs and cuts recorded as evidence",
	"LEDGER-QUARANTINE": "Quarantine events (STATE_QUARANTINED)",
	"LEDGER-OMEGA": "Gaps in the record: what was never ledgered",
	"MIND-PROPOSE": "An NPC action proposed (move / interact / transact / spawn / despawn)",
	"MIND-ADMIT": "NPC intent allowed, payload a dict, nonce fresh",
	"MIND-COMMIT": "Action committed; Hot memory updated from the receipt only",
	"MIND-HOT": "What the NPC is doing now (current action / zone)",
	"MIND-WARM": "Relationships (-100..100 trust), schedules, shop status",
	"MIND-COLD": "Receipt-spine reference for every committed action",
	"MIND-WITNESS": "What the NPC saw, trusted only with a VALIDATED receipt",
	"MIND-HEARSAY": "What the NPC heard — carried, never acted on",
	"MIND-CUT": "The NPC as a camera subject (who the shot follows)",
	"MIND-QUARANTINE": "A compromised NPC held apart (fail-closed)",
	"MIND-OMEGA": "What the NPC does not know (its Ω)",
	"CINEMA-PROPOSE": "A sequence proposed (ordered shots, from content data)",
	"CINEMA-ADMIT": "Sequence shape validated; malformed content refused",
	"CINEMA-COMMIT": "Sequence run recorded (shots played, trigger receipts)",
	"CINEMA-HOT": "The shot playing right now",
	"CINEMA-WARM": "The shots queued next in this sequence",
	"CINEMA-COLD": "Past runs (completed / stopped_trigger_discarded)",
	"CINEMA-WITNESS": "What the camera witnessed (the shot's subject, on record)",
	"CINEMA-HEARSAY": "A shot staged from rumor — never trusted as fact",
	"CINEMA-CUT": "The cut itself: first / third / cinematic, one shared system",
	"CINEMA-QUARANTINE": "A sequence stopped fail-closed (trigger discarded)",
	"CINEMA-OMEGA": "The shot the director does not have (missing coverage)",
	"WORLD-PROPOSE": "A district/block offered to load",
	"WORLD-ADMIT": "Budget check: fits the district budget or waits visibly",
	"WORLD-COMMIT": "Block loaded Hot, tier-promoted through MemoryBraid",
	"WORLD-HOT": "The focus district/block, loaded and live",
	"WORLD-WARM": "Neighbour districts/blocks, loaded nearby",
	"WORLD-COLD": "Far districts, stand-in markers only (void horizon)",
	"WORLD-WITNESS": "What is actually rendered and observed in the loaded world",
	"WORLD-HEARSAY": "A district described by rumor, not loaded — never rendered as real",
	"WORLD-CUT": "Camera cut to a loaded block (only Hot/Warm can be framed)",
	"WORLD-QUARANTINE": "A quarantined block: deferred, never Hot",
	"WORLD-OMEGA": "The unloaded world: what is not there yet",
	"PLAYER-PROPOSE": "Your action offered (move, buy, work, rob, mission step)",
	"PLAYER-ADMIT": "Your action validated (money, permissions, nonce)",
	"PLAYER-COMMIT": "Your action committed with a receipt (money moved, mission advanced)",
	"PLAYER-HOT": "What you are doing right now",
	"PLAYER-WARM": "Your relationships, jobs, schedules, nearby NPCs",
	"PLAYER-COLD": "Your full history: receipts for everything you did",
	"PLAYER-WITNESS": "What you directly saw happen",
	"PLAYER-HEARSAY": "What you heard about (rumors, NPC talk) — untrusted until witnessed",
	"PLAYER-CUT": "The camera on you (first / third person, one shared system)",
	"PLAYER-QUARANTINE": "You held apart (jail, fail-closed states)",
	"PLAYER-OMEGA": "What you do not know (the game's unknowns about you and for you)",
}

## The legal crossings from the design file, normalized as
## "A|B" with A < B alphabetically (crossings are unordered).
## v1.5.0 #6: this is the STATIC base table. The live table is
## static + added_crossings, and it grows ONLY through a gated,
## ledgered crossing-addition event (Game.braid_table_add, permit
## CROSSING_ADD on the core_play brick). Nothing else may add to it:
## add_crossing() is the only writer, and it refuses QUARANTINE
## pairs (fail-closed, never table-legal), MIND-OMEGA pairs (legal
## by the omega rule already), unknown strands, and duplicates.
const LEGAL_CROSSINGS: Array = [
	"MIND-PROPOSE|SPINE-ADMIT",
	"LEDGER-COLD|SPINE-COMMIT",
	"LEDGER-WITNESS|MIND-WITNESS",
	"MIND-HEARSAY|MIND-WITNESS",
	"PLAYER-PROPOSE|SPINE-ADMIT",
	"PLAYER-COLD|SPINE-COMMIT",
	"CINEMA-CUT|WORLD-HOT",
	"LEDGER-HOT|WORLD-HOT",
	"CINEMA-PROPOSE|SPINE-ADMIT",
	"LEDGER-COMMIT|WORLD-PROPOSE",
]

## Gated additions to the table (pair keys, "A|B" normalized).
## Session state on this instance: reset by reset_added(), restored
## from the save by set_added(). Never written directly.
var added_crossings: Array = []

## The live table: static base + gated additions, deduplicated.
func legal_crossings() -> Array:
	var out: Array = []
	out.append_array(LEGAL_CROSSINGS)
	for k in added_crossings:
		if not out.has(k):
			out.append(k)
	return out

func is_legal(a: String, b: String) -> bool:
	return _pair_key(a, b) in legal_crossings()

## The only writer for the table. Validates, then records the pair.
## Returns {"ok": true, "key": pair_key} or {"ok": false, "reason": ...}.
## This function does NOT check the gate receipt — that is
## Game._braid_table_add_receipt's job. Callers that bypass the gate
## are bypassing the rule; the public path is Game.braid_table_add.
func add_crossing(a: String, b: String) -> Dictionary:
	if not DESCRIBE.has(a) or not DESCRIBE.has(b):
		return {"ok": false, "reason": "Unknown strand in crossing: %s x %s" % [a, b]}
	if strand_kind(a) == "QUARANTINE" or strand_kind(b) == "QUARANTINE":
		return {"ok": false, "reason": "QUARANTINE pairs are fail-closed and never table-legal"}
	if a == "MIND-OMEGA" or b == "MIND-OMEGA":
		return {"ok": false, "reason": "MIND-OMEGA pairs are legal by the omega rule already — nothing to add"}
	var key := _pair_key(a, b)
	if key in legal_crossings():
		return {"ok": false, "reason": "Crossing already legal: %s x %s" % [a, b]}
	added_crossings.append(key)
	return {"ok": true, "key": key}

## Replace the added table from saved [{a, b}] pairs (load path).
## Invalid pairs are skipped, never trusted.
func set_added(pairs: Array) -> void:
	added_crossings.clear()
	for p in pairs:
		var d := p as Dictionary
		if d.is_empty():
			continue
		var a := String(d.get("a", ""))
		var b := String(d.get("b", ""))
		if a == "" or b == "":
			continue
		add_crossing(a, b)

## Added pairs as [{a, b}] for the save file.
func added_pairs() -> Array:
	var out: Array = []
	for k in added_crossings:
		var parts := String(k).split("|")
		if parts.size() == 2:
			out.append({"a": parts[0], "b": parts[1]})
	return out

func reset_added() -> void:
	added_crossings.clear()

## All 66 strand names, system-major order.
static func strand_names() -> Array:
	var out: Array = []
	for system in SYSTEMS:
		for kind in KINDS:
			out.append(String(system) + "-" + String(kind))
	return out

## One-line description of what the strand carries ("" if unknown).
static func describe(strand: String) -> String:
	return String(DESCRIBE.get(strand, ""))

static func strand_system(strand: String) -> String:
	var parts := strand.split("-")
	return String(parts[0]) if parts.size() > 0 else ""

static func strand_kind(strand: String) -> String:
	var parts := strand.split("-")
	return String(parts[1]) if parts.size() > 1 else ""

static func _pair_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

## Classify a crossing attempt. Returns:
##   {"ok": true, "rule": "legal"} — a listed legal crossing.
##   {"ok": true, "rule": "omega_gap"} — MIND-OMEGA x any strand:
##       a gap is flagged; the watcher records what is unknown.
##   {"ok": false, "rule": "quarantine", "quarantined": true} — any
##       strand x QUARANTINE: fail-closed, the crossing does NOT
##       happen; the strand is held and the hold is ledgered.
##   {"ok": false, "rule": "unknown_strand"} / {"ok": false,
##       "rule": "illegal"} — refused, nothing happens.
func classify(a: String, b: String) -> Dictionary:
	if not DESCRIBE.has(a) or not DESCRIBE.has(b):
		return {"ok": false, "rule": "unknown_strand", "reason": "Unknown strand in crossing: %s x %s" % [a, b]}
	if strand_kind(a) == "QUARANTINE" or strand_kind(b) == "QUARANTINE":
		return {"ok": false, "rule": "quarantine", "quarantined": true, "reason": "QUARANTINE crossing is fail-closed: %s x %s does not happen; the strand is held." % [a, b]}
	if a == "MIND-OMEGA" or b == "MIND-OMEGA":
		return {"ok": true, "rule": "omega_gap", "reason": "MIND-OMEGA flags a gap on %s" % (b if a == "MIND-OMEGA" else a)}
	if _pair_key(a, b) in legal_crossings():
		return {"ok": true, "rule": "legal", "reason": ""}
	return {"ok": false, "rule": "illegal", "reason": "No legal crossing: %s x %s" % [a, b]}

## Attempt a crossing. On success returns {"ok": true, "rule": ...,
## "crossing": {"a":..., "b":..., "rule":..., "data":..., "at":...}}.
## On refusal returns {"ok": false, "rule": ..., "reason": ...}
## (and "quarantined": true for a QUARANTINE hold). Deterministic:
## same inputs, same result. No ledger writes here — the caller
## (Game.braid_cross) writes the ledger entry.
func cross(a: String, b: String, data: Dictionary = {}) -> Dictionary:
	var res: Dictionary = classify(a, b)
	if not bool(res.get("ok", false)):
		return res
	var crossing := {
		"a": a,
		"b": b,
		"rule": String(res.get("rule", "")),
		"data": data,
		"at": int(Time.get_unix_time_from_system()),
	}
	res["crossing"] = crossing
	return res
