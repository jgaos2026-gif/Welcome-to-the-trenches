class_name GameState
extends Node
## Welcome to the Trenches — core game state (autoload "Game").
## Owns: characters, ledger, shops, clock, Heat, jail, phone data, saves.
## Every money/progression/save transition is a hash-chained ledger entry
## (TrenchesLedger). A save is verified before it is applied; a corrupt save
## is quarantined, never silently trusted. AVA never writes here.

signal state_changed
signal toast(msg)
signal time_advanced

const RealTimeScript := preload("res://scripts/real_time.gd")
const SAVE_PATH := "user://trenches_save.json"
const LEGACY_PATH := "user://trenches_legacy.json"
const SETTINGS_PATH := "user://trenches_settings.cfg"
const BRICK_VERSIONS := {
	"core": "1.0", "ledger": "1.0", "missions": "1.0", "economy": "1.1",
	"jail": "1.0", "phone": "1.0", "weapons": "1.0", "vehicles": "1.0",
	"npc": "1.0", "world": "1.1",
}
# Game minutes per real second (1 real second = 1 game minute; a game day = 24 real minutes).
const TIME_RATE := 1.0
const DAYS_IN_MONTH := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const END_MINUTES := 214 * 1440  # June 1 2015 -> Jan 1 2016

var characters: Dictionary = {}
var active: String = "marcus"
var ledger: Array = []
var shops: Dictionary = {}
var world: Dictionary = {}
var jail: Dictionary = {}
var settings: Dictionary = {}
var legacy_echoes: Array = []
var save_exists: bool = false
var last_quarantine: String = ""
var paused: bool = false
var game_over: bool = false
var current_district := "little_village"  # maintained by main.gd (streaming manager); the search zone is named after it
var quarantine: Array = []  # refused commits (session-only); each refusal is also ledgered as COMMIT_QUARANTINED
var vault_checkpoint: Dictionary = {}  # SB689 Vault: the last VERIFIED save, in-memory golden image. pulse_check() finds a bad brick; load re-stitches from here, never from the broken save.
var records: Dictionary = {"best_race_s": 0.0, "best_stunt_s": 0.0, "most_cash": 500.0, "total_earned": 0.0}  # session + lifetime records (local leaderboard)
var _saved_play_mode := "flat"  # "flat" (phone), "cardboard" ($5 viewer: stereo split-screen + gyro look), or "vr" (OpenXR headset) — the menu choice; persisted separately so it sticks even with no save file.
var titan_bricks: TitanClipBricks = null  # TITAN v1.2.0: clip-brick declarations (data, not code)
var titan_spine: TitanSpine = null  # TITAN v1.2.0: spine admission gate (PROPOSED → VALIDATED → COMMITTED/DISCARDED)
var titan_watcher: TitanWatcher = null  # TITAN v1.4.0: Watcher Agent — deterministic rules-based observer (ABC×XYZ assessments). Not an LLM; no cloud calls.
var titan_braid: TitanBraid = null  # TITAN v1.4.0: 66-strand braid registry (6 systems x 11 kinds) + the crossing table.
var braid_word: Array = []  # v1.4.0: session-only ordered crossings (the run of the game). Batched into one BRAID_WORD ledger entry per save, so money accounting stays 1:1 and saves stay small.
var abc_moods: Dictionary = {}  # v1.4.0: shopkeeper pricing moods by business id, -0.05..+0.05. Empty = neutral (prices unchanged).
var omega_open: Dictionary = {}  # v1.5.0 #2: open MIND-OMEGA records by id. Each carries the gap, actor, blocked crossing id, and witness-set.
var _omega_seq := 0

func _ready() -> void:
	save_exists = FileAccess.file_exists(SAVE_PATH)
	legacy_echoes = _load_legacy()
	new_game()
	_load_persisted_settings()
	# TITAN v1.2.0 — spine + clip bricks. The gate is consulted by the
	# consequential paths (pay/spend/buy/jobs/hustles); a DISCARDED
	# proposal never mutates state and never enters the ledger.
	titan_bricks = TitanClipBricks.new()
	titan_bricks.load_from_dir()
	titan_spine = TitanSpine.new(titan_bricks)
	# TITAN v1.4.0 — Watcher Agent: observes decision events only
	# (no _process, no timers) and returns ABC×XYZ assessments for
	# Game to ledger. Deterministic rules, not an LLM, no cloud calls.
	titan_watcher = TitanWatcher.new()
	# TITAN v1.4.0 — 66-strand braid: the registry of the 6 systems x
	# 11 kinds and the legal crossing table (design file).
	titan_braid = TitanBraid.new()

# ---------------------------------------------------------------- settings
# The start-menu Game Version choice (FLAT / VR) lives in its own small
# settings file, not in the save: it must stick across Continue / New game
# and across sessions, and a v1.0 save must never clobber it.
func play_mode() -> String:
	return String(settings.get("play_mode", "flat"))

func set_play_mode(mode: String) -> void:
	# AUDIT FIX (v1.1 wiring audit): the old body mapped anything that was
	# not "vr" to "flat" — choosing CARDBOARD silently saved as flat, so a
	# restart lost the $5-viewer pick. All three modes persist now.
	var m := "flat"
	if mode == "cardboard" or mode == "vr":
		m = mode
	_saved_play_mode = m
	settings["play_mode"] = m
	_save_persisted_settings()

func _save_persisted_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "play_mode", _saved_play_mode)
	cfg.set_value("game", "cinema", bool(settings.get("cinema", true)))
	# v1.3.0: brightness rides in the same file, same pattern.
	cfg.set_value("game", "brightness", float(settings.get("brightness", 1.0)))
	cfg.save(SETTINGS_PATH)

func _load_persisted_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_saved_play_mode = String(cfg.get_value("game", "play_mode", "flat"))
	settings["play_mode"] = _saved_play_mode
	settings["cinema"] = bool(cfg.get_value("game", "cinema", true))
	# v1.3.0: brightness, 0.7–1.5, default 1.0. A pre-v1.3.0 file has
	# no key, so get_value falls back to 1.0 — old settings stay valid.
	settings["brightness"] = clampf(float(cfg.get_value("game", "brightness", 1.0)), 0.7, 1.5)

# v1.2.0 cinema presentation (vignette + film grain + letterbox).
# Default ON; the toggle lives on the start menu and the pause menu.
func set_cinema(enabled: bool) -> void:
	settings["cinema"] = enabled
	_save_persisted_settings()

func cinema_enabled() -> bool:
	return bool(settings.get("cinema", true))

# v1.3.0 brightness setting: screen brightness multiplier for the
# night-readability fix. Default 1.0, range 0.7–1.5. The sky
# controller multiplies ambient energy by it and the graphics
# controller / mobile adapter multiply exposure by it — both read it
# live from settings, so the pause-menu slider takes effect at once.
# Persisted in user://trenches_settings.cfg alongside cinema.
func brightness() -> float:
	return clampf(float(settings.get("brightness", 1.0)), 0.7, 1.5)

func set_brightness(v: float) -> void:
	settings["brightness"] = clampf(v, 0.7, 1.5)
	_save_persisted_settings()

func _load_legacy() -> Array:
	if not FileAccess.file_exists(LEGACY_PATH):
		return []
	var f := FileAccess.open(LEGACY_PATH, FileAccess.READ)
	if f == null:
		return []
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is Dictionary and data.has("echoes"):
		return data["echoes"]
	return []

# ---------------------------------------------------------------- new game
func new_character(cid: String, cname: String) -> Dictionary:
	return {
		"id": cid, "name": cname, "cash": GameData.START_CASH,
		"rep": 10, "respect": 5, "fear": 0, "heat": 0,
		"skills": {"strength": 2, "stamina": 3, "health": 80, "appearance": 5, "street": 2, "work": 1, "driving": 1, "knowledge": 2},
		"needs": {"energy": 100.0, "hunger": 80.0, "hygiene": 80.0},
		"inventory": [], "weapons": {"pistol": {"owned": false, "mag": 0, "reserve": 0}, "desert_eagle": {"owned": false, "mag": 0, "reserve": 0}, "shotgun": {"owned": false, "mag": 0, "reserve": 0}, "sawn_shotgun": {"owned": false, "mag": 0, "reserve": 0}, "rifle": {"owned": false, "mag": 0, "reserve": 0}, "ak47": {"owned": false, "mag": 0, "reserve": 0}, "ak74": {"owned": false, "mag": 0, "reserve": 0}, "sniper": {"owned": false, "mag": 0, "reserve": 0}, "smg": {"owned": false, "mag": 0, "reserve": 0}, "uzi": {"owned": false, "mag": 0, "reserve": 0}, "bazooka": {"owned": false, "mag": 0, "reserve": 0}, "knife": {"owned": false}, "katana": {"owned": false}, "machete": {"owned": false}, "bat": {"owned": false}, "silencer": false}, "weapon_instances": [],
		"job": "", "shifts_worked": 0, "noshows": 0, "fired": [], "references": [],
		"record": {"arrests": 0, "convictions": [], "jail_days": 0},
		"home": "couch", "car": "", "fuel": 0.0,
		"banked": 0.0, "loot": 0.0,  # banked cash (ATM) + unfenced loot (fence it to clean it)
		"favors": 0, "injury": {"type": "", "severity": 0}, "driving_xp": 0.0,  # favors currency, clinic injury, getaway-driver XP
		"clues": [], "search_zone": "", "search_until": 0, "masked": false,  # heat clues + the active search + mask state
		"stored_cars": [], "outfit": "street", "owned_outfits": ["street"], "relationships": {}, "gang": "", "dates": 0,  # garage cars, worn + owned outfits, NPC trust/grudges, gang, dates taken
		"flags": {}, "mission_stage": 0,
		"onboarding": {"move": false, "look": false, "talk": false, "job": false, "paid": false, "spent": false, "saved": false},
		"paths": {"worker": 0, "hustler": 0, "fighter": 0, "artist": 0, "fixer": 0, "anchor": 0, "ghost": 0, "owner": 0, "name": 0},
		"phone": {"battery": 100.0, "contacts": ["Rosa", "Don Mateo"], "texts": [], "photos": [], "has_phone": true},
		"pos": [-34.0, 0.0, 0.0], "yaw": -1.5708,
		"alive": true, "in_jail": false,
	}

func new_game() -> void:
	# The menu's play-mode choice survives a new game — starting over must
	# not silently flip a VR pick back to flat (or the reverse).
	var keep_mode := String(settings.get("play_mode", _saved_play_mode))
	var keep_cinema := bool(settings.get("cinema", true))
	var keep_brightness := clampf(float(settings.get("brightness", 1.0)), 0.7, 1.5)
	characters = {"marcus": new_character("marcus", "Marcus"), "renee": new_character("renee", "Renee")}
	active = "marcus"
	ledger = []
	shops = {}
	var shop_list: Array = []
	shop_list.append_array(GameData.BUSINESSES_LV)
	shop_list.append_array(GameData.BUSINESSES_CITY)
	for p in GameData.PLACES:
		if bool(p.get("shop", false)):
			shop_list.append(p)
	for b in shop_list:
		var stock := {}
		for it in GameData.items_for_business(b["id"]):
			stock[it["id"]] = 8 if it["id"] != "work_boots" else 4
		shops[b["id"]] = {"cash": 300.0 if b["id"] == "botas" else 150.0, "stock": stock, "open": true, "closed_until": 0}
	world = {"district": "little_village", "minutes": 8 * 60, "weather": "clear", "weather_timer": 0, "turf": GameData.TURF_DEFAULT.duplicate(true), "war": {}, "story_flags": {}, "rent_due_in_days": 7, "last_crime_minutes": -100000, "stocks": _stocks_price_map(), "stocks_holdings": {}, "heist_plan": {}, "session": {"start_minutes": 8 * 60, "earned": 0.0, "crimes": 0, "races": 0, "stunts": 0}, "impound": [], "stashes": {}, "safehouse_upgrades": {}, "truces": {}, "tags": {}, "rival": {"stage": 0, "last_encounter": 0}, "rumors": [], "pawned": [], "race_league": {"season": 1, "races_done": 0, "player_points": 0, "standings": {}}, "snitch": {"suspect": _pick_snitch_suspect(), "clues_found": 0, "accused": false, "resolved": false}, "lawyer_uses": 0, "lawyer_retained": false, "bondsman_debt": 0.0, "block_investment": {"clean_lots": 0, "gardens": 0}, "last_real_date": "", "real_events_fired": {}, "endgame_branch": {}, "bootstrap": {}}
	_apply_legacy_seed()
	jail = {"in_jail": false, "days_left": 0, "charge": "", "bond": 0.0, "day_routine": 0}
	settings = {"gyro": false, "camera": "first", "vr": false, "snap_turn": true, "sound": true, "play_mode": keep_mode, "cinema": keep_cinema, "brightness": keep_brightness, "aim_assist": 0.7, "stick_dynamic": false, "blood": true, "scream_volume": 0.8, "master_volume": 1.0, "music_volume": 0.7, "sfx_volume": 1.0}
	game_over = false
	paused = false
	ledger_append("GENESIS", {"game": "Welcome to the Trenches", "version": "1.1", "bricks": BRICK_VERSIONS})
	# v1.4.0: fresh shopkeeper moods + fresh watcher; register every
	# cutscene clip that verifies right now, so only verified clips can
	# ever play (an unverified clip never plays).
	abc_moods = {}
	omega_open = {}
	_omega_seq = 0
	braid_word = []
	if titan_watcher != null:
		titan_watcher.reset()
	# v1.5.0 #6: bootstrap the LOD rung crossings into the table
	# through the gated addition path (same as any other addition).
	_bootstrap_braid_table()
	for entry in CinemaCutscene.verified_entries():
		ledger_append("CUTSCENE_VERIFIED", {"clip": String(entry.get("id", "")), "sha256": String(entry.get("sha256", ""))})
	emit_signal("state_changed")

func active_char() -> Dictionary:
	return characters[active]

func other_id() -> String:
	return "renee" if active == "marcus" else "marcus"

# ---------------------------------------------------------------- ledger
func ledger_append(entry_type: String, data: Dictionary) -> Dictionary:
	var entry := TrenchesLedger.new_entry(ledger.size(), entry_type, data, TrenchesLedger.head_hash(ledger), int(Time.get_unix_time_from_system()))
	ledger.append(entry)
	return entry

func _quarantine_commit(entry_type: String, data: Dictionary, reason: String) -> void:
	# A refused commit never enters the chain. The refusal itself IS
	# ledgered (COMMIT_QUARANTINED) so the attempt stays on the record,
	# and the full bad commit is kept in the session quarantine list.
	quarantine.append({"type": entry_type, "data": data, "reason": reason, "at": int(Time.get_unix_time_from_system())})
	ledger_append("COMMIT_QUARANTINED", {"character": active, "entry_type": entry_type, "reason": reason})
	# Braid: a refused commit is a QUARANTINE crossing — fail-closed.
	# The crossing does not happen; the hold is ledgered HERE as
	# COMMIT_QUARANTINED (exactly one entry — the v1.2.0 accounting
	# must stay 1:1), so the braid records it in the session word
	# only (braid_note), batched into BRAID_WORD at save. No second
	# live entry.
	braid_note("SPINE-PROPOSE", "SPINE-QUARANTINE", {"entry_type": entry_type, "reason": reason})

func ledger_append_checked(entry_type: String, data: Dictionary) -> Dictionary:
	# Validated append: money moves go through this so no cash can move
	# without a valid, hash-chained ledger entry behind it.
	var reason := TrenchesLedger.validate_commit(ledger.size(), entry_type, data)
	if reason != "":
		_quarantine_commit(entry_type, data, reason)
		return {"ok": false, "reason": reason}
	ledger_append(entry_type, data)
	return {"ok": true}

# ---------------------------------------------------------------- TITAN spine gate (v1.2.0)
func titan_gate(kind: String, data: Dictionary = {}) -> Dictionary:
	# Admission gate for one consequential action. Returns the spine
	# decision {"ok": bool, "state": "COMMITTED"/"DISCARDED", ...}.
	# A DISCARDED decision means: do not apply the action, do not ledger
	# it, do not quarantine it — the proposal simply never happened.
	if titan_spine == null:
		return {"ok": false, "state": "DISCARDED", "reason": "spine not initialized"}
	var action := data.duplicate()
	action["kind"] = kind
	# Braid: every proposal is PLAYER-PROPOSE x SPINE-ADMIT and every
	# commit is SPINE-COMMIT x LEDGER-COLD. Recorded in the session
	# braid word (braid_note) and batched into one BRAID_WORD ledger
	# entry per save — ledgering each gate crossing live would break
	# the 1:1 money accounting (one pay = one MONEY_PAY entry) and
	# bloat saves. The word IS the run of the game; the batch puts
	# every crossing on the ledger, in order.
	braid_note("PLAYER-PROPOSE", "SPINE-ADMIT", {"kind": kind})
	var res: Dictionary = titan_spine.propose(action)
	if bool(res.get("ok", false)):
		braid_note("SPINE-COMMIT", "LEDGER-COLD", {"kind": kind})
	return res

func titan_checkpoint() -> Dictionary:
	# HMAC-SHA256 checkpoint over the current ledger head (see titan_spine.gd
	# for the honest limits: fixed build key, tamper-evidence not authenticity).
	if titan_spine == null:
		return {}
	return titan_spine.checkpoint(TrenchesLedger.head_hash(ledger), ledger.size())

# ---------------------------------------------------------------- ABC×XYZ + TITAN Watcher (v1.4.0)
func abc_observe(event_type: String, data: Dictionary) -> Dictionary:
	# One decision event, observed: the Watcher builds the ABC×XYZ
	# assessment (trace + director beat + Ω gaps + movement intents) and
	# Game ledgers it. The assessment is an OBSERVATION — provenance
	# stays "observation", never a verified fact. Event-only: callers
	# invoke this on decisions (witness, rumor, gang flip), never per
	# frame, so the ledger grows by a few entries per event, not per tick.
	if titan_watcher == null:
		return {}
	var d := data.duplicate()
	if not d.has("minutes"):
		d["minutes"] = int(world.get("minutes", 0))
	if not d.has("position"):
		d["position"] = Vector3.ZERO
	var trace: Dictionary = titan_watcher.observe(event_type, d)
	if trace.is_empty():
		return trace
	ledger_append("ABCXYZ_TRACE", {"event": event_type, "trace": trace})
	ledger_append("WATCHER_ASSESSMENT", {"event": event_type, "assessment": trace, "provenance": "observation"})
	for gap in (trace.get("new_omega_gaps", []) as Array):
		# v1.5.0 #2: each gap opens a full Ω record (blocked crossing
		# + witness-set), ledgered as an enriched OMEGA_GAP.
		open_omega(String(gap), event_type, String(d.get("actor", "")), String(d.get("other", "")))
	# Braid: the observation itself is a crossing (assess=false — the
	# assessment above is already written; the watcher does not assess
	# its own work). MIND-PROPOSE x SPINE-ADMIT: an NPC action goes to
	# the gate. MIND-WITNESS x LEDGER-WITNESS: an observed event is
	# recorded as witnessed fact (receipt required). MIND-HEARSAY x
	# MIND-WITNESS: a rumor is checked against witness, never trusted
	# without a receipt.
	if event_type == "gang_hostile":
		braid_cross("MIND-PROPOSE", "SPINE-ADMIT", {"event": event_type}, false)
	elif event_type == "witness":
		braid_cross("MIND-WITNESS", "LEDGER-WITNESS", {"event": event_type}, false)
	elif event_type == "rumor":
		braid_cross("MIND-HEARSAY", "MIND-WITNESS", {"event": event_type}, false)
	return trace

# ---------------------------------------------------------------- MIND-OMEGA: actionable unknowns (v1.5.0 #2)
# An Ω is an open unknown with a name, a blocked crossing, and the
# witness-set that would resolve it. The player closes one by
# deliberately supplying a witness — showing the actor the thing,
# bringing them to it, or having another NPC share their validated
# receipt. Hearsay NEVER closes an Ω: only a validating ledger receipt
# (WITNESS_REMEMBERS, AMENDS_MADE, SHOP_ROBBED/SHOP_REOPENED) or
# current world state counts. Closing is ledgered as OMEGA_CLOSED.
func open_omega(gap: String, event_type: String, actor: String, other: String) -> Dictionary:
	var target_is_shop := other != "" and shops.has(other)
	var rec := AbcXyz.omega_record_for_gap(gap, event_type, actor, other, target_is_shop)
	# Dedup: one open Ω per gap+actor. The event is still ledgered
	# (OMEGA_GAP per event, so the count keeps growing); the dict
	# holds the single open record.
	for k in omega_open:
		var old: Dictionary = omega_open[k]
		if String(old.get("gap", "")) == gap and String(old.get("actor", "")) == actor:
			ledger_append("OMEGA_GAP", {"event": event_type, "gap": gap, "id": String(old.get("id", "")), "actor": actor, "blocked_crossing": String(old.get("blocked_crossing", "")), "witness_set": old.get("witness_set", [])})
			return old
	_omega_seq += 1
	var oid := "omega_%d" % _omega_seq
	var record := {
		"id": oid, "gap": gap, "actor": actor, "event": event_type,
		"blocked_crossing": String(rec["blocked_crossing"]),
		"witness_set": rec["witness_set"],
		"opened_at": int(world.get("minutes", 0)), "status": "open",
	}
	omega_open[oid] = record
	ledger_append("OMEGA_GAP", {"event": event_type, "gap": gap, "id": oid, "actor": actor, "blocked_crossing": String(record["blocked_crossing"]), "witness_set": record["witness_set"]})
	# Player-facing surface: one toast when an NPC first gains an open
	# unknown (not per gap, not for the player's own gaps, not for
	# crossing assessments with no actor).
	if actor != "" and actor != active and omega_for_actor(actor).size() == 1:
		emit_signal("toast", "%s doesn't know: %s — show them what you saw." % [_actor_display(actor), gap])
	return record

func omega_for_actor(npc_id: String) -> Array:
	var out: Array = []
	for k in omega_open:
		if String((omega_open[k] as Dictionary).get("actor", "")) == npc_id:
			out.append(omega_open[k])
	return out

func omega_for_shop(business_id: String) -> Array:
	# Open Ωs about a shop: any record whose witness-set names a
	# shop_state fact for this shop, or whose actor owns the shop.
	var out: Array = []
	var owner := owner_npc_id_for(business_id)
	for k in omega_open:
		var rec: Dictionary = omega_open[k]
		if owner != "" and String(rec.get("actor", "")) == owner:
			out.append(rec)
			continue
		for w in (rec.get("witness_set", []) as Array):
			var wd := w as Dictionary
			if String(wd.get("kind", "")) == "shop_state" and String(wd.get("fact", "")) == business_id:
				out.append(rec)
				break
	return out

func omega_open_list() -> Array:
	return omega_open.values()

func _actor_display(npc_id: String) -> String:
	if npc_id == "":
		return "The block"
	if npc_id == active:
		return "You"
	for def in GameData.NPC_CAST:
		if String(def.get("id", "")) == npc_id:
			return String(def.get("name", npc_id))
	return npc_id

func supply_witness(gap_id: String, via: String, witness_npc_id: String = "") -> Dictionary:
	# Deliberately supply a witness for an open Ω. via: "show" (the
	# player shows the actor the proof), "bring" (the player brings
	# the actor to the fact — only facts observable right now),
	# "share" (another NPC shares their own firsthand receipt).
	if not omega_open.has(gap_id):
		return {"ok": false, "reason": "no such open omega"}
	var rec: Dictionary = omega_open[gap_id]
	var ws: Array = rec.get("witness_set", [])
	if ws.is_empty():
		return {"ok": false, "reason": "no witness can resolve this gap"}
	if via != "show" and via != "bring" and via != "share":
		return {"ok": false, "reason": "unknown supply path"}
	if via == "share" and witness_npc_id == "":
		return {"ok": false, "reason": "share needs the witnessing npc"}
	for w in ws:
		var wd := w as Dictionary
		var sat := _witness_entry_satisfied(wd, via, witness_npc_id)
		if sat != "":
			_close_omega(rec, via, sat)
			return {"ok": true, "msg": "%s now knows: %s" % [_actor_display(String(rec.get("actor", ""))), String(rec.get("gap", ""))]}
	return {"ok": false, "reason": "no validating receipt for what this gap needs"}

func share_witness_with(gap_id: String, witness_npc_id: String) -> Dictionary:
	return supply_witness(gap_id, "share", witness_npc_id)

func _witness_entry_satisfied(wd: Dictionary, via: String, witness_npc_id: String) -> String:
	# Returns a description of the satisfying receipt, or "" when this
	# entry is not satisfied. Hearsay (RUMOR_STARTED, rumor traces)
	# is never consulted here — it cannot satisfy anything.
	var kind := String(wd.get("kind", ""))
	var fact := String(wd.get("fact", ""))
	if kind == "crime":
		# "bring" cannot bring anyone to a past event.
		if via == "bring":
			return ""
		for e in ledger:
			if String(e.get("type", "")) != "WITNESS_REMEMBERS":
				continue
			var d: Dictionary = e.get("data", {})
			if String(d.get("crime", "")) != fact:
				continue
			if via == "share" and String(d.get("npc", "")) != witness_npc_id:
				continue
			return "witnessed %s by %s" % [fact, String(d.get("npc", ""))]
		return ""
	if kind == "shop_state":
		var shop := fact
		var state := String(wd.get("state", "open"))
		if state == "open":
			# Current state: the shop is open right now (the player can
			# point at it, or bring the actor to it).
			if shop_is_open(shop):
				return "shop %s is open" % shop
			# Ledger proof: it reopened after a closure.
			for e in ledger:
				if String(e.get("type", "")) in ["SHOP_REOPENED", "SHOP_OPENED"] and String((e.get("data", {}) as Dictionary).get("business", "")) == shop:
					return "shop %s reopened (ledger)" % shop
			return ""
		if state == "closed":
			if not shop_is_open(shop):
				return "shop %s is closed" % shop
			return ""
		if state == "robbed":
			for e in ledger:
				if String(e.get("type", "")) == "SHOP_ROBBED" and String((e.get("data", {}) as Dictionary).get("business", "")) == shop:
					return "shop %s was robbed (ledger)" % shop
			return ""
		return ""
	if kind == "amends":
		# An amends receipt is the player's own face-to-face payment;
		# a third party cannot share it (they were not there), and
		# nobody can be brought to a past payment.
		if via != "show":
			return ""
		# An amends receipt evidences the player's turn generally; it
		# is not tied to one crime. (Documented, not hidden.)
		for e in ledger:
			if String(e.get("type", "")) != "AMENDS_MADE":
				continue
			var d: Dictionary = e.get("data", {})
			if String(d.get("npc", "")) == fact:
				return "amends made with %s" % fact
		return ""
	return ""

func _close_omega(rec: Dictionary, via: String, witness_desc: String) -> void:
	var oid := String(rec.get("id", ""))
	omega_open.erase(oid)
	ledger_append("OMEGA_CLOSED", {"id": oid, "gap": String(rec.get("gap", "")), "actor": String(rec.get("actor", "")), "blocked_crossing": String(rec.get("blocked_crossing", "")), "via": via, "witness": witness_desc})
	var actor := String(rec.get("actor", ""))
	if actor == "":
		emit_signal("toast", "Omega closed: %s" % String(rec.get("gap", "")))
	elif actor == active:
		emit_signal("toast", "You now know: %s" % String(rec.get("gap", "")))
	else:
		emit_signal("toast", "%s now knows: %s" % [_actor_display(actor), String(rec.get("gap", ""))])
	emit_signal("state_changed")

func make_amends(npc_id: String) -> Dictionary:
	# Pay $50 to make amends with an npc who saw the player commit a
	# crime. The npc SAW the payment face-to-face — that is the
	# witness. Closes their "whether the player will strike again" Ω.
	# Requires an open amends-Ω for them; a rumor never substitutes.
	var has_amends := false
	for rec in omega_for_actor(npc_id):
		for w in (((rec as Dictionary).get("witness_set", [])) as Array):
			if String((w as Dictionary).get("kind", "")) == "amends":
				has_amends = true
	if not has_amends:
		return {"ok": false, "msg": "They have nothing to forgive — no open wrong between you."}
	var c := active_char()
	if float(c.get("cash", 0.0)) < 50.0:
		return {"ok": false, "msg": "Making amends costs $50. You have $%.2f." % float(c.get("cash", 0.0))}
	if not spend(50.0, "make amends"):
		return {"ok": false, "msg": "The payment failed."}
	ledger_append("AMENDS_MADE", {"character": active, "npc": npc_id, "amount": 50.0})
	for bid in shops:
		if owner_npc_id_for(String(bid)) == npc_id:
			AbcXyz.nudge_mood(abc_moods, String(bid), "kindness")
	for rec in omega_for_actor(npc_id):
		var r := rec as Dictionary
		for w in (r.get("witness_set", []) as Array):
			if String((w as Dictionary).get("kind", "")) == "amends":
				_close_omega(r, "show", "amends made with %s ($50)" % npc_id)
				break
	emit_signal("state_changed")
	return {"ok": true, "msg": "You made amends with %s. They saw you pay it back." % _actor_display(npc_id)}

# ---------------------------------------------------------------- 66-strand braid (v1.4.0)
func braid_cross(a: String, b: String, data: Dictionary = {}, assess: bool = true) -> Dictionary:
	# One live crossing: validate against the braid table, ledger it,
	# and let the Watcher travel it (it reads the crossing and writes
	# its ABC×XYZ assessment back as a new crossing on the MIND
	# strands — MIND-OMEGA x LEDGER-COLD, an omega-flagged observation
	# in cold memory, never a witnessed fact). Illegal crossings are
	# refused (nothing happens); QUARANTINE crossings are fail-closed
	# (the crossing does not happen, the hold is ledgered).
	# Assessment crossings never re-trigger assessment (assess=false)
	# — the braid walk always ends. Event-only, never per frame.
	# v1.5.0 #6: a refused crossing is itself ledgered as
	# BRAID_REFUSED (illegal = "not in the table"). The v14 braid
	# test counts only BRAID_CROSSING entries, so this is compatible.
	if titan_braid == null:
		return {"ok": false, "rule": "braid_not_initialized", "reason": "braid not initialized"}
	var res: Dictionary = titan_braid.cross(a, b, data)
	if bool(res.get("quarantined", false)):
		ledger_append("BRAID_QUARANTINE", {"a": a, "b": b, "data": data, "reason": String(res.get("reason", ""))})
		return res
	if not bool(res.get("ok", false)):
		ledger_append("BRAID_REFUSED", {"a": a, "b": b, "rule": String(res.get("rule", "")), "reason": String(res.get("reason", ""))})
		return res
	ledger_append("BRAID_CROSSING", {"a": a, "b": b, "rule": String(res.get("rule", "")), "data": data})
	if assess and titan_watcher != null:
		# v1.5.0 #5: the watcher assesses with the current tick, and
		# the assessment write-back below is stamped from_watcher +
		# tick so the watcher refuses it in the same tick.
		var tick := int(world.get("minutes", 0))
		var assessment: Dictionary = titan_watcher.observe_crossing(res["crossing"], tick)
		if not assessment.is_empty():
			ledger_append("WATCHER_ASSESSMENT", {"event": "braid_crossing", "assessment": assessment, "provenance": "observation"})
			for gap in (assessment.get("new_omega_gaps", []) as Array):
				# v1.5.0 #2: crossing-assessment gaps open Ω records too
				# (actor "" — they belong to the crossing, not a person).
				open_omega(String(gap), "braid_crossing", "", "")
			braid_cross("MIND-OMEGA", "LEDGER-COLD", {"assessment": assessment, "from_watcher": true, "tick": tick}, false)
	return res

# ---------------------------------------------------------------- Crossing table (v1.5.0 #6)
# The braid table is the static design-file list PLUS gated additions.
# It grows ONLY through braid_table_add: a proposal through the spine
# gate (permit CROSSING_ADD on the core_play brick) with a committed
# receipt, ledgered as BRAID_TABLE_ADD. No other path adds to it.
# Rung crossings from the v1.5.0 #1 LOD ladder are bootstrapped at
# new_game through this same gated path (no exception).
const BRAID_BOOTSTRAP_CROSSINGS: Array = [
	["WORLD-HOT", "WORLD-WARM"],
	["WORLD-WARM", "WORLD-COLD"],
	["WORLD-HOT", "WORLD-COLD"],
]

func braid_table_add(a: String, b: String) -> Dictionary:
	# Public path: propose the addition through the gate. A DISCARDED
	# proposal (no permitting brick) adds nothing and ledgers nothing
	# as an addition — the gate's decision log records the discard.
	if titan_braid == null:
		return {"ok": false, "reason": "braid not initialized"}
	var receipt: Dictionary = titan_gate("CROSSING_ADD", {"a": a, "b": b})
	if not bool(receipt.get("ok", false)):
		return {"ok": false, "reason": String(receipt.get("reason", "gate refused the addition"))}
	return _braid_table_add_receipt(a, b, receipt)

func _braid_table_add_receipt(a: String, b: String, receipt: Dictionary) -> Dictionary:
	# Consume a gate receipt and grow the table. A missing or refused
	# receipt is refused here and ledgered as BRAID_TABLE_ADD_REFUSED
	# — the table never grows without a receipt.
	if titan_braid == null:
		return {"ok": false, "reason": "braid not initialized"}
	if receipt.is_empty() or not bool(receipt.get("ok", false)) or String(receipt.get("state", "")) != "COMMITTED":
		ledger_append("BRAID_TABLE_ADD_REFUSED", {"a": a, "b": b, "reason": "no committed gate receipt"})
		return {"ok": false, "reason": "no committed gate receipt"}
	var added: Dictionary = titan_braid.add_crossing(a, b)
	if not bool(added.get("ok", false)):
		ledger_append("BRAID_TABLE_ADD_REFUSED", {"a": a, "b": b, "reason": String(added.get("reason", ""))})
		return {"ok": false, "reason": String(added.get("reason", ""))}
	ledger_append("BRAID_TABLE_ADD", {"a": a, "b": b, "key": String(added.get("key", "")), "receipt": {"kind": "CROSSING_ADD", "state": "COMMITTED"}})
	return {"ok": true, "key": String(added.get("key", ""))}

func _bootstrap_braid_table() -> void:
	# New-game bootstrap: the LOD rung crossings (#1) enter the table
	# through the same gated path as any other addition.
	if titan_braid == null:
		return
	titan_braid.reset_added()
	for pair in BRAID_BOOTSTRAP_CROSSINGS:
		braid_table_add(String(pair[0]), String(pair[1]))

func braid_note(a: String, b: String, data: Dictionary = {}) -> Dictionary:
	# Record a crossing in the session braid word WITHOUT ledgering
	# it live. Used by the gate (titan_gate): a pay/spend runs the
	# gate many times per session, and ledgering each crossing live
	# would break the 1:1 money accounting and bloat saves. The word
	# is batched into one BRAID_WORD ledger entry at save (see
	# save_game), so every crossing still reaches the ledger, in
	# order. A QUARANTINE note goes in the word too (marked
	# quarantined) — the hold itself is already on the ledger as
	# COMMIT_QUARANTINED by the caller, so no second live entry is
	# written here.
	if titan_braid == null:
		return {"ok": false, "rule": "braid_not_initialized", "reason": "braid not initialized"}
	var res: Dictionary = titan_braid.classify(a, b)
	if bool(res.get("quarantined", false)):
		braid_word.append({"a": a, "b": b, "rule": "quarantine", "quarantined": true, "data": data, "at": int(Time.get_unix_time_from_system())})
		return res
	if not bool(res.get("ok", false)):
		return res
	braid_word.append({"a": a, "b": b, "rule": String(res.get("rule", "")), "data": data, "at": int(Time.get_unix_time_from_system())})
	return res

func take_npc_intent(npc_id: String, npc_gang: String, npc_pos: Vector3) -> Dictionary:
	# One-shot movement intent for one NPC (consumed at its next
	# retarget): gang members gather toward a watched event, everyone
	# else disperses away from it. Returns {} when nothing is fresh.
	if titan_watcher == null:
		return {}
	return titan_watcher.area_intent_for(npc_id, npc_gang, npc_pos, int(world.get("minutes", 0)))

func evidence_score(cid: String) -> int:
	var score := 0
	for e in ledger:
		var d: Dictionary = e.get("data", {})
		if String(d.get("character", "")) != cid:
			continue
		match String(e.get("type", "")):
			"MONEY_PAY":
				score += 2
			"JOB_SHIFT":
				score += 5
			"JOB_PROMOTION":
				score += 15
			"RANK_EARN":
				score += 10
			"BUSINESS_BOUGHT":
				score += 40
			"CAR_BOUGHT":
				score += 20
			"MISSION_COMPLETE":
				score += 8
			"CHAPTER_COMPLETE":
				score += 25
			"RENT_PAID":
				score += 3
			"CRIME":
				score += 4
			"JAIL_SERVED":
				score += 6
			"BREAKOUT":
				score += 30
	return score

func rank_index(cid: String) -> int:
	var s := evidence_score(cid)
	var idx := 0
	for i in range(GameData.RANK_THRESHOLDS.size()):
		if s >= GameData.RANK_THRESHOLDS[i]:
			idx = i
	return idx

func rank_name(cid: String) -> String:
	return GameData.RANKS[rank_index(cid)]

# ---------------------------------------------------------------- clock
func date_parts_for(total_minutes: int) -> Dictionary:
	var total_days: int = total_minutes / 1440
	var mins_of_day: int = total_minutes % 1440
	var month := 6
	var day := 1
	var remaining := total_days
	while remaining >= DAYS_IN_MONTH[month - 1]:
		remaining -= DAYS_IN_MONTH[month - 1]
		month += 1
		if month > 12:
			month = 1
	day = remaining + 1
	var year := 2015
	if month < 6:
		year = 2016
	return {"year": year, "month": month, "day": day, "hour": mins_of_day / 60, "minute": mins_of_day % 60, "total_days": total_days}

func date_parts() -> Dictionary:
	return date_parts_for(int(world["minutes"]))

func date_string() -> String:
	var d := date_parts()
	return "%04d-%02d-%02d %02d:%02d" % [d["year"], d["month"], d["day"], d["hour"], d["minute"]]

func date_string_for(total_minutes: int) -> String:
	var d := date_parts_for(total_minutes)
	return "%04d-%02d-%02d %02d:%02d" % [d["year"], d["month"], d["day"], d["hour"], d["minute"]]

func chapter() -> int:
	var m: int = date_parts()["month"]
	if m == 6:
		return 1
	if m == 7:
		return 2
	if m == 8 or m == 9:
		return 3
	if m == 10 or m == 11:
		return 4
	return 5

func chapter_name() -> String:
	return GameData.CHAPTERS[chapter() - 1]["name"]

func is_game_over() -> bool:
	return int(world["minutes"]) >= END_MINUTES

func advance_time(minutes: float) -> void:
	var before_chapter := chapter()
	var before_day: int = date_parts()["total_days"]
	world["minutes"] = int(world["minutes"]) + int(minutes)
	var c := active_char()
	# Needs decay.
	c["needs"]["energy"] = clampf(float(c["needs"]["energy"]) - 0.03 * minutes, 0.0, 100.0)
	c["needs"]["hunger"] = clampf(float(c["needs"]["hunger"]) - 0.04 * minutes, 0.0, 100.0)
	c["needs"]["hygiene"] = clampf(float(c["needs"]["hygiene"]) - 0.01 * minutes, 0.0, 100.0)
	# Phone battery drains.
	if bool(c["phone"]["has_phone"]):
		c["phone"]["battery"] = clampf(float(c["phone"]["battery"]) - 0.02 * minutes, 0.0, 100.0)
	# Heat decays when laying low: -1 per 180 quiet minutes. In a hideout
	# (idea 1, third batch) it decays twice as fast; in the library
	# (idea 3, fourth batch) it decays 1.5x — the cops don't look there.
	if int(c["heat"]) > 0 and int(world["minutes"]) - int(world["last_crime_minutes"]) > 180:
		var quiet_blocks: int = (int(world["minutes"]) - int(world["last_crime_minutes"])) / 180
		var decay := quiet_blocks
		var hideout: Dictionary = world.get("hideout", {})
		if not hideout.is_empty() and int(world["minutes"]) < int(hideout.get("until", 0)):
			decay = quiet_blocks * 2
		elif bool(c["flags"].get("inside_library", false)):
			decay = int(float(quiet_blocks) * 1.5)
		c["heat"] = maxi(0, int(c["heat"]) - decay)
		world["last_crime_minutes"] = int(world["minutes"])
	# A search goes cold when its timer runs out: the trail cools, -1 heat.
	if int(c.get("search_until", 0)) > 0 and int(world["minutes"]) >= int(c["search_until"]):
		c["search_until"] = 0
		c["search_zone"] = ""
		c["heat"] = maxi(0, int(c["heat"]) - 1)
		ledger_append("SEARCH_COLD", {"character": active})
		# Endgame branch: the search going cold is step 2 of the what-if.
		_check_endgame_branch("search_cold")
		emit_signal("toast", "The search went cold. Heat %d." % int(c["heat"]))
	# Weather drifts on its own: every 30 game-minutes, roll for a change.
	world["weather_timer"] = int(world.get("weather_timer", 0)) + int(minutes)
	if int(world["weather_timer"]) >= 30:
		world["weather_timer"] = 0
		roll_weather()
	# Rent: every 7 days.
	var after_day: int = date_parts()["total_days"]
	if after_day > before_day:
		world["rent_due_in_days"] = int(world["rent_due_in_days"]) - (after_day - before_day)
		if int(world["rent_due_in_days"]) <= 0:
			_charge_rent()
		# Shops: daily restock + reopen any shop whose closure expired.
		_daily_shop_upkeep(after_day - before_day)
		# Grudges cool slowly: every enemy relationship decays 2/day,
		# silently, for both characters (encyclopedia: NPC memory persists
		# but grudges are not forever).
		for cid in characters:
			var ch: Dictionary = characters[cid]
			var rels: Dictionary = ch.get("relationships", {})
			for nid in rels:
				var r: Dictionary = rels[nid]
				if int(r.get("enemy", 0)) > 0:
					r["enemy"] = maxi(0, int(r["enemy"]) - 2 * (after_day - before_day))
			ch["relationships"] = rels
			# Injuries (idea 9): heal 1 severity per in-game day, waited out.
			var inj: Dictionary = ch.get("injury", {"type": "", "severity": 0})
			if int(inj.get("severity", 0)) > 0:
				inj["severity"] = maxi(0, int(inj["severity"]) - (after_day - before_day))
				if int(inj["severity"]) == 0:
					inj["type"] = ""
				ch["injury"] = inj
	# Chapter change.
	if chapter() != before_chapter:
		ledger_append("CHAPTER_COMPLETE", {"character": active, "chapter": before_chapter, "name": GameData.CHAPTERS[before_chapter - 1]["name"]})
		emit_signal("toast", "Chapter %d — %s" % [chapter(), chapter_name()])
	if is_game_over():
		game_over = true
	emit_signal("time_advanced")
	emit_signal("state_changed")

func _charge_rent() -> void:
	var c := active_char()
	var cost := GameData.RENT_ROOM_WEEKLY if c["home"] == "couch" or c["home"] == "room" else GameData.RENT_FLAT_WEEKLY
	if c["home"] == "couch":
		cost = 0.0  # couch-surfing is free but fragile
	if cost > 0.0:
		if float(c["cash"]) >= cost:
			c["cash"] = float(c["cash"]) - cost
			c["flags"]["rent_paid_once"] = true
			ledger_append("RENT_PAID", {"character": active, "amount": cost, "home": c["home"]})
			emit_signal("toast", "Rent paid: $%.2f" % cost)
		else:
			c["flags"]["rent_debt"] = true
			ledger_append("RENT_MISSED", {"character": active, "amount": cost, "home": c["home"]})
			emit_signal("toast", "Rent missed — you owe $%.2f. Pay it or find a couch." % cost)
	world["rent_due_in_days"] = 7

# ---------------------------------------------------------------- money
func pay(amount: float, reason: String, extra: Dictionary = {}) -> bool:
	if amount <= 0.0 or not is_finite(amount):
		return false
	# TITAN v1.2.0: spine gate first — a DISCARDED proposal pays nothing.
	if not bool(titan_gate("MONEY_PAY", {"amount": amount}).get("ok", false)):
		return false
	var data := {"character": active, "amount": amount, "reason": reason}
	if TrenchesLedger.validate_commit(ledger.size(), "MONEY_PAY", data) != "":
		_quarantine_commit("MONEY_PAY", data, TrenchesLedger.validate_commit(ledger.size(), "MONEY_PAY", data))
		return false
	var c := active_char()
	c["cash"] = float(c["cash"]) + amount
	# Session / records hook (encyclopedia: persistence + local leaderboard).
	var sess: Dictionary = world.get("session", {})
	sess["earned"] = float(sess.get("earned", 0.0)) + amount
	world["session"] = sess
	records["total_earned"] = float(records.get("total_earned", 0.0)) + amount
	records["most_cash"] = maxf(float(records.get("most_cash", 500.0)), float(c["cash"]))
	data["cash_after"] = c["cash"]
	for k in extra:
		data[k] = extra[k]
	ledger_append("MONEY_PAY", data)
	emit_signal("state_changed")
	return true

func spend(amount: float, reason: String, extra: Dictionary = {}) -> bool:
	if amount <= 0.0 or not is_finite(amount):
		return false
	# TITAN v1.2.0: spine gate first — a DISCARDED proposal spends nothing.
	if not bool(titan_gate("MONEY_SPEND", {"amount": amount}).get("ok", false)):
		return false
	var c := active_char()
	if float(c["cash"]) < amount:
		return false
	var data := {"character": active, "amount": amount, "reason": reason}
	if TrenchesLedger.validate_commit(ledger.size(), "MONEY_SPEND", data) != "":
		_quarantine_commit("MONEY_SPEND", data, TrenchesLedger.validate_commit(ledger.size(), "MONEY_SPEND", data))
		return false
	c["cash"] = float(c["cash"]) - amount
	data["cash_after"] = c["cash"]
	for k in extra:
		data[k] = extra[k]
	ledger_append("MONEY_SPEND", data)
	emit_signal("state_changed")
	return true

# ---------------------------------------------------------------- pocket / banked / loot
func deposit(amount: float) -> Dictionary:
	# Pocket cash -> banked cash (ATM). Banked money is safe from a
	# shakedown; it is NOT loot and it is NOT the other character's.
	if amount <= 0.0 or not is_finite(amount):
		return {"ok": false, "msg": "Deposit what?"}
	var c := active_char()
	if float(c["cash"]) < amount:
		return {"ok": false, "msg": "You only have $%.2f on you." % float(c["cash"])}
	var data := {"character": active, "amount": amount}
	# TITAN v1.2.0: spine gate before the ledgered deposit.
	var gate := titan_gate("MONEY_BANKED", {"amount": amount})
	if not bool(gate.get("ok", false)):
		return {"ok": false, "msg": "The spine refused the deposit (%s)." % String(gate.get("reason", ""))}
	var check := ledger_append_checked("MONEY_BANKED", data)
	if not bool(check.get("ok", false)):
		return {"ok": false, "msg": "The ledger refused the deposit (%s)." % String(check.get("reason", ""))}
	c["cash"] = float(c["cash"]) - amount
	c["banked"] = float(c.get("banked", 0.0)) + amount
	emit_signal("state_changed")
	return {"ok": true, "msg": "Deposited $%.2f. Banked: $%.2f." % [amount, float(c["banked"])]}

func withdraw(amount: float) -> Dictionary:
	# Banked cash -> pocket cash (ATM).
	if amount <= 0.0 or not is_finite(amount):
		return {"ok": false, "msg": "Withdraw what?"}
	var c := active_char()
	if float(c.get("banked", 0.0)) < amount:
		return {"ok": false, "msg": "You only have $%.2f banked." % float(c.get("banked", 0.0))}
	var data := {"character": active, "amount": amount}
	# TITAN v1.2.0: spine gate before the ledgered withdrawal.
	var gate := titan_gate("MONEY_WITHDRAWN", {"amount": amount})
	if not bool(gate.get("ok", false)):
		return {"ok": false, "msg": "The spine refused the withdrawal (%s)." % String(gate.get("reason", ""))}
	var check := ledger_append_checked("MONEY_WITHDRAWN", data)
	if not bool(check.get("ok", false)):
		return {"ok": false, "msg": "The ledger refused the withdrawal (%s)." % String(check.get("reason", ""))}
	c["banked"] = float(c.get("banked", 0.0)) - amount
	c["cash"] = float(c["cash"]) + amount
	emit_signal("state_changed")
	return {"ok": true, "msg": "Withdrew $%.2f. Pocket: $%.2f." % [amount, float(c["cash"])]}

func fence_cut() -> float:
	# The fence's cut grows with the heat: 15% clean, up to 45% at 6 stars.
	# The New Year's resolution "get rich" cuts it 5% (idea 20, third batch).
	var cut := clampf(0.15 + 0.05 * float(wanted_stars()), 0.15, 0.45)
	if String(world.get("resolution", "")) == "get_rich":
		cut = maxf(0.10, cut - 0.05)
	return cut

func fence_loot() -> Dictionary:
	# Unfenced loot -> clean pocket cash at the fence (Pulaski Pawn).
	# The fence takes its cut; the rest is yours, ledgered.
	var c := active_char()
	var gross := float(c.get("loot", 0.0))
	if gross <= 0.0:
		return {"ok": false, "msg": "No unfenced loot to move."}
	var cut := fence_cut()
	var clean := roundf(gross * (1.0 - cut) * 100.0) / 100.0
	var data := {"character": active, "gross": gross, "cut": cut, "clean": clean}
	# TITAN v1.2.0: spine gate before the ledgered fence.
	var gate := titan_gate("LOOT_FENCED", {"amount": clean})
	if not bool(gate.get("ok", false)):
		return {"ok": false, "msg": "The spine refused the fence (%s)." % String(gate.get("reason", ""))}
	var check := ledger_append_checked("LOOT_FENCED", data)
	if not bool(check.get("ok", false)):
		return {"ok": false, "msg": "The ledger refused the fence (%s)." % String(check.get("reason", ""))}
	c["loot"] = 0.0
	c["cash"] = float(c["cash"]) + clean
	emit_signal("state_changed")
	return {"ok": true, "msg": "Fenced $%.2f of loot — the cut was %.0f%%, you keep $%.2f clean." % [gross, cut * 100.0, clean]}

func buy_item(business_id: String, item_id: String) -> Dictionary:
	var item := GameData.item_by_id(item_id)
	if item.is_empty():
		return {"ok": false, "msg": "No such item."}
	if not shops.has(business_id):
		return {"ok": false, "msg": "No such shop."}
	if not shop_is_open(business_id):
		return {"ok": false, "msg": "%s is closed right now." % GameData.business_by_id(business_id)["name"]}
	if not can_shop_at(business_id):
		return {"ok": false, "msg": "The owner won't serve you — you wronged them. Make it right first."}
	var shop: Dictionary = shops[business_id]
	var stock: Dictionary = shop["stock"]
	if int(stock.get(item_id, 0)) <= 0:
		return {"ok": false, "msg": "%s is out of stock." % item["name"]}
	var c := active_char()
	# Friends get a better price at their shop (friendship >= 50 = 10% off);
	# an enemy owner marks everything up 10% (grudge pricing). Dynamic
	# prices (idea 5): heat + district demand + turf discount, live.
	var price := float(item["price"]) * (1.0 - friend_discount(business_id) + enemy_markup(business_id)) * price_modifier(business_id)
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "You can't afford %s ($%.2f). You have $%.2f." % [item["name"], price, float(c["cash"])]}
	# TITAN v1.2.0: spine gate for the inventory change (buy), before payment.
	var gate := titan_gate("ITEM_BUY", {"amount": price, "business": business_id, "item": item_id})
	if not bool(gate.get("ok", false)):
		return {"ok": false, "msg": "The spine refused the purchase (%s)." % String(gate.get("reason", ""))}
	if not spend(price, "buy " + item_id, {"business": business_id, "item": item_id}):
		return {"ok": false, "msg": "Payment failed."}
	stock[item_id] = int(stock[item_id]) - 1
	shop["cash"] = float(shop["cash"]) + price
	_apply_item_effect(item)
	return {"ok": true, "msg": "Bought %s for $%.2f." % [item["name"], price]}

func _apply_item_effect(item: Dictionary) -> void:
	var c := active_char()
	match String(item.get("kind", "")):
		"food":
			c["needs"]["hunger"] = clampf(float(c["needs"]["hunger"]) + float(item.get("hunger", 0)), 0.0, 100.0)
		"clothes":
			c["skills"]["appearance"] = maxi(1, int(c["skills"]["appearance"]) + int(item.get("appearance", 0)))
			c["inventory"].append(item["id"])
		"service":
			if item.has("hygiene"):
				c["needs"]["hygiene"] = clampf(float(c["needs"]["hygiene"]) + float(item["hygiene"]), 0.0, 100.0)
		"weapon":
			# Gun-shop item ids are suffixed ("pistol_gun"); the pawn ids
			# are the bare weapon ids. Both map to the same weapon slot.
			var wid := String(item["id"]).replace("_gun", "")
			if c["weapons"].has(wid):
				c["weapons"][wid]["owned"] = true
				if wid == "pistol":
					c["weapons"]["pistol"]["mag"] = 12
		"ammo":
			# Ammo routes by the item's weapon + rounds fields (gun-shop
			# ammo_shotgun / ammo_rifle / ammo_smg), not always the pistol.
			var awid := String(item.get("weapon", "pistol"))
			var rounds := int(item.get("rounds", 12))
			if c["weapons"].has(awid) and bool(c["weapons"][awid].get("owned", false)):
				c["weapons"][awid]["reserve"] = int(c["weapons"][awid]["reserve"]) + rounds
			elif awid == "pistol" and not bool(c["weapons"]["pistol"].get("owned", false)):
				c["weapons"]["pistol"]["reserve"] = int(c["weapons"]["pistol"]["reserve"]) + rounds
		"attachment":
			# The silencer (Iron & Lead): silenced shots raise no heat
			# from the shot itself and lower detection. See Weapons.
			if item["id"] == "silencer":
				c["weapons"]["silencer"] = true
		"outfit":
			# Buying an outfit adds it to the owned wardrobe, then wears it
			# right away: one system, and the fresh look sheds the
			# outfit/face heat clue.
			var oid := String(item.get("outfit", "street"))
			var owned: Array = c.get("owned_outfits", ["street"])
			if not owned.has(oid):
				owned.append(oid)
			c["owned_outfits"] = owned
			change_outfit(oid)
		"phone":
			c["phone"]["has_phone"] = true
			c["phone"]["battery"] = 100.0
		_:
			c["inventory"].append(item["id"])

# ---------------------------------------------------------------- shops: open / close / rob / restock
func shop_is_open(business_id: String) -> bool:
	var shop: Dictionary = shops.get(business_id, {})
	if shop.is_empty():
		return true
	_apply_shop_reopens()
	if not bool(shop.get("open", true)):
		return false
	return int(shop.get("closed_until", 0)) == 0

func shop_closed_until(business_id: String) -> int:
	var shop: Dictionary = shops.get(business_id, {})
	return int(shop.get("closed_until", 0))

func _restock_shop(business_id: String, amount: int, full: bool = false) -> void:
	var shop: Dictionary = shops.get(business_id, {})
	if shop.is_empty():
		return
	var stock: Dictionary = shop.get("stock", {})
	for it in GameData.items_for_business(business_id):
		var max_stock := 4 if it["id"] == "work_boots" else 8
		var cur := int(stock.get(it["id"], 0))
		stock[it["id"]] = max_stock if full else mini(max_stock, cur + amount)

func _apply_shop_reopens() -> void:
	# A shop whose 3-day closure has expired reopens with a full restock.
	# Called lazily from shop_is_open and on day change, so a v1.0 save
	# (no closed_until key) can never get stuck closed.
	for bid in shops:
		var shop: Dictionary = shops[bid]
		var until := int(shop.get("closed_until", 0))
		if until > 0 and int(world["minutes"]) >= until:
			shop["open"] = true
			shop["closed_until"] = 0
			_restock_shop(bid, 0, true)
			ledger_append("SHOP_REOPENED", {"business": bid})

func _daily_shop_upkeep(days_passed: int) -> void:
	var after_day: int = int(date_parts()["total_days"])
	var before_day: int = after_day - days_passed
	for bid in shops:
		var shop: Dictionary = shops[bid]
		var until := int(shop.get("closed_until", 0))
		if until > 0 and int(world["minutes"]) >= until:
			shop["open"] = true
			shop["closed_until"] = 0
			_restock_shop(bid, 0, true)
			ledger_append("SHOP_REOPENED", {"business": bid})
		elif bool(shop.get("open", true)):
			_restock_shop(bid, 2 * days_passed)
	# Stock market ticks once a day (encyclopedia: economy).
	stock_tick(days_passed)
	# Stash raids (idea 11): at heat >= 4 the cops may raid a stash.
	# A lookout (favor) warns first; security level 1+ holds the door.
	if int(active_char()["heat"]) >= 4:
		var stashes: Dictionary = world.get("stashes", {})
		var targets: Array = []
		for sid in stashes:
			if float(stashes[sid]) > 0.0:
				targets.append(sid)
		if not targets.is_empty() and randf() < 0.30 * float(days_passed):
			var sid: String = targets[randi() % targets.size()]
			if bool(active_char()["flags"].get("lookout_active", false)):
				active_char()["flags"]["lookout_active"] = false
				ledger_append("RAID_WARNED", {"character": active, "safehouse": sid})
				emit_signal("toast", "Your lookout warns you — the cops are coming for the %s stash. You move it in time." % sid)
			elif safehouse_upgrade_level(sid, "security") >= 1:
				ledger_append("RAID_BLOCKED", {"character": active, "safehouse": sid})
				emit_signal("toast", "The cops came for the %s stash — the reinforced door held." % sid)
			else:
				var held := float(stashes[sid])
				var lost := roundf(held * 0.5 * 100.0) / 100.0
				stashes[sid] = held - lost
				world["stashes"] = stashes
				ledger_append("STASH_RAID", {"character": active, "safehouse": sid, "lost": lost})
				emit_signal("toast", "Raid on the %s stash — $%.2f gone." % [sid, lost])
	# Tags (idea 17): rivals paint over the player's tag in a district
	# they hold, once a day.
	var tags: Dictionary = world.get("tags", {})
	var changed := false
	for did in tags.keys():
		var holder := turf_holder(did)
		if holder != "" and holder != String(active_char().get("gang", "")):
			tags.erase(did)
			changed = true
			ledger_append("TAG_PAINTED_OVER", {"character": active, "district": did, "by": holder})
	if changed:
		world["tags"] = tags
		emit_signal("toast", "A rival gang painted over your tag.")
	# Rumors (idea 10): a rumor fades after a day unless it is fed.
	var rumors: Array = world.get("rumors", [])
	var kept: Array = []
	for r in rumors:
		var rd: Dictionary = r
		if int(world["minutes"]) - int(rd.get("at", 0)) < 1440:
			kept.append(rd)
	world["rumors"] = kept
	# Property income: $60/day per business the player owns, credited to
	# the owning character (the business is bought per character).
	for bid in shops:
		if owns_business(bid):
			var c := active_char()
			# Owning the garage (idea 16) pays $100/day — fixing cars.
			var daily := 100.0 if bid == "carshop" else 60.0
			# The player's own store markup (idea 2, fourth batch) scales
			# the income; the "own the block" resolution adds 10%.
			daily *= 1.0 + float(c["flags"].get("markup_" + bid, 0.0))
			if String(world.get("resolution", "")) == "own_block":
				daily *= 1.10
			c["cash"] = float(c["cash"]) + daily * float(days_passed)
			ledger_append("BUSINESS_INCOME", {"character": active, "business": bid, "amount": daily * float(days_passed)})
	# The numbers (idea 20, fourth batch): the winning number is drawn
	# at the end of the day; a hit pays $50.
	var plays: Array = world.get("numbers_plays", [])
	if not plays.is_empty():
		var win := randi_range(1, 10)
		for p in plays:
			var pd: Dictionary = p
			if int(pd.get("day", -1)) == before_day and int(pd.get("pick", 0)) == win:
				pay(50.0, "numbers win")
				ledger_append("NUMBERS_WIN", {"character": active, "pick": win})
				emit_signal("toast", "The numbers hit %d — you win $50!" % win)
		world["numbers_plays"] = []
	# The community fund (idea 16, fourth batch): neighbors pool $10/day
	# when the block is healthy (health >= 60).
	if int(world.get("block_health", 50)) >= 60:
		world["community_fund"] = float(world.get("community_fund", 0.0)) + 10.0 * float(days_passed)
	# Letters (idea 18, third batch): a threat, thanks, a tip, or a love
	# letter waits in the safehouse mailbox (one a day, at most).
	if randf() < 0.5:
		var letters: Array = world.get("letters", [])
		var kinds := ["threat", "thanks", "tip", "love"]
		var kind: String = kinds[randi() % kinds.size()]
		var text := ""
		match kind:
			"threat":
				text = "Stay off our block. — The Vipers"
			"thanks":
				text = "Thanks for the help with the light. The kids can play out again. — Mrs. Alvarez"
			"tip":
				text = "The cops are watching the canal tonight. Don't be stupid. — A friend"
			"love":
				text = "I was thinking about you. Come by when the sun goes down. — M"
		letters.append({"from": "mailbox", "kind": kind, "text": text, "day": after_day, "read": false})
		world["letters"] = letters
		emit_signal("toast", "A letter waits in your safehouse mailbox.")

func rob_shop(business_id: String, witnessed: bool, style: String = "stealth", use_car: bool = false) -> Dictionary:
	var shop: Dictionary = shops.get(business_id, {})
	if shop.is_empty():
		return {"ok": false, "msg": "No such shop."}
	if not shop_is_open(business_id):
		return {"ok": false, "msg": "Already closed — nothing to take."}
	var till := float(shop.get("cash", 0.0))
	if till <= 0.0:
		return {"ok": false, "msg": "The till is empty. Nothing worth taking."}
	var loud := style == "loud"
	# Stealth takes half the till; loud takes it all — but the take is
	# UNFENCED loot either way. It only becomes clean pocket cash at the
	# fence (Pulaski Pawn), minus the fence's heat-dependent cut.
	var take := till if loud else till * 0.5
	take = roundf(take * 100.0) / 100.0
	# Heist plan: if a heist was planned on this shop, the crew takes 40%
	# of the take (2 crew if the player is in a gang; a lone job has no
	# crew and no cut). The plan is consumed by the robbery either way.
	var plan: Dictionary = world.get("heist_plan", {})
	if String(plan.get("business", "")) == business_id:
		if int(plan.get("crew", 0)) > 0:
			var crew_cut := roundf(take * 0.4 * 100.0) / 100.0
			take = roundf((take - crew_cut) * 100.0) / 100.0
			ledger_append("HEIST_CREW_CUT", {"character": active, "business": business_id, "crew_cut": crew_cut})
		world["heist_plan"] = {}
	var rob_data := {"character": active, "business": business_id, "amount": take}
	if TrenchesLedger.validate_commit(ledger.size(), "SHOP_ROBBED", rob_data) != "":
		_quarantine_commit("SHOP_ROBBED", rob_data, TrenchesLedger.validate_commit(ledger.size(), "SHOP_ROBBED", rob_data))
		return {"ok": false, "msg": "The ledger refused the robbery. Nothing taken."}
	shop["cash"] = 0.0
	shop["open"] = false
	shop["closed_until"] = int(world["minutes"]) + 3 * 1440
	var c := active_char()
	c["loot"] = float(c.get("loot", 0.0)) + take
	ledger_append("SHOP_ROBBED", {"character": active, "business": business_id, "amount": take, "style": style, "unfenced": true})
	ledger_append("SHOP_CLOSED", {"character": active, "business": business_id, "closed_until": int(shop["closed_until"])})
	var clues: Array = []
	if loud:
		# The alarm goes off whether or not anyone is watching: +2 stars.
		add_heat(2, "robbery alarm")
		clues.append("cctv")
		# The CCTV logged it even with no witness — but the +2 alarm heat
		# already covers it, so the clue itself adds no extra heat here.
		add_clue("cctv", false)
	if witnessed:
		clues.append("face")
		if loud:
			clues.append("weapon")
	if use_car:
		clues.append("plate")
	var res := record_crime("robbery", witnessed, clues)
	# v1.5.0 #2 — the robbery is observed as a crime event: the Ω is
	# "whether anyone saw it", resolved only by a firsthand witness
	# receipt (WITNESS_REMEMBERS for "robbery"), never by hearsay.
	abc_observe("crime", {"actor": active, "other": "robbery", "relationship": {"friend": 0, "enemy": 0}, "observation": "inferred", "context": "robbed " + business_id, "facts": [], "unknowns": ["whether anyone saw it"]})
	# The owner remembers: robbing their shop makes them an enemy.
	var owner := owner_npc_id_for(business_id)
	if owner != "":
		bond(owner, "enemy", 25)
	# Endgame branch: a loud robbery is step 1 of the what-if chain.
	if loud:
		_check_endgame_branch("loud_rob")
	emit_signal("state_changed")
	if loud:
		return {"ok": true, "msg": "Loud take: $%.2f in unfenced loot — the alarm is up, +2 stars. Fence it at Pulaski Pawn. %s" % [take, String(res.get("msg", ""))]}
	return {"ok": true, "msg": "Quiet take: $%.2f in unfenced loot. Fence it at Pulaski Pawn. %s" % [take, String(res.get("msg", ""))]}

# ---------------------------------------------------------------- character switch
func switch_character() -> Dictionary:
	var other := other_id()
	var c := active_char()
	if not bool(c["alive"]):
		return {"ok": false, "msg": "That character's run is over."}
	if bool(jail["in_jail"]):
		return {"ok": false, "msg": "You can't switch while in jail."}
	active = other
	ledger_append("CHARACTER_SWITCH", {"character": active, "from": c["id"]})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Now playing %s." % characters[active]["name"]}

# ---------------------------------------------------------------- jobs
func can_take_job(job_id: String) -> Dictionary:
	var job := GameData.job_by_id(job_id)
	var c := active_char()
	var req: Dictionary = job.get("req", {})
	if req.has("strength") and int(c["skills"]["strength"]) < int(req["strength"]):
		return {"ok": false, "msg": "Needs Strength %d. Train at the gym." % int(req["strength"])}
	if bool(req.get("car", false)) and String(c["car"]) == "":
		return {"ok": false, "msg": "Needs a car."}
	if bool(req.get("record_clean", false)) and int(c["record"]["arrests"]) > 0:
		return {"ok": false, "msg": "Needs a clean record."}
	if bool(req.get("reference", false)) and c["references"].is_empty():
		return {"ok": false, "msg": "Needs a reference — finish shifts somewhere first."}
	if bool(req.get("clothes", false)) and int(c["skills"]["appearance"]) < 8:
		return {"ok": false, "msg": "Needs decent clothes — buy a jacket."}
	if String(c["job"]) == job_id:
		return {"ok": false, "msg": "You already work there."}
	return {"ok": true, "msg": "Hired."}

func take_job(job_id: String) -> Dictionary:
	var check := can_take_job(job_id)
	if not bool(check["ok"]):
		return check
	# TITAN v1.2.0: spine gate for mission/job acceptance.
	var gate := titan_gate("JOB_TAKE", {"job": job_id})
	if not bool(gate.get("ok", false)):
		return {"ok": false, "msg": "The spine refused the job (%s)." % String(gate.get("reason", ""))}
	active_char()["job"] = job_id
	ledger_append("JOB_TAKEN", {"character": active, "job": job_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Hired: %s." % GameData.job_by_id(job_id)["title"]}

func finish_shift(job_id: String, tasks_done: int, tasks_total: int) -> Dictionary:
	# TITAN v1.2.0: spine gate for mission/job completion, before any mutation.
	var gate := titan_gate("JOB_SHIFT", {"job": job_id})
	if not bool(gate.get("ok", false)):
		return {"ok": false, "msg": "The spine refused the shift (%s)." % String(gate.get("reason", ""))}
	var job := GameData.job_by_id(job_id)
	var c := active_char()
	var wage := float(job["wage"])
	if String(job_id) == "mechanic" and int(c["shifts_worked"]) > 10:
		wage = float(job.get("grows_to", wage))
	var gross := wage * float(job["shift_hours"])
	if bool(job.get("tips", false)):
		gross += 8.0
	if tasks_done < tasks_total:
		gross *= 0.6  # sloppy shift, short pay
	pay(gross, "shift " + job_id, {"job": job_id, "tasks": "%d/%d" % [tasks_done, tasks_total]})
	c["shifts_worked"] = int(c["shifts_worked"]) + 1
	c["paths"]["worker"] = int(c["paths"]["worker"]) + 1
	# Career ladder (idea 3): track shifts per rung; a rung's threshold
	# promotes the player. Favors (idea 3): a finished shift earns 1 favor
	# every 3rd shift — the block owes you one.
	var rung_before := String(career_rung()["rung"])
	c["flags"]["shifts_" + job_id] = int(c["flags"].get("shifts_" + job_id, 0)) + 1
	if int(c["shifts_worked"]) % 3 == 0:
		earn_favor(1, "shift " + job_id)
	check_career_promotion(rung_before)
	# Bondsman debt (idea 2): a bondsman-work shift pays the debt first.
	if job_id == "bondsman_work" and float(world.get("bondsman_debt", 0.0)) > 0.0:
		var debt := float(world["bondsman_debt"])
		var paid := minf(gross, debt)
		world["bondsman_debt"] = debt - paid
		ledger_append("BOND_DEBT_PAID", {"character": active, "amount": paid})
	# Working a shift builds trust with the employer (friendship +5).
	var owner := owner_npc_id_for(String(job.get("business", "")))
	if owner != "":
		bond(owner, "friend", 5)
	if int(c["shifts_worked"]) >= 3 and not c["references"].has(job_id):
		c["references"].append(job_id)
		ledger_append("JOB_REFERENCE", {"character": active, "job": job_id})
	ledger_append("JOB_SHIFT", {"character": active, "job": job_id, "pay": gross, "tasks": "%d/%d" % [tasks_done, tasks_total]})
	c["needs"]["energy"] = clampf(float(c["needs"]["energy"]) - 25.0, 0.0, 100.0)
	c["needs"]["hunger"] = clampf(float(c["needs"]["hunger"]) - 20.0, 0.0, 100.0)
	advance_time(float(job["shift_hours"]) * 60.0)
	emit_signal("state_changed")
	return {"ok": true, "msg": "Shift done. Paid $%.2f." % gross}

func miss_shift() -> void:
	var c := active_char()
	c["noshows"] = int(c["noshows"]) + 1
	ledger_append("JOB_NOSHOW", {"character": active, "job": c["job"], "count": c["noshows"]})
	if int(c["noshows"]) >= 3 and String(c["job"]) != "":
		var fired_job: String = c["job"]
		c["fired"].append(fired_job)
		c["job"] = ""
		ledger_append("JOB_FIRED", {"character": active, "job": fired_job, "reason": "3 no-shows"})
		emit_signal("toast", "Fired from %s — three no-shows." % GameData.job_by_id(fired_job)["title"])
	emit_signal("state_changed")

# ---------------------------------------------------------------- heat / crime / police
func wanted_stars() -> int:
	# 0-6 wanted stars, read straight off heat.
	return clampi(int(active_char()["heat"]), 0, 6)

func lifestyle_tier() -> String:
	# Lifestyle, recomputed from what the character actually holds
	# (pocket + banked). Loot does not count — it is not clean yet.
	var c := active_char()
	var wealth := float(c["cash"]) + float(c.get("banked", 0.0))
	if wealth < 100.0:
		return "Broke"
	if wealth <= 500.0:
		return "Getting by"
	if wealth < 2000.0:
		return "Stable"
	if wealth < 10000.0:
		return "Comfortable"
	return "Ballin'"

func add_heat(stars: int, reason: String) -> void:
	var c := active_char()
	c["heat"] = clampi(int(c["heat"]) + stars, 0, 6)
	world["last_crime_minutes"] = int(world["minutes"])
	ledger_append("HEAT", {"character": active, "heat": c["heat"], "reason": reason})
	emit_signal("state_changed")

func add_clue(clue_id: String, raise_heat: bool = true) -> bool:
	# A heat clue is one thing the police KNOW: "cctv" (a camera logged
	# it), "face" (someone saw your face), "outfit" (your clothes were
	# seen), "weapon" (your gun/knife was seen), "plate" (your car's
	# plate was seen). A clue already on file is not logged twice. Each
	# fresh clue extends the active search by 15 minutes (30 minimum).
	var c := active_char()
	var clues: Array = c.get("clues", [])
	if clues.has(clue_id):
		return false
	clues.append(clue_id)
	c["clues"] = clues
	# Clues drive heat: every fresh clue the police log is +1 heat.
	# (The loud-robbery alarm already adds +2, so it logs cctv with
	# raise_heat=false to avoid double-counting the same alarm.)
	if raise_heat:
		c["heat"] = clampi(int(c["heat"]) + 1, 0, 6)
	if clue_id == "face":
		c["masked"] = false  # seen face means the mask is off / useless
	var now := int(world["minutes"])
	c["search_until"] = maxi(int(c.get("search_until", 0)), now + 30) + 15
	c["search_zone"] = current_district
	ledger_append("CLUE_LOGGED", {"character": active, "clue": clue_id, "zone": current_district})
	emit_signal("state_changed")
	return true

func shed_clue(clue_id: String) -> Dictionary:
	# Shed one clue and the trail cools a little: -1 heat. Mask up sheds
	# "face", a fresh outfit sheds "outfit", swapping the car sheds
	# "plate". Laying low sheds nothing by itself — time does that.
	var c := active_char()
	var clues: Array = c.get("clues", [])
	if not clues.has(clue_id):
		return {"ok": false, "msg": "No such clue on you."}
	clues.erase(clue_id)
	c["clues"] = clues
	c["heat"] = maxi(0, int(c["heat"]) - 1)
	if clues.is_empty():
		c["search_until"] = 0
		c["search_zone"] = ""
	ledger_append("CLUE_SHED", {"character": active, "clue": clue_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Trail cooled. Heat %d." % int(c["heat"])}

func mask_up() -> Dictionary:
	# Mask up: they won't see your face now. Sheds a "face" clue if one
	# is on file (and cools the trail), but works pre-emptively too.
	active_char()["masked"] = true
	var res := shed_clue("face")
	if bool(res.get("ok", false)):
		return {"ok": true, "msg": "Mask up. Face clue shed. Heat %d." % int(active_char()["heat"])}
	return {"ok": true, "msg": "Mask up. They won't see your face now."}

func buy_outfit(outfit_id: String) -> Dictionary:
	# Buy an outfit at the clothing shop (or wear one you own). Wearing
	# it changes the look AND sheds the outfit/face clue (one system).
	var c := active_char()
	var o := GameData.outfit_by_id(outfit_id)
	if o.is_empty():
		return {"ok": false, "msg": "No such outfit."}
	var owned: Array = c.get("owned_outfits", [])
	if not owned.has(outfit_id):
		var price := float(o.get("price", 0.0))
		if float(c["cash"]) < price:
			return {"ok": false, "msg": "The %s fit is $%.2f. You have $%.2f." % [String(o["name"]), price, float(c["cash"])]}
		if not spend(price, "buy outfit " + outfit_id):
			return {"ok": false, "msg": "Payment failed."}
		owned.append(outfit_id)
		c["owned_outfits"] = owned
		ledger_append("OUTFIT_BOUGHT", {"character": active, "outfit": outfit_id, "price": price})
	return change_outfit(outfit_id)

func repair_stored_car(index: int) -> Dictionary:
	# Repair a stored car ($1.50 per damage point, clean cash).
	var c := active_char()
	var stored: Array = c.get("stored_cars", [])
	if index < 0 or index >= stored.size():
		return {"ok": false, "msg": "No such stored car."}
	var entry: Dictionary = stored[index]
	var cost := float(entry.get("damage", 0.0)) * 1.5
	if cost <= 0.0:
		return {"ok": false, "msg": "That car is already clean."}
	if float(c["cash"]) < cost:
		return {"ok": false, "msg": "Repair is $%.2f. You have $%.2f." % [cost, float(c["cash"])]}
	if not spend(cost, "repair stored car"):
		return {"ok": false, "msg": "Payment failed."}
	entry["damage"] = 0.0
	stored[index] = entry
	c["stored_cars"] = stored
	ledger_append("CAR_REPAIRED", {"character": active, "car": String(entry.get("car_id", "")), "cost": cost})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Repaired for $%.2f. Good as new." % cost}

func change_outfit(outfit_id := "") -> Dictionary:
	# Change outfit (safe-house wardrobe or the clothing shop): one
	# system, two places to use it. A fresh look sheds the outfit clue
	# and the face clue — they can't pick you out of the crowd in it.
	var c := active_char()
	if outfit_id != "" and not GameData.outfit_by_id(outfit_id).is_empty():
		c["outfit"] = outfit_id
	var shed_o := shed_clue("outfit")
	var shed_f := shed_clue("face")
	if bool(shed_o.get("ok", false)) or bool(shed_f.get("ok", false)):
		return {"ok": true, "msg": "New fit. The trail cools. Heat %d." % int(c["heat"])}
	return {"ok": true, "msg": "Changed into the %s fit." % String(c.get("outfit", "street"))}

func swap_vehicle() -> Dictionary:
	return shed_clue("plate")

func decay_search_extra(minutes: float) -> void:
	# Leaving the search zone burns the search timer down faster.
	var c := active_char()
	if int(c.get("search_until", 0)) > 0:
		c["search_until"] = maxi(0, int(c["search_until"]) - int(minutes))

func record_crime(crime_id: String, witnessed: bool, clues: Array = []) -> Dictionary:
	var crime: Dictionary = GameData.CRIMES[crime_id]
	var c := active_char()
	c["paths"]["hustler"] = int(c["paths"]["hustler"]) + 1
	var sess: Dictionary = world.get("session", {})
	sess["crimes"] = int(sess.get("crimes", 0)) + 1
	world["session"] = sess
	if witnessed:
		add_heat(int(crime["heat"]), crime_id)
		for clue in clues:
			add_clue(String(clue))
		ledger_append("CRIME", {"character": active, "crime": crime_id, "witnessed": true})
		return {"ok": true, "msg": "Someone saw that. Heat is now %d." % int(c["heat"])}
	ledger_append("CRIME", {"character": active, "crime": crime_id, "witnessed": false})
	return {"ok": true, "msg": "Nobody saw it — this time."}

# ---------------------------------------------------------------- police station: fines + surrender
func pay_fine() -> Dictionary:
	# Pay a fine at the police desk: clean cash, scaled by stars. Pays
	# the whole heat down and clears the clues + the active search.
	var stars := wanted_stars()
	if stars <= 0:
		return {"ok": false, "msg": "You're clean — no fine to pay."}
	var cost := 50.0 * float(stars)
	var c := active_char()
	if float(c["cash"]) < cost:
		return {"ok": false, "msg": "The fine is $%.2f. You have $%.2f." % [cost, float(c["cash"])]}
	if not spend(cost, "police fine", {"stars": stars}):
		return {"ok": false, "msg": "Payment failed."}
	c["heat"] = 0
	c["clues"] = []
	c["search_until"] = 0
	c["search_zone"] = ""
	ledger_append("FINE_PAID", {"character": active, "amount": cost, "stars": stars})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Fine paid ($%.2f). You're clean — for now." % cost}

# ---------------------------------------------------------------- weather (clear / cloudy / rain / clearing)
func set_weather(w: String) -> void:
	# Weather states (23:29 CST, idea 6 — WEATHER THAT CHANGES PLAY):
	# clear, cloudy, rain, clearing, fog (cuts police detection to 15m),
	# heatwave (thins pedestrians), snow (winter, from the real-date
	# system — grip 0.7, the snow-day event).
	if w in ["clear", "cloudy", "rain", "clearing", "fog", "heatwave", "snow"]:
		world["weather"] = w
		world["weather_timer"] = 0
		emit_signal("state_changed")

func roll_weather() -> void:
	# Weather drifts on its own: mostly holds, sometimes turns. The
	# season (from the real date) weights it: winter can snow, summer can
	# heatwave, fog rolls in at night.
	var cur := String(world.get("weather", "clear"))
	var roll := randf()
	var next := cur
	var season := RealTimeScript.season()
	match cur:
		"clear":
			if roll < 0.25:
				next = "cloudy"
			elif roll < 0.32:
				next = "rain"
			elif roll < 0.36 and season == "summer":
				next = "heatwave"
			elif roll < 0.38 and season == "winter":
				next = "snow"
		"cloudy":
			if roll < 0.30:
				next = "rain"
			elif roll < 0.55:
				next = "clear"
			elif roll < 0.60:
				next = "fog"
		"rain":
			if roll < 0.45:
				next = "clearing"
			elif roll < 0.55:
				next = "cloudy"
		"clearing":
			if roll < 0.70:
				next = "clear"
		"fog":
			if roll < 0.60:
				next = "clear"
		"heatwave":
			if roll < 0.50:
				next = "clear"
		"snow":
			if roll < 0.50:
				next = "cloudy"
	if next != cur:
		world["weather"] = next
		ledger_append("WEATHER", {"weather": next})
		emit_signal("toast", "Weather: %s." % next.capitalize())
		emit_signal("state_changed")

func weather_grip() -> float:
	# Rain makes the asphalt slick: a small, noticeable grip loss.
	# Snow is worse (0.7) — the snow-day event.
	match String(world.get("weather", "clear")):
		"rain":
			return 0.85
		"snow":
			return 0.7
	return 1.0

func weather_darkness() -> float:
	# How much the clouds darken the sky (0 = clear).
	match String(world.get("weather", "clear")):
		"cloudy":
			return 0.25
		"rain":
			return 0.50
		"clearing":
			return 0.15
		"fog":
			return 0.35
		"snow":
			return 0.30
		"heatwave":
			return -0.10
	return 0.0

# ---------------------------------------------------------------- garages + car shop + customization
func stored_car_new(car_id: String, garage_id: String) -> Dictionary:
	var cd := GameData.car_by_id(car_id)
	return {"car_id": car_id, "name": String(cd.get("name", car_id)), "color": "c8c8c8", "finish": "gloss", "damage": 0.0, "fuel": float(cd.get("fuel_cap", 12.0)), "garage": garage_id, "rims": "stock", "hydraulics": false, "upgrades": {"engine": 0, "brakes": 0, "handling": 0}}

func store_car(car_data: Dictionary, garage_id: String) -> Dictionary:
	# Park the current car in a garage. It stays there, saved, until
	# retrieved. Cap: 6 stored cars per character.
	var c := active_char()
	var stored: Array = c.get("stored_cars", [])
	if stored.size() >= 6:
		return {"ok": false, "msg": "Both garages are full (6 cars)."}
	var entry: Dictionary = car_data.duplicate(true)
	entry["garage"] = garage_id
	stored.append(entry)
	c["stored_cars"] = stored
	ledger_append("CAR_STORED", {"character": active, "car": String(entry.get("car_id", "")), "garage": garage_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Stored in the %s garage." % GameData.business_by_id(garage_id)["name"]}

func garage_cars(garage_id: String) -> Array:
	var out: Array = []
	var c := active_char()
	var stored: Array = c.get("stored_cars", [])
	for i in range(stored.size()):
		if String(stored[i].get("garage", "")) == garage_id:
			out.append({"index": i, "car": stored[i]})
	return out

func retrieve_car(index: int) -> Dictionary:
	# Take a stored car back out. Main spawns the node from this dict.
	var c := active_char()
	var stored: Array = c.get("stored_cars", [])
	if index < 0 or index >= stored.size():
		return {"ok": false, "msg": "No such stored car."}
	var entry: Dictionary = stored[index]
	stored.remove_at(index)
	c["stored_cars"] = stored
	c["car"] = String(entry.get("car_id", ""))
	ledger_append("CAR_RETRIEVED", {"character": active, "car": String(entry.get("car_id", ""))})
	emit_signal("state_changed")
	return {"ok": true, "car": entry}

func buy_car_shop(car_id: String, garage_id: String) -> Dictionary:
	# Buy a car at Lowrider Customs with clean cash. It goes straight to
	# the garage — stored + saved — never handed to you on the street.
	var cd := GameData.car_by_id(car_id)
	if cd.is_empty():
		return {"ok": false, "msg": "No such car."}
	var price := float(cd["price"]) * price_modifier("carshop")
	var c := active_char()
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "You can't afford the %s ($%.2f). You have $%.2f." % [cd["name"], price, float(c["cash"])]}
	if not spend(price, "buy car " + car_id, {"car": car_id}):
		return {"ok": false, "msg": "Payment failed."}
	var entry := stored_car_new(car_id, garage_id)
	var stored: Array = c.get("stored_cars", [])
	stored.append(entry)
	c["stored_cars"] = stored
	c["car"] = car_id
	ledger_append("CAR_BOUGHT", {"character": active, "car": car_id, "price": float(cd["price"]), "garage": garage_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Bought the %s — parked in the %s garage." % [cd["name"], GameData.business_by_id(garage_id)["name"]]}

func customize_car(index: int, kind: String, value: String, price: float) -> Dictionary:
	# Paint / rims / hydraulics / performance upgrades, per stored car.
	# Everything persists in the save with the car.
	var c := active_char()
	var stored: Array = c.get("stored_cars", [])
	if index < 0 or index >= stored.size():
		return {"ok": false, "msg": "No such stored car."}
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "You can't afford that ($%.2f). You have $%.2f." % [price, float(c["cash"])]}
	var entry: Dictionary = stored[index]
	match kind:
		"paint":
			entry["color"] = value
		"finish":
			entry["finish"] = value
		"rims":
			entry["rims"] = value
		"hydraulics":
			entry["hydraulics"] = true
		"upgrade":
			var up: Dictionary = entry.get("upgrades", {"engine": 0, "brakes": 0, "handling": 0})
			var def := {}
			for u in GameData.CAR_UPGRADES:
				if u["id"] == value:
					def = u
			if def.is_empty():
				return {"ok": false, "msg": "No such upgrade."}
			if int(up.get(value, 0)) >= int(def["max"]):
				return {"ok": false, "msg": "%s is already maxed." % String(def["name"])}
			up[value] = int(up.get(value, 0)) + 1
			entry["upgrades"] = up
		_:
			return {"ok": false, "msg": "No such customization."}
	if price > 0.0 and not spend(price, "customize car", {"kind": kind, "value": value}):
		return {"ok": false, "msg": "Payment failed."}
	stored[index] = entry
	c["stored_cars"] = stored
	ledger_append("CAR_CUSTOM", {"character": active, "car": String(entry.get("car_id", "")), "kind": kind, "value": value, "price": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Customized the %s." % String(entry.get("name", "car"))}

# ---------------------------------------------------------------- chop shop
func chop_value(car_id: String) -> float:
	# A stolen car is worth 40% of its list price at the chop shop, times
	# the dynamic price modifier (idea 5 — the chop shop's district demand).
	var cd := GameData.car_by_id(car_id)
	if cd.is_empty():
		return 0.0
	return float(cd["price"]) * 0.4 * price_modifier("chop")

func chop_car(car_id: String) -> Dictionary:
	# Sell a stolen car at the chop shop. The fence-style cut applies
	# (heat-dependent), and the car is gone — so the plate clue sheds.
	var c := active_char()
	var gross := chop_value(car_id)
	if gross <= 0.0:
		return {"ok": false, "msg": "That car isn't worth chopping."}
	var cut := fence_cut()
	var clean := roundf(gross * (1.0 - cut) * 100.0) / 100.0
	var data := {"character": active, "car": car_id, "gross": gross, "cut": cut, "clean": clean}
	var check := ledger_append_checked("CHOP_SHOP", data)
	if not bool(check.get("ok", false)):
		return {"ok": false, "msg": "The ledger refused the chop (%s)." % String(check.get("reason", ""))}
	c["cash"] = float(c["cash"]) + clean
	shed_clue("plate")
	if String(c.get("car", "")) == car_id:
		c["car"] = ""
	emit_signal("state_changed")
	return {"ok": true, "msg": "Chopped the car — $%.2f clean after the %.0f%% cut. The plate clue is gone." % [clean, cut * 100.0]}

# ---------------------------------------------------------------- relationships: friends, enemies, memory
func rel(npc_id: String) -> Dictionary:
	var rels: Dictionary = active_char().get("relationships", {})
	return rels.get(npc_id, {"friend": 0, "romance": 0, "enemy": 0, "memory": []})

func bond(npc_id: String, kind: String, amount: int) -> void:
	# Trust / romance / grudge, 0-100, stored per character. NPCs
	# remember what you did: the memory list is the ledger's NPC memory.
	var c := active_char()
	var rels: Dictionary = c.get("relationships", {})
	var r: Dictionary = rels.get(npc_id, {"friend": 0, "romance": 0, "enemy": 0, "memory": []})
	r[kind] = clampi(int(r.get(kind, 0)) + amount, 0, 100)
	if kind == "enemy" and amount > 0:
		var mem: Array = r.get("memory", [])
		mem.append("wronged them")
		r["memory"] = mem
	rels[npc_id] = r
	c["relationships"] = rels
	ledger_append("NPC_MEMORY", {"character": active, "npc": npc_id, "kind": kind, "value": int(r[kind])})
	emit_signal("state_changed")

func owner_npc_id_for(business_id: String) -> String:
	# The named owner of a business (from NPC_CAST "place"), or "".
	for def in GameData.NPC_CAST:
		if String(def.get("place", "")) == business_id:
			return String(def.get("id", ""))
	return ""

func friend_discount(business_id: String) -> float:
	# A friend (trust >= 50) at their own shop gives you 10% off.
	var owner := owner_npc_id_for(business_id)
	if owner == "":
		return 0.0
	return 0.10 if int(rel(owner).get("friend", 0)) >= 50 else 0.0

# ---------------------------------------------------------------- gangs + turf
func join_gang(gid: String) -> Dictionary:
	var g := GameData.gang_by_id(gid)
	if g.is_empty():
		return {"ok": false, "msg": "No such gang."}
	active_char()["gang"] = gid
	ledger_append("GANG_JOIN", {"character": active, "gang": gid})
	emit_signal("state_changed")
	return {"ok": true, "msg": "You're with the %s now. Their turf is yours to defend." % String(g["name"])}

func leave_gang() -> Dictionary:
	active_char()["gang"] = ""
	ledger_append("GANG_LEAVE", {"character": active})
	emit_signal("state_changed")
	return {"ok": true, "msg": "You're out. No colors, no crew."}

func turf_holder(district_id: String) -> String:
	return String(Dictionary(world.get("turf", {})).get(district_id, ""))

func start_turf_war(district_id: String) -> Dictionary:
	# A turf war: your gang moves on a rival district. Win it (beat the
	# rival crew on their turf) and the district flips to your gang.
	var c := active_char()
	var gid := String(c.get("gang", ""))
	if gid == "":
		return {"ok": false, "msg": "You're not with any gang. Join one first."}
	var holder := turf_holder(district_id)
	if holder == gid:
		return {"ok": false, "msg": "Your gang already holds %s." % district_id}
	if not Dictionary(world.get("war", {})).is_empty():
		return {"ok": false, "msg": "A war is already on. Finish it first."}
	world["war"] = {"district": district_id, "gang": gid, "rival": holder, "started": int(world["minutes"])}
	ledger_append("TURF_WAR_START", {"character": active, "district": district_id, "gang": gid, "rival": holder})
	emit_signal("state_changed")
	return {"ok": true, "msg": "War for %s. Take the rival crew down and the turf is yours." % district_id}

func win_turf_war() -> Dictionary:
	var war: Dictionary = world.get("war", {})
	if war.is_empty():
		return {"ok": false, "msg": "No war is on."}
	var district := String(war.get("district", ""))
	var gid := String(war.get("gang", ""))
	var turf: Dictionary = world.get("turf", {})
	turf[district] = gid
	world["turf"] = turf
	world["war"] = {}
	var c := active_char()
	c["respect"] = int(c["respect"]) + 10
	ledger_append("TURF_WON", {"character": active, "district": district, "gang": gid})
	emit_signal("state_changed")
	return {"ok": true, "msg": "%s is %s turf now. Respect +10." % [district, GameData.gang_by_id(gid)["name"]]}

func lose_turf_war() -> Dictionary:
	var war: Dictionary = world.get("war", {})
	if war.is_empty():
		return {"ok": false, "msg": "No war is on."}
	world["war"] = {}
	var c := active_char()
	c["respect"] = maxi(0, int(c["respect"]) - 5)
	ledger_append("TURF_LOST", {"character": active, "district": String(war.get("district", ""))})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Lost the war. Respect -5."}

# ---------------------------------------------------------------- dates
func ask_date(npc_id: String) -> Dictionary:
	# Ask someone out: only the dateable cast (marta/lupe/carmen/ramon)
	# say yes, and only if they like you a little already (friend >= 10
	# or you have met them). A yes sets the flag; go_on_date does the date.
	if not (npc_id in GameData.DATEABLE):
		return {"ok": false, "msg": "They're not looking to date. The block is small — don't make it awkward."}
	var c := active_char()
	var rels: Dictionary = c.get("relationships", {})
	var r: Dictionary = rels.get(npc_id, {})
	if int(r.get("friend", 0)) < 10 and not bool(c["flags"].get("met_" + npc_id, false)):
		return {"ok": false, "msg": "They barely know you. Talk to them first — help out, say hello, be around."}
	c["flags"]["dating_" + npc_id] = true
	ledger_append("DATE_ASKED", {"character": active, "npc": npc_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "They say yes. Dinner at Rosa's ($30) or the club ($50)?"}

func go_on_date(npc_id: String, option_id: String) -> Dictionary:
	# A date costs money and in-game time and builds the relationship.
	# Adults-only register: romance, clubs, loyalty — no explicit content.
	var opt := {}
	for o in GameData.DATE_OPTIONS:
		if o["id"] == option_id:
			opt = o
	if opt.is_empty():
		return {"ok": false, "msg": "No such date."}
	var c := active_char()
	if float(c["cash"]) < float(opt["price"]):
		return {"ok": false, "msg": "The date costs $%.2f. You have $%.2f." % [float(opt["price"]), float(c["cash"])]}
	if not spend(float(opt["price"]), "date " + option_id, {"npc": npc_id}):
		return {"ok": false, "msg": "Payment failed."}
	advance_time(float(opt["minutes"]))
	bond(npc_id, "friend", int(opt["friend"]))
	bond(npc_id, "romance", int(opt["romance"]))
	c["dates"] = int(c.get("dates", 0)) + 1
	ledger_append("DATE", {"character": active, "npc": npc_id, "kind": option_id, "price": float(opt["price"])})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Good date. They like you more now."}

# ---------------------------------------------------------------- phone calls
func log_call(from_name: String, text: String, answered: bool) -> void:
	# A call is a real game event: it lands in the phone texts and on
	# the ledger, with a real effect applied by the caller.
	var c := active_char()
	var texts: Array = c["phone"]["texts"]
	texts.append({"from": from_name, "time": date_string_for(int(world["minutes"])), "text": ("CALL: " if answered else "MISSED CALL: ") + text})
	c["phone"]["texts"] = texts
	ledger_append("CALL_ANSWERED" if answered else "CALL_DECLINED", {"character": active, "from": from_name})
	emit_signal("state_changed")

# ---------------------------------------------------------------- witness / enemy pricing / pawn / property / stocks / gambling / heist / fishing / hoops
func note_witness(npc_id: String, crime_id: String) -> void:
	# Encyclopedia (NPC memory + persistent consequences): a NAMED witness
	# remembers the player, changes behavior (enemy +10, specific memory),
	# and that affects later encounters (enemy markup, shop refusal, hunts).
	bond(npc_id, "enemy", 10)
	var c := active_char()
	var rels: Dictionary = c.get("relationships", {})
	var r: Dictionary = rels.get(npc_id, {"friend": 0, "romance": 0, "enemy": 0, "memory": []})
	var mem: Array = r.get("memory", [])
	var line := "saw me do %s" % crime_id
	if not mem.has(line):
		mem.append(line)
	r["memory"] = mem
	rels[npc_id] = r
	c["relationships"] = rels
	ledger_append("WITNESS_REMEMBERS", {"character": active, "npc": npc_id, "crime": crime_id})
	# v1.4.0 ABC×XYZ — the witness decides what this means, and the
	# Watcher assesses it: witnessed fact (provenance stays witnessed),
	# relationship stance from the grudge, Ω gaps recorded. A witnessed
	# crime at a shop the witness owns sours that shopkeeper (+5% mood).
	abc_observe("witness", {
		"actor": npc_id, "other": active,
		"relationship": {"friend": int(r.get("friend", 0)), "enemy": int(r.get("enemy", 0))},
		"observation": "witnessed", "context": "saw player do " + crime_id,
		"facts": [line], "unknowns": ["whether the player will strike again"],
	})
	for bid in shops:
		if owner_npc_id_for(String(bid)) == npc_id:
			AbcXyz.nudge_mood(abc_moods, String(bid), "witnessed_crime")

func enemy_markup(business_id: String) -> float:
	# An enemy owner (grudge >= 50) marks everything up 10%.
	var owner := owner_npc_id_for(business_id)
	if owner == "":
		return 0.0
	return 0.10 if int(rel(owner).get("enemy", 0)) >= 50 else 0.0

func can_shop_at(business_id: String) -> bool:
	# An enemy owner (grudge >= 50) refuses to serve the player at all.
	var owner := owner_npc_id_for(business_id)
	if owner == "":
		return true
	return int(rel(owner).get("enemy", 0)) < 50

func sell_item(business_id: String, item_id: String) -> Dictionary:
	# Sell an inventory item at a pawn shop for 50% of its price.
	var item := GameData.item_by_id(item_id)
	if item.is_empty():
		return {"ok": false, "msg": "No such item."}
	if business_id != "pawn":
		return {"ok": false, "msg": "Only the pawn shop buys back items."}
	if not shop_is_open(business_id):
		return {"ok": false, "msg": "The pawn shop is closed right now."}
	var c := active_char()
	var inv: Array = c.get("inventory", [])
	if not inv.has(item_id):
		return {"ok": false, "msg": "You don't have %s to sell." % item["name"]}
	var price := roundf(float(item["price"]) * 0.5 * 100.0) / 100.0
	inv.erase(item_id)
	c["inventory"] = inv
	c["cash"] = float(c["cash"]) + price
	# Idea 14 — PAWN SHOP: the pawned item is recorded for buy-back (150%
	# of the sale price, within 7 days). The fence pays more for hot goods;
	# the pawn is the honest price.
	var pawned: Array = world.get("pawned", [])
	pawned.append({"item": item_id, "sale_price": price, "at": int(world["minutes"])})
	world["pawned"] = pawned
	ledger_append("ITEM_SOLD", {"character": active, "business": business_id, "item": item_id, "amount": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Sold %s for $%.2f." % [item["name"], price]}

func owns_business(business_id: String) -> bool:
	return bool(active_char().get("flags", {}).get("owns_business_" + business_id, false))

func buy_business(business_id: String) -> Dictionary:
	# Buy a shop outright: price = $4,000 + $1,000 per item it stocks.
	# The taqueria (Rosa's story shop) is never for sale. Income is $60/day.
	if business_id == "taqueria":
		return {"ok": false, "msg": "Rosa's place isn't for sale — that's her story."}
	if owns_business(business_id):
		return {"ok": false, "msg": "You already own this place."}
	var items := GameData.items_for_business(business_id)
	if items.is_empty():
		return {"ok": false, "msg": "There's nothing to buy here."}
	var price := 4000.0 + 1000.0 * float(items.size())
	var c := active_char()
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "Buying this place costs $%.2f. You have $%.2f." % [price, float(c["cash"])]}
	if not spend(price, "buy business " + business_id, {"business": business_id}):
		return {"ok": false, "msg": "Payment failed."}
	c["flags"]["owns_business_" + business_id] = true
	ledger_append("BUSINESS_BOUGHT", {"character": active, "business": business_id, "amount": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "You own %s now — $60/day, credited every morning." % GameData.business_by_id(business_id).get("name", business_id)}

func _stocks_price_map() -> Dictionary:
	var m := {}
	for s in GameData.STOCKS:
		m[String(s.get("symbol", ""))] = float(s.get("price", 1.0))
	return m

func stock_tick(days: int = 1) -> void:
	# The (fictional) Chicago street-market: each stock moves ±8% a day.
	var stocks: Dictionary = world.get("stocks", {})
	for sym in stocks:
		var change := 1.0 + randf_range(-0.08, 0.08) * float(days)
		stocks[sym] = maxi(1.0, roundf(float(stocks[sym]) * change * 100.0) / 100.0)
	world["stocks"] = stocks

func buy_stock(symbol: String, shares: int) -> Dictionary:
	var stocks: Dictionary = world.get("stocks", {})
	if not stocks.has(symbol):
		return {"ok": false, "msg": "No such stock."}
	if shares <= 0:
		return {"ok": false, "msg": "Buy whole shares, at least 1."}
	var price := float(stocks[symbol]) * float(shares)
	var c := active_char()
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "%d shares of %s cost $%.2f. You have $%.2f." % [shares, symbol, price, float(c["cash"])]}
	if not spend(price, "buy stock " + symbol, {"symbol": symbol, "shares": shares}):
		return {"ok": false, "msg": "Payment failed."}
	var holdings: Dictionary = world.get("stocks_holdings", {})
	holdings[symbol] = int(holdings.get(symbol, 0)) + shares
	world["stocks_holdings"] = holdings
	ledger_append("STOCK_BUY", {"character": active, "symbol": symbol, "shares": shares, "amount": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Bought %d shares of %s for $%.2f." % [shares, symbol, price]}

func sell_stock(symbol: String, shares: int) -> Dictionary:
	var holdings: Dictionary = world.get("stocks_holdings", {})
	var owned := int(holdings.get(symbol, 0))
	if owned < shares or shares <= 0:
		return {"ok": false, "msg": "You only hold %d shares of %s." % [owned, symbol]}
	var stocks: Dictionary = world.get("stocks", {})
	var price := float(stocks.get(symbol, 0.0)) * float(shares)
	holdings[symbol] = owned - shares
	world["stocks_holdings"] = holdings
	var c := active_char()
	c["cash"] = float(c["cash"]) + price
	ledger_append("STOCK_SELL", {"character": active, "symbol": symbol, "shares": shares, "amount": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Sold %d shares of %s for $%.2f." % [shares, symbol, price]}

func gamble(game: String, bet: float) -> Dictionary:
	# Casinos/gambling at Discos 26: dice ($10), darts ($5), pool ($10).
	# Dice/pool win chance 0.45, darts 0.5; a win pays 2x the bet.
	# Friday night at Discos pays 3x instead of 2x (live event).
	var table := {"dice": 10.0, "darts": 5.0, "pool": 10.0}
	if not table.has(game):
		return {"ok": false, "msg": "No such game."}
	if bet != float(table[game]):
		return {"ok": false, "msg": "%s is $%.0f a game." % [game.capitalize(), float(table[game])]}
	var c := active_char()
	if float(c["cash"]) < bet:
		return {"ok": false, "msg": "You need $%.0f to play." % bet}
	if not spend(bet, "gamble " + game):
		return {"ok": false, "msg": "Payment failed."}
	var friday: bool = (int(date_parts()["total_days"]) % 7) == 4
	var win_chance := 0.5 if game == "darts" else 0.45
	var won := randf() < win_chance
	var payout := 0.0
	if won:
		payout = bet * (3.0 if friday else 2.0)
		c["cash"] = float(c["cash"]) + payout
	advance_time(15.0)
	ledger_append("GAMBLE", {"character": active, "game": game, "bet": bet, "won": won, "payout": payout})
	emit_signal("state_changed")
	if won:
		return {"ok": true, "msg": "You won %s — $%.2f back%s!" % [game, payout, " (Friday 3x)" if friday else ""]}
	return {"ok": true, "msg": "You lost the %s game ($%.2f)." % [game, bet]}

func plan_heist(business_id: String, style: String = "stealth") -> Dictionary:
	# Heist planning: $100 to plan, a crew of 2 if the player is in a gang
	# (0 otherwise — a lone job). Execution is the robbery itself
	# (rob_shop); the crew takes 40% of the take. Stored on the world.
	var shop: Dictionary = shops.get(business_id, {})
	if shop.is_empty():
		return {"ok": false, "msg": "No such shop."}
	if float(shop.get("cash", 0.0)) < 100.0:
		return {"ok": false, "msg": "The till is too thin to plan a heist on."}
	var c := active_char()
	if float(c["cash"]) < 100.0:
		return {"ok": false, "msg": "Planning costs $100. You have $%.2f." % float(c["cash"])}
	if not spend(100.0, "plan heist " + business_id, {"business": business_id}):
		return {"ok": false, "msg": "Payment failed."}
	var crew := 2 if String(c.get("gang", "")) != "" else 0
	world["heist_plan"] = {"business": business_id, "style": style, "crew": crew, "planned_at": int(world["minutes"])}
	ledger_append("HEIST_PLANNED", {"character": active, "business": business_id, "style": style, "crew": crew})
	emit_signal("state_changed")
	if crew > 0:
		return {"ok": true, "msg": "Heist planned on %s (%s). Your crew of 2 takes 40%% of the take." % [GameData.business_by_id(business_id).get("name", business_id), style]}
	return {"ok": true, "msg": "Heist planned on %s (%s). No crew — you keep the whole take, and all the risk." % [GameData.business_by_id(business_id).get("name", business_id), style]}

func fish_catch() -> Dictionary:
	# Fishing at the lakefront pier: needs a rod; 60% catch, 1-2 fish.
	var c := active_char()
	var inv: Array = c.get("inventory", [])
	if not inv.has("fishing_rod"):
		return {"ok": false, "msg": "You need a fishing rod (Pulaski Pawn, $30)."}
	advance_time(20.0)
	if randf() < 0.6:
		var n := 1 if randf() < 0.5 else 2
		for i in range(n):
			inv.append("fish")
		c["inventory"] = inv
		ledger_append("FISHING", {"character": active, "caught": n})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Caught %d fish. The pawn shop buys them ($8 each)." % n}
	ledger_append("FISHING", {"character": active, "caught": 0})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Nothing biting. Twenty minutes gone."}

func shoot_hoops() -> Dictionary:
	# Basketball at the lakefront court: 5 shots, make chance 0.4 + 0.03
	# per street skill; $10 bet vs a bystander, 3+ makes wins $20.
	var c := active_char()
	if float(c["cash"]) < 10.0:
		return {"ok": false, "msg": "The game is $10. You have $%.2f." % float(c["cash"])}
	if not spend(10.0, "hoops bet"):
		return {"ok": false, "msg": "Payment failed."}
	var make_chance := 0.4 + 0.03 * float(int(c["skills"].get("street", 2)))
	var makes := 0
	for i in range(5):
		if randf() < make_chance:
			makes += 1
	advance_time(15.0)
	if makes >= 3:
		c["cash"] = float(c["cash"]) + 20.0
		ledger_append("HOOPS", {"character": active, "makes": makes, "won": true})
		emit_signal("state_changed")
		return {"ok": true, "msg": "You made %d of 5 — you win the $20." % makes}
	ledger_append("HOOPS", {"character": active, "makes": makes, "won": false})
	emit_signal("state_changed")
	return {"ok": true, "msg": "You made %d of 5. The bystander keeps your $10." % makes}

# ---------------------------------------------------------------- word on the street (visible memory / reputation)
func street_rep_summary() -> Dictionary:
	# Part A1: the street-rep summary — who you are on the block, from the
	# EXISTING ledger NPC memory. No second memory system.
	var c := active_char()
	var rels: Dictionary = c.get("relationships", {})
	var friends: Array = []
	var enemies: Array = []
	var owes_you: Array = []
	for nid in rels:
		var r: Dictionary = rels[nid]
		if int(r.get("friend", 0)) >= 50:
			friends.append(nid)
			owes_you.append(nid)
		if int(r.get("enemy", 0)) >= 50:
			enemies.append(nid)
	return {
		"rep": int(c["rep"]), "respect": int(c["respect"]), "fear": int(c["fear"]),
		"heat": int(c["heat"]), "rank": rank_name(active),
		"friends": friends, "enemies": enemies, "owes_you": owes_you,
	}

func street_memory_list() -> Array:
	# Part A1: per-NPC memory entries the player can read — name, the
	# relationship numbers, and the remembered lines (from the ledger's
	# NPC memory, via relationships).
	var rels: Dictionary = active_char().get("relationships", {})
	var out: Array = []
	for nid in rels:
		var r: Dictionary = rels[nid]
		out.append({"npc": nid, "name": GameData.npc_display_name(nid), "friend": int(r.get("friend", 0)), "romance": int(r.get("romance", 0)), "enemy": int(r.get("enemy", 0)), "memory": r.get("memory", [])})
	return out

# ---------------------------------------------------------------- the 20 ideas (John, 23:27 CST) — each maps to an existing system
func block_feed() -> Array:
	# Idea 1 — THE BLOCK FEED: in-game social media, generated from the
	# LEDGER (read-only against committed state, never invented). NPC posts
	# come from recent ledger events; the player's posts are photo-mode
	# shots (phone photos). Likes feed rank/rep (a post's likes are
	# computed from rep; a liked post nudges the author's friendship).
	var posts: Array = []
	var wname := "Marcus" if active == "marcus" else "Renee"
	for i in range(maxi(0, ledger.size() - 12), ledger.size()):
		var e: Dictionary = ledger[i]
		var d: Dictionary = e.get("data", {})
		var who := String(d.get("character", active))
		wname = "Marcus" if who == "marcus" else "Renee"
		match String(e.get("type", "")):
			"MISSION_COMPLETE":
				posts.append({"author": "Rosa", "text": "Heard %s finished a job on 26th. The block notices." % wname, "likes": 4 + int(active_char()["rep"]) / 5, "mine": false})
			"CRIME":
				posts.append({"author": "Neighbor", "text": "Somebody hit a shop last night. Keep your doors locked.", "likes": 6, "mine": false})
			"DATE":
				posts.append({"author": "Marta", "text": "Best date in weeks. %s knows how to treat somebody." % wname, "likes": 9, "mine": false})
			"BUSINESS_BOUGHT":
				posts.append({"author": "Don Mateo", "text": "%s owns a shop now. That's how you build something." % wname, "likes": 12, "mine": false})
			"JAIL_SERVED":
				posts.append({"author": "Sal", "text": "Somebody's back out. Don't make me post your bond again.", "likes": 3, "mine": false})
			"BRANCH_COMPLETE", "BOOTSTRAP_COMPLETE":
				posts.append({"author": "Rosa", "text": "%s closed a loop the rest of us couldn't even see." % wname, "likes": 15, "mine": false})
	var c := active_char()
	for photo in (c["phone"].get("photos", []) as Array):
		# Player posts: photo-mode shots. Likes scale with rep.
		var likes := 5 + int(c["rep"]) / 4
		posts.append({"author": wname, "text": "Shot on 26th: %s" % String(photo), "likes": likes, "mine": true})
	return posts

func like_post(author: String) -> Dictionary:
	# Liking a post nudges the author's friendship (+2) — the feed feeds
	# the relationship system, not a separate counter.
	if author == "" or author == "Neighbor":
		return {"ok": false, "msg": "Nothing to like there."}
	bond(author.to_lower().replace(" ", "_"), "friend", 2)
	return {"ok": true, "msg": "Liked. %s remembers the love." % author}

func dj_line() -> String:
	# Idea 2 — RADIO THAT TALKS ABOUT YOU: DJ + caller lines triggered by
	# LEDGER events (missions, heat, crimes). Read-only against committed
	# state — every line names a real event that already happened.
	var c := active_char()
	var stars := wanted_stars()
	if stars >= 3:
		return "DJ: The pigs are ALL over 26th tonight — %d stars and climbing. Y'all stay low." % stars
	if int(c["heat"]) >= 1:
		return "DJ: Word is somebody's hot on the block. Keep it moving, keep it quiet."
	for i in range(ledger.size() - 1, maxi(-1, ledger.size() - 6), -1):
		var e: Dictionary = ledger[i]
		match String(e.get("type", "")):
			"MISSION_COMPLETE":
				return "Caller: Big shout to %s — they came through for the block today." % ("Marcus" if active == "marcus" else "Renee")
			"DATE":
				return "DJ: Somebody's in love on 26th. Play them something slow."
			"BUSINESS_BOUGHT":
				return "Caller: %s owns a shop now? That's the dream, right there." % ("Marcus" if active == "marcus" else "Renee")
			"CRIME":
				return "DJ: Somebody got robbed on the block. Lock your doors, lock your cars."
	return "DJ: 26th St, summer 2015 — the block is alive and the music don't stop."

func favors() -> int:
	return int(active_char().get("favors", 0))

func earn_favor(amount: int, reason: String) -> void:
	# Idea 3 — FAVORS AS CURRENCY: earned via missions/side jobs, spent
	# for rides, hideouts, lookouts. Governed by the spine (ledgered).
	var c := active_char()
	c["favors"] = int(c.get("favors", 0)) + amount
	ledger_append("FAVOR_EARN", {"character": active, "amount": amount, "reason": reason})

func spend_favor(what: String) -> Dictionary:
	# 1 favor = a free ride (Pink Line / taxi, no fare); 2 favors = a
	# hideout (shed 1 heat, lay low); 1 favor = a lookout (early warning
	# — the next raid/search is announced before it lands).
	var costs := {"ride": 1, "hideout": 2, "lookout": 1}
	if not costs.has(what):
		return {"ok": false, "msg": "No such favor."}
	var cost := int(costs[what])
	var c := active_char()
	if int(c.get("favors", 0)) < cost:
		return {"ok": false, "msg": "That costs %d favor%s. You have %d." % [cost, "s" if cost > 1 else "", int(c.get("favors", 0))]}
	c["favors"] = int(c["favors"]) - cost
	match what:
		"hideout":
			c["heat"] = maxi(0, int(c["heat"]) - 1)
			if int(c["heat"]) == 0:
				c["clues"] = []
		"lookout":
			c["flags"]["lookout_active"] = true
	ledger_append("FAVOR_SPEND", {"character": active, "what": what, "cost": cost})
	emit_signal("state_changed")
	match what:
		"ride":
			return {"ok": true, "msg": "A favor buys the ride — no fare."}
		"hideout":
			return {"ok": true, "msg": "Somebody hides you for a while. Heat %d." % int(c["heat"])}
		"lookout":
			return {"ok": true, "msg": "A lookout is posted. You'll hear about trouble before it lands."}
	return {"ok": false, "msg": "No such favor."}

func price_modifier(business_id: String) -> float:
	# Idea 5 — DYNAMIC PRICES: shop catalog, fence payouts and car prices
	# get modifiers from heat + district demand, recomputed live on every
	# call (heat / district / turf change = the price changes).
	# +2% per heat star (risk premium, max +12%), +5% when the shop is in
	# the district the player is standing in (demand), -10% when the
	# player's gang holds that district (turf discount). Clamped 0.85-1.25.
	var m := 1.0 + 0.02 * float(wanted_stars())
	var district := String(GameData.BUSINESS_DISTRICTS.get(business_id, "little_village"))
	if district == current_district:
		m += 0.05
	var holder := turf_holder(district)
	if holder != "" and holder == String(active_char().get("gang", "")):
		m -= 0.10
	# Rumors (idea 10): a rumor about a shop raises its prices 10%.
	for r in (world.get("rumors", []) as Array):
		if String((r as Dictionary).get("target", "")) == business_id:
			m += 0.10
	# Block health (idea 8, third batch): a healthy block (health >= 70)
	# means the shops cut you a break (-5%).
	if int(world.get("block_health", 50)) >= 70:
		m -= 0.05
	# The New Year's resolution (idea 20, third batch): "own the block"
	# means your own stores earn more — but you pay more elsewhere? No:
	# the resolution is a goal, not a tax. "Get rich" cuts the fence cut
	# (see fence_cut), "own the block" adds business income (see the
	# daily upkeep). Prices here are untouched by the resolution.
	# v1.4.0 ABC×XYZ — shopkeeper pricing mood: a shopkeeper you were
	# seen robbing (or who heard a rumor about their shop) marks prices
	# up to +5%; one you treated well cuts you up to -5%. Fresh shops
	# have no mood (0.0), so prices are unchanged until a decision
	# event moves the mood. Deterministic given abc_moods.
	m += AbcXyz.mood_delta(abc_moods, business_id)
	return clampf(m, 0.85, 1.25)

func police_detection_radius() -> float:
	# Idea 6 — WEATHER THAT CHANGES PLAY: fog cuts the police detection
	# radius (25m -> 15m); outfit tags shift it too (idea 9).
	var r := 25.0
	if String(world.get("weather", "clear")) == "fog":
		r = 15.0
	r *= 1.0 + outfit_cop_modifier()
	return r

func outfit_tags() -> Array:
	var oid := String(active_char().get("outfit", "street"))
	for o in GameData.OUTFITS:
		if String(o["id"]) == oid:
			return o.get("tags", ["casual"])
	return ["casual"]

func outfit_cop_modifier() -> float:
	# Idea 9 — CLOTHES CHANGE HOW PEOPLE TREAT YOU: banger +20% cop
	# detection, formal -10%, worker -5%. The tags come from customization.
	var tags: Array = outfit_tags()
	if tags.has("banger"):
		return 0.20
	if tags.has("formal"):
		return -0.10
	if tags.has("worker"):
		return -0.05
	return 0.0

func outfit_respect_bonus() -> int:
	# Banger on your own gang's turf reads +5 respect; formal reads +2
	# with shopkeepers (the discount is the friend system — respect is
	# the visible number).
	var tags: Array = outfit_tags()
	if tags.has("banger"):
		var holder := turf_holder(current_district)
		if holder != "" and holder == String(active_char().get("gang", "")):
			return 5
	if tags.has("formal"):
		return 2
	return 0

func ride_pink_line(to_station: String) -> Dictionary:
	# Idea 7 — THE PINK LINE: ride the L between stations. CTA fare
	# $2.25, 15 game-minutes. A favor (idea 3) buys the ride free.
	var target := {}
	for s in GameData.PINK_LINE_STATIONS:
		if String(s["id"]) == to_station:
			target = s
	if target.is_empty():
		return {"ok": false, "msg": "No such station."}
	var c := active_char()
	var free := false
	if int(c.get("favors", 0)) >= 1 and bool(c["flags"].get("pink_line_free", false)):
		free = true
		c["flags"]["pink_line_free"] = false
		c["favors"] = int(c["favors"]) - 1
		ledger_append("FAVOR_SPEND", {"character": active, "what": "ride", "cost": 1})
	elif float(c["cash"]) < GameData.CTA_FARE:
		return {"ok": false, "msg": "The fare is $%.2f. You have $%.2f." % [GameData.CTA_FARE, float(c["cash"])]}
	else:
		if not spend(GameData.CTA_FARE, "pink line fare", {"station": to_station}):
			return {"ok": false, "msg": "Payment failed."}
	advance_time(15.0)
	current_district = String(target["district"])
	world["district"] = current_district
	ledger_append("PINK_LINE_RIDE", {"character": active, "station": to_station, "free": free})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Pink Line to %s — 15 minutes, %s." % [String(target["name"]), "on a favor" if free else "$%.2f" % GameData.CTA_FARE]}

func eat_at_rosa() -> Dictionary:
	# Idea 8 — ROSA'S AS A LIVING HUB: eat at the taqueria for health +
	# stamina (player system), $8, 15 minutes. The food items in the shop
	# already feed hunger; eating HERE also heals.
	var c := active_char()
	if float(c["cash"]) < 8.0:
		return {"ok": false, "msg": "A plate at Rosa's is $8. You have $%.2f." % float(c["cash"])}
	if not spend(8.0, "eat at rosa's"):
		return {"ok": false, "msg": "Payment failed."}
	c["skills"]["health"] = mini(100, int(c["skills"]["health"]) + 10)
	c["needs"]["hunger"] = clampf(float(c["needs"]["hunger"]) + 20.0, 0.0, 100.0)
	c["needs"]["energy"] = clampf(float(c["needs"]["energy"]) + 10.0, 0.0, 100.0)
	advance_time(15.0)
	bond("rosa", "friend", 2)
	ledger_append("EAT_AT_ROSAS", {"character": active, "amount": 8.0})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Rosa feeds you. Health +10, and she likes you a little more."}

func gossip_with_rosa() -> Dictionary:
	# Idea 8 — gossip for clues: Rosa tells the player something real
	# about the block (richest open shop, the rival's stage, a district's
	# turf holder). Once a day, 10 minutes, free.
	var c := active_char()
	var day: int = int(date_parts()["total_days"])
	if int(c["flags"].get("gossip_day", -1)) == day:
		return {"ok": false, "msg": "Rosa's told you everything she knows today. Come back tomorrow."}
	c["flags"]["gossip_day"] = day
	advance_time(10.0)
	var line := ""
	var best := ""
	var best_cash := 0.0
	for bid in shops:
		var shop: Dictionary = shops[bid]
		if bool(shop.get("open", true)) and float(shop.get("cash", 0.0)) > best_cash:
			best_cash = float(shop.get("cash", 0.0))
			best = String(GameData.business_by_id(bid).get("name", bid))
	var rival: Dictionary = world.get("rival", {})
	if int(rival.get("stage", 0)) >= 1:
		line = "Rosa: Rico's been asking about you. Stage %d — he doesn't forget." % int(rival.get("stage", 0))
	elif best != "":
		line = "Rosa: %s has the fattest till on the block tonight ($%.0f). Don't say I told you." % [best, best_cash]
	else:
		line = "Rosa: The block is quiet tonight. Enjoy it — it never lasts."
	phone_add_text("Rosa", line)
	ledger_append("GOSSIP", {"character": active, "line": line})
	emit_signal("state_changed")
	return {"ok": true, "msg": line}

func safehouse_upgrade_level(safehouse_id: String, kind: String) -> int:
	var ups: Dictionary = world.get("safehouse_upgrades", {})
	var entry: Dictionary = ups.get(safehouse_id, {})
	return int(entry.get(kind, 0))

func safehouse_upgrade(safehouse_id: String, kind: String) -> Dictionary:
	# Idea 10 — SAFEHOUSE UPGRADES: stash security (raid protection),
	# furniture (rest bonus), lookout (early warning). Prices rise per
	# level; stored on the world, saved with the game.
	var prices := {"security": [500.0, 1000.0], "furniture": [200.0, 400.0], "lookout": [300.0, 600.0]}
	if not prices.has(kind):
		return {"ok": false, "msg": "No such upgrade."}
	var level := safehouse_upgrade_level(safehouse_id, kind)
	if level >= 2:
		return {"ok": false, "msg": "Already maxed out."}
	var price: float = (prices[kind] as Array)[level]
	var c := active_char()
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "That upgrade costs $%.0f. You have $%.2f." % [price, float(c["cash"])]}
	if not spend(price, "safehouse upgrade " + kind, {"safehouse": safehouse_id}):
		return {"ok": false, "msg": "Payment failed."}
	var ups: Dictionary = world.get("safehouse_upgrades", {})
	var entry: Dictionary = ups.get(safehouse_id, {})
	entry[kind] = level + 1
	ups[safehouse_id] = entry
	world["safehouse_upgrades"] = ups
	ledger_append("SAFEHOUSE_UPGRADE", {"character": active, "safehouse": safehouse_id, "kind": kind, "level": level + 1})
	emit_signal("state_changed")
	return {"ok": true, "msg": "%s upgraded to level %d at %s." % [kind.capitalize(), level + 1, safehouse_id]}

func stash_deposit(safehouse_id: String, amount: float) -> Dictionary:
	# Idea 11 — STASH-HOUSE NETWORK: each safehouse holds its own stash
	# (separate from banked cash, which is safe at the ATM). Stashes are
	# convenient — and raidable when heat is high.
	var c := active_char()
	if amount <= 0.0 or float(c["cash"]) < amount:
		return {"ok": false, "msg": "You only have $%.2f on you." % float(c["cash"])}
	c["cash"] = float(c["cash"]) - amount
	var stashes: Dictionary = world.get("stashes", {})
	stashes[safehouse_id] = float(stashes.get(safehouse_id, 0.0)) + amount
	world["stashes"] = stashes
	ledger_append("STASH_DEPOSIT", {"character": active, "safehouse": safehouse_id, "amount": amount})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Stashed $%.2f at %s." % [amount, safehouse_id]}

func stash_withdraw(safehouse_id: String, amount: float) -> Dictionary:
	var stashes: Dictionary = world.get("stashes", {})
	var held := float(stashes.get(safehouse_id, 0.0))
	if amount <= 0.0 or held < amount:
		return {"ok": false, "msg": "That stash only holds $%.2f." % held}
	stashes[safehouse_id] = held - amount
	world["stashes"] = stashes
	var c := active_char()
	c["cash"] = float(c["cash"]) + amount
	ledger_append("STASH_WITHDRAW", {"character": active, "safehouse": safehouse_id, "amount": amount})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Took $%.2f out of the %s stash." % [amount, safehouse_id]}

func evidence_count() -> int:
	# Idea 12 — THE PAPER TRAIL: evidence is the ledger's witnessed-crime
	# entries + the live clues. The count is computed, never a bare counter.
	var n := 0
	for e in ledger:
		var d: Dictionary = e.get("data", {})
		if String(e.get("type", "")) == "CRIME" and bool(d.get("witnessed", false)):
			n += 1
		if String(e.get("type", "")) == "WITNESS_REMEMBERS":
			n += 1
	return n + int(active_char().get("clues", []).size())

func destroy_evidence() -> Dictionary:
	# Idea 12: steal/destroy evidence in the police evidence room. Cuts
	# heat permanently (-2, clears 1 clue) — but there is a 30% chance the
	# destruction is witnessed, which adds +1 heat instead. The paper
	# trail is a real risk, not a free reset.
	var c := active_char()
	if evidence_count() <= 0:
		return {"ok": false, "msg": "There's no evidence on you to destroy."}
	if randf() < 0.30:
		add_heat(1, "caught in the evidence room")
		ledger_append("EVIDENCE_DESTROY_FAILED", {"character": active})
		emit_signal("state_changed")
		return {"ok": false, "msg": "Somebody saw you in the evidence room. Heat +1."}
	c["heat"] = maxi(0, int(c["heat"]) - 2)
	if not (c["clues"] as Array).is_empty():
		(c["clues"] as Array).remove_at(0)
	ledger_append("EVIDENCE_DESTROYED", {"character": active, "heat_after": int(c["heat"])})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Evidence destroyed. Heat %d — that part of the trail is gone for good." % int(c["heat"])}

func has_truce(gang_id: String) -> bool:
	var truces: Dictionary = world.get("truces", {})
	return bool((truces.get(gang_id, {}) as Dictionary).get("active", false))

func broker_truce(gang_id: String) -> Dictionary:
	# Idea 13 — GANG DIPLOMACY: broker a truce with a gang ($200 broker
	# fee, respect >= 20). While it holds, that gang's members are not
	# hostile on the player's turf and no war can start with them.
	var c := active_char()
	if has_truce(gang_id):
		return {"ok": false, "msg": "There's already a truce with them."}
	if int(c["respect"]) < 20:
		return {"ok": false, "msg": "They won't talk to you — respect %d, they want 20." % int(c["respect"])}
	if float(c["cash"]) < 200.0:
		return {"ok": false, "msg": "The broker wants $200. You have $%.2f." % float(c["cash"])}
	if not spend(200.0, "broker truce " + gang_id):
		return {"ok": false, "msg": "Payment failed."}
	var truces: Dictionary = world.get("truces", {})
	truces[gang_id] = {"active": true, "since": int(world["minutes"]), "terms": "no fighting on 26th"}
	world["truces"] = truces
	ledger_append("TRUCE_BROKERED", {"character": active, "gang": gang_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Truce with %s — no fighting on 26th. Honor it, or it breaks loud." % gang_id}

func break_truce(gang_id: String, reason: String) -> void:
	# Betrayal has ledger consequences: the truce breaks, respect -10,
	# and the gang is hostile again.
	var truces: Dictionary = world.get("truces", {})
	if not bool((truces.get(gang_id, {}) as Dictionary).get("active", false)):
		return
	(truces[gang_id] as Dictionary)["active"] = false
	world["truces"] = truces
	var c := active_char()
	c["respect"] = maxi(0, int(c["respect"]) - 10)
	ledger_append("TRUCE_BROKEN", {"character": active, "gang": gang_id, "reason": reason})
	emit_signal("state_changed")

func deal_with_witness(npc_id: String, method: String) -> Dictionary:
	# Idea 14 — DEAL WITH YOUR WITNESSES: a witness flagged in the ledger
	# (a "saw me do X" memory) can be paid off ($50), scared (rep/heat
	# risk), or won over (1 favor). Each has ledger consequences.
	var r := rel(npc_id)
	var mem: Array = r.get("memory", [])
	var is_witness := false
	for m in mem:
		if String(m).begins_with("saw me do"):
			is_witness = true
	if not is_witness and int(r.get("enemy", 0)) < 10:
		return {"ok": false, "msg": "%s isn't a witness against you." % GameData.npc_display_name(npc_id)}
	var c := active_char()
	match method:
		"pay":
			if float(c["cash"]) < 50.0:
				return {"ok": false, "msg": "Paying them off costs $50. You have $%.2f." % float(c["cash"])}
			if not spend(50.0, "pay off witness " + npc_id):
				return {"ok": false, "msg": "Payment failed."}
			bond(npc_id, "enemy", -20)
			_mark_witness_memory(npc_id, "paid off")
			ledger_append("WITNESS_PAID", {"character": active, "npc": npc_id, "amount": 50.0})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Paid off. %s won't talk." % GameData.npc_display_name(npc_id)}
		"scare":
			if int(c["respect"]) < 20 and int(c["fear"]) < 10:
				return {"ok": false, "msg": "They're not scared of you yet — respect 20 or fear 10."}
			bond(npc_id, "enemy", -10)
			add_heat(1, "scared a witness")
			_mark_witness_memory(npc_id, "scared quiet")
			ledger_append("WITNESS_SCARED", {"character": active, "npc": npc_id})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Scared quiet — but the block saw it. Heat +1."}
		"win_over":
			if int(c.get("favors", 0)) < 1:
				return {"ok": false, "msg": "Winning them over costs 1 favor. You have none."}
			c["favors"] = int(c["favors"]) - 1
			bond(npc_id, "friend", 20)
			bond(npc_id, "enemy", -20)
			_mark_witness_memory(npc_id, "won over")
			ledger_append("WITNESS_WON_OVER", {"character": active, "npc": npc_id})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Won over. %s is on your side now." % GameData.npc_display_name(npc_id)}
	return {"ok": false, "msg": "No such way to deal with them."}

func _mark_witness_memory(npc_id: String, note: String) -> void:
	var c := active_char()
	var rels: Dictionary = c.get("relationships", {})
	var r: Dictionary = rels.get(npc_id, {"friend": 0, "romance": 0, "enemy": 0, "memory": []})
	var mem: Array = r.get("memory", [])
	for i in range(mem.size()):
		if String(mem[i]).begins_with("saw me do"):
			mem[i] = String(mem[i]) + " (" + note + ")"
	r["memory"] = mem
	rels[npc_id] = r
	c["relationships"] = rels

func paint_tag(district_id: String) -> Dictionary:
	# Idea 17 — MURALS AND TAGS: paint a tag in a district ($5 paint,
	# 10 minutes, +2 rep). The tag is a transparent quad + label on a
	# mural wall (decals do NOT work in Compatibility). Rivals paint over
	# tags in districts they hold (see _daily_tag_upkeep).
	var c := active_char()
	if float(c["cash"]) < 5.0:
		return {"ok": false, "msg": "Paint costs $5. You have $%.2f." % float(c["cash"])}
	if not spend(5.0, "paint tag " + district_id):
		return {"ok": false, "msg": "Payment failed."}
	advance_time(10.0)
	var tags: Dictionary = world.get("tags", {})
	tags[district_id] = {"gang": String(c.get("gang", "")), "by": active, "at": int(world["minutes"])}
	world["tags"] = tags
	c["rep"] = int(c["rep"]) + 2
	ledger_append("TAG_PAINTED", {"character": active, "district": district_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Your tag is up in %s. Rep +2." % district_id}

func rival_stage() -> int:
	return int((world.get("rival", {}) as Dictionary).get("stage", 0))

func rival_beaten() -> Dictionary:
	# Idea 4 — A NAMED RIVAL: beating Rico escalates the rivalry (stage
	# +1, respect +5). His encounters scale with the player's rep/heat
	# (main spawns him when rep >= 20 or heat >= 2).
	var rival: Dictionary = world.get("rival", {})
	var stage := int(rival.get("stage", 0)) + 1
	rival["stage"] = stage
	rival["last_encounter"] = int(world["minutes"])
	world["rival"] = rival
	var c := active_char()
	c["respect"] = mini(100, int(c["respect"]) + 5)
	bond("rico", "enemy", 10)
	ledger_append("RIVAL_BEATEN", {"character": active, "stage": stage})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Rico goes down — stage %d. Respect +5." % stage}

func ending_summary() -> Dictionary:
	# Idea 19 — MULTIPLE ENDINGS: the ending is determined by ledger
	# totals (money, rep, heat, relationships), computed in compute_ending.
	# This is the summary the ending screen reads back.
	var c := active_char()
	var businesses := 0
	for bid in shops:
		if owns_business(bid):
			businesses += 1
	var friends := 0
	var enemies := 0
	for nid in (c.get("relationships", {}) as Dictionary):
		var r: Dictionary = (c["relationships"] as Dictionary)[nid]
		if int(r.get("friend", 0)) >= 50:
			friends += 1
		if int(r.get("enemy", 0)) >= 50:
			enemies += 1
	return {
		"ending": compute_ending(active),
		"total_earned": float(records.get("total_earned", 0.0)),
		"most_cash": float(records.get("most_cash", 500.0)),
		"rep": int(c["rep"]), "respect": int(c["respect"]), "heat": int(c["heat"]),
		"rank": rank_name(active), "businesses": businesses,
		"friends": friends, "enemies": enemies,
		"arrests": int((c["record"] as Dictionary).get("arrests", 0)),
		"crimes": int((world.get("session", {}) as Dictionary).get("crimes", 0)),
	}

# ---------------------------------------------------------------- impound (busted while driving)
func impound_car(car_data: Dictionary) -> void:
	# Research P1 (busted/impound): arrested while driving loses the car
	# to the impound lot. Retrieval is $200 at the police station.
	var imp: Array = world.get("impound", [])
	imp.append(car_data)
	world["impound"] = imp
	ledger_append("CAR_IMPOUNDED", {"character": active, "car": String(car_data.get("id", ""))})

func retrieve_impound(index: int) -> Dictionary:
	var imp: Array = world.get("impound", [])
	if index < 0 or index >= imp.size():
		return {"ok": false, "msg": "No such impounded car."}
	var c := active_char()
	if float(c["cash"]) < 200.0:
		return {"ok": false, "msg": "The impound fee is $200. You have $%.2f." % float(c["cash"])}
	if not spend(200.0, "impound fee"):
		return {"ok": false, "msg": "Payment failed."}
	var car_data: Dictionary = imp[index]
	imp.remove_at(index)
	world["impound"] = imp
	store_car(car_data, "garage_home")
	ledger_append("CAR_RETRIEVED", {"character": active, "car": String(car_data.get("id", ""))})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Paid the $200 fee — the car is back in your garage."}

# ---------------------------------------------------------------- braid consistency (time-travel model, adapted)
# Source: ~/workspace/time-travel-model/ (simulation, 7/7 tests). The game
# ledger IS the timeline (same canonical-JSON + sha256 shape). The model's
# three operations map onto the ONE ledger — no second timeline system:
#  append = a normal forward step (ledger_append, already the rule);
#  jump_back = a flashback QUERY (read-only, cannot change the past);
#  branch = an Endgame fork (a mission chain forked off one ledger entry).
# Rules as built: grandfather REJECTED + quarantined, bootstrap ACCEPTED,
# Endgame forked. The model's rule-mode choice is still open — if a mode
# choice becomes necessary, that is an open question, not an invented rule.
const STORY_PROTECTED := ["rosa", "don_mateo", "sal"]  # story dependencies: the braid will not let them be erased

func is_story_protected(npc_id: String) -> bool:
	return STORY_PROTECTED.has(npc_id)

func check_loop_conflicts(target_seq: int, new_facts: Dictionary) -> Array:
	# The model's _conflicts(): scan the loop (target entry through the
	# current head) for the same fact key with different values. Facts are
	# point-in-time claims keyed by name, read from the ledger entries'
	# data. Empty = consistent.
	var seen := {}
	var conflicts: Array = []
	var start := clampi(target_seq, 0, ledger.size())
	for i in range(start, ledger.size()):
		var d: Dictionary = (ledger[i] as Dictionary).get("data", {})
		for key in d:
			if seen.has(key) and seen[key] != d[key]:
				conflicts.append({"fact": key, "loop_value": seen[key], "attempted_value": d[key]})
			else:
				seen[key] = d[key]
	for key in new_facts:
		if seen.has(key) and seen[key] != new_facts[key]:
			conflicts.append({"fact": key, "loop_value": seen[key], "attempted_value": new_facts[key]})
		else:
			seen[key] = new_facts[key]
	return conflicts

func flashback(target_seq: int) -> Dictionary:
	# FLASHBACKS AS QUERIES, NOT JUMPS (GDD rule): replay a past ledger
	# entry to learn something (a clue, a location, a line of dialogue).
	# The player observes — the entry is read-only and the past is NOT
	# changed. The query itself is a forward ledger step (FLASHBACK_QUERY).
	if target_seq < 0 or target_seq >= ledger.size():
		return {"ok": false, "msg": "There's nothing that far back in the ledger."}
	var e: Dictionary = ledger[target_seq]
	ledger_append("FLASHBACK_QUERY", {"character": active, "target_seq": target_seq, "type": String(e.get("type", ""))})
	emit_signal("state_changed")
	return {"ok": true, "msg": "You remember it now.", "entry": e}

func attempt_paradox(npc_id: String, action: String) -> Dictionary:
	# GRANDFATHER QUARANTINE: the player tried to erase a story dependency
	# (kill a character the story needs). The loop check finds the
	# contradiction (alive:<npc> true in the loop, false in the attempt),
	# the braid REJECTS it, quarantines the attempt, and tells the player
	# plainly in-world. Never fails silently; always explains.
	var facts := {"alive:" + npc_id: false}
	var conflicts := check_loop_conflicts(0, facts)
	quarantine.append({"type": "PARADOX_ATTEMPT", "data": {"npc": npc_id, "action": action}, "reason": "grandfather contradiction", "at": int(Time.get_unix_time_from_system())})
	ledger_append("PARADOX_QUARANTINED", {"character": active, "npc": npc_id, "action": action, "conflicts": conflicts.size()})
	emit_signal("toast", "The braid won't allow it — %s is part of the story. The attempt is quarantined in the ledger." % npc_id)
	emit_signal("state_changed")
	return {"ok": false, "msg": "The braid won't allow it — %s is part of the story." % npc_id, "conflicts": conflicts}

func _check_endgame_branch(trigger: String) -> void:
	# Branch step hooks (rob loud / search cold / slept) — all inside
	# game_state, so the branch state lives with the ledger, not in main.
	var branch: Dictionary = world.get("endgame_branch", {})
	if not bool(branch.get("active", false)):
		return
	var stage := int(branch.get("stage", 1))
	if stage == 1 and trigger == "loud_rob":
		advance_endgame_branch()
	elif stage == 2 and trigger == "search_cold":
		advance_endgame_branch()
	elif stage == 3 and trigger == "slept":
		advance_endgame_branch()

func start_endgame_branch() -> Dictionary:
	# ENDGAME BRANCH: one forked "what-if" chain, forked off the main story
	# at the current ledger head. The main chain is untouched; the branch
	# is a separate mission chain (3 steps) that rejoins the main story
	# when it completes (its rewards land on the main chain; the main
	# mission_stage never moves). Requires Mission 001 done (stage >= 6).
	var c := active_char()
	if int(c["mission_stage"]) < 6:
		return {"ok": false, "msg": "Finish Mission 001 first — the branch forks from what you already did."}
	var branch: Dictionary = world.get("endgame_branch", {})
	if bool(branch.get("active", false)):
		return {"ok": false, "msg": "The branch is already open."}
	if bool(branch.get("done", false)):
		return {"ok": false, "msg": "That what-if is already written."}
	world["endgame_branch"] = {"active": true, "stage": 1, "branch_point_seq": ledger.size() - 1, "done": false}
	ledger_append("BRANCH_FORK", {"character": active, "branch_point_seq": ledger.size() - 1, "what_if": "loud at the taqueria"})
	emit_signal("state_changed")
	return {"ok": true, "msg": "What if you had gone LOUD at the taqueria? Step 1: rob a shop loud. The branch is open — the main story waits."}

func advance_endgame_branch() -> Dictionary:
	# Called by _check_endgame_branch when the world shows a branch step
	# happened (a loud robbery, the search going cold, a night slept at a
	# safehouse). Completing it rejoins the main story: the reward lands,
	# the main mission_stage never moved.
	var branch: Dictionary = world.get("endgame_branch", {})
	if not bool(branch.get("active", false)):
		return {"ok": false, "msg": "No branch is open."}
	var stage := int(branch.get("stage", 1))
	if stage == 1:
		branch["stage"] = 2
		world["endgame_branch"] = branch
		ledger_append("BRANCH_STEP", {"character": active, "stage": 1, "step": "went loud"})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Branch step 1 done — you went loud. Step 2: survive until the search goes cold."}
	if stage == 2:
		branch["stage"] = 3
		world["endgame_branch"] = branch
		ledger_append("BRANCH_STEP", {"character": active, "stage": 2, "step": "search went cold"})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Branch step 2 done — the search went cold. Step 3: sleep it off at a safehouse."}
	if stage == 3:
		branch["active"] = false
		branch["done"] = true
		world["endgame_branch"] = branch
		pay(150.0, "endgame branch complete")
		var c := active_char()
		c["respect"] = mini(100, int(c["respect"]) + 5)
		ledger_append("BRANCH_COMPLETE", {"character": active, "reward": 150.0})
		emit_signal("state_changed")
		return {"ok": true, "msg": "The what-if is written: $150 and +5 respect. The branch rejoins the main story — your real story never moved."}
	return {"ok": false, "msg": "The branch is already closed."}

func start_bootstrap() -> Dictionary:
	# BOOTSTRAP MISSIONS: the model accepts bootstrap loops — a
	# self-consistent loop with no external origin. The chain: Rosa heard
	# someone left a stash at the canal for you. The final step reveals,
	# via a flashback query on your own Mission 001 ledger entry, that YOU
	# left it there. The thing you are chasing is something you set in
	# motion. No external origin — the loop closes.
	var c := active_char()
	if int(c["mission_stage"]) < 6:
		return {"ok": false, "msg": "Finish Mission 001 first — the loop starts there."}
	var boot: Dictionary = world.get("bootstrap", {})
	if bool(boot.get("active", false)):
		return {"ok": false, "msg": "The loop is already open."}
	if bool(boot.get("done", false)):
		return {"ok": false, "msg": "That loop already closed."}
	world["bootstrap"] = {"active": true, "stage": 1, "done": false}
	ledger_append("BOOTSTRAP_START", {"character": active, "what": "the canal stash"})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Rosa: someone left a stash at the canal with your name on it. Step 1: go find it."}

func advance_bootstrap(step: int) -> Dictionary:
	# step 1 = the stash was found (canal collectible); step 2 = the
	# flashback query reveals your own Mission 001 entry — the loop closes.
	var boot: Dictionary = world.get("bootstrap", {})
	if not bool(boot.get("active", false)):
		return {"ok": false, "msg": "No loop is open."}
	if step == 1 and int(boot.get("stage", 1)) == 1:
		boot["stage"] = 2
		world["bootstrap"] = boot
		ledger_append("BOOTSTRAP_STEP", {"character": active, "stage": 1, "step": "stash found"})
		emit_signal("state_changed")
		return {"ok": true, "msg": "The stash is yours — but the note is in YOUR handwriting. Step 2: remember when you left it. (Flashback, at Rosa's.)"}
	if step == 2 and int(boot.get("stage", 1)) == 2:
		boot["active"] = false
		boot["done"] = true
		world["bootstrap"] = boot
		# The flashback query on the Mission 001 entry: the loop's origin
		# is the player's own earlier act. Bootstrap accepted — no
		# external origin, and the chain stays consistent.
		var target := 0
		for i in range(ledger.size()):
			var e: Dictionary = ledger[i]
			if String(e.get("type", "")) == "MISSION_COMPLETE":
				var d: Dictionary = e.get("data", {})
				if String(d.get("mission", "")) == "M01_SAVE":
					target = i
					break
		flashback(target)
		pay(75.0, "bootstrap loop closed")
		ledger_append("BOOTSTRAP_COMPLETE", {"character": active, "reward": 75.0})
		emit_signal("state_changed")
		return {"ok": true, "msg": "You left it there yourself, back in Mission 001 — the loop closes. No first cause. $75 in the stash."}
	return {"ok": false, "msg": "That step isn't open right now."}

# ---------------------------------------------------------------- second batch (John, 23:29 CST) — each maps to an existing system
func _pick_snitch_suspect() -> String:
	# Idea 8 — FIND THE SNITCH: one contact may be an informant. The
	# suspect is picked at new-game from the named contacts (never Rosa —
	# she is the story anchor). The player gathers clues to find out.
	var pool := ["sal", "tony", "marta", "don_mateo"]
	return pool[randi() % pool.size()]

func _apply_legacy_seed() -> void:
	# Idea 20 — LEGACY ACROSS PLAYTHROUGHS: on a new game, read the
	# previous save's legend totals (rep, rank, key deeds) and seed the
	# new game. Small and explicit: +5 starting rep per previous character
	# who reached rank "Name" or higher, and a flag so the block remembers
	# the last Marcus and Renee.
	if legacy_echoes.is_empty():
		return
	var bonus := 0
	for e in legacy_echoes:
		if String(e.get("rank", "")) in ["Name", "Legend"]:
			bonus += 5
	if bonus > 0:
		for cid in characters:
			characters[cid]["rep"] = int(characters[cid]["rep"]) + bonus
			characters[cid]["flags"]["legacy_bonus"] = bonus
		ledger_append("LEGACY_SEED", {"bonus_rep": bonus, "echoes": legacy_echoes.size()})

func steal_back_car(index: int) -> Dictionary:
	# Idea 1 — IMPOUND + RECLAIM: pay the $200 fee, or steal the car back.
	# Stealing it back is a mission-grade risk: 30% caught (+2 heat, and
	# the car stays impounded), 70% free and clean.
	var imp: Array = world.get("impound", [])
	if index < 0 or index >= imp.size():
		return {"ok": false, "msg": "No such impounded car."}
	if randf() < 0.30:
		add_heat(2, "caught stealing back an impounded car")
		ledger_append("STEAL_BACK_FAILED", {"character": active})
		emit_signal("state_changed")
		return {"ok": false, "msg": "Caught at the lot. Heat +2 — the car stays impounded."}
	var car_data: Dictionary = imp[index]
	imp.remove_at(index)
	world["impound"] = imp
	store_car(car_data, "garage_home")
	ledger_append("STEAL_BACK", {"character": active, "car": String(car_data.get("id", ""))})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Stole it back clean — the car is in your garage, no fee."}

func bail_out(method: String) -> Dictionary:
	# Idea 2 — THE BONDSMAN: get out of jail for cash (the 10% bond, as
	# before) or a favor (2 favors to Sal), or on Sal's debt — the debt
	# becomes missions (the bondsman_work job pays it down).
	if not bool(jail.get("in_jail", false)):
		return {"ok": false, "msg": "You're not in jail."}
	var bond := float(jail.get("bond", 0.0))
	var ten_percent := bond * 0.10
	var c := active_char()
	match method:
		"cash":
			return JailSystem.pay_bond()
		"favor":
			if int(c.get("favors", 0)) < 2:
				return {"ok": false, "msg": "Sal wants 2 favors. You have %d." % int(c.get("favors", 0))}
			c["favors"] = int(c["favors"]) - 2
			jail["in_jail"] = false
			jail["days_left"] = 0
			c["in_jail"] = false
			ledger_append("BOND_FAVOR", {"character": active, "amount": ten_percent})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Sal calls it in — 2 favors, and you're out."}
		"debt":
			world["bondsman_debt"] = ten_percent
			jail["in_jail"] = false
			jail["days_left"] = 0
			c["in_jail"] = false
			ledger_append("BOND_DEBT", {"character": active, "amount": ten_percent})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Sal covers the $%.2f — but you owe him. Work it off (bondsman work at the pawn shop)." % ten_percent}
	return {"ok": false, "msg": "No such way out."}

func career_rung() -> Dictionary:
	# Idea 3 — LEGIT CAREER LADDER: dishwasher -> line cook -> kitchen
	# manager. Promotions unlock on shifts worked; each rung is a real
	# JOBS entry with a raise. The whole game is playable straight.
	var c := active_char()
	var dish := int(c["flags"].get("shifts_dishwasher", 0))
	var cook := int(c["flags"].get("shifts_line_cook", 0))
	if cook >= 10:
		return {"rung": "kitchen_manager", "job": "kitchen_manager", "title": "Kitchen Manager", "wage": 18.0}
	if dish >= 5:
		return {"rung": "line_cook", "job": "line_cook", "title": "Line Cook", "wage": 13.0}
	return {"rung": "dishwasher", "job": "dishwasher", "title": "Dishwasher", "wage": 10.0}

func check_career_promotion(prev_rung: String) -> void:
	# Called from finish_shift with the rung BEFORE the shift: crossing a
	# rung's shift threshold promotes the player (ledger + toast). The
	# next rung's job unlocks.
	var after := String(career_rung()["rung"])
	if after != prev_rung:
		ledger_append("CAREER_PROMOTION", {"character": active, "rung": after})
		emit_signal("toast", "Promotion: you're a %s now ($%.2f/hr)." % [String(career_rung()["title"]), float(career_rung()["wage"])])
		emit_signal("state_changed")

func mentor_kid(kind: String) -> Dictionary:
	# Idea 4 — MENTOR THE KIDS: basketball or homework help on the block.
	# Non-violent, rep + story. A kid NPC offers it in dialogue.
	var c := active_char()
	match kind:
		"homework":
			advance_time(10.0)
			c["rep"] = int(c["rep"]) + 2
			ledger_append("MENTOR", {"character": active, "kind": "homework"})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Homework done. The kid's mom sees it. Rep +2."}
		"hoops":
			advance_time(15.0)
			c["rep"] = int(c["rep"]) + 3
			ledger_append("MENTOR", {"character": active, "kind": "hoops"})
			emit_signal("state_changed")
			return {"ok": true, "msg": "You run with the kids on the court. Rep +3."}
	return {"ok": false, "msg": "No such way to help."}

func invest_block(kind: String) -> Dictionary:
	# Idea 5 — INVEST IN THE BLOCK: spend cash to clean a lot ($150) or
	# plant a garden ($200). The neighborhood visibly improves (main adds
	# the props at the park) and the block respects it (+2 rep each).
	var prices := {"clean_lot": 150.0, "garden": 200.0}
	if not prices.has(kind):
		return {"ok": false, "msg": "No such investment."}
	var price: float = prices[kind]
	var c := active_char()
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "That costs $%.0f. You have $%.2f." % [price, float(c["cash"])]}
	if not spend(price, "invest block " + kind):
		return {"ok": false, "msg": "Payment failed."}
	var inv: Dictionary = world.get("block_investment", {"clean_lots": 0, "gardens": 0})
	var key := "clean_lots" if kind == "clean_lot" else "gardens"
	inv[key] = int(inv.get(key, 0)) + 1
	world["block_investment"] = inv
	c["rep"] = int(c["rep"]) + 2
	ledger_append("BLOCK_INVEST", {"character": active, "kind": kind, "amount": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "The block looks a little better tonight. Rep +2."}

func payphone_tip() -> Dictionary:
	# Idea 6 — PAYPHONE NETWORK: payphones across the map are mission
	# contacts + anonymous tips. A tip is a real fact from the ledger
	# (richest open shop, the rival's stage, a district's turf holder) —
	# read-only, never invented. 10 minutes, free, once per payphone visit.
	var line := ""
	var best := ""
	var best_cash := 0.0
	for bid in shops:
		var shop: Dictionary = shops[bid]
		if bool(shop.get("open", true)) and float(shop.get("cash", 0.0)) > best_cash:
			best_cash = float(shop.get("cash", 0.0))
			best = String(GameData.business_by_id(bid).get("name", bid))
	var rival: Dictionary = world.get("rival", {})
	if int(rival.get("stage", 0)) >= 1:
		line = "Anonymous: Rico's been asking about you. Stage %d." % int(rival.get("stage", 0))
	elif best != "":
		line = "Anonymous: %s has the fattest till tonight ($%.0f)." % [best, best_cash]
	else:
		line = "Anonymous: The block is quiet. Enjoy it."
	advance_time(10.0)
	phone_add_text("Payphone", line)
	ledger_append("PAYPHONE_TIP", {"character": active, "line": line})
	emit_signal("state_changed")
	return {"ok": true, "msg": line}

func plan_heist_full(business_id: String, style: String, crew: int, driver: String) -> Dictionary:
	# Idea 7 — HEIST PLANNING BOARD: at the safehouse, pick the crew
	# (0-2, needs a gang for a crew), the approach (stealth/loud), and the
	# getaway driver (needs a car + driving skill 3+). The plan changes
	# the mission: each crew member takes 20% of the take, and a getaway
	# driver shortens the search after the robbery.
	var res := plan_heist(business_id, style)
	if not bool(res.get("ok", false)):
		return res
	var plan: Dictionary = world.get("heist_plan", {})
	var c := active_char()
	var max_crew := 2 if String(c.get("gang", "")) != "" else 0
	plan["crew"] = clampi(crew, 0, max_crew)
	plan["driver"] = driver if (driver == "" or (String(c.get("car", "")) != "" and int(c["skills"].get("driving", 1)) >= 3)) else ""
	world["heist_plan"] = plan
	ledger_append("HEIST_BOARD", {"character": active, "business": business_id, "crew": int(plan["crew"]), "driver": String(plan["driver"])})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Plan set: %s, %s, crew %d%s." % [GameData.business_by_id(business_id).get("name", business_id), style, int(plan["crew"]), ", getaway driver set" if String(plan["driver"]) != "" else ", no driver"]}

func snitch_clue() -> Dictionary:
	# Idea 8 — FIND THE SNITCH: gather clues (gossip, payphone tips, the
	# evidence room). Each clue found is a real ledger fact; 3 clues is
	# enough to accuse with confidence.
	var snitch: Dictionary = world.get("snitch", {})
	if bool(snitch.get("resolved", false)):
		return {"ok": false, "msg": "The snitch question is already settled."}
	var found := int(snitch.get("clues_found", 0)) + 1
	snitch["clues_found"] = found
	world["snitch"] = snitch
	ledger_append("SNITCH_CLUE", {"character": active, "clues": found})
	emit_signal("state_changed")
	if found >= 3:
		return {"ok": true, "msg": "That's 3 clues. You know who it is now — accuse them, or let it ride."}
	return {"ok": true, "msg": "Clue %d of 3. Keep digging." % found}

func accuse_snitch(npc_id: String) -> Dictionary:
	# Accuse a contact of being the informant. Right: +10 rep, +5 respect,
	# the snitch is exposed. Wrong: -10 rep, -10 friend with the accused.
	var snitch: Dictionary = world.get("snitch", {})
	if bool(snitch.get("resolved", false)):
		return {"ok": false, "msg": "The snitch question is already settled."}
	if int(snitch.get("clues_found", 0)) < 2:
		return {"ok": false, "msg": "You need at least 2 clues before you point a finger."}
	var c := active_char()
	snitch["accused"] = true
	snitch["resolved"] = true
	world["snitch"] = snitch
	if String(snitch.get("suspect", "")) == npc_id:
		c["rep"] = int(c["rep"]) + 10
		c["respect"] = mini(100, int(c["respect"]) + 5)
		ledger_append("SNITCH_EXPOSED", {"character": active, "npc": npc_id})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Right. %s was the informant — the block knows now. Rep +10." % GameData.npc_display_name(npc_id)}
	bond(npc_id, "friend", -10)
	c["rep"] = maxi(0, int(c["rep"]) - 10)
	ledger_append("FALSE_ACCUSATION", {"character": active, "npc": npc_id})
	emit_signal("state_changed")
	return {"ok": false, "msg": "Wrong. %s wasn't the snitch — and now they know you thought so. Rep -10." % GameData.npc_display_name(npc_id)}

func set_injury(injury_type: String, severity: int) -> void:
	# Idea 9 — CLINIC + INJURIES: an injury persists until treated at the
	# clinic (cash) or waited out (1 severity per in-game day). While
	# injured, movement is impaired (player.gd reads the severity).
	var c := active_char()
	c["injury"] = {"type": injury_type, "severity": clampi(severity, 1, 3)}
	ledger_append("INJURED", {"character": active, "type": injury_type, "severity": int(c["injury"]["severity"])})
	emit_signal("state_changed")

func check_injury() -> void:
	# Called when the player's health drops: health below 30 means an
	# injury (a sprain from a hard landing, a wound from a fight).
	var c := active_char()
	if int(c["skills"]["health"]) < 30 and int((c.get("injury", {}) as Dictionary).get("severity", 0)) == 0:
		set_injury("sprain", 1)

func treat_injury() -> Dictionary:
	# At the clinic: $50 per severity, or wait it out (1/day). The clinic
	# is a real place (St. Anthony Clinic) with an interior.
	var c := active_char()
	var sev := int((c.get("injury", {}) as Dictionary).get("severity", 0))
	if sev <= 0:
		return {"ok": false, "msg": "You're not injured."}
	var cost := 50.0 * float(sev)
	if float(c["cash"]) < cost:
		return {"ok": false, "msg": "Treatment is $%.0f. You have $%.2f — or wait it out (1 severity a day)." % [cost, float(c["cash"])]}
	if not spend(cost, "clinic treatment"):
		return {"ok": false, "msg": "Payment failed."}
	c["injury"] = {"type": "", "severity": 0}
	c["skills"]["health"] = mini(100, int(c["skills"]["health"]) + 20)
	ledger_append("TREATED", {"character": active, "amount": cost})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Treated at the clinic. Health +20, injury gone."}

func start_rumor(target: String) -> Dictionary:
	# Idea 10 — RUMORS: start a rumor about a rival gang or a shop (1
	# favor). Rumors move prices (+10% at the target shop), heat, and NPC
	# behavior. True rumors come from ledger events; false ones are the
	# player's own invention — and they can backfire.
	var c := active_char()
	if int(c.get("favors", 0)) < 1:
		return {"ok": false, "msg": "Starting a rumor costs 1 favor. You have none."}
	c["favors"] = int(c["favors"]) - 1
	var rumors: Array = world.get("rumors", [])
	rumors.append({"target": target, "true": false, "strength": 1, "at": int(world["minutes"])})
	world["rumors"] = rumors
	ledger_append("RUMOR_STARTED", {"character": active, "target": target})
	# v1.4.0 ABC×XYZ — a rumor is hearsay by construction: the Watcher
	# scales it by trust (0.4 — the player's own invention) and the
	# provenance stays "hearsay", never witnessed fact. The target
	# shopkeeper hears about it (+0.02 mood).
	abc_observe("rumor", {
		"actor": active, "other": target,
		"relationship": {"friend": 0, "enemy": 0},
		"observation": "hearsay", "trust": 0.4,
		"context": "started a rumor about " + target,
		"facts": [], "unknowns": ["whether anyone believes it", "whether it backfires"],
	})
	AbcXyz.nudge_mood(abc_moods, target, "rumor")
	emit_signal("state_changed")
	return {"ok": true, "msg": "Word spreads about %s. Prices there will feel it." % target}

func squash_rumor(index: int) -> Dictionary:
	# Squash a rumor: $50 or 1 favor. Removes it and its price effect.
	var rumors: Array = world.get("rumors", [])
	if index < 0 or index >= rumors.size():
		return {"ok": false, "msg": "No such rumor."}
	var c := active_char()
	if float(c["cash"]) >= 50.0:
		spend(50.0, "squash rumor")
	elif int(c.get("favors", 0)) >= 1:
		c["favors"] = int(c["favors"]) - 1
	else:
		return {"ok": false, "msg": "Squashing a rumor costs $50 or 1 favor."}
	var r: Dictionary = rumors[index]
	rumors.remove_at(index)
	world["rumors"] = rumors
	ledger_append("RUMOR_SQUASHED", {"character": active, "target": String(r.get("target", ""))})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Rumor squashed. The block moves on."}

func fight_bout() -> Dictionary:
	# Idea 12 — BOXING GYM: fight a bout at the gym (Ellis). $20 entry,
	# win chance 0.3 + 0.05 per strength. Win: $60 + rep +3. Lose: health
	# -20 + rep -1. The gym is the hub for stamina/melee training.
	var c := active_char()
	if float(c["cash"]) < 20.0:
		return {"ok": false, "msg": "A bout costs $20 to enter. You have $%.2f." % float(c["cash"])}
	if not spend(20.0, "boxing bout"):
		return {"ok": false, "msg": "Payment failed."}
	var win_chance := 0.3 + 0.05 * float(int(c["skills"].get("strength", 2)))
	var won := randf() < win_chance
	advance_time(30.0)
	if won:
		c["cash"] = float(c["cash"]) + 60.0
		c["rep"] = int(c["rep"]) + 3
		ledger_append("BOUT_WON", {"character": active})
		emit_signal("state_changed")
		return {"ok": true, "msg": "You win the bout — $60 and the gym is talking. Rep +3."}
	c["skills"]["health"] = maxi(5, int(c["skills"]["health"]) - 20)
	c["rep"] = maxi(0, int(c["rep"]) - 1)
	check_injury()
	ledger_append("BOUT_LOST", {"character": active})
	emit_signal("state_changed")
	return {"ok": true, "msg": "You lose the bout. Health -20, rep -1. Train more."}

func borrow_car(friend_id: String) -> Dictionary:
	# Idea 13 — BORROWED CARS: a friend (trust >= 50) lends a car, with
	# conditions — bring it back clean, no heat in it. Damage or dirt
	# costs rep when you return it.
	if int(rel(friend_id).get("friend", 0)) < 50:
		return {"ok": false, "msg": "%s doesn't trust you enough to lend a car yet (friend 50)." % GameData.npc_display_name(friend_id)}
	var c := active_char()
	if String(c.get("car", "")) != "":
		return {"ok": false, "msg": "You already have a car out."}
	var entry := stored_car_new("clean_sedan", "garage_home")
	entry["borrowed_from"] = friend_id
	entry["borrowed_damage"] = 0
	var stored: Array = c.get("stored_cars", [])
	stored.append(entry)
	c["stored_cars"] = stored
	c["car"] = "clean_sedan"
	ledger_append("CAR_BORROWED", {"character": active, "from": friend_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "%s lends you their sedan. Bring it back clean, no heat in it." % GameData.npc_display_name(friend_id)}

func return_borrowed_car() -> Dictionary:
	# Return a borrowed car: clean + no heat = +5 friend; damaged = -5
	# friend + rep -2; heat in it = -10 friend.
	var c := active_char()
	var stored: Array = c.get("stored_cars", [])
	var idx := -1
	var entry := {}
	for i in range(stored.size()):
		var s: Dictionary = stored[i]
		if String(s.get("borrowed_from", "")) != "":
			idx = i
			entry = s
	if idx < 0:
		return {"ok": false, "msg": "You're not borrowing a car."}
	var friend_id := String(entry.get("borrowed_from", ""))
	var damage := int(entry.get("damage", 0))
	stored.remove_at(idx)
	c["stored_cars"] = stored
	if String(c.get("car", "")) == String(entry.get("id", "")):
		c["car"] = ""
	if damage >= 20:
		bond(friend_id, "friend", -5)
		c["rep"] = maxi(0, int(c["rep"]) - 2)
		ledger_append("CAR_RETURNED_DAMAGED", {"character": active, "from": friend_id, "damage": damage})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Returned damaged (%d). %s is not happy. Rep -2." % [damage, GameData.npc_display_name(friend_id)]}
	if int(c["heat"]) > 0:
		bond(friend_id, "friend", -10)
		ledger_append("CAR_RETURNED_HOT", {"character": active, "from": friend_id})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Returned it hot — the cops were looking. %s won't lend again soon." % GameData.npc_display_name(friend_id)}
	bond(friend_id, "friend", 5)
	ledger_append("CAR_RETURNED", {"character": active, "from": friend_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Returned clean. %s trusts you more now." % GameData.npc_display_name(friend_id)}

func buy_back_pawned(index: int) -> Dictionary:
	# Idea 14 — PAWN SHOP: sell anything (50% at the pawn), buy it back
	# for 150% of the sale price within 7 days. The fence pays more for
	# hot goods; the pawn is the honest price.
	var pawned: Array = world.get("pawned", [])
	if index < 0 or index >= pawned.size():
		return {"ok": false, "msg": "No such pawned item."}
	var entry: Dictionary = pawned[index]
	if int(world["minutes"]) - int(entry.get("at", 0)) > 7 * 1440:
		pawned.remove_at(index)
		world["pawned"] = pawned
		return {"ok": false, "msg": "Too late — the pawn shop sold it on."}
	var price := roundf(float(entry.get("sale_price", 0.0)) * 1.5 * 100.0) / 100.0
	var c := active_char()
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "Buying it back costs $%.2f. You have $%.2f." % [price, float(c["cash"])]}
	if not spend(price, "buy back pawned " + String(entry.get("item", ""))):
		return {"ok": false, "msg": "Payment failed."}
	pawned.remove_at(index)
	world["pawned"] = pawned
	var inv: Array = c.get("inventory", [])
	inv.append(String(entry.get("item", "")))
	c["inventory"] = inv
	ledger_append("PAWN_BUYBACK", {"character": active, "item": String(entry.get("item", "")), "amount": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Bought back your %s for $%.2f." % [GameData.item_by_id(String(entry.get("item", ""))).get("name", entry.get("item", "")), price]}

func launder(amount: float, business_id: String) -> Dictionary:
	# Idea 18 — CLEAN MONEY LAUNDRY: wash unfenced loot through the
	# taqueria or laundromat — a flat 20% cut (better than the fence's
	# 15-45% when heat is high), with a 10% risk the wash is noticed
	# (heat +1, the business closes 1 day). Ties pocket/unfenced/banked.
	if business_id != "taqueria" and business_id != "lavanderia":
		return {"ok": false, "msg": "Only the taqueria or the laundromat washes money."}
	if not shop_is_open(business_id):
		return {"ok": false, "msg": "%s is closed right now." % GameData.business_by_id(business_id)["name"]}
	var c := active_char()
	if amount <= 0.0 or float(c.get("loot", 0.0)) < amount:
		return {"ok": false, "msg": "You only have $%.2f in unfenced loot." % float(c.get("loot", 0.0))}
	var clean := roundf(amount * 0.8 * 100.0) / 100.0
	c["loot"] = float(c["loot"]) - amount
	c["cash"] = float(c["cash"]) + clean
	if randf() < 0.10:
		add_heat(1, "laundry noticed")
		var shop: Dictionary = shops[business_id]
		shop["open"] = false
		shop["closed_until"] = int(world["minutes"]) + 1440
		ledger_append("LAUNDER_NOTICED", {"character": active, "business": business_id, "amount": amount})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Washed $%.2f — but somebody noticed. Heat +1, %s closes for a day." % [clean, GameData.business_by_id(business_id)["name"]]}
	ledger_append("LAUNDER", {"character": active, "business": business_id, "amount": amount, "clean": clean})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Washed $%.2f of loot through %s (20%% cut). Clean cash." % [clean, GameData.business_by_id(business_id)["name"]]}

func driving_escape() -> void:
	# Idea 19 — GETAWAY DRIVER REP: escaping a chase while driving grows
	# the driving skill. Every 25 XP is +1 driving (max 10). Tighter
	# handling + cops lose you faster (see car.gd + the search decay).
	var c := active_char()
	c["driving_xp"] = float(c.get("driving_xp", 0.0)) + 10.0
	var level := mini(10, 1 + int(float(c["driving_xp"]) / 25.0))
	if level > int(c["skills"].get("driving", 1)):
		c["skills"]["driving"] = level
		ledger_append("DRIVING_UP", {"character": active, "level": level})
		emit_signal("toast", "Getaway driving up — level %d. The car answers quicker now." % level)

func call_lawyer(what: String) -> Dictionary:
	# Idea 20 — CALL YOUR LAWYER: Saul, the lawyer contact. He can cut a
	# fine in half ($100 or 1 favor) or beat a charge outright ($300 or 2
	# favors, when arrested). Limited to 3 uses per game — he doesn't work
	# for free forever.
	if int(world.get("lawyer_uses", 0)) >= 3:
		return {"ok": false, "msg": "Saul's done with you — 3 uses, that's the retainer."}
	var c := active_char()
	match what:
		"cut_fine":
			var stars := wanted_stars()
			if stars <= 0:
				return {"ok": false, "msg": "You're clean — no fine for Saul to cut."}
			if float(c["cash"]) >= 100.0:
				spend(100.0, "lawyer cut fine")
			elif int(c.get("favors", 0)) >= 1:
				c["favors"] = int(c["favors"]) - 1
				ledger_append("FAVOR_SPEND", {"character": active, "what": "lawyer", "cost": 1})
			else:
				return {"ok": false, "msg": "Saul wants $100 or 1 favor."}
			world["lawyer_uses"] = int(world.get("lawyer_uses", 0)) + 1
			# Halve the heat (the fine is halved too — the next pay_fine
			# call charges half).
			c["heat"] = maxi(0, int(c["heat"]) - maxi(1, int(c["heat"]) / 2))
			ledger_append("LAWYER_FINE", {"character": active, "heat_after": int(c["heat"])})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Saul makes some calls. Heat %d — the fine is halved." % int(c["heat"])}
		"beat_charge":
			if not bool(jail.get("in_jail", false)):
				return {"ok": false, "msg": "You're not in jail — nothing to beat."}
			if float(c["cash"]) >= 300.0:
				spend(300.0, "lawyer beat charge")
			elif int(c.get("favors", 0)) >= 2:
				c["favors"] = int(c["favors"]) - 2
				ledger_append("FAVOR_SPEND", {"character": active, "what": "lawyer", "cost": 2})
			else:
				return {"ok": false, "msg": "Beating a charge costs $300 or 2 favors."}
			world["lawyer_uses"] = int(world.get("lawyer_uses", 0)) + 1
			jail = {"in_jail": false, "days_left": 0, "charge": "", "bond": 0.0, "day_routine": 0}
			c["in_jail"] = false
			ledger_append("LAWYER_CHARGE", {"character": active})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Saul beats the charge. You walk — no jail time, no conviction."}
	return {"ok": false, "msg": "Saul doesn't do that."}

func race_league_race(player_time_s: float) -> Dictionary:
	# Idea 17 — RACING LEAGUE: a season is 5 races. Each race, 3 AI
	# racers post times near the player's; points 10/6/4/2 by place.
	# After 5 races the champion takes $500 + rep +10. Standings live on
	# the world, saved with the game.
	var league: Dictionary = world.get("race_league", {"season": 1, "races_done": 0, "player_points": 0, "standings": {}})
	var ai_times: Array = []
	for i in range(3):
		ai_times.append(player_time_s * randf_range(0.92, 1.12))
	ai_times.sort()
	var place := 1
	for t in ai_times:
		if float(t) < player_time_s:
			place += 1
	var points: int = int([10, 6, 4, 2][place - 1])
	league["player_points"] = int(league.get("player_points", 0)) + points
	league["races_done"] = int(league.get("races_done", 0)) + 1
	var sess: Dictionary = world.get("session", {})
	sess["races"] = int(sess.get("races", 0)) + 1
	world["session"] = sess
	ledger_append("LEAGUE_RACE", {"character": active, "place": place, "points": points, "season": int(league.get("season", 1))})
	if int(league["races_done"]) >= 5:
		# Season over: the player wins the championship if they have the
		# most points (the AI totals are simulated from their race times).
		var ai_total := 0
		for i in range(5):
			ai_total += [10, 6, 4, 2][randi() % 4]
		var champion := int(league.get("player_points", 0)) >= ai_total
		league["races_done"] = 0
		league["season"] = int(league.get("season", 1)) + 1
		if champion:
			league["player_points"] = 0
			world["race_league"] = league
			pay(500.0, "racing league championship")
			var c := active_char()
			c["rep"] = int(c["rep"]) + 10
			ledger_append("LEAGUE_CHAMPION", {"character": active, "season": int(league.get("season", 1)) - 1})
			emit_signal("state_changed")
			return {"ok": true, "msg": "Season champion! $500 and the block knows your name. Rep +10."}
		league["player_points"] = 0
		world["race_league"] = league
		ledger_append("LEAGUE_SEASON_END", {"character": active, "champion": false})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Season over — you didn't take the championship. Next season starts now."}
	world["race_league"] = league
	emit_signal("state_changed")
	return {"ok": true, "msg": "Race %d of the season — you placed %d (+%d pts). Total: %d." % [int(league.get("races_done", 0)), place, points, int(league.get("player_points", 0))]}

# ---------------------------------------------------------------- third batch (John, 23:32 CST) — each maps to an existing system
func hideout_move() -> Dictionary:
	# Idea 1 — HIDEOUT MOVE: after a big heat spike (heat >= 4), Rosa
	# arranges a temporary hideout in another district ($100 or 1 favor).
	# Lay low until heat cools — heat decays 2x in the hideout, and the
	# main missions pause (main checks the hideout flag before advancing
	# mission steps).
	var c := active_char()
	if int(c["heat"]) < 4:
		return {"ok": false, "msg": "You're not hot enough to need a hideout."}
	if float(c["cash"]) >= 100.0:
		spend(100.0, "hideout move")
	elif int(c.get("favors", 0)) >= 1:
		c["favors"] = int(c["favors"]) - 1
		ledger_append("FAVOR_SPEND", {"character": active, "what": "hideout", "cost": 1})
	else:
		return {"ok": false, "msg": "Rosa needs $100 or 1 favor to set it up."}
	var districts := ["north_avenue", "south_avenue", "west_blocks", "waterfront"]
	var dest: String = districts[randi() % districts.size()]
	world["hideout"] = {"district": dest, "until": int(world["minutes"]) + 360}
	current_district = dest
	world["district"] = dest
	ledger_append("HIDEOUT_MOVE", {"character": active, "district": dest})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Rosa hides you in %s for 6 hours. Heat decays twice as fast there — missions wait." % dest}

func dap(npc_id: String) -> Dictionary:
	# Idea 6 — HANDSHAKE / DAP REP: greet people on the block. +1 rep and
	# +1 friend, once per NPC per day. Ignoring everyone costs a little
	# (the day-change checks: no daps in a day = rep -1).
	var c := active_char()
	var day: int = int(date_parts()["total_days"])
	var key := "dap_day_" + npc_id
	if int(c["flags"].get(key, -1)) == day:
		return {"ok": false, "msg": "You already dapped them up today."}
	c["flags"][key] = day
	c["flags"]["daps_today"] = int(c["flags"].get("daps_today", 0)) + 1
	c["rep"] = int(c["rep"]) + 1
	bond(npc_id, "friend", 1)
	ledger_append("DAP", {"character": active, "npc": npc_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Dap. %s sees you. Rep +1." % GameData.npc_display_name(npc_id)}

func mural_commission(business_id: String) -> Dictionary:
	# Idea 7 — MURAL COMMISSIONS: paid art work for a shop owner ($100,
	# +5 rep, +1 artist path). Requires a tag painted in that district
	# first — the owner has seen your work.
	var tags: Dictionary = world.get("tags", {})
	var district := String(GameData.BUSINESS_DISTRICTS.get(business_id, "little_village"))
	if not tags.has(district):
		return {"ok": false, "msg": "Paint a tag in %s first — the owner wants to see your work." % district}
	var c := active_char()
	pay(100.0, "mural commission " + business_id)
	c["rep"] = int(c["rep"]) + 5
	c["paths"]["artist"] = int(c["paths"]["artist"]) + 1
	ledger_append("MURAL_COMMISSION", {"character": active, "business": business_id, "amount": 100.0})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Mural done at %s — $100, rep +5. The block walks past your work every day." % GameData.business_by_id(business_id).get("name", business_id)}

func block_captain_quest(kind: String) -> Dictionary:
	# Idea 8 — BLOCK CAPTAIN: rep >= 40 makes you the block captain, and
	# neighbors bring problems. A dispute (mediate, +2 block health), a
	# broken streetlight ($50 to fix, +3), a lost dog (find it, +2).
	# Block health feeds the price modifier (-5% when health >= 70).
	var c := active_char()
	if int(c["rep"]) < 40:
		return {"ok": false, "msg": "The block doesn't bring you problems yet — rep 40."}
	var health := int(world.get("block_health", 50))
	match kind:
		"dispute":
			advance_time(20.0)
			health = mini(100, health + 2)
			c["rep"] = int(c["rep"]) + 2
		"streetlight":
			if float(c["cash"]) < 50.0:
				return {"ok": false, "msg": "Fixing the light costs $50. You have $%.2f." % float(c["cash"])}
			spend(50.0, "fix streetlight")
			advance_time(30.0)
			health = mini(100, health + 3)
			c["rep"] = int(c["rep"]) + 2
		"lost_dog":
			advance_time(30.0)
			health = mini(100, health + 2)
			c["rep"] = int(c["rep"]) + 2
			bond("dog", "friend", 5)
		_:
			return {"ok": false, "msg": "No such problem."}
	world["block_health"] = health
	ledger_append("BLOCK_CAPTAIN", {"character": active, "kind": kind, "health": health})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Handled. Block health %d." % health}

func feed_dog() -> Dictionary:
	# Idea 9 — STRAY DOG COMPANION: the block's stray follows you when
	# fed ($2, a taco). It warns when cops or rivals are close (main
	# checks the dog's following state + the nearest police/rival).
	var c := active_char()
	if float(c["cash"]) < 2.0:
		return {"ok": false, "msg": "A taco for the dog is $2."}
	if not spend(2.0, "feed the dog"):
		return {"ok": false, "msg": "Payment failed."}
	world["dog"] = {"fed": true, "fed_at": int(world["minutes"]), "following": true}
	ledger_append("DOG_FED", {"character": active})
	emit_signal("state_changed")
	return {"ok": true, "msg": "The stray eats, then falls in behind you. It'll growl when trouble's close."}

func court_hearing() -> Dictionary:
	# Idea 10 — COURT HEARINGS: a big charge (murder, or heat >= 5) means
	# a hearing. The lawyer, the record, and the rep decide the outcome:
	# acquitted (no jail, heat -2), reduced (half the sentence), or full.
	var c := active_char()
	var charge: String = jail.get("charge", "")
	if not bool(jail.get("in_jail", false)):
		return {"ok": false, "msg": "You're not facing a charge."}
	var score := 0
	if bool(world.get("lawyer_retained", false)):
		score += 3
	if int(c["rep"]) >= 40:
		score += 2
	if int(c["rep"]) >= 20:
		score += 1
	score -= int((c["record"] as Dictionary).get("arrests", 0))
	score -= 2 if charge == "murder" else 0
	var days := int(jail.get("days_left", 0))
	if score >= 3:
		jail = {"in_jail": false, "days_left": 0, "charge": "", "bond": 0.0, "day_routine": 0}
		c["in_jail"] = false
		c["heat"] = maxi(0, int(c["heat"]) - 2)
		ledger_append("HEARING_ACQUITTED", {"character": active, "charge": charge, "score": score})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Acquitted. The judge heard your name on the block — and your lawyer. You walk."}
	if score >= 0:
		jail["days_left"] = maxi(1, days / 2)
		ledger_append("HEARING_REDUCED", {"character": active, "charge": charge, "score": score, "days_left": int(jail["days_left"])})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Reduced sentence — %d days left instead of %d." % [int(jail["days_left"]), days]}
	ledger_append("HEARING_FULL", {"character": active, "charge": charge, "score": score})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Full sentence stands — %d days. The record speaks louder than the rep." % days}

func family_dinner(topic: String) -> Dictionary:
	# Idea 12 — FAMILY DINNER AT ROSA'S: Sunday dinner, every week.
	# Choices at the table change relationships and unlock missions.
	var c := active_char()
	if (date_parts()["total_days"] % 7) != 6:
		return {"ok": false, "msg": "Sunday dinner is on Sundays. Rosa's table is open then."}
	if int(c["flags"].get("dinner_week", -1)) == int(world["minutes"]) / 10080:
		return {"ok": false, "msg": "You already ate this week. Next Sunday."}
	c["flags"]["dinner_week"] = int(world["minutes"]) / 10080
	advance_time(90.0)
	match topic:
		"block":
			bond("rosa", "friend", 5)
			bond("don_mateo", "friend", 3)
		"future":
			bond("rosa", "friend", 3)
			c["flags"]["dinner_future"] = true
		"past":
			bond("rosa", "friend", 5)
			bond("aunt", "friend", 3)
		_:
			return {"ok": false, "msg": "No such topic."}
	ledger_append("FAMILY_DINNER", {"character": active, "topic": topic})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Sunday dinner. The table is full, the stories are long, and the block feels like family."}

func haggle(item_id: String, offer: float) -> Dictionary:
	# Idea 13 — SWAP MEET: weekend market (Saturday/Sunday) for rare
	# items, car parts, clothes, with haggling. Offer >= 75% of the price
	# and the vendor usually takes it; lower and they counter (or walk).
	var item := GameData.item_by_id(item_id)
	if item.is_empty():
		return {"ok": false, "msg": "No such item."}
	if (date_parts()["total_days"] % 7) < 5:
		return {"ok": false, "msg": "The swap meet is Saturday and Sunday."}
	var price := float(item["price"])
	if offer < price * 0.75:
		return {"ok": false, "msg": "The vendor laughs. \"%.0f? Come back with %.0f.\"" % [offer, price * 0.75]}
	var c := active_char()
	if float(c["cash"]) < offer:
		return {"ok": false, "msg": "You can't afford $%.2f." % offer}
	if not spend(offer, "swap meet " + item_id):
		return {"ok": false, "msg": "Payment failed."}
	_apply_item_effect(item)
	ledger_append("SWAP_MEET", {"character": active, "item": item_id, "paid": offer, "list": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Deal — %s for $%.2f (listed $%.2f)." % [item["name"], offer, price]}

func get_tattoo(design: String) -> Dictionary:
	# Idea 19 (fourth batch) — TATTOO SHOP: ink with meaning/rep effects.
	# "26th" (+5 rep), "Rosa's rose" (+5 friend with Rosa), "Skull"
	# (+5 fear). $80, and the artist tells a story with each one.
	var designs := {"26th": {"rep": 5, "fear": 0}, "rose": {"rep": 0, "fear": 0}, "skull": {"rep": 0, "fear": 5}}
	if not designs.has(design):
		return {"ok": false, "msg": "No such design."}
	var c := active_char()
	if float(c["cash"]) < 80.0:
		return {"ok": false, "msg": "Ink is $80. You have $%.2f." % float(c["cash"])}
	if not spend(80.0, "tattoo " + design):
		return {"ok": false, "msg": "Payment failed."}
	var d: Dictionary = designs[design]
	c["rep"] = int(c["rep"]) + int(d["rep"])
	c["fear"] = mini(100, int(c["fear"]) + int(d["fear"]))
	if design == "rose":
		bond("rosa", "friend", 5)
	var tattoos: Array = c.get("flags", {}).get("tattoos", [])
	tattoos.append(design)
	c["flags"]["tattoos"] = tattoos
	ledger_append("TATTOO", {"character": active, "design": design})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Ink done — %s. The artist's story stays with you." % design}

func clean_home(safehouse_id: String) -> Dictionary:
	# PART C — HOUSECLEANING WITH RESTRAINTS (the parent's reading of
	# John's words): clean your home at the safehouse, part of the home
	# loop (ties to community service). RESTRAINTS, plainly: it takes 30
	# in-game minutes, costs $5 in cleaning supplies, and has a cooldown
	# of once per in-game day so it can't be farmed. A clean home gives a
	# small rest bonus: sleeping there restores +10% more energy.
	var c := active_char()
	var day: int = int(date_parts()["total_days"])
	if int(c["flags"].get("cleaned_day", -1)) == day:
		return {"ok": false, "msg": "Already cleaned today. Once a day — that's the rule, or it stops meaning anything."}
	if float(c["cash"]) < 5.0:
		return {"ok": false, "msg": "Cleaning supplies are $5. You have $%.2f." % float(c["cash"])}
	if not spend(5.0, "clean home " + safehouse_id):
		return {"ok": false, "msg": "Payment failed."}
	advance_time(30.0)
	c["flags"]["cleaned_day"] = day
	world["home_clean"] = {"safehouse": safehouse_id, "day": day}
	ledger_append("HOME_CLEANED", {"character": active, "safehouse": safehouse_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Home's clean. Tonight's sleep will hit harder (+10% rest)."}

# ---------------------------------------------------------------- fourth batch (John, 23:34 CST) — each maps to an existing system
func band_step(step: int) -> Dictionary:
	# Idea 1 — GARAGE BAND: record a demo (mission chain), play gigs
	# (events), the block shows up (NPC attendance scales with rep).
	# Step 1: write a song (community center, 30 min). Step 2: record the
	# demo ($50 at Discos 26). Step 3: play a gig at the block party.
	var band: Dictionary = world.get("band", {"stage": 0, "demo": false, "gigs": 0})
	var c := active_char()
	if step == 1 and int(band.get("stage", 0)) == 0:
		advance_time(30.0)
		band["stage"] = 1
		world["band"] = band
		ledger_append("BAND_SONG", {"character": active})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Song written. Now record the demo at Discos 26 ($50)."}
	if step == 2 and int(band.get("stage", 0)) == 1:
		if float(c["cash"]) < 50.0:
			return {"ok": false, "msg": "Recording the demo costs $50."}
		spend(50.0, "record demo")
		band["stage"] = 2
		band["demo"] = true
		world["band"] = band
		ledger_append("BAND_DEMO", {"character": active})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Demo recorded. The block party is your stage — play a gig."}
	if step == 3 and int(band.get("stage", 0)) == 2:
		var attendance := 5 + int(c["rep"]) / 10
		band["gigs"] = int(band.get("gigs", 0)) + 1
		band["stage"] = 0
		world["band"] = band
		pay(40.0 + float(attendance), "gig at the block party")
		c["rep"] = int(c["rep"]) + 3
		ledger_append("BAND_GIG", {"character": active, "attendance": attendance})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Gig played — %d people showed up. $%.2f and the block is singing along." % [attendance, 40.0 + float(attendance)]}
	return {"ok": false, "msg": "That step isn't open right now."}

func set_store_markup(business_id: String, markup: float) -> Dictionary:
	# Idea 2 — OWN THE CORNER STORE: buy the store, stock it, set prices
	# (the player's own markup -10%/0%/+10% — the shop's income scales),
	# deal with shoplifters (an NPC event when the player owns a store).
	if not owns_business(business_id):
		return {"ok": false, "msg": "You don't own that store."}
	if markup < -0.10 or markup > 0.10:
		return {"ok": false, "msg": "Markup is -10% to +10%."}
	var c := active_char()
	c["flags"]["markup_" + business_id] = markup
	ledger_append("STORE_MARKUP", {"character": active, "business": business_id, "markup": markup})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Prices at %s set to %+.0f%%." % [GameData.business_by_id(business_id).get("name", business_id), markup * 100.0]}

func library_read() -> Dictionary:
	# Idea 3 — LIBRARY: read for skill boosts (+1 knowledge, 30 min).
	var c := active_char()
	advance_time(30.0)
	c["skills"]["knowledge"] = mini(10, int(c["skills"]["knowledge"]) + 1)
	ledger_append("LIBRARY_READ", {"character": active})
	emit_signal("state_changed")
	return {"ok": true, "msg": "An hour in the stacks. Knowledge +1."}

func library_research() -> Dictionary:
	# Idea 3: computers for clues/research — reveals a real fact about
	# the snitch question or the block (read-only against the ledger).
	var snitch: Dictionary = world.get("snitch", {})
	var line := ""
	if int(snitch.get("clues_found", 0)) < 3 and not bool(snitch.get("resolved", false)):
		line = "The library computer shows a pattern: %s keeps showing up near the police station." % GameData.npc_display_name(String(snitch.get("suspect", "")))
		snitch_clue()
	else:
		line = "The library computer shows the block's history — 26th St, summer 2015, and your name in it."
	advance_time(20.0)
	ledger_append("LIBRARY_RESEARCH", {"character": active, "line": line})
	emit_signal("state_changed")
	return {"ok": true, "msg": line}

func barber_cut() -> Dictionary:
	# Idea 16 — BARBERSHOP: get a cut ($15) — appearance +5, rep +1,
	# and the shop is neutral ground (main skips enemy spawns inside).
	var c := active_char()
	if float(c["cash"]) < 15.0:
		return {"ok": false, "msg": "A cut is $15. You have $%.2f." % float(c["cash"])}
	if not spend(15.0, "barber cut"):
		return {"ok": false, "msg": "Payment failed."}
	advance_time(30.0)
	c["appearance"] = int(c.get("appearance", 50)) + 5
	c["rep"] = int(c["rep"]) + 1
	ledger_append("BARBER_CUT", {"character": active})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Fresh cut. Appearance +5, rep +1. The shop is neutral ground — nobody starts anything in here."}

func barbershop_gossip() -> Dictionary:
	# The barbershop hears the best gossip in the neighborhood: a clue
	# (once per story day) or a rumor.
	var c := active_char()
	var day: int = int(date_parts()["total_days"])
	if int(c["flags"].get("barber_gossip_day", -1)) == day:
		return {"ok": false, "msg": "The shop's told you everything it knows today. Come back tomorrow."}
	c["flags"]["barber_gossip_day"] = day
	advance_time(15.0)
	var res := snitch_clue()
	ledger_append("BARBER_GOSSIP", {"character": active})
	emit_signal("state_changed")
	return {"ok": true, "msg": "The barber leans in: %s" % String(res.get("msg", "somebody's talking."))}

func wash_clothes() -> Dictionary:
	# Idea 5 — LAUNDROMAT: wash clothes at the lavanderia ($5) — a clean
	# outfit reads +1 rep and +1 respect until the next crime. The
	# laundry front ties to the money laundry (launder() already uses it).
	var c := active_char()
	if float(c["cash"]) < 5.0:
		return {"ok": false, "msg": "A wash is $5."}
	if not spend(5.0, "wash clothes"):
		return {"ok": false, "msg": "Payment failed."}
	advance_time(20.0)
	c["rep"] = int(c["rep"]) + 1
	c["flags"]["outfit_clean"] = true
	ledger_append("WASH_CLOTHES", {"character": active})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Clean clothes, clean look. Rep +1 — and the block notices."}

func plant_garden() -> Dictionary:
	# Idea 6 — ROOFTOP GARDEN: grow food for Rosa's kitchen or sell it.
	# $20 seeds, 3 in-game days to grow, harvest for +5 friend with Rosa
	# or $40 cash.
	var garden: Dictionary = world.get("rooftop_garden", {"planted": false, "grown_at": 0})
	if bool(garden.get("planted", false)):
		return {"ok": false, "msg": "Something's already growing up there."}
	var c := active_char()
	if float(c["cash"]) < 20.0:
		return {"ok": false, "msg": "Seeds are $20."}
	if not spend(20.0, "garden seeds"):
		return {"ok": false, "msg": "Payment failed."}
	garden = {"planted": true, "grown_at": int(world["minutes"]) + 3 * 1440, "crop": "tomatoes"}
	world["rooftop_garden"] = garden
	ledger_append("GARDEN_PLANTED", {"character": active})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Planted. Three days and the rooftop feeds somebody."}

func harvest_garden(to_rosa: bool) -> Dictionary:
	var garden: Dictionary = world.get("rooftop_garden", {"planted": false, "grown_at": 0})
	if not bool(garden.get("planted", false)):
		return {"ok": false, "msg": "Nothing planted."}
	if int(world["minutes"]) < int(garden.get("grown_at", 0)):
		return {"ok": false, "msg": "Not grown yet — a few more days."}
	world["rooftop_garden"] = {"planted": false, "grown_at": 0}
	var c := active_char()
	if to_rosa:
		bond("rosa", "friend", 5)
		ledger_append("GARDEN_HARVEST_ROSA", {"character": active})
		emit_signal("state_changed")
		return {"ok": true, "msg": "The harvest goes to Rosa's kitchen. She feeds the block with it. Friend +5."}
	pay(40.0, "garden harvest sold")
	ledger_append("GARDEN_HARVEST_SOLD", {"character": active, "amount": 40.0})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Sold the harvest for $40."}

func vigilante_step(choice: String) -> Dictionary:
	# Idea 7 — VIGILANTE ARC: someone's hurting the neighborhood. Deal
	# with it your way — the ledger records the choice (violent: +fear,
	# +heat; peaceful: +rep, +respect). Three steps, one chain.
	var vig: Dictionary = world.get("vigilante", {"stage": 0, "done": false})
	var c := active_char()
	if bool(vig.get("done", false)):
		return {"ok": false, "msg": "That arc is closed."}
	if int(vig.get("stage", 0)) == 0:
		vig["stage"] = 1
		world["vigilante"] = vig
		ledger_append("VIGILANTE_START", {"character": active})
		emit_signal("state_changed")
		return {"ok": true, "msg": "A neighbor tells you who's hurting the block. Find them — then decide how it ends."}
	if int(vig.get("stage", 0)) == 1:
		if choice == "violent":
			add_heat(2, "vigilante justice")
			c["fear"] = mini(100, int(c["fear"]) + 10)
			vig["stage"] = 2
			world["vigilante"] = vig
			ledger_append("VIGILANTE_VIOLENT", {"character": active})
			emit_signal("state_changed")
			return {"ok": true, "msg": "You handle it the hard way. The block is safer — and a little afraid of you. Fear +10, heat +2."}
		if choice == "peaceful":
			c["rep"] = int(c["rep"]) + 5
			c["respect"] = mini(100, int(c["respect"]) + 5)
			vig["stage"] = 2
			world["vigilante"] = vig
			ledger_append("VIGILANTE_PEACEFUL", {"character": active})
			emit_signal("state_changed")
			return {"ok": true, "msg": "You handle it without a fist. The block respects that more. Rep +5, respect +5."}
		return {"ok": false, "msg": "Violent or peaceful — pick one."}
	if int(vig.get("stage", 0)) == 2:
		vig["done"] = true
		world["vigilante"] = vig
		ledger_append("VIGILANTE_DONE", {"character": active})
		emit_signal("state_changed")
		return {"ok": true, "msg": "The arc closes. The block remembers what you did — and how."}
	return {"ok": false, "msg": "That arc is closed."}

func elder_approval() -> Dictionary:
	# Idea 8 — THE ELDERS: Don Mateo's approval gates big moves (buying a
	# business, brokering a truce, starting a war). Rep >= 30 earns it;
	# rep >= 40 earns it without asking.
	var c := active_char()
	if int(c["rep"]) >= 30:
		c["flags"]["elder_approval"] = true
		ledger_append("ELDER_APPROVAL", {"character": active})
		emit_signal("state_changed")
		return {"ok": true, "msg": "Don Mateo nods. \"You're ready. The block trusts you.\" Big moves are open."}
	return {"ok": false, "msg": "Don Mateo: \"Not yet. The block needs to know your name first.\" (Rep 30.)"}

func has_elder_approval() -> bool:
	return bool(active_char().get("flags", {}).get("elder_approval", false)) or int(active_char()["rep"]) >= 40

func eviction_defense_step(choice: String) -> Dictionary:
	# Idea 12 — EVICTION DEFENSE: a landlord comes for Rosa's and the
	# families. Fight it — legal, political, or otherwise. Handled with
	# care: this mirrors John's own story, and it is his story to tell.
	# The landlord is the antagonist; the families are the focus.
	var ev: Dictionary = world.get("eviction_defense", {"stage": 0, "done": false})
	var c := active_char()
	if bool(ev.get("done", false)):
		return {"ok": false, "msg": "The defense is over — Rosa's still stands."}
	if int(ev.get("stage", 0)) == 0:
		ev["stage"] = 1
		world["eviction_defense"] = ev
		ledger_append("EVICTION_NOTICE", {"character": active})
		emit_signal("state_changed")
		return {"ok": true, "msg": "A notice on Rosa's door. The landlord wants the building — and the families in it. How do you fight it?"}
	if int(ev.get("stage", 0)) == 1:
		match choice:
			"legal":
				if float(c["cash"]) < 200.0:
					return {"ok": false, "msg": "The lawyer needs $200 to file."}
				spend(200.0, "eviction defense legal")
				ev["stage"] = 2
				ev["approach"] = "legal"
				world["eviction_defense"] = ev
			"political":
				ev["stage"] = 2
				ev["approach"] = "political"
				ev["signatures"] = 0
				world["eviction_defense"] = ev
				ledger_append("EVICTION_POLITICAL", {"character": active})
				emit_signal("state_changed")
				return {"ok": true, "msg": "Political: get 5 neighbors to sign. Talk to people on the block — they'll sign for Rosa."}
			"confront":
				add_heat(1, "confronted the landlord")
				ev["stage"] = 2
				ev["approach"] = "confront"
				world["eviction_defense"] = ev
			_:
				return {"ok": false, "msg": "Legal, political, or confront — pick one."}
		ledger_append("EVICTION_DEFENSE", {"character": active, "approach": String(ev.get("approach", ""))})
		emit_signal("state_changed")
		return {"ok": true, "msg": "The fight is on. Finish it — the building's future is the block's future."}
	if int(ev.get("stage", 0)) == 2:
		if String(ev.get("approach", "")) == "political" and int(ev.get("signatures", 0)) < 5:
			return {"ok": false, "msg": "You need 5 signatures — %d so far. Keep talking to neighbors." % int(ev.get("signatures", 0))}
		ev["done"] = true
		world["eviction_defense"] = ev
		c["rep"] = int(c["rep"]) + 10
		c["respect"] = mini(100, int(c["respect"]) + 5)
		ledger_append("EVICTION_STOPPED", {"character": active, "approach": String(ev.get("approach", ""))})
		emit_signal("state_changed")
		return {"ok": true, "msg": "The eviction is stopped. Rosa's still stands — and the block knows who stood for it. Rep +10."}
	return {"ok": false, "msg": "The defense is over."}

func organize_march() -> Dictionary:
	# Idea 13 — PROTEST MARCH: organize it ($100, +5 rep, 10 neighbors
	# walk), protect it (the police presence — de-escalate or it disperses).
	var c := active_char()
	if float(c["cash"]) < 100.0:
		return {"ok": false, "msg": "Organizing the march costs $100 (signs, water, a permit)." }
	if not spend(100.0, "organize march"):
		return {"ok": false, "msg": "Payment failed."}
	c["rep"] = int(c["rep"]) + 5
	ledger_append("MARCH", {"character": active, "marchers": 10})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Ten neighbors walk with you down 26th. The block walks together."}

func community_fund_spend(kind: String) -> Dictionary:
	# Idea 16 — COMMUNITY FUND: neighbors pool money ($10/day when block
	# health is high); you decide how it's spent — clean a lot, fix a
	# streetlight, help a family. Ledgered, and block health rises.
	var fund := float(world.get("community_fund", 0.0))
	var costs := {"clean_lot": 50.0, "streetlight": 50.0, "help_family": 100.0}
	if not costs.has(kind):
		return {"ok": false, "msg": "No such use."}
	var cost: float = costs[kind]
	if fund < cost:
		return {"ok": false, "msg": "The fund holds $%.2f — that costs $%.0f." % [fund, cost]}
	world["community_fund"] = fund - cost
	var health := mini(100, int(world.get("block_health", 50)) + 3)
	world["block_health"] = health
	ledger_append("COMMUNITY_FUND", {"character": active, "kind": kind, "amount": cost})
	emit_signal("state_changed")
	return {"ok": true, "msg": "The fund pays for it. Block health %d." % health}

func play_numbers(bet: float, pick: int) -> Dictionary:
	# Idea 20 — PLAY THE NUMBERS: street lottery. Pick 1-10, bet $5; the
	# winning number is drawn at the end of the day (in the daily upkeep).
	# Win: $50.
	if bet != 5.0:
		return {"ok": false, "msg": "The numbers are $5 a play."}
	if pick < 1 or pick > 10:
		return {"ok": false, "msg": "Pick 1-10."}
	var c := active_char()
	if float(c["cash"]) < 5.0:
		return {"ok": false, "msg": "You need $5 to play."}
	if not spend(5.0, "play the numbers"):
		return {"ok": false, "msg": "Payment failed."}
	var plays: Array = world.get("numbers_plays", [])
	plays.append({"pick": pick, "day": date_parts()["total_days"]})
	world["numbers_plays"] = plays
	ledger_append("NUMBERS_PLAY", {"character": active, "pick": pick})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Played %d. The draw is tonight — $50 if it hits." % pick}

func set_resolution(kind: String) -> Dictionary:
	# Idea 20 (third batch) — NEW YEAR'S RESOLUTION: every January 1st
	# the game offers a resolution, a goal for the year that shapes the
	# missions. "Get rich" (fence cut -5%), "Go straight" (career wages
	# +10%), "Own the block" (business income +10%), "Leave the life"
	# (the ending weights shift toward leaving).
	var kinds := ["get_rich", "go_straight", "own_block", "leave_life"]
	if not kinds.has(kind):
		return {"ok": false, "msg": "No such resolution."}
	world["resolution"] = kind
	ledger_append("RESOLUTION", {"character": active, "kind": kind})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Resolution set: %s. The year will hold you to it." % kind.replace("_", " ")}

# ---------------------------------------------------------------- real date + time (John, 23:29 CST)
# The world's calendar + clock follow the DEVICE'S REAL DATE/TIME (local
# time, no server — the offline rule stands). STORY vs WORLD: story
# missions keep their summer-2015 dates; the ambient world (seasons,
# holidays, weather, schedules, vendors, radio) follows the real date.
# Where they conflict, the world wins for ambient content and the story
# keeps its dates. Event repeats are capped at one firing per real date
# (the anti-farm rule — a rewound clock cannot farm events).
func on_return() -> Dictionary:
	# The returning-player greeting: uses the last-played date from the
	# save, and runs the daily/weekly content check.
	var last := String(world.get("last_real_date", ""))
	var today := RealTimeScript.date_str()
	world["last_real_date"] = today
	var msg := RealTimeScript.greeting()
	if last != "" and last != today:
		msg += " Last time you were here: %s." % last
		ledger_append("RETURN", {"last": last, "today": today})
	emit_signal("state_changed")
	return {"ok": true, "msg": msg, "last": last, "today": today}

func real_event_fired(key: String) -> bool:
	return bool((world.get("real_events_fired", {}) as Dictionary).get(key, false))

func mark_real_event_fired(key: String) -> void:
	(world.get("real_events_fired", {}) as Dictionary)[key] = true

func check_real_date_events() -> Array:
	# Fires the real-date events, once per real date each. Returns the
	# list of events that fired (main toasts them). Christmas: snow,
	# holiday lights + decorations, a Christmas event + missions, holiday
	# vendors, radio Christmas mentions. July 4th: fireworks. New Year's:
	# the resolution offer. Halloween, Thanksgiving, Valentine's, St.
	# Patrick's, Easter: a toast + a small event flag the world reads.
	var d := RealTimeScript.now()
	var fired: Array = []
	var holiday := RealTimeScript.holiday(d)
	if holiday != "":
		var key := RealTimeScript.event_key(d, "holiday_" + holiday)
		if not real_event_fired(key):
			mark_real_event_fired(key)
			fired.append(holiday)
			ledger_append("HOLIDAY", {"holiday": holiday, "date": RealTimeScript.date_str(d)})
	if RealTimeScript.is_sunday(d):
		var key2 := RealTimeScript.event_key(d, "sunday_dinner")
		if not real_event_fired(key2):
			mark_real_event_fired(key2)
			fired.append("sunday_dinner")
	# The winter season can snow (the weather roll picks it up).
	if RealTimeScript.season(d) == "winter" and String(world.get("weather", "clear")) == "clear" and randf() < 0.2:
		set_weather("snow")
		fired.append("snow")
	# New Year's resolution (idea 20, third batch): every January 1st
	# the game offers a resolution — main shows the choice panel.
	if holiday == "new_years":
		var key3 := RealTimeScript.event_key(d, "resolution_offer")
		if not real_event_fired(key3):
			mark_real_event_fired(key3)
			fired.append("resolution_offer")
	if not fired.is_empty():
		emit_signal("state_changed")
	return fired

# ---------------------------------------------------------------- arsenal (John, 23:36 CST)
# Gun shops with multiple weapons, styles, attachments, upgrades,
# grenades, sticky bombs, swords, AKs, bazookas. Each weapon the player
# owns is an INSTANCE in the save: {id, style, attachments [], upgrades
# {damage, fire_rate, range, accuracy, mag, reload}, kills}. The base
# stats live in GameData.WEAPONS; weapon_stats() folds in the instance's
# attachments + upgrades at runtime. NPCs use the same base data.
func weapon_instances() -> Array:
	var c := active_char()
	if not c.has("weapon_instances"):
		c["weapon_instances"] = []
	return c["weapon_instances"]

func _ensure_weapon_instance(weapon_id: String) -> Dictionary:
	for inst in weapon_instances():
		if String(inst.get("id", "")) == weapon_id:
			return inst
	var inst := {"id": weapon_id, "style": "black", "attachments": [], "upgrades": {"damage": 0, "fire_rate": 0, "range": 0, "accuracy": 0, "mag": 0, "reload": 0}, "kills": 0}
	weapon_instances().append(inst)
	return inst

func weapon_stats(weapon_id: String) -> Dictionary:
	# Base stats + the instance's attachments + upgrades, folded in.
	var base: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	if base.is_empty():
		return {}
	var s := base.duplicate()
	var inst := _ensure_weapon_instance(weapon_id)
	for a in inst.get("attachments", []):
		var att: Dictionary = GameData.ATTACHMENTS.get(String(a), {})
		if att.is_empty():
			continue
		s["accuracy"] = clampf(float(s.get("accuracy", 0.5)) + float(att.get("accuracy", 0.0)), 0.0, 1.0)
		s["loudness"] = maxi(0, int(s.get("loudness", 1)) + int(att.get("loudness", 0)))
		s["mag"] = int(float(s.get("mag", 1)) * float(att.get("mag_mult", 1.0)))
		s["recoil"] = float(s.get("recoil", 0.5)) * float(att.get("recoil_mult", 1.0))
		s["assist"] = float(s.get("assist", 0.0)) + float(att.get("assist", 0.0))
	var up: Dictionary = inst.get("upgrades", {})
	s["damage"] = float(s.get("damage", 0)) * (1.0 + 0.10 * int(up.get("damage", 0)))
	s["fire_interval"] = float(s.get("fire_interval", 1.0)) / (1.0 + 0.10 * int(up.get("fire_rate", 0)))
	s["range"] = float(s.get("range", 0.0)) * (1.0 + 0.10 * int(up.get("range", 0)))
	s["accuracy"] = clampf(float(s.get("accuracy", 0.5)) + 0.05 * int(up.get("accuracy", 0)), 0.0, 1.0)
	s["mag"] = int(s.get("mag", 1)) + int(up.get("mag", 0)) * 2
	s["reload_time"] = float(s.get("reload_time", 1.0)) / (1.0 + 0.10 * int(up.get("reload", 0)))
	return s

func buy_weapon(weapon_id: String, shop_id: String) -> Dictionary:
	# Multiple gun shops, different stock/tiers/prices. The licensed shop
	# sells at list; the black-market dealer is +20% and each purchase
	# carries +1 heat (the dealer is watched). Exact catalog match on
	# every purchase (MONEY_SPEND, Demo 1.1 money rules). Throwables are
	# bought as consumables (a stack count in the inventory).
	var shop: Dictionary = GameData.GUN_SHOPS.get(shop_id, {})
	if shop.is_empty():
		return {"ok": false, "msg": "No such gun shop."}
	if not (shop.get("stock", []) as Array).has(weapon_id):
		return {"ok": false, "msg": "%s doesn't stock that." % String(shop.get("name", shop_id))}
	var base: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	if base.is_empty():
		return {"ok": false, "msg": "No such weapon."}
	var price := float(base["price"]) * float(shop.get("markup", 1.0))
	var c := active_char()
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "That costs $%.2f. You have $%.2f." % [price, float(c["cash"])]}
	if not spend(price, "buy weapon " + weapon_id + " at " + shop_id):
		return {"ok": false, "msg": "Payment failed."}
	if String(base.get("kind", "")) == "throwable":
		c["inventory"].append(weapon_id)
	else:
		# The weapons dict shape is {"owned": bool, "mag": int,
		# "reserve": int} for guns and {"owned": bool} for melee.
		var slot := {"owned": true}
		if String(base.get("kind", "")) != "melee":
			slot["mag"] = int(base.get("mag", 1))
			slot["reserve"] = 0
		(c["weapons"] as Dictionary)[weapon_id] = slot
		_ensure_weapon_instance(weapon_id)
	if int(shop.get("heat_risk", 0)) > 0:
		add_heat(int(shop["heat_risk"]), "black-market purchase")
	ledger_append("WEAPON_BOUGHT", {"character": active, "weapon": weapon_id, "shop": shop_id, "price": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Bought the %s at %s for $%.2f." % [String(base["name"]), String(shop.get("name", shop_id)), price]}

func sell_weapon(weapon_id: String) -> Dictionary:
	# Sell a weapon back for 50% of its base price (the shop keeps the
	# rest). Throwables sell one at a time from the inventory stack.
	var base: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	if base.is_empty():
		return {"ok": false, "msg": "No such weapon."}
	var c := active_char()
	if String(base.get("kind", "")) == "throwable":
		if not c["inventory"].has(weapon_id):
			return {"ok": false, "msg": "You don't have one to sell."}
		c["inventory"].erase(weapon_id)
	else:
		var wdict: Dictionary = c["weapons"]
		if not bool((wdict.get(weapon_id, {}) as Dictionary).get("owned", false)):
			return {"ok": false, "msg": "You don't own one."}
		wdict[weapon_id] = {"owned": false, "mag": 0, "reserve": 0} if String(base.get("kind", "")) != "melee" else {"owned": false}
		for i in range(weapon_instances().size()):
			if String(weapon_instances()[i].get("id", "")) == weapon_id:
				weapon_instances().remove_at(i)
				break
	var back := float(base["price"]) * 0.5
	pay(back, "sold " + weapon_id)
	ledger_append("WEAPON_SOLD", {"character": active, "weapon": weapon_id, "amount": back})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Sold the %s for $%.2f." % [String(base["name"]), back]}

func trade_in_weapon(old_id: String, new_id: String, shop_id: String) -> Dictionary:
	# Trade in an old weapon toward a new one: the old one's 50% value
	# comes off the new one's price.
	var sold := sell_weapon(old_id)
	if not bool(sold.get("ok", false)):
		return sold
	var base: Dictionary = GameData.WEAPONS.get(new_id, {})
	var shop: Dictionary = GameData.GUN_SHOPS.get(shop_id, {})
	if base.is_empty() or shop.is_empty():
		return {"ok": false, "msg": "No such weapon or shop."}
	var price := float(base["price"]) * float(shop.get("markup", 1.0)) - float(base["price"]) * 0.5
	var c := active_char()
	if float(c["cash"]) < price:
		return {"ok": false, "msg": "After the trade-in, that costs $%.2f. You have $%.2f." % [price, float(c["cash"])]}
	if not spend(price, "trade in " + old_id + " for " + new_id):
		return {"ok": false, "msg": "Payment failed."}
	var slot := {"owned": true}
	if String(base.get("kind", "")) != "melee":
		slot["mag"] = int(base.get("mag", 1))
		slot["reserve"] = 0
	(c["weapons"] as Dictionary)[new_id] = slot
	_ensure_weapon_instance(new_id)
	ledger_append("WEAPON_TRADED", {"character": active, "old": old_id, "new": new_id, "price": price})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Traded the %s for the %s — $%.2f after the trade-in." % [String(GameData.WEAPONS.get(old_id, {}).get("name", old_id)), String(base["name"]), price]}

func buy_attachment(weapon_id: String, attachment_id: String) -> Dictionary:
	# Attachments: a cost + a REAL stat effect, persisted on the instance.
	var att: Dictionary = GameData.ATTACHMENTS.get(attachment_id, {})
	if att.is_empty():
		return {"ok": false, "msg": "No such attachment."}
	var inst := _ensure_weapon_instance(weapon_id)
	if (inst.get("attachments", []) as Array).has(attachment_id):
		return {"ok": false, "msg": "That attachment is already fitted."}
	var c := active_char()
	if float(c["cash"]) < float(att["price"]):
		return {"ok": false, "msg": "That costs $%.2f." % float(att["price"])}
	if not spend(float(att["price"]), "attachment " + attachment_id + " for " + weapon_id):
		return {"ok": false, "msg": "Payment failed."}
	inst["attachments"].append(attachment_id)
	ledger_append("ATTACHMENT_BOUGHT", {"character": active, "weapon": weapon_id, "attachment": attachment_id, "price": float(att["price"])})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Fitted the %s on the %s." % [String(att["name"]), String(GameData.WEAPONS.get(weapon_id, {}).get("name", weapon_id))]}

func upgrade_weapon(weapon_id: String, path: String) -> Dictionary:
	# Per-weapon upgrade paths, tiers + costs. Tier 1 $150, tier 2 $300,
	# tier 3 $600 (max tier 3). Each tier: +10% on that stat. Persisted
	# on the instance, in the save.
	var paths := ["damage", "fire_rate", "range", "accuracy", "mag", "reload"]
	if not paths.has(path):
		return {"ok": false, "msg": "No such upgrade path."}
	var inst := _ensure_weapon_instance(weapon_id)
	var up: Dictionary = inst.get("upgrades", {})
	var tier := int(up.get(path, 0))
	if tier >= 3:
		return {"ok": false, "msg": "That path is maxed (tier 3)."}
	var cost: float = float([150.0, 300.0, 600.0][tier])
	var c := active_char()
	if float(c["cash"]) < cost:
		return {"ok": false, "msg": "Tier %d %s costs $%.2f." % [tier + 1, path, cost]}
	if not spend(cost, "upgrade " + weapon_id + " " + path):
		return {"ok": false, "msg": "Payment failed."}
	up[path] = tier + 1
	inst["upgrades"] = up
	ledger_append("WEAPON_UPGRADED", {"character": active, "weapon": weapon_id, "path": path, "tier": tier + 1, "cost": cost})
	emit_signal("state_changed")
	return {"ok": true, "msg": "%s %s → tier %d (+10%%)." % [String(GameData.WEAPONS.get(weapon_id, {}).get("name", weapon_id)), path, tier + 1]}

func apply_weapon_style(weapon_id: String, style_id: String) -> Dictionary:
	# Weapon finishes: visual only unless tied to a stat in the data
	# (gold +1 fear, chrome +1 rep). Persisted per weapon instance.
	var style: Dictionary = GameData.WEAPON_STYLES.get(style_id, {})
	if style.is_empty():
		return {"ok": false, "msg": "No such finish."}
	var inst := _ensure_weapon_instance(weapon_id)
	var c := active_char()
	if float(c["cash"]) < float(style["price"]):
		return {"ok": false, "msg": "That finish costs $%.2f." % float(style["price"])}
	if not spend(float(style["price"]), "weapon style " + style_id + " for " + weapon_id):
		return {"ok": false, "msg": "Payment failed."}
	inst["style"] = style_id
	c["fear"] = mini(100, int(c["fear"]) + int(style.get("fear", 0)))
	c["rep"] = int(c["rep"]) + int(style.get("rep", 0))
	ledger_append("WEAPON_STYLED", {"character": active, "weapon": weapon_id, "style": style_id})
	emit_signal("state_changed")
	return {"ok": true, "msg": "The %s is now %s." % [String(GameData.WEAPONS.get(weapon_id, {}).get("name", weapon_id)), String(style["name"])]}

func throw_throwable(weapon_id: String, target_pos: Vector3) -> Dictionary:
	# Grenades (timed fuse 2.5s, blast 6m), sticky bombs (stick to a
	# surface/vehicle, remote or timed detonation), molotovs (fire spread).
	# Consumes one from the inventory stack. The engine (effects.gd +
	# weapons.gd) does the fuse, the stick, the blast, and the fire.
	var base: Dictionary = GameData.WEAPONS.get(weapon_id, {})
	if base.is_empty() or String(base.get("kind", "")) != "throwable":
		return {"ok": false, "msg": "That's not a throwable."}
	var c := active_char()
	if not c["inventory"].has(weapon_id):
		return {"ok": false, "msg": "You don't have one."}
	c["inventory"].erase(weapon_id)
	ledger_append("THROWABLE_THROWN", {"character": active, "weapon": weapon_id, "target": [target_pos.x, target_pos.y, target_pos.z]})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Thrown — %s." % String(base["name"]), "weapon": weapon_id, "fuse_s": float(base.get("fuse_s", 0.0)), "blast_radius": float(base.get("blast_radius", 0.0)), "fire": bool(base.get("fire", false)), "sticky": bool(base.get("sticky", false))}

# ---------------------------------------------------------------- save / load
func save_game() -> Dictionary:
	# White-paper law: "No unverified state becomes trusted state." The
	# pulse check runs BEFORE anything is written — a broken chain never
	# reaches the save file.
	var pre_pulse := TrenchesLedger.pulse_check(ledger)
	if not bool(pre_pulse["ok"]):
		return {"ok": false, "msg": "The ledger pulse check failed at brick %d — nothing was saved, nothing was trusted." % int(pre_pulse["bad_index"])}
	# Braid: batch the session braid word into one BRAID_WORD entry
	# (the order of crossings IS the run of the game) before the save
	# is written, then clear the word.
	if not braid_word.is_empty():
		ledger_append("BRAID_WORD", {"crossings": braid_word.duplicate(true), "count": braid_word.size()})
		braid_word = []
	var data := {
		"version": 1, "bricks": BRICK_VERSIONS,
		"saved_at": int(Time.get_unix_time_from_system()),
		"active": active, "characters": characters, "ledger": ledger,
		"shops": shops, "world": world, "jail": jail,
		"settings": settings, "legacy_echoes": legacy_echoes, "records": records,
		"braid_added": titan_braid.added_pairs() if titan_braid != null else [],
	}
	var hash := TrenchesLedger.hash_text(TrenchesLedger.canonical_json(data))
	data["save_hash"] = hash
	var text := JSON.stringify(data)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "msg": "Could not open the save file."}
	f.store_string(text)
	save_exists = true
	ledger_append("SAVE_WRITE", {"character": active, "entries": ledger.size()})
	# Re-write with the SAVE_WRITE entry included.
	data = {
		"version": 1, "bricks": BRICK_VERSIONS,
		"saved_at": int(Time.get_unix_time_from_system()),
		"active": active, "characters": characters, "ledger": ledger,
		"shops": shops, "world": world, "jail": jail,
		"settings": settings, "legacy_echoes": legacy_echoes, "records": records,
		"braid_added": titan_braid.added_pairs() if titan_braid != null else [],
	}
	hash = TrenchesLedger.hash_text(TrenchesLedger.canonical_json(data))
	data["save_hash"] = hash
	f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	# SB689 Vault: the last verified save is the golden image.
	vault_checkpoint = data.duplicate(true)
	var c := active_char()
	c["onboarding"]["saved"] = true
	emit_signal("state_changed")
	return {"ok": true, "msg": "Game saved. %d ledger entries verified." % ledger.size()}

func verify_save_data(data: Dictionary) -> bool:
	if not data.has("save_hash") or not data.has("ledger"):
		return false
	var expect: String = data["save_hash"]
	var copy := data.duplicate(true)
	copy.erase("save_hash")
	if TrenchesLedger.hash_text(TrenchesLedger.canonical_json(copy)) != expect:
		return false
	if not TrenchesLedger.verify_chain(data["ledger"]):
		return false
	return true

func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {"ok": false, "msg": "No save found."}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {"ok": false, "msg": "Could not read the save file."}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return _quarantine_save("Save file is not valid JSON.")
	if not verify_save_data(parsed):
		return _quarantine_save("Save failed verification (hash or ledger chain).")
	return _apply_save_data(parsed)

func _apply_save_data(parsed: Dictionary) -> Dictionary:
	# Applies a VERIFIED save — from disk, or the Vault checkpoint when
	# re-stitching after a corrupt save. Every v1.1 key is defaulted so
	# v1.0 saves still load.
	characters = parsed["characters"]
	active = parsed["active"]
	# v1.0 saves have no banked/loot/clues/search keys — default them so
	# old saves load and every character reads clean.
	for cid in characters:
		var ch: Dictionary = characters[cid]
		ch["banked"] = float(ch.get("banked", 0.0))
		ch["loot"] = float(ch.get("loot", 0.0))
		ch["clues"] = ch.get("clues", [])
		ch["search_zone"] = String(ch.get("search_zone", ""))
		ch["search_until"] = int(ch.get("search_until", 0))
		ch["masked"] = bool(ch.get("masked", false))
		# v1.1 saves add garage cars, outfit, relationships, gang, dates.
		ch["stored_cars"] = ch.get("stored_cars", [])
		ch["outfit"] = String(ch.get("outfit", "street"))
		ch["owned_outfits"] = ch.get("owned_outfits", ["street"])
		if not (ch["owned_outfits"] as Array).has(ch["outfit"]):
			(ch["owned_outfits"] as Array).append(ch["outfit"])
		ch["relationships"] = ch.get("relationships", {})
		ch["gang"] = String(ch.get("gang", ""))
		ch["dates"] = int(ch.get("dates", 0))
		if not ch["weapons"].has("silencer"):
			ch["weapons"]["silencer"] = false
		# v1.1 weapon slots — default them so v1.0 saves load.
		for wid in ["shotgun", "rifle", "smg", "bat", "desert_eagle", "sawn_shotgun", "ak47", "ak74", "sniper", "uzi", "bazooka", "katana", "machete"]:
			if not (ch["weapons"] as Dictionary).has(wid):
				(ch["weapons"] as Dictionary)[wid] = {"owned": false, "mag": 0, "reserve": 0} if wid != "bat" and wid != "katana" and wid != "machete" else {"owned": false}
		ch["weapon_instances"] = ch.get("weapon_instances", [])
		# v1.1 character keys from the 20-idea batches — default them.
		ch["favors"] = int(ch.get("favors", 0))
		ch["injury"] = ch.get("injury", {"type": "", "severity": 0})
		ch["driving_xp"] = float(ch.get("driving_xp", 0.0))
	ledger = parsed["ledger"]
	# v1.5.0 #6: restore the gated table additions. v1.5.0 saves carry
	# them as braid_added; older saves replay the ledger's
	# BRAID_TABLE_ADD receipts; a save with neither gets the rung
	# bootstrap through the gated path (same as new_game).
	if titan_braid != null:
		var added: Array = parsed.get("braid_added", [])
		if added.is_empty():
			for e in ledger:
				if String(e.get("type", "")) == "BRAID_TABLE_ADD":
					var d: Dictionary = e.get("data", {})
					added.append({"a": String(d.get("a", "")), "b": String(d.get("b", ""))})
		titan_braid.set_added(added)
		if titan_braid.added_crossings.is_empty():
			_bootstrap_braid_table()
	shops = parsed["shops"]
	# v1.0 saves have no closed_until/open keys — default them so old saves
	# load and every shop reads open. v1.1 saves gain the city shops too.
	for bid in shops:
		var s: Dictionary = shops[bid]
		if not s.has("open"):
			s["open"] = true
		if not s.has("closed_until"):
			s["closed_until"] = 0
	for b in GameData.BUSINESSES_CITY:
		if not shops.has(b["id"]):
			var stock := {}
			for it in GameData.items_for_business(b["id"]):
				stock[it["id"]] = 8
			shops[b["id"]] = {"cash": 150.0, "stock": stock, "open": true, "closed_until": 0}
	for p in GameData.PLACES:
		if bool(p.get("shop", false)) and not shops.has(p["id"]):
			var stock2 := {}
			for it in GameData.items_for_business(p["id"]):
				stock2[it["id"]] = 8
			shops[p["id"]] = {"cash": 150.0, "stock": stock2, "open": true, "closed_until": 0}
	world = parsed["world"]
	# v1.1 world keys — default them on old saves.
	if not world.has("turf"):
		world["turf"] = GameData.TURF_DEFAULT.duplicate(true)
	if not world.has("weather"):
		world["weather"] = "clear"
	if not world.has("weather_timer"):
		world["weather_timer"] = 0
	if not world.has("war"):
		world["war"] = {}
	if not world.has("stocks"):
		world["stocks"] = GameData.STOCKS.duplicate(true)
	if not world.has("stocks_holdings"):
		world["stocks_holdings"] = {}
	if not world.has("heist_plan"):
		world["heist_plan"] = {}
	if not world.has("session"):
		world["session"] = {"start_minutes": int(world.get("minutes", 480)), "earned": 0.0, "crimes": 0, "races": 0, "stunts": 0}
	if not world.has("impound"):
		world["impound"] = []
	if not world.has("endgame_branch"):
		world["endgame_branch"] = {}
	if not world.has("bootstrap"):
		world["bootstrap"] = {}
	# v1.1 world keys from the 20-idea batches + the real-date system —
	# default them on old saves so v1.0 saves still load.
	var world_defaults := {
		"stashes": {}, "safehouse_upgrades": {}, "truces": {}, "tags": {},
		"rival": {"stage": 0, "last_encounter": 0}, "rumors": [], "pawned": [],
		"race_league": {"season": 1, "races_done": 0, "player_points": 0, "standings": {}},
		"snitch": {"suspect": _pick_snitch_suspect(), "clues_found": 0, "accused": false, "resolved": false},
		"lawyer_uses": 0, "lawyer_retained": false, "bondsman_debt": 0.0,
		"block_investment": {"clean_lots": 0, "gardens": 0}, "last_real_date": "",
		"real_events_fired": {}, "hideout": {}, "dog": {"fed": false, "fed_at": 0, "following": false},
		"band": {"stage": 0, "demo": false, "gigs": 0},
		"vigilante": {"stage": 0, "done": false},
		"eviction_defense": {"stage": 0, "done": false},
		"rooftop_garden": {"planted": false, "grown_at": 0},
		"community_fund": 0.0, "numbers_plays": [], "block_health": 50,
		"home_clean": {"safehouse": "", "day": -1}, "resolution": "",
		"letters": [], "car_meet": {"active": false, "at": 0},
	}
	for k in world_defaults:
		if not world.has(k):
			world[k] = world_defaults[k]
	jail = parsed["jail"]
	settings = parsed.get("settings", settings)
	# A v1.0 save has no play_mode key, and no save may clobber the menu's
	# persisted choice — the settings file is the authority.
	settings["play_mode"] = _saved_play_mode
	# v1.1 settings keys — default them on old saves.
	if not settings.has("aim_assist"):
		settings["aim_assist"] = 0.7
	if not settings.has("stick_dynamic"):
		settings["stick_dynamic"] = false
	# Realism + audio settings (23:36 + 23:38 CST) — default on.
	if not settings.has("blood"):
		settings["blood"] = true
	if not settings.has("scream_volume"):
		settings["scream_volume"] = 0.8
	if not settings.has("master_volume"):
		settings["master_volume"] = 1.0
	if not settings.has("music_volume"):
		settings["music_volume"] = 0.7
	if not settings.has("sfx_volume"):
		settings["sfx_volume"] = 1.0
	# v1.2.0 cinema presentation — default on for old saves too.
	if not settings.has("cinema"):
		settings["cinema"] = true
	legacy_echoes = parsed.get("legacy_echoes", [])
	records = parsed.get("records", records)
	# The loaded save is verified — it becomes the new Vault checkpoint.
	vault_checkpoint = parsed.duplicate(true)
	game_over = false
	emit_signal("state_changed")
	return {"ok": true, "msg": "Save loaded and verified. %d ledger entries." % ledger.size()}

func _quarantine_save(reason: String) -> Dictionary:
	var ts := int(Time.get_unix_time_from_system())
	var qpath := "user://quarantine/trenches_save_%d.json" % ts
	DirAccess.make_dir_recursive_absolute("user://quarantine")
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f != null:
		var q := FileAccess.open(qpath, FileAccess.WRITE)
		if q != null:
			q.store_string(f.get_as_text())
	last_quarantine = qpath
	# SB689 Healing & Vault: a bad brick is discarded and the spine
	# re-stitches from the Vault (the last verified checkpoint) when one
	# exists. Only when there is no checkpoint does it fall back to a
	# fresh game. Nothing is silently trusted either way.
	if not vault_checkpoint.is_empty():
		_apply_save_data(vault_checkpoint)
		return {"ok": false, "msg": "Save was corrupt: %s Moved to quarantine (%s). Restored the last verified checkpoint — nothing was silently trusted." % [reason, qpath]}
	new_game()
	return {"ok": false, "msg": "Save was corrupt: %s Moved to quarantine (%s). Started a fresh game — nothing was silently trusted." % [reason, qpath]}

# ---------------------------------------------------------------- phone
func phone_add_text(from_name: String, text: String) -> void:
	var c := active_char()
	c["phone"]["texts"].append({"from": from_name, "text": text, "time": date_string(), "read": false})
	if c["phone"]["texts"].size() > 40:
		c["phone"]["texts"] = c["phone"]["texts"].slice(-40)
	emit_signal("state_changed")

func phone_add_contact(contact_name: String) -> void:
	var c := active_char()
	if not c["phone"]["contacts"].has(contact_name):
		c["phone"]["contacts"].append(contact_name)

func phone_take_photo(label: String) -> void:
	var c := active_char()
	c["phone"]["photos"].append({"label": label, "time": date_string(), "district": world["district"]})
	ledger_append("PHOTO", {"character": active, "label": label})

# ---------------------------------------------------------------- endings / legacy
func compute_ending(cid: String) -> String:
	# MULTIPLE ENDINGS (idea 19, first batch): the ending is determined
	# by the ledger totals (money, rep, heat, relationships) after the
	# final mission chain. Three endings:
	# - "Leave the Life" (high rep, low heat, a legit path — a job or a
	#   business, the "go straight" resolution): you walk away clean.
	# - "Own the Block" (high rep, high respect, businesses owned, the
	#   "own the block" resolution): the block is yours.
	# - "Go Out in a Blaze" (high heat, high fear, the record is long):
	#   it ends the way it was always going to end.
	# Death and prison still end the story first (the old endings).
	var c: Dictionary = characters[cid]
	if not bool(c["alive"]):
		return "Gone"
	if bool(c["in_jail"]) or int(c["record"]["jail_days"]) > 300:
		return "Inside"
	var money := float(c["cash"]) + float(c["banked"])
	var rep := int(c["rep"])
	var respect := int(c["respect"])
	var heat := int(c["heat"])
	var fear := int(c["fear"])
	var arrests := int(c["record"]["arrests"])
	var businesses := 0
	for bid in shops:
		if owns_business(bid):
			businesses += 1
	var resolution := String(world.get("resolution", ""))
	if resolution == "leave_life" or (rep >= 50 and heat <= 1 and (String(c["job"]) != "" or businesses > 0)):
		return "Leave the Life"
	if resolution == "own_block" or (rep >= 60 and respect >= 50 and businesses >= 2):
		return "Own the Block"
	if heat >= 5 or fear >= 60 or arrests >= 3:
		return "Go Out in a Blaze"
	if money >= 20000.0 and rep >= 40:
		return "Own the Block"
	if rep >= 40:
		return "Leave the Life"
	return "Go Out in a Blaze"

func save_legacy_echoes() -> void:
	var echoes := []
	for cid in characters:
		var c: Dictionary = characters[cid]
		echoes.append({"character": cid, "name": c["name"], "ending": compute_ending(cid), "rank": rank_name(cid), "cash": c["cash"]})
	legacy_echoes = echoes
	var f := FileAccess.open(LEGACY_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"echoes": echoes}))

# ---------------------------------------------------------------- sleep / eat / gym
func sleep(hours: float) -> Dictionary:
	var c := active_char()
	c["needs"]["energy"] = clampf(float(c["needs"]["energy"]) + 12.0 * hours, 0.0, 100.0)
	c["needs"]["hunger"] = clampf(float(c["needs"]["hunger"]) - 3.0 * hours, 0.0, 100.0)
	# Home loop: sleeping at home recharges the phone (GPS / map) to full.
	c["phone"]["battery"] = 100.0
	advance_time(hours * 60.0)
	# Endgame branch: sleeping it off at a safehouse is step 3 — the
	# branch rejoins the main story here.
	_check_endgame_branch("slept")
	ledger_append("SLEEP", {"character": active, "hours": hours})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Slept %.1f hours. Energy restored." % hours}

func train_gym(minutes: float) -> Dictionary:
	var c := active_char()
	if float(c["needs"]["energy"]) < 20.0:
		return {"ok": false, "msg": "Too tired to train. Sleep first."}
	var skills: Dictionary = c["skills"]
	if int(minutes) >= 30:
		skills["strength"] = mini(10, int(skills["strength"]) + 1)
	if int(minutes) >= 45:
		skills["stamina"] = mini(10, int(skills["stamina"]) + 1)
	c["needs"]["energy"] = clampf(float(c["needs"]["energy"]) - 20.0, 0.0, 100.0)
	c["paths"]["fighter"] = int(c["paths"]["fighter"]) + 1
	advance_time(minutes)
	ledger_append("GYM", {"character": active, "minutes": minutes})
	emit_signal("state_changed")
	return {"ok": true, "msg": "Good session. Strength %d, Stamina %d." % [int(c["skills"]["strength"]), int(c["skills"]["stamina"])]}
