extends Node
# v1.3 shared event bus (autoload "Bus"). Every v1.3 system is a self-contained module
# that talks to the others ONLY through these events plus the world-state autoload
# ("Game"). Modules never call each other directly.
#
# Event catalogue (name -> payload keys). Documented in v1.3-build-report.md too.
const EVENTS: = {
	"ledger_appended": "entry (the hash-chained ledger entry just written)",
	"time_advanced": "before, now (game minutes)",
	"crime_committed": "character, crime, witnessed, witnesses[], business, district, loud, use_car, outfit, truth_seq",
	"player_seen": "character, by (npc id), distance",
	"los_broken": "character, seconds (no witness or cop in sight)",
	"outfit_changed": "character, outfit, where",
	"mask_toggled": "character, masked, seen",
	"car_ditched": "character, car",
	"rumor_spread": "rumor_id, state, about, holders",
	"rumor_solid": "rumor_id, about, details",
	"outfit_heat_changed": "character, value, state",
	"fear_changed": "character, district, delta, reason",
	"district_shift": "district, territory, state, from",
	"shift_finished": "character, job, gross, payroll",
	"payday": "character, amount",
	"wage_raise": "jobs_raised, hours_cut_job",
	"fight_result": "character, won",
	"arrested": "character, crime, public",
	"jail_served": "character",
	"trap_triggered": "character, kind, cost",
	"npc_reaction": "npc, reaction, line",
	"titan_decision": "kind, state (COMMITTED/DISCARDED), reason, seq",
	"save_loaded": "migrated_from, restored_sections",
}

signal event(name: String, data: Dictionary)

var _subs: = {}
var history: Array = []       # last 256 events (tests + debugging)
var depth: = 0
const MAX_DEPTH: = 8          # guards against event loops

func _ready() -> void:
	TrenchSystems.register(self)

func subscribe(name: String, cb: Callable) -> void:
	if not _subs.has(name):
		_subs[name] = []
	if not (_subs[name] as Array).has(cb):
		(_subs[name] as Array).append(cb)

func unsubscribe_all() -> void:
	_subs.clear()

func publish(name: String, data: Dictionary = {}) -> void:
	history.append({"name": name, "data": data})
	if history.size() > 256:
		history.remove_at(0)
	if depth >= MAX_DEPTH:
		push_warning("Bus: event depth limit hit at %s" % name)
		return
	depth += 1
	for cb in (_subs.get(name, []) as Array).duplicate():
		if (cb as Callable).is_valid():
			(cb as Callable).call(data)
	depth -= 1
	event.emit(name, data)

func count(name: String) -> int:
	var n: = 0
	for h in history:
		if String(h["name"]) == name:
			n += 1
	return n

func clear_history() -> void:
	history.clear()
