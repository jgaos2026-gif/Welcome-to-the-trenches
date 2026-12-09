class_name NpcBrain
extends RefCounted
# v1.3 NPC brains: one profile per named character (name, job, routine, relationships,
# memory of the player read from the Ledger) and a reaction model the scene NPCs use
# (greet / ignore / nervous / flee / call police) with short contextual barks.
# Deterministic: no randomness in the decision, so the same situation reads the same.

const ROUTINES: = {
	"rosa": [[6, 21, "taqueria"], [21, 30, "home"]],
	"marta": [[5, 15, "panaderia"], [15, 20, "block"], [20, 29, "home"]],
	"don_mateo": [[8, 20, "cornerstore stoop"], [20, 32, "home"]],
	"tony": [[8, 18, "autoshop"], [18, 22, "block"], [22, 32, "home"]],
	"sal": [[9, 19, "pawn"], [19, 33, "home"]],
	"ellis": [[6, 21, "gym"], [21, 30, "home"]],
	"mr_johnson": [[6, 15, "warehouse"], [15, 30, "home"]],
	"aunt": [[7, 12, "church"], [12, 31, "apartments"]],
	"mother": [[7, 16, "work"], [16, 31, "apartments"]],
	"brother": [[8, 15, "school"], [15, 20, "park"], [20, 32, "apartments"]],
}
const DEFAULT_ROUTINE: = [[7, 17, "work"], [17, 21, "out on the block"], [21, 31, "home"]]
const POLICE_CALLERS: = ["padre_luis", "dona_elena", "mr_johnson", "aunt", "officer_ruiz"]

static func all_ids() -> Array:
	var ids: Array = []
	for d in GameData.NPC_CAST:
		ids.append(String(d["id"]))
	for k in GameData.WORD_CAST:
		ids.append(String(k))
	return ids

static func job_of(npc_id: String) -> String:
	for d in GameData.NPC_CAST:
		if String(d["id"]) == npc_id:
			return String(d.get("role", ""))
	return {"lupe": "Tamale vendor", "carmen": "Taqueria cook", "beto": "Warehouse loader", "dona_elena": "Retired seamstress",
		"chuy": "Corner regular", "padre_luis": "Parish priest", "officer_ruiz": "CPD beat officer", "memo": "Tire shop",
		"ms_ochoa": "Warehouse office", "kiki": "High-school kid"}.get(npc_id, "Neighbor")

static func where_now(npc_id: String, hour: int) -> String:
	var r: Array = ROUTINES.get(npc_id, DEFAULT_ROUTINE)
	for slot in r:
		var a: = int(slot[0])
		var b: = int(slot[1])
		if (hour >= a and hour < b) or (hour + 24 >= a and hour + 24 < b):
			return String(slot[2])
	return "home"

static func memory_of_player(npc_id: String, cid: String) -> Array:
	var out: Array = []
	var c: Dictionary = Game.characters.get(cid, {})
	var r: Dictionary = (c.get("relationships", {}) as Dictionary).get(npc_id, {})
	for m in r.get("memory", []):
		out.append(String(m))
	for e in Game.ledger:
		var d: Dictionary = e.get("data", {})
		if String(d.get("npc", "")) == npc_id and String(d.get("character", "")) == cid and out.size() < 12:
			out.append("%s (#%d)" % [String(e["type"]).to_lower().replace("_", " "), int(e["seq"])])
	return out

static func profile(npc_id: String) -> Dictionary:
	var friends: Array = []
	for pair in GameData.SOCIAL_FRIENDS:
		if pair[0] == npc_id:
			friends.append(pair[1])
		elif pair[1] == npc_id:
			friends.append(pair[0])
	return {"id": npc_id, "name": GameData.npc_display_name(npc_id), "job": job_of(npc_id),
		"routine": ROUTINES.get(npc_id, DEFAULT_ROUTINE), "talks_to": GameData.SOCIAL_GRAPH.get(npc_id, []),
		"friends": friends, "memory": memory_of_player(npc_id, Game.active)}

# ctx: {"weapon_out": bool, "crash": bool, "distance": float, "hour": int}
static func reaction(npc_id: String, cid: String, ctx: Dictionary) -> Dictionary:
	var c: Dictionary = Game.characters.get(cid, {})
	var rel: Dictionary = (c.get("relationships", {}) as Dictionary).get(npc_id, {})
	var friend: = int(rel.get("friend", 0))
	var enemy: = int(rel.get("enemy", 0))
	var oh: = OutfitHeat.value(c)
	var alarm: Dictionary = Game.world.get("npc_alarm", {})
	var alarmed: = int(alarm.get("until", -1)) > int(Game.world.get("minutes", 0))
	if bool(ctx.get("weapon_out", false)) or bool(ctx.get("crash", false)):
		if npc_id in POLICE_CALLERS or hash(npc_id) % 3 == 0:
			return {"reaction": "call_police", "line": "I'm calling it in. Don't come closer."}
		return {"reaction": "flee", "line": "¡Ay, no! Get away from me!"}
	var held: = StreetWord.freshest_held_by(npc_id)
	var talked_about: = not held.is_empty() and StreetWord.names_player(held, cid)
	if oh > 50.0 or (talked_about and String(held["state"]) == "solid") or alarmed and oh > 0.0:
		return {"reaction": "nervous", "line": "…You look like the one they're talking about." if oh > 50.0 else "People are saying things about you."}
	if enemy >= 50:
		return {"reaction": "ignore", "line": "Keep walking."}
	if friend >= 30:
		return {"reaction": "greet", "line": "¡Oye, %s! Good to see you." % String(c.get("name", ""))}
	var h: = int(ctx.get("hour", 12))
	if h < 12:
		return {"reaction": "greet", "line": "Buenos días."}
	if h >= 20:
		return {"reaction": "ignore", "line": "Late to be out, mijo."}
	return {"reaction": "greet", "line": "¿Qué onda?"}

static func register(bus: Node) -> void:
	bus.subscribe("crime_committed", func(d: Dictionary) -> void: on_crime(d))

# a witnessed crime puts the block on edge for 30 game minutes
static func on_crime(d: Dictionary) -> void:
	if bool(d.get("witnessed", false)):
		Game.world["npc_alarm"] = {"district": String(d.get("district", "")), "until": int(Game.world.get("minutes", 0)) + 30}
