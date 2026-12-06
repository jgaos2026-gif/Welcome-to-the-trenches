extends RefCounted
class_name TrenchesMissionFlow

const LAST_STEP := 4

static func advance(current_step: int, npc_id: String) -> int:
	var step := clampi(current_step, 0, LAST_STEP)
	match step:
		0:
			if npc_id == "payphone": return 1
		1:
			if npc_id == "rosa": return 2
		2:
			if npc_id == "johnson": return 3
		3:
			if npc_id == "rosa": return 4
	return step

static func is_complete(step: int) -> bool:
	return clampi(step, 0, LAST_STEP) == LAST_STEP
