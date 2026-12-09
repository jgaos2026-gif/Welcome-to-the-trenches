class_name TrenchBraid
extends RefCounted
# v1.3 Braid Ledger. ledger.gd stays the ONE record of truth; the braid is a DERIVED
# index (strands, knots, loops, crossings, callbacks) rebuilt by replaying the ledger.
# Every decision the braid makes (a crossing, a broken knot, a callback firing) is
# itself written to the ledger as a BRAID_* entry, so replay reproduces live state.
# Game terms only: inspired by John's BCT vocabulary, not a claim about technology.

const MAX_OPEN_PER_OWNER: = 64
const DAY: = 1440

# ledger type -> strand operation
const RULES: = {
	"RENT_MISSED": {"op": "open", "kind": "knot", "tier": 2, "due_days": 7, "label": "Rent's late. The landlord is counting."},
	"RENT_PAID": {"op": "close", "match": "RENT_MISSED"},
	"BOND_POSTED": {"op": "open", "kind": "knot", "tier": 3, "due_days": 21, "label": "You owe Sal for the bond."},
	"BOND_DEBT": {"op": "open", "kind": "knot", "tier": 3, "due_days": 21, "label": "You owe Sal for the bond."},
	"BOND_DEBT_PAID": {"op": "close", "match": "BOND_DEBT"},
	"WITNESS_REMEMBERS": {"op": "open", "kind": "thread", "tier": 1, "label": "Someone saw you."},
	"SHOP_ROBBED": {"op": "open", "kind": "thread", "tier": 3, "label": "You hit a store on the block.", "callback": "store_owner_recognises"},
	"TRUCE_BROKERED": {"op": "open", "kind": "knot", "tier": 2, "due_days": 30, "label": "A truce you put your name on."},
	"TRUCE_BROKEN": {"op": "break", "match": "TRUCE_BROKERED"},
	"MISSION_COMPLETE": {"op": "open", "kind": "thread", "tier": 1, "label": "You did right by Rosa.", "only_npc": "rosa", "callback": "rosa_vouches"},
	"HUSTLE": {"op": "open", "kind": "thread", "tier": 0, "label": "Small hustle.", "merge": true},
	"JAIL_SERVED": {"op": "open", "kind": "loop", "tier": 2, "every_days": 7, "times": 4, "label": "Probation check-in.", "callback": "probation_officer"},
	"GANG_JOIN": {"op": "open", "kind": "thread", "tier": 2, "label": "You're with a crew now.", "callback": "corner_remembers"},
	"GANG_LEAVE": {"op": "release", "match": "GANG_JOIN"},
	"BOUT_WON": {"op": "open", "kind": "thread", "tier": 0, "label": "The gym saw you win.", "merge": true},
	"BOUT_LOST": {"op": "open", "kind": "thread", "tier": 0, "label": "The gym saw you lose.", "merge": true},
	"AMBUSH_SURVIVED": {"op": "open", "kind": "thread", "tier": 2, "label": "Somebody set you up in that alley.", "callback": "corner_remembers"},
}

# Callbacks: the strand comes back. "flip" = seen from the OTHER protagonist's side (Mobius).
const CALLBACKS: = {
	"rosa_vouches": {"text": "Rosa told the court you're a worker, not a problem.", "days": [10, 20]},
	"store_owner_recognises": {"text": "The store you hit is still shuttered. The owner asked around — and the description fits.", "days": [10, 20], "flip": true},
	"furniture_cousin": {"text": "Your furniture client is the bondsman's cousin. Small city.", "days": [10, 20]},
	"sal_calls_debt": {"text": "Sal's $300. Due Friday. He doesn't send letters.", "days": [5, 9]},
	"witness_asks_money": {"text": "The one who saw you wants money to keep forgetting.", "days": [3, 8]},
	"brother_park": {"text": "Your little brother still remembers the park promise.", "days": [7, 14]},
	"mural_good_deed": {"text": "A new mural went up. Someone painted what you did for the block.", "days": [10, 20]},
	"corner_remembers": {"text": "The corner remembers that fight. They let you know.", "days": [6, 12]},
	"probation_officer": {"text": "Probation check-in. Miss it and it's a violation.", "days": [7, 7]},
	"landlord_notice": {"text": "The landlord taped a notice to the door. Same tone as always.", "days": [3, 6]},
}

static func empty_state() -> Dictionary:
	return {"strands": {}, "seq": 0, "crossings": 0, "flips": []}

static func state() -> Dictionary:
	if not Game.world.has("braid") or not (Game.world["braid"] is Dictionary):
		Game.world["braid"] = empty_state()
	return Game.world["braid"]

static func _owner(data: Dictionary) -> String:
	var o: = String(data.get("character", ""))
	return o if o in ["marcus", "renee"] else "marcus"

static func subject_of(entry: Dictionary) -> String:
	var d: Dictionary = entry.get("data", {})
	if d.has("npc") and String(d["npc"]) != "":
		return String(d["npc"])
	if d.has("business") and String(d["business"]) != "":
		var own: = ""
		for def in GameData.NPC_CAST:
			if String(def.get("place", "")) == String(d["business"]):
				own = String(def["id"])
		return own if own != "" else String(d["business"])
	if d.has("gang"):
		return "crew:" + String(d["gang"])
	if d.has("district"):
		return String(d["district"])
	return String(entry.get("type", "")).to_lower()

static func _gm(entry: Dictionary) -> int:
	return int((entry.get("data", {}) as Dictionary).get("gm", 0))

static func _rng_days(entry: Dictionary, lo: int, hi: int) -> int:
	if hi <= lo:
		return lo
	var h: = String(entry.get("entry_hash", entry.get("entry_id", "x")))
	return lo + int(abs(hash(h)) % (hi - lo + 1))

static func open_strands(b: Dictionary, owner: String = "") -> Array:
	var out: Array = []
	for sid in b["strands"]:
		var s: Dictionary = b["strands"][sid]
		if String(s["status"]) in ["open", "closing"] and (owner == "" or String(s["owner"]) == owner):
			out.append(s)
	return out

static func _find(b: Dictionary, owner: String, source_type: String, subject: String = "") -> Dictionary:
	var best: Dictionary = {}
	for s in open_strands(b, owner):
		if String(s.get("source", "")) == source_type and (subject == "" or String(s["subject"]) == subject):
			if best.is_empty() or int(s["opened_seq"]) > int(best["opened_seq"]):
				best = s
	return best

# Apply one ledger entry to a braid dict. `live` = true when called from Game.ledger_append
# (may emit BRAID_* entries); false during replay (BRAID_* entries are applied as records).
static func apply_entry(b: Dictionary, entry: Dictionary, live: bool) -> void:
	var t: = String(entry.get("type", ""))
	var d: Dictionary = entry.get("data", {})
	var seq: = int(entry.get("seq", 0))
	match t:
		"BRAID_CROSSING":
			b["crossings"] = int(b.get("crossings", 0)) + 1
			var sa: Dictionary = b["strands"].get(String(d.get("strand", "")), {})
			if not sa.is_empty():
				(sa["touches"] as Array).append(seq)
			return
		"KNOT_BROKEN":
			var sk: Dictionary = b["strands"].get(String(d.get("strand", "")), {})
			if not sk.is_empty():
				sk["status"] = "broken"
			return
		"LOOP_DUE":
			var sl: Dictionary = b["strands"].get(String(d.get("strand", "")), {})
			if not sl.is_empty():
				sl["times_left"] = int(sl.get("times_left", 0)) - 1
				sl["due_min"] = int(sl["due_min"]) + int(sl.get("every_min", 7 * DAY))
				if int(sl["times_left"]) <= 0:
					_try_close(sl)
			return
		"BRAID_CALLBACK":
			var sc: Dictionary = b["strands"].get(String(d.get("strand", "")), {})
			if not sc.is_empty():
				for cb in sc["callbacks"]:
					if String(cb["event"]) == String(d.get("event", "")) and not bool(cb["fired"]):
						cb["fired"] = true
						break
				(sc["touches"] as Array).append(seq)
				if String(sc["status"]) == "closing":
					sc["status"] = "closed"
				if bool(d.get("flip", false)):
					_open(b, {"kind": "thread", "tier": 2, "label": "Seen from the other side: " + String(d.get("text", ""))},
						String(d.get("to", "renee")), String(sc["subject"]), seq, "MOBIUS_FLIP", _gm(entry))
					(b["flips"] as Array).append({"from": String(sc["id"]), "to": String(d.get("to", "")), "seq": seq})
			return
		"MIGRATED", "SECTION_RESTORED", "SAVE_WRITE":
			return
	if not RULES.has(t):
		return
	var rule: Dictionary = RULES[t]
	if rule.has("only_npc") and String(d.get("npc", d.get("giver", ""))) != String(rule["only_npc"]):
		return
	var owner: = _owner(d)
	var subject: = subject_of(entry)
	if live:
		_maybe_cross(b, entry, owner, subject, String(rule.get("kind", "")))
	match String(rule["op"]):
		"open":
			if bool(rule.get("merge", false)):
				for s in open_strands(b, owner):
					if String(s["source"]) == t and String(s["subject"]) == subject:
						(s["touches"] as Array).append(seq)
						return
			var s2: = _open(b, rule, owner, subject, seq, t, _gm(entry))
			if rule.has("callback"):
				var cbd: Dictionary = CALLBACKS[String(rule["callback"])]
				var days: Array = cbd["days"]
				(s2["callbacks"] as Array).append({"at_min": _gm(entry) + _rng_days(entry, int(days[0]), int(days[1])) * DAY,
					"event": String(rule["callback"]), "fired": false})
			_enforce_cap(b, owner)
		"close":
			var sc2: = _find(b, owner, String(rule["match"]))
			if sc2.is_empty() and t == "RENT_PAID":
				sc2 = _find(b, "marcus" if owner == "renee" else "renee", "RENT_MISSED")
			if not sc2.is_empty():
				(sc2["touches"] as Array).append(seq)
				_try_close(sc2, _gm(entry))
		"break":
			var sb: = _find(b, owner, String(rule["match"]))
			if not sb.is_empty():
				sb["status"] = "broken"
		"release":
			var sr: = _find(b, owner, String(rule["match"]))
			if not sr.is_empty():
				sr["status"] = "released"

static func _open(b: Dictionary, rule: Dictionary, owner: String, subject: String, seq: int, source: String, gm: int) -> Dictionary:
	b["seq"] = int(b.get("seq", 0)) + 1
	var sid: = "str_%d" % int(b["seq"])
	var s: = {"id": sid, "kind": String(rule.get("kind", "thread")), "owner": owner, "subject": subject,
		"label": String(rule.get("label", source)), "tier": int(rule.get("tier", 0)), "opened_seq": seq,
		"opened_min": gm, "source": source,
		"due_min": gm + int(rule.get("due_days", -1)) * DAY if rule.has("due_days") else (gm + int(rule.get("every_days", 0)) * DAY if rule.has("every_days") else -1),
		"every_min": int(rule.get("every_days", 0)) * DAY, "times_left": int(rule.get("times", 0)),
		"status": "open", "touches": [seq], "callbacks": []}
	b["strands"][sid] = s
	return s

# Loop-back rule (OASIS): a strand of tier >= 2 must have at least one fired callback
# before it can close. Otherwise it goes to "closing" and gets a callback scheduled.
static func _try_close(s: Dictionary, gm: int = -1) -> void:
	if int(s["tier"]) >= 2:
		var fired: = false
		for cb in s["callbacks"]:
			if bool(cb["fired"]):
				fired = true
		if not fired:
			s["status"] = "closing"
			var has_pending: = false
			for cb in s["callbacks"]:
				if not bool(cb["fired"]):
					has_pending = true
			if not has_pending:
				var ev: = "landlord_notice" if String(s["source"]) == "RENT_MISSED" else ("sal_calls_debt" if String(s["source"]).begins_with("BOND") else "corner_remembers")
				var base: = gm if gm >= 0 else int(s.get("opened_min", 0))
				(s["callbacks"] as Array).append({"at_min": base + DAY, "event": ev, "fired": false})
			return
	s["status"] = "closed"

static func _enforce_cap(b: Dictionary, owner: String) -> void:
	var open: = open_strands(b, owner)
	if open.size() <= MAX_OPEN_PER_OWNER:
		return
	var by_subject: = {}
	for s in open:
		if int(s["tier"]) == 0:
			var k: = String(s["subject"])
			if by_subject.has(k):
				var keep: Dictionary = by_subject[k]
				(keep["touches"] as Array).append_array(s["touches"])
				s["status"] = "merged"
			else:
				by_subject[k] = s
	open = open_strands(b, owner)
	if open.size() > MAX_OPEN_PER_OWNER:
		open.sort_custom(func(a, c): return int(a["opened_seq"]) < int(c["opened_seq"]))
		for s in open:
			if open_strands(b, owner).size() <= MAX_OPEN_PER_OWNER:
				break
			if int(s["tier"]) < 2:
				s["status"] = "merged"

static func _maybe_cross(b: Dictionary, entry: Dictionary, owner: String, subject: String, kind: String) -> void:
	for s in open_strands(b):
		if String(s["subject"]) != subject:
			continue
		if String(s["owner"]) != owner or String(s["kind"]) != kind:
			Game.ledger_append("BRAID_CROSSING", {"strand": String(s["id"]), "by": owner, "with": String(s["owner"]),
				"subject": subject, "cause": String(entry.get("type", "")), "seq": int(entry.get("seq", 0))})
			return

# Called from Game.ledger_append after every entry.
static func on_append(entry: Dictionary) -> void:
	var t: = String(entry.get("type", ""))
	if t.begins_with("BRAID_") or t in ["KNOT_BROKEN", "LOOP_DUE"]:
		apply_entry(state(), entry, false)
		return
	apply_entry(state(), entry, true)

static func crossings_count() -> int:
	return int(state().get("crossings", 0))

# Called from Game.advance_time. Writes ledger entries for everything that comes due.
static func tick(minutes_now: int) -> void:
	var b: = state()
	var due: Array = []
	for sid in b["strands"]:
		var s: Dictionary = b["strands"][sid]
		if not (String(s["status"]) in ["open", "closing"]):
			continue
		if String(s["kind"]) == "knot" and int(s["due_min"]) >= 0 and minutes_now > int(s["due_min"]) and String(s["status"]) == "open":
			due.append(["KNOT_BROKEN", s, {}])
		elif String(s["kind"]) == "loop" and int(s["due_min"]) >= 0 and minutes_now >= int(s["due_min"]):
			due.append(["LOOP_DUE", s, {}])
		for cb in s["callbacks"]:
			if not bool(cb["fired"]) and minutes_now >= int(cb["at_min"]):
				due.append(["BRAID_CALLBACK", s, cb])
				break
	for item in due:
		var s2: Dictionary = item[1]
		match String(item[0]):
			"KNOT_BROKEN":
				Game.ledger_append("KNOT_BROKEN", {"strand": String(s2["id"]), "character": String(s2["owner"]), "subject": String(s2["subject"]), "label": String(s2["label"])})
				var c: Dictionary = Game.characters.get(String(s2["owner"]), {})
				if not c.is_empty():
					c["respect"] = maxi(0, int(c.get("respect", 0)) - 5)
					var rels: Dictionary = c.get("relationships", {})
					if rels.has(String(s2["subject"])):
						var r: Dictionary = rels[String(s2["subject"])]
						r["enemy"] = mini(100, int(r.get("enemy", 0)) + 10)
				Game.emit_signal("toast", "Knot broke: %s" % String(s2["label"]))
			"LOOP_DUE":
				Game.ledger_append("LOOP_DUE", {"strand": String(s2["id"]), "character": String(s2["owner"]), "label": String(s2["label"])})
			"BRAID_CALLBACK":
				var cb2: Dictionary = item[2]
				var cbd: Dictionary = CALLBACKS.get(String(cb2["event"]), {"text": "It came back."})
				var flip: = bool(cbd.get("flip", false))
				var to: = "renee" if String(s2["owner"]) == "marcus" else "marcus"
				Game.ledger_append("BRAID_CALLBACK", {"strand": String(s2["id"]), "event": String(cb2["event"]), "character": String(s2["owner"]),
					"text": String(cbd["text"]), "flip": flip, "to": to, "gm": minutes_now})
				Game.emit_signal("toast", String(cbd["text"]))

static func rebuild_from_ledger(ledger: Array) -> Dictionary:
	var b: = empty_state()
	for e in ledger:
		apply_entry(b, e, false)
	return b

static func came_back_line(s: Dictionary) -> String:
	for cb in s.get("callbacks", []):
		if bool(cb["fired"]):
			return "Came back: " + String(CALLBACKS.get(String(cb["event"]), {}).get("text", ""))
	if String(s.get("status", "")) == "closing":
		return "Not done with you yet."
	if int(s.get("due_min", -1)) >= 0:
		return "Due " + Game.date_string_for(int(s["due_min"])).substr(0, 10)
	return ""

# --- bus wiring ------------------------------------------------------------------
static func register(bus: Node) -> void:
	bus.subscribe("ledger_appended", func(d: Dictionary) -> void: on_append(d["entry"]))
	bus.subscribe("time_advanced", func(d: Dictionary) -> void: tick(int(d["now"])))
