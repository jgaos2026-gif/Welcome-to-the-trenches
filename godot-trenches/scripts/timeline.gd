class_name TrenchTimeline
extends RefCounted
# v1.3: GDScript port of John's time_travel.py prototype (hash-chained timeline with
# loop consistency checks, quarantine and branches). A game mechanic, not physics.
# Used by the Braid Ledger for: per-strand integrity, flashback/"what really happened"
# checks that cannot contradict established facts, and the Mobius flip (a fork seen
# from the other protagonist's side). Rejected attempts are returned (the caller turns
# them into Street Word rumours instead of facts).
#
# Hash shape matches the Python: canonical JSON (sorted keys, ", " and ": " separators,
# unicode kept) + SHA-256 over {prev_hash, t, actor, facts, note, jump_target}.

const GENESIS: = "GENESIS"

var entries: Array = []
var branches: Dictionary = {}
var quarantine: Array = []

static func canonical_json(v: Variant) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "true" if v else "false"
		TYPE_INT:
			return str(v)
		TYPE_FLOAT:
			var f: float = v
			if f == floorf(f) and absf(f) < 1e15:
				return "%d.0" % int(f)
			return str(f)
		TYPE_STRING, TYPE_STRING_NAME:
			return JSON.stringify(String(v))
		TYPE_ARRAY:
			var parts: PackedStringArray = []
			for x in v:
				parts.append(canonical_json(x))
			return "[" + ", ".join(parts) + "]"
		TYPE_DICTIONARY:
			var keys: Array = (v as Dictionary).keys()
			var skeys: Array = []
			for k in keys:
				skeys.append(String(k))
			skeys.sort()
			var parts2: PackedStringArray = []
			for k in skeys:
				var val: Variant = (v as Dictionary).get(k, (v as Dictionary).get(StringName(k)))
				parts2.append(JSON.stringify(k) + ": " + canonical_json(val))
			return "{" + ", ".join(parts2) + "}"
	return JSON.stringify(str(v))

static func content_hash(prev_hash: String, t: int, actor: String, facts: Dictionary, note: String, jump_target: Variant) -> String:
	var content: = {"prev_hash": prev_hash, "t": t, "actor": actor, "facts": facts, "note": note, "jump_target": jump_target}
	return canonical_json(content).sha256_text()

func head_id() -> String:
	return GENESIS if entries.is_empty() else String(entries[entries.size() - 1]["id"])

static func make_entry(prev_hash: String, t: int, actor: String, facts: Dictionary, note: String, jump_target: Variant = null) -> Dictionary:
	return {"id": content_hash(prev_hash, t, actor, facts, note, jump_target), "prev_hash": prev_hash, "t": t,
		"actor": actor, "facts": facts.duplicate(true), "note": note, "jump_target": jump_target}

func append(actor: String, facts: Dictionary, note: String = "") -> Dictionary:
	var e: = make_entry(head_id(), entries.size(), actor, facts, note)
	entries.append(e)
	return e

func _find_index(entry_id: String, chain: Array) -> int:
	for i in range(chain.size()):
		if String(chain[i]["id"]) == entry_id:
			return i
	return -1

static func conflicts(loop_entries: Array, new_facts: Dictionary) -> Array:
	var seen: = {}
	var out: Array = []
	for e in loop_entries:
		var fx: Dictionary = e["facts"]
		for k in fx:
			if seen.has(k) and seen[k] != fx[k]:
				out.append({"fact": k, "loop_value": seen[k], "attempted_value": fx[k]})
			else:
				seen[k] = fx[k]
	for k in new_facts:
		if seen.has(k) and seen[k] != new_facts[k]:
			out.append({"fact": k, "loop_value": seen[k], "attempted_value": new_facts[k]})
		else:
			seen[k] = new_facts[k]
	return out

# Close a loop back to target_id. Returns {"ok": true, "entry": e} or, on a
# contradiction, {"ok": false, "record": quarantine_record} with the chain unchanged.
func jump_back(target_id: String, actor: String, facts: Dictionary, note: String = "") -> Dictionary:
	var idx: = _find_index(target_id, entries)
	if idx < 0:
		return {"ok": false, "record": {"reason": "unknown jump target"}}
	var c: = conflicts(entries.slice(idx), facts)
	if not c.is_empty():
		var rec: = {"attempt": {"target_id": target_id, "actor": actor, "facts": facts.duplicate(true), "note": note},
			"reason": "contradiction in loop", "conflicts": c}
		quarantine.append(rec)
		return {"ok": false, "record": rec}
	var e: = make_entry(head_id(), entries.size(), actor, facts, note, target_id)
	entries.append(e)
	return {"ok": true, "entry": e}

func branch(at_id: String, actor: String, facts: Dictionary, note: String = "") -> Dictionary:
	var idx: = _find_index(at_id, entries)
	if idx < 0:
		return {}
	var prefix: Array = entries.slice(0, idx + 1)
	var e: = make_entry(at_id, prefix.size(), actor, facts, note)
	var chain: Array = prefix.duplicate(true)
	chain.append(e)
	var bid: = "branch-%d-%s" % [branches.size() + 1, String(e["id"]).substr(0, 8)]
	branches[bid] = chain
	return {"id": bid, "entries": chain}

static func verify_chain(chain: Array) -> Dictionary:
	var expected_prev: = GENESIS
	for i in range(chain.size()):
		var e: Dictionary = chain[i]
		var rc: = content_hash(String(e.get("prev_hash", "")), int(e.get("t", -1)), String(e.get("actor", "")),
			e.get("facts", {}), String(e.get("note", "")), e.get("jump_target", null))
		if rc != String(e.get("id", "")):
			return {"ok": false, "reason": "entry %d: id mismatch (content changed)" % i}
		if String(e["prev_hash"]) != expected_prev:
			return {"ok": false, "reason": "entry %d: prev_hash link broken" % i}
		if int(e["t"]) != i:
			return {"ok": false, "reason": "entry %d: sequence number out of order" % i}
		expected_prev = String(e["id"])
	return {"ok": true, "reason": "ok"}

func verify_all() -> Dictionary:
	var results: = {}
	var r: = verify_chain(entries)
	results["main"] = r["reason"]
	var all_ok: bool = r["ok"]
	for bid in branches:
		var rb: = verify_chain(branches[bid])
		results[bid] = rb["reason"]
		all_ok = all_ok and bool(rb["ok"])
	return {"ok": all_ok, "results": results}

func to_dict() -> Dictionary:
	return {"entries": entries, "branches": branches, "quarantine": quarantine}

static func from_dict(d: Dictionary) -> TrenchTimeline:
	var t: = TrenchTimeline.new()
	t.entries = d.get("entries", [])
	t.branches = d.get("branches", {})
	t.quarantine = d.get("quarantine", [])
	return t
