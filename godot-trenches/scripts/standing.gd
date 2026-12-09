class_name TrenchStanding
extends RefCounted
# v1.3 District standing + territory, and Fear wiring.
# Per character, per district: {"rep", "respect", "fear"}. Global rep/respect/fear stay
# as they were (HUD and older code keep working); standing_in(district) is the local view.
# Territory 0-100% per district (Little Village, Pilsen): Contested <=60, Controlled 61-89,
# Fortified 90-100. It is the player's hold on the block, not a crew owning an address.
# The 3D map still uses older invented district ids; canon_district() maps them.

const CONTESTED_MAX: = 60
const CONTROLLED_MAX: = 89

static func canon_district(d3d: String) -> String:
	match d3d:
		"east_industrial", "waterfront", "pilsen":
			return "pilsen"
	return "little_village"

static func territory_state(pct: int) -> String:
	if pct <= CONTESTED_MAX:
		return "Contested"
	if pct <= CONTROLLED_MAX:
		return "Controlled"
	return "Fortified"

static func standing(c: Dictionary, district: String) -> Dictionary:
	if not c.has("standing") or not (c["standing"] is Dictionary):
		c["standing"] = {}
	var st: Dictionary = c["standing"]
	if not st.has(district):
		st[district] = {"rep": 0, "respect": 0, "fear": 0}
	return st[district]

static func standing_in(cid: String, district: String) -> Dictionary:
	return standing(Game.characters.get(cid, {}), canon_district(district))

static func territory() -> Dictionary:
	if not Game.world.has("territory") or not (Game.world["territory"] is Dictionary):
		Game.world["territory"] = GameData.TERRITORY_DEFAULT.duplicate(true)
	return Game.world["territory"]

static func shift_territory(district: String, delta: int, reason: String) -> void:
	var t: = territory()
	var d: = canon_district(district)
	var before: = int(t.get(d, 0))
	var after: = clampi(before + delta, 0, 100)
	t[d] = after
	if territory_state(before) != territory_state(after):
		Game.ledger_append("DISTRICT_SHIFT", {"district": d, "territory": after, "state": territory_state(after), "from": territory_state(before), "reason": reason})
		Bus.publish("district_shift", {"district": d, "territory": after, "state": territory_state(after), "from": territory_state(before)})

static func change_fear(cid: String, district: String, delta: int, reason: String) -> void:
	var c: Dictionary = Game.characters.get(cid, {})
	if c.is_empty():
		return
	var d: = canon_district(district)
	var s: = standing(c, d)
	s["fear"] = clampi(int(s["fear"]) + delta, -100, 100)
	c["fear"] = maxi(0, int(c.get("fear", 0)) + delta)
	Game.ledger_append("FEAR_CHANGED", {"character": cid, "district": d, "delta": delta, "reason": reason})
	Bus.publish("fear_changed", {"character": cid, "district": d, "delta": delta, "reason": reason})

static func change_respect(cid: String, district: String, delta: int) -> void:
	var c: Dictionary = Game.characters.get(cid, {})
	if c.is_empty():
		return
	var s: = standing(c, canon_district(district))
	s["respect"] = int(s["respect"]) + delta

static func register(bus: Node) -> void:
	bus.subscribe("crime_committed", func(d: Dictionary) -> void: on_crime(d))
	bus.subscribe("fight_result", func(d: Dictionary) -> void: change_fear(String(d["character"]), Game.current_district, 3 if bool(d["won"]) else -4, "fight won" if bool(d["won"]) else "fight lost"))
	bus.subscribe("arrested", func(d: Dictionary) -> void: on_arrest(d))
	bus.subscribe("jail_served", func(d: Dictionary) -> void: change_fear(String(d["character"]), Game.current_district, 4, "came home from County"))
	bus.subscribe("rumor_solid", func(d: Dictionary) -> void: on_rumor_solid(d))
	bus.subscribe("shift_finished", func(d: Dictionary) -> void: on_shift(d))

static func on_crime(d: Dictionary) -> void:
	var cid: = String(d.get("character", Game.active))
	var dist: = String(d.get("district", Game.current_district))
	if String(d.get("crime", "")) == "robbery":
		change_fear(cid, dist, 6 if bool(d.get("loud", false)) else 2, "loud robbery" if bool(d.get("loud", false)) else "quiet robbery")
		shift_territory(dist, -3, "store robbed")

static func on_arrest(d: Dictionary) -> void:
	if bool(d.get("public", true)):
		change_fear(String(d["character"]), Game.current_district, -5, "arrested in public")
	shift_territory(Game.current_district, -5, "arrest")

static func on_rumor_solid(d: Dictionary) -> void:
	var det: Dictionary = d.get("details", {})
	if Game.characters.has(String(det.get("who", ""))):
		shift_territory(Game.current_district, -2, "the block talks")

static func on_shift(d: Dictionary) -> void:
	var cid: = String(d.get("character", Game.active))
	change_respect(cid, Game.current_district, 1)
	var c: Dictionary = Game.characters.get(cid, {})
	if int(c.get("shifts_worked", 0)) % 3 == 0:
		shift_territory(Game.current_district, 1, "seen working")

# migration: v1.2 global stats seed Little Village standing
static func seed_from_globals(c: Dictionary) -> void:
	var s: = standing(c, "little_village")
	if int(s["rep"]) == 0 and int(s["respect"]) == 0 and int(s["fear"]) == 0:
		s["rep"] = int(c.get("rep", 0))
		s["respect"] = int(c.get("respect", 0))
		s["fear"] = int(c.get("fear", 0))
