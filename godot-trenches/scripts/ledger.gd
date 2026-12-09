class_name TrenchesLedger
extends RefCounted




























const GENESIS: = "GENESIS"

static func canonical_json(value: Variant) -> String:

	return JSON.stringify(value, "", true)

static func hash_text(text: String) -> String:
	return text.sha256_text()

static func new_entry(seq: int, entry_type: String, data: Dictionary, prev_hash: String, timestamp: int) -> Dictionary:
	var body: = {
		"seq": seq, 
		"type": entry_type, 
		"data": data, 
		"prev_hash": prev_hash, 
		"timestamp": timestamp, 
	}
	var entry_id: = hash_text(canonical_json(body))
	var entry: = body.duplicate()
	entry["entry_id"] = entry_id
	var entry_hash: = hash_text(canonical_json(entry))
	entry["entry_hash"] = entry_hash
	return entry

static func _check_entry(e: Dictionary, i: int, expected_prev: String) -> String:

	if not e.has("seq") or not e.has("type") or not e.has("data") or not e.has("prev_hash") or not e.has("timestamp") or not e.has("entry_id") or not e.has("entry_hash"):
		return "missing brick fields"
	if int(e["seq"]) != i:
		return "seq out of order"
	if String(e["prev_hash"]) != expected_prev:
		return "prev_hash mismatch"
	var body: = {
		"seq": e["seq"], 
		"type": e["type"], 
		"data": e["data"], 
		"prev_hash": e["prev_hash"], 
		"timestamp": e["timestamp"], 
	}
	if hash_text(canonical_json(body)) != String(e["entry_id"]):
		return "entry_id hash mismatch"
	var with_id: = body.duplicate()
	with_id["entry_id"] = e["entry_id"]
	if hash_text(canonical_json(with_id)) != String(e["entry_hash"]):
		return "entry_hash mismatch"
	return ""

static func verify_chain(entries: Array) -> bool:
	var expected_prev: = GENESIS
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		if _check_entry(e, i, expected_prev) != "":
			return false
		expected_prev = String(e["entry_hash"])
	return true

static func pulse_check(entries: Array) -> Dictionary:




	var expected_prev: = GENESIS
	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		var bad: = _check_entry(e, i, expected_prev)
		if bad != "":
			return {"ok": false, "bad_index": i, "reason": bad, "checked": i, "head": head_hash(entries)}
		expected_prev = String(e["entry_hash"])
	return {"ok": true, "bad_index": -1, "reason": "", "checked": entries.size(), "head": head_hash(entries)}

static func vera_audit(entries: Array) -> Dictionary:


	var pulse: = pulse_check(entries)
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



	if entry_type == "":
		return "empty entry type"
	if seq < 0:
		return "negative seq"
	if entry_type == "GENESIS" and seq != 0:
		return "GENESIS only at seq 0"
	if entry_type in ["MONEY_PAY", "MONEY_SPEND", "SHOP_ROBBED", "RENT_PAID", "RENT_MISSED", "MONEY_BANKED", "MONEY_WITHDRAWN"]:
		if not data.has("amount"):
			return "money entry without amount"
		var a: = float(data["amount"])
		if not is_finite(a) or a < 0.0:
			return "money amount not finite/non-negative"
	if entry_type == "LOOT_FENCED":
		for k in ["gross", "cut", "clean"]:
			if not data.has(k):
				return "fence entry missing " + k
		if float(data["gross"]) < 0.0 or float(data["clean"]) < 0.0:
			return "fence amounts negative"



		if float(data["cut"]) < 0.1 or float(data["cut"]) > 0.45:
			return "fence cut out of range"
	return ""

static func head_hash(entries: Array) -> String:
	if entries.is_empty():
		return GENESIS
	return String(entries[entries.size() - 1]["entry_hash"])
