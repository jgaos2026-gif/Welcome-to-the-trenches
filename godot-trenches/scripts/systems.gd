class_name TrenchSystems
extends RefCounted
# v1.3 module map. Each module registers its own bus subscriptions here; nothing else
# wires modules together.
#   Braid Ledger   braid.gd        ledger_appended, time_advanced
#   Street Word    street_word.gd  crime_committed, time_advanced
#   Outfit Heat    outfit_heat.gd  crime_committed, outfit_changed, mask_toggled, car_ditched, los_broken, rumor_solid
#   Standing/Fear  standing.gd     crime_committed, fight_result, arrested, jail_served, rumor_solid, shift_finished
#   Economy        economy.gd      shift_finished, time_advanced
#   NPC brains     npc_brain.gd    outfit_heat_changed, rumor_spread, crime_committed
#   Weather/time   game_state.gd   (CHICAGO_CLIMATE, game_calendar) publishes time_advanced
#   Cinematic      cinematic.gd    scene-side, reads state
#   Governor       bct_governor.gd scene-side, measures and sets tiers

static func register(bus: Node) -> void:
	TrenchBraid.register(bus)
	StreetWord.register(bus)
	OutfitHeat.register(bus)
	TrenchStanding.register(bus)
	TrenchEconomy.register(bus)
	NpcBrain.register(bus)

static func modules() -> Array:
	return ["braid", "street_word", "outfit_heat", "standing", "economy", "npc_brain", "weather_time", "cinematic", "governor"]
