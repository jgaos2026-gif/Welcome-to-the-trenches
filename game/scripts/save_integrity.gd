extends RefCounted
class_name TrenchesSaveIntegrity

const SAVE_PATH := "user://trenches_chicago_save.json"
var ledger: Array[Dictionary] = []
var last_hash := "GENESIS"

func record(event_type: String, payload: Dictionary) -> Dictionary:
	var canonical := JSON.stringify(payload, "", true, true)
	var material := last_hash + "|" + event_type + "|" + canonical
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(material.to_utf8_buffer())
	var digest := ctx.finish().hex_encode()
	var entry := {
		"sequence": ledger.size() + 1,
		"type": event_type,
		"payload": payload.duplicate(true),
		"previous_hash": last_hash,
		"hash": digest
	}
	ledger.append(entry)
	last_hash = digest
	return entry

func verify_chain() -> bool:
	var previous := "GENESIS"
	for i in range(ledger.size()):
		var entry := ledger[i]
		if entry.get("sequence") != i + 1 or entry.get("previous_hash") != previous:
			return false
		var material := previous + "|" + str(entry.get("type")) + "|" + JSON.stringify(entry.get("payload", {}), "", true, true)
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(material.to_utf8_buffer())
		var digest := ctx.finish().hex_encode()
		if digest != entry.get("hash"):
			return false
		previous = digest
	return previous == last_hash

func _hash_text(value: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(value.to_utf8_buffer())
	return ctx.finish().hex_encode()

func save_state(state: Dictionary) -> bool:
	var state_hash := _hash_text(JSON.stringify(state, "", true, true))
	record("STATE_SNAPSHOT", {"state_hash":state_hash})
	var envelope := {"schema": 1, "state": state, "state_hash": state_hash, "ledger": ledger, "head": last_hash}
	var temp := SAVE_PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(envelope, "\t"))
	file.flush()
	file.close()
	var destination := ProjectSettings.globalize_path(SAVE_PATH)
	var temporary := ProjectSettings.globalize_path(temp)
	var backup := destination + ".bak"
	if FileAccess.file_exists(backup):
		if not FileAccess.file_exists(destination):
			var recovery_err := DirAccess.rename_absolute(backup, destination)
			if recovery_err != OK:
				DirAccess.remove_absolute(temporary)
				return false
		else:
			DirAccess.remove_absolute(backup)
	if FileAccess.file_exists(destination):
		var backup_err := DirAccess.rename_absolute(destination, backup)
		if backup_err != OK:
			DirAccess.remove_absolute(temporary)
			return false
	var err := DirAccess.rename_absolute(temporary, destination)
	if err != OK:
		if FileAccess.file_exists(backup): DirAccess.rename_absolute(backup, destination)
		return false
	if FileAccess.file_exists(backup): DirAccess.remove_absolute(backup)
	return true

func load_state() -> Dictionary:
	var destination := ProjectSettings.globalize_path(SAVE_PATH)
	var backup := destination + ".bak"
	if not FileAccess.file_exists(SAVE_PATH) and FileAccess.file_exists(backup):
		DirAccess.rename_absolute(backup, destination)
	if not FileAccess.file_exists(SAVE_PATH): return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null: return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY: return {}
	if int(parsed.get("schema", 0)) != 1: return {}
	var entries = parsed.get("ledger", [])
	if typeof(entries) != TYPE_ARRAY:
		return {"integrity_error": true}
	ledger.clear()
	for item in entries:
		if typeof(item) != TYPE_DICTIONARY:
			ledger.clear()
			last_hash = "GENESIS"
			return {"integrity_error": true}
		ledger.append(item)
	last_hash = str(parsed.get("head", "GENESIS"))
	if not verify_chain():
		ledger.clear()
		last_hash = "GENESIS"
		return {"integrity_error": true}
	var raw_state = parsed.get("state", {})
	if typeof(raw_state) != TYPE_DICTIONARY:
		ledger.clear()
		last_hash = "GENESIS"
		return {"integrity_error": true}
	var restored_state: Dictionary = raw_state
	var actual_state_hash := _hash_text(JSON.stringify(restored_state, "", true, true))
	var expected_state_hash := str(parsed.get("state_hash", ""))
	var ledger_state_hash := ""
	if not ledger.is_empty() and ledger[-1].get("type") == "STATE_SNAPSHOT":
		ledger_state_hash = str(ledger[-1].get("payload", {}).get("state_hash", ""))
	if actual_state_hash != expected_state_hash or actual_state_hash != ledger_state_hash:
		ledger.clear()
		last_hash = "GENESIS"
		return {"integrity_error": true}
	return restored_state
