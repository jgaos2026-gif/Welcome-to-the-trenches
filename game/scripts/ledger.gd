class_name TrenchesLedger
extends RefCounted
## Append-only hash-chained ledger for Welcome to the Trenches.
## Shape mirrors the ava_braid pattern: canonical JSON (sorted keys) + sha256.
## entry_id  = sha256(canonical_json({seq, type, data, prev_hash, timestamp}))
## entry_hash = sha256(canonical_json(entry without entry_hash))
## A broken chain is never silently trusted — verify() returns false and the
## caller must quarantine the save file and start from genesis.
##
## SB689 SPINE MAPPING (design source: SB689 Architecture Analysis;
## JGA SB688/SB689/SD90V3 White Paper — the spine's law):
## "No unverified state becomes trusted state. No module activates without
## verification. No business process operates outside the integrity braid."
## Each ledger entry IS a Stitch Brick: state + hash computed at
## instantiation, metadata (type/kind) + timestamp, so the decision sequence
## can be reconstructed from the chain. The chain is the spine (Merkle-lite:
## each brick's hash commits to the previous brick's hash). Missions, money,
## ranks and saves are all bricks on this ONE chain — there is no second
## ledger.
## The Vault is the golden image: genesis + the last verified head hash
## (Game keeps the last verified save as its vault checkpoint).
## pulse_check() is the spine's pulse check — it detects a brick whose hash
## no longer matches; the caller discards it and re-stitches from the Vault
## (the last verified checkpoint), never from the broken brick.
## VERA (JGA AVA Governance System: Verification, Enforcement & Risk
## Auditing) is the auditor role: vera_audit() verifies accuracy, reports
## risk early, and returns an audit-ready record. It never mutates the chain.
## (VERA the governance auditor is NOT vera_chatbot_5_31dk.py — that CLI
## chatbot script is explicitly not used for the game.)

const GENESIS := "GENESIS"

static func canonical_json(value: Variant) -> String:
	# JSON round-trips may represent an integral JSON number as either an
	# int or a float. Normalize integral floats before hashing so a payload
	# hashes identically before and after save -> JSON parse -> verification.
	return JSON.stringify(_canonical_value(value), "", true)

static func _canonical_value(value: Variant) -> Variant:
	if value is Dictionary:
		var normalized_dict: Dictionary = {}
		var keys: Array = value.keys()
		keys.sort()
		for key in keys:
			normalized_dict[key] = _canonical_value(value[key])
		return normalized_dict
	if value is Array:
		var normalized_array: Array = []
		for item in value:
			normalized_array.append(_canonical_value(item))
		return normalized_array
	if typeof(value) == TYPE_FLOAT:
		var number := float(value)
		# Stay within the exact integer range shared by JSON/IEEE-754
		# implementations; preserve fractional values unchanged.
		if is_finite(number) and number == floor(number) and absf(number) <= 9007199254740991.0:
			return int(number)
	return value

static func hash_text(text: String) -> String:
	return text.sha256_text()

static func new_entry(seq: int, entry_type: String, data: Dictionary, prev_hash: String, timestamp: int) -> Dictionary:
	var body := {
		"seq": seq,
		"type": entry_type,
		"data": data,
		"prev_hash": prev_hash,
		"timestamp": timestamp,
	}
	var entry_id := hash_text(canonical_json(body))
	var entry := body.duplicate()
	entry["entry_id"] = entry_id
	var entry_hash := hash_text(canonical_json(entry))
	entry["entry_hash"] = entry_hash
	return entry

static func _check_entry(e: Dictionary, i: int, expected_prev: String) -> String:
	# Returns "" when the brick at index i is intact, else the reason.
	if not e.has("seq") or not e.has("type") or not e.has("data") or not e.has("prev_hash") or not e.has("timestamp") or not e.has("entry_id") or not e.has("entry_hash"):
		return "missing brick fields"
	if int(e["seq"]) != i:
		return "seq out of order"
	if String(e["prev_hash"]) != expected_prev:
		return "prev_hash mismatch"
	var body := {
		"seq": e["seq"],
		"type": e["type"],
		"data": e["data"],
		"prev_hash": e["prev_hash"],
		"timestamp": e["timestamp"],
	}
	if hash_text(canonical_json(body)) != String(e["entry_id"]):
		return "entry_id hash mismatch"
	var with_id := body.duplicate()
	with_id["entry_id"] = e["entry_id"]
	if hash_text(canonical_json(with_id)) != String(e["entry_hash"]):
		return "entry_hash mismatch"
	return ""

static func verify_chain(entries: Array) -> bool:
	var expected_prev := GENESIS
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		if _check_entry(e, i, expected_prev) != "":
			return false
		expected_prev = String(e["entry_hash"])
	return true

static func pulse_check(entries: Array) -> Dictionary:
	# The spine's pulse check (SB689 Healing & Vault): detects a brick whose
	# hash no longer matches. Throttled by the caller — on save/load, never
	# every frame. Returns the first bad brick so the caller can discard it
	# and re-stitch from the Vault.
	var expected_prev := GENESIS
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		var bad := _check_entry(e, i, expected_prev)
		if bad != "":
			return {"ok": false, "bad_index": i, "reason": bad, "checked": i, "head": head_hash(entries)}
		expected_prev = String(e["entry_hash"])
	return {"ok": true, "bad_index": -1, "reason": "", "checked": entries.size(), "head": head_hash(entries)}

static func vera_audit(entries: Array) -> Dictionary:
	# VERA audit (governance doc): verify accuracy, detect risk early, keep
	# an audit-ready record. Read-only — it never mutates the chain.
	var pulse := pulse_check(entries)
	return {
		"ok": bool(pulse["ok"]),
		"auditor": "VERA",
		"entries_checked": int(pulse["checked"]),
		"head_hash": String(pulse["head"]),
		"bad_index": int(pulse["bad_index"]),
		"reason": String(pulse["reason"]),
		"timestamp": int(Time.get_unix_time_from_system()),
	}

static func validate_commit(seq: int, entry_type: String, data: Dictionary) -> String:
	# Pre-append validation for the braided ledger: an impossible or
	# contradictory commit is refused BEFORE it can enter the chain.
	# Returns "" when the commit is valid, else the reason it was refused.
	if entry_type == "":
		return "empty entry type"
	if seq < 0:
		return "negative seq"
	if entry_type == "GENESIS" and seq != 0:
		return "GENESIS only at seq 0"
	if entry_type in ["MONEY_PAY", "MONEY_SPEND", "SHOP_ROBBED", "RENT_PAID", "RENT_MISSED", "MONEY_BANKED", "MONEY_WITHDRAWN"]:
		if not data.has("amount"):
			return "money entry without amount"
		var a := float(data["amount"])
		if not is_finite(a) or a < 0.0:
			return "money amount not finite/non-negative"
	if entry_type == "LOOT_FENCED":
		for k in ["gross", "cut", "clean"]:
			if not data.has(k):
				return "fence entry missing " + k
		if float(data["gross"]) < 0.0 or float(data["clean"]) < 0.0:
			return "fence amounts negative"
		# The real fence cut is 15% + 5% per wanted star, capped at 45%,
		# with a 10% floor (get-rich resolution). Anything outside that
		# range cannot come from the real fence.
		if float(data["cut"]) < 0.10 or float(data["cut"]) > 0.45:
			return "fence cut out of range"
	return ""

static func head_hash(entries: Array) -> String:
	if entries.is_empty():
		return GENESIS
	return String(entries[entries.size() - 1]["entry_hash"])
