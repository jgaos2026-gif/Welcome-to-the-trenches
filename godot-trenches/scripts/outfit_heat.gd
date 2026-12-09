class_name OutfitHeat
extends RefCounted
# v1.3 Outfit Heat 0-100: how well the police and the block can match YOU to what was
# seen. Separate from wanted stars. HUD: hidden when Clean (0), amber "OUTFIT LOGGED"
# 1-50, crimson "MATCH ALERT" 51-100.
# Raises: a witnessed crime (+25, loud +15 more), mask on/off in view (+15), a solid
# Street Word rumour that describes the fit you are wearing (+10).
# Sheds: swapping clothes at a store/safehouse (to 0 if the new fit differs from the
# logged one), ditching the logged car (-20), breaking line of sight (-1.5 per second).

const MAX: = 100
const LOS_DECAY_PER_S: = 1.5

static func data(c: Dictionary) -> Dictionary:
	if not c.has("outfit_heat") or not (c["outfit_heat"] is Dictionary):
		c["outfit_heat"] = {"value": 0.0, "outfit": "", "car": ""}
	return c["outfit_heat"]

static func value(c: Dictionary) -> float:
	return float(data(c)["value"])

static func state_for(v: float) -> String:
	if v <= 0.0:
		return "clean"
	if v <= 50.0:
		return "logged"
	return "match"

static func label_for(v: float) -> String:
	match state_for(v):
		"logged":
			return "OUTFIT LOGGED"
		"match":
			return "MATCH ALERT"
	return ""

static func look_of(c: Dictionary) -> String:
	return String(GameData.OUTFIT_LOOKS.get(String(c.get("outfit", "street")), "hoodie"))

static func _set_value(c: Dictionary, v: float, reason: String) -> void:
	var d: = data(c)
	var before: = float(d["value"])
	d["value"] = clampf(v, 0.0, float(MAX))
	if state_for(before) != state_for(float(d["value"])):
		Game.ledger_append("OUTFIT_HEAT", {"character": String(c.get("id", "")), "value": int(d["value"]), "state": state_for(float(d["value"])), "reason": reason})
	if absf(before - float(d["value"])) >= 0.5:
		Bus.publish("outfit_heat_changed", {"character": String(c.get("id", "")), "value": float(d["value"]), "state": state_for(float(d["value"]))})

static func add(c: Dictionary, amount: float, reason: String) -> void:
	_set_value(c, value(c) + amount, reason)

static func register(bus: Node) -> void:
	bus.subscribe("crime_committed", func(d: Dictionary) -> void: on_crime(d))
	bus.subscribe("outfit_changed", func(d: Dictionary) -> void: on_outfit_changed(d))
	bus.subscribe("mask_toggled", func(d: Dictionary) -> void: on_mask(d))
	bus.subscribe("car_ditched", func(d: Dictionary) -> void: on_car_ditched(d))
	bus.subscribe("los_broken", func(d: Dictionary) -> void: add(_char(d), -LOS_DECAY_PER_S * float(d.get("seconds", 1.0)), "out of sight"))
	bus.subscribe("rumor_solid", func(d: Dictionary) -> void: on_rumor_solid(d))

static func on_mask(d: Dictionary) -> void:
	if bool(d.get("seen", false)):
		add(_char(d), 15.0, "mask in view")

static func _char(d: Dictionary) -> Dictionary:
	return Game.characters.get(String(d.get("character", Game.active)), Game.active_char())

static func on_crime(d: Dictionary) -> void:
	var c: = _char(d)
	if not bool(d.get("witnessed", false)):
		return
	var amt: = 25.0 + (15.0 if bool(d.get("loud", false)) else 0.0)
	if bool(c.get("masked", false)):
		amt *= 0.5
	var od: = data(c)
	od["outfit"] = String(c.get("outfit", "street"))
	if bool(d.get("use_car", false)):
		od["car"] = String(c.get("car", ""))
	add(c, amt, "witnessed " + String(d.get("crime", "")))

static func on_outfit_changed(d: Dictionary) -> void:
	var c: = _char(d)
	var od: = data(c)
	var where: = String(d.get("where", ""))
	if where in ["store", "safehouse", "wardrobe", "trunk"] and String(d.get("outfit", "")) != String(od.get("outfit", "")):
		od["outfit"] = ""
		_set_value(c, 0.0, "changed clothes at " + where)

static func on_car_ditched(d: Dictionary) -> void:
	var c: = _char(d)
	var od: = data(c)
	if String(od.get("car", "")) != "" and String(d.get("car", "")) == String(od["car"]):
		od["car"] = ""
		add(c, -20.0, "ditched the car")

static func on_rumor_solid(d: Dictionary) -> void:
	var det: Dictionary = d.get("details", {})
	var who: = String(det.get("who", ""))
	if not Game.characters.has(who):
		return
	var c: Dictionary = Game.characters[who]
	if String(det.get("outfit", "")) == look_of(c):
		add(c, 10.0, "the block describes your fit")

# police see further when your outfit is logged
static func detection_mult(c: Dictionary) -> float:
	return 1.0 + value(c) / 200.0
