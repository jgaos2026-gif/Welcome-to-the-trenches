extends RefCounted
class_name TrenchesSaveIntegrity

const SAVE_PATH := "user://trenches_chicago_save.json"
var ledger: Array[Dictionary] = []
var last_hash := "GENESIS"

func _hash_text(value: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(value.to_utf8_buffer())
	return ctx.finish().hex_encode()

func record(event_type: String, payload: Dictionary) -> Dictionary:
	var payload_json := JSON.stringify(payload, "", true, true)
	var material := last_hash + "|" + event_type + "|" + payload_json
	var digest := _hash_text(material)
	var entry := {
		"sequence": ledger.size() + 1,
		"type": event_type,
		"payload_json": payload_json,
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
		var event_type := str(entry.get("type", ""))
		var payload_json := str(entry.get("payload_json", ""))
		var decoded = JSON.parse_string(payload_json)
		if typeof(decoded) != TYPE_DICTIONARY:
			return false
		var digest := _hash_text(previous + "|" + event_type + "|" + payload_json)
		if digest != entry.get("hash"):
			return false
		previous = digest
	return previous == last_hash

func save_state(state: Dictionary) -> bool:
	var state_json := JSON.stringify(state, "", true, true)
	var state_hash := _hash_text(state_json)
	record("STATE_SNAPSHOT", {"state_hash":state_hash})
	var envelope := {
		"schema": 1,
		"state_json": state_json,
		"state_hash": state_hash,
		"ledger": ledger,
		"head": last_hash
	}
	var temp := SAVE_PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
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
		if FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, destination)
		return false
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return true

func _reject_save() -> Dictionary:
	ledger.clear()
	last_hash = "GENESIS"
	return {"integrity_error": true}

func load_state() -> Dictionary:
	var destination := ProjectSettings.globalize_path(SAVE_PATH)
	var backup := destination + ".bak"
	if not FileAccess.file_exists(SAVE_PATH) and FileAccess.file_exists(backup):
		var recovery_err := DirAccess.rename_absolute(backup, destination)
		if recovery_err != OK:
			return _reject_save()
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return _reject_save()
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("schema", 0)) != 1:
		return _reject_save()
	var entries = parsed.get("ledger", [])
	if typeof(entries) != TYPE_ARRAY:
		return _reject_save()
	ledger.clear()
	for item in entries:
		if typeof(item) != TYPE_DICTIONARY:
			return _reject_save()
		ledger.append(item)
	last_hash = str(parsed.get("head", "GENESIS"))
	if not verify_chain():
		return _reject_save()
	var state_json := str(parsed.get("state_json", ""))
	var restored_state = JSON.parse_string(state_json)
	if typeof(restored_state) != TYPE_DICTIONARY:
		return _reject_save()
	var actual_state_hash := _hash_text(state_json)
	var expected_state_hash := str(parsed.get("state_hash", ""))
	var ledger_state_hash := ""
	if not ledger.is_empty() and ledger[-1].get("type") == "STATE_SNAPSHOT":
		var snapshot_payload = JSON.parse_string(str(ledger[-1].get("payload_json", "")))
		if typeof(snapshot_payload) == TYPE_DICTIONARY:
			ledger_state_hash = str(snapshot_payload.get("state_hash", ""))
	if actual_state_hash != expected_state_hash or actual_state_hash != ledger_state_hash:
		return _reject_save()
	return restored_state
