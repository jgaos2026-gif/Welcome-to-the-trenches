class_name TrenchStreetEvents
extends RefCounted
## Street-life events (John, 23:23 CST, feature 5 + the 20-idea batches).
## Random street events near the player: block parties, dice games,
## mural painting, random encounters, lakefront car meets, snowball
## fights, weddings, protests, marches, funerals, blackouts, swap meets.
## Reuses the existing NPC/mission/economy systems; spawn/despawn near
## the player; small rewards (cash, rep, clues). Main owns the spawning
## (it has the NPC machinery); this class picks the event and applies
## the reward through the real Game functions — no parallel economy.

const EVENTS := {
	"block_party": {"name": "Block Party", "districts": ["little_village", "west_blocks"], "hours": [17, 18, 19, 20], "rep": 2, "cash": 0, "desc": "Music, food, and the whole block out on 26th."},
	"dice_game": {"name": "Dice Game", "districts": ["little_village", "east_industrial"], "hours": [12, 13, 14, 15, 16, 17, 18, 19, 20, 21], "rep": 1, "cash": 0, "desc": "A dice game on the corner. $10 to play, winner takes the pot."},
	"mural_painting": {"name": "Mural Painting", "districts": ["little_village", "waterfront"], "hours": [10, 11, 12, 13, 14, 15, 16], "rep": 2, "cash": 0, "desc": "Somebody's painting the wall. Grab a brush."},
	"random_encounter": {"name": "Random Encounter", "districts": ["little_village", "north_avenue", "south_avenue", "west_blocks", "downtown"], "hours": [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20], "rep": 1, "cash": 0, "desc": "A neighbor needs a hand."},
	"car_meet": {"name": "Lakefront Car Meet", "districts": ["lakefront"], "hours": [18, 19, 20, 21], "rep": 3, "cash": 0, "desc": "Shows, races, and trading at the lakefront."},
	"snowball_fight": {"name": "Snowball Fight", "districts": ["little_village", "west_blocks"], "hours": [10, 11, 12, 13, 14, 15, 16], "rep": 2, "cash": 0, "desc": "Snow day. The block is throwing snowballs.", "season": "winter"},
	"wedding": {"name": "Block Wedding", "districts": ["little_village"], "hours": [14, 15, 16], "rep": 5, "cash": 0, "desc": "A wedding on the block. Help set it up, protect it, dance.", "weekend": true},
	"march": {"name": "Protest March", "districts": ["little_village", "downtown"], "hours": [12, 13, 14], "rep": 5, "cash": 0, "desc": "The block walks together.", "weekend": true},
	"funeral": {"name": "Funeral", "districts": ["little_village"], "hours": [11, 12, 13], "rep": 2, "cash": 0, "desc": "The block mourns. Revenge or peace — your call.", "after_war": true},
	"blackout": {"name": "Blackout", "districts": ["little_village", "west_blocks"], "hours": [20, 21, 22], "rep": 2, "cash": 0, "desc": "The lights are out. Candles, the block outside, and a choice.", "season": "summer"},
	"swap_meet": {"name": "Swap Meet", "districts": ["west_blocks"], "hours": [9, 10, 11, 12, 13, 14], "rep": 1, "cash": 0, "desc": "Rare items, car parts, clothes — haggle for them.", "weekend": true},
}

static func pick_event(district: String, hour: int, season: String, is_weekend: bool, war_just_ended: bool) -> Dictionary:
	# Pick a street event for the current place + time. Returns {} when
	# nothing fits (most of the time — events are occasional, not constant).
	var candidates: Array = []
	for eid in EVENTS:
		var e: Dictionary = EVENTS[eid]
		if not (e["districts"] as Array).has(district):
			continue
		if not (e["hours"] as Array).has(hour):
			continue
		if String(e.get("season", "")) != "" and String(e["season"]) != season:
			continue
		if bool(e.get("weekend", false)) and not is_weekend:
			continue
		if bool(e.get("after_war", false)) and not war_just_ended:
			continue
		candidates.append(eid)
	if candidates.is_empty():
		return {}
	var eid: String = candidates[randi() % candidates.size()]
	var e: Dictionary = EVENTS[eid].duplicate()
	e["id"] = eid
	return e

static func apply_reward(event_id: String) -> Dictionary:
	# The reward for taking part: rep + the event's cash, through the
	# real Game functions (ledgered). The dice game pays through
	# Game.gamble; the car meet through the race league; the rest here.
	var e: Dictionary = EVENTS.get(event_id, {})
	if e.is_empty():
		return {"ok": false, "msg": "No such event."}
	var c := Game.active_char()
	var rep := int(e.get("rep", 0))
	var cash := float(e.get("cash", 0.0))
	if rep > 0:
		c["rep"] = int(c["rep"]) + rep
	if cash > 0.0:
		Game.pay(cash, "street event " + event_id)
	Game.ledger_append("STREET_EVENT", {"character": Game.active, "event": event_id, "rep": rep, "cash": cash})
	Game.emit_signal("state_changed")
	return {"ok": true, "msg": "%s — rep +%d." % [String(e.get("name", event_id)), rep]}
