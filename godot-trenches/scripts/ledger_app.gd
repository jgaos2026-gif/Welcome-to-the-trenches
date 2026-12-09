class_name LedgerApp
extends RefCounted
# v1.3 phone app "Ledger": Open (strands by due date, tier, why it came back),
# Word (rumours about you: state chip, holders, believed vs true), Year (tier >= 2
# moments by month). Touch-first: rows >= 48 px, at most 30 rows (virtualised by cap).
# Copy tone: VERA — short, blunt, never preachy.

const MAX_ROWS: = 30
const YEAR_TYPES: = {"SHOP_ROBBED": "Hit a store", "ARREST": "Arrested", "JAIL_SERVED": "Came home from County",
	"RENT_MISSED": "Missed rent", "KNOT_BROKEN": "Broke a promise", "BRAID_CALLBACK": "It came back",
	"WAGE_RAISE": "Minimum wage went to $10", "PAYDAY": "Payday", "DISTRICT_SHIFT": "The block shifted",
	"WORD_SOLID": "The block decided what it knows", "BRAID_CROSSING": "Two lives crossed", "MIGRATED": "Save carried forward",
	"SECTION_RESTORED": "A damaged page was rebuilt"}
const TIER_ICON: = ["·", "▪", "◆", "◆◆", "◆◆◆"]

static func open_rows(cid: String) -> Array:
	var rows: Array = []
	var strands: = TrenchBraid.open_strands(TrenchBraid.state(), cid)
	strands.sort_custom(func(a, b):
		var da: = int(a["due_min"]) if int(a["due_min"]) >= 0 else 1 << 30
		var db: = int(b["due_min"]) if int(b["due_min"]) >= 0 else 1 << 30
		return da < db)
	for s in strands:
		var line: = "%s  %s" % [TIER_ICON[clampi(int(s["tier"]), 0, 4)], String(s["label"])]
		var why: = TrenchBraid.came_back_line(s)
		rows.append({"title": line, "sub": why})
		if rows.size() >= MAX_ROWS:
			break
	if rows.is_empty():
		rows.append({"title": "Nothing open. Enjoy it.", "sub": ""})
	return rows

static func word_rows(cid: String) -> Array:
	var rows: Array = []
	for r in StreetWord.about_player(cid):
		var d: Dictionary = r["details"]
		var t: Dictionary = r.get("true_details", d)
		var believed: = "%s, %s" % [String(d.get("who", "?")).capitalize(), String(r["act"]).replace("_", " ")]
		if String(d.get("outfit", "")) != "":
			believed += ", " + String(d["outfit"])
		var truth: = "%s, %s" % [String(t.get("who", "?")).capitalize(), String(t.get("outfit", ""))]
		rows.append({"title": "[%s] %s" % [String(r["state"]).to_upper(), believed],
			"sub": "%d people carry it · Truth: %s" % [(r["holders"] as Dictionary).size(), truth]})
		if rows.size() >= MAX_ROWS:
			break
	if rows.is_empty():
		rows.append({"title": "Nobody's talking about you. Yet.", "sub": ""})
	return rows

static func year_rows(cid: String) -> Array:
	var rows: Array = []
	for i in range(Game.ledger.size() - 1, -1, -1):
		var e: Dictionary = Game.ledger[i]
		var t: = String(e["type"])
		if not YEAR_TYPES.has(t):
			continue
		var d: Dictionary = e.get("data", {})
		var who: = String(d.get("character", ""))
		if who != "" and who != cid and t != "WAGE_RAISE" and t != "DISTRICT_SHIFT":
			continue
		var when: = ""
		if d.has("gm"):
			when = Game.date_string_for(int(d["gm"])).substr(0, 7)
		var sub: = String(d.get("text", d.get("label", d.get("reason", ""))))
		rows.append({"title": "%s  %s" % [when, YEAR_TYPES[t]], "sub": sub, "seq": int(e["seq"])})
		if rows.size() >= MAX_ROWS:
			break
	if rows.is_empty():
		rows.append({"title": "The year is still blank.", "sub": ""})
	return rows

static func rows_for(tab: String, cid: String) -> Array:
	match tab:
		"Word":
			return word_rows(cid)
		"Year":
			return year_rows(cid)
	return open_rows(cid)

static func fill(container: Control, tab: String, cid: String) -> void:
	for r in rows_for(tab, cid):
		var pc: = PanelContainer.new()
		pc.custom_minimum_size = Vector2(0, 48)
		var vb: = VBoxContainer.new()
		pc.add_child(vb)
		var l: = Label.new()
		l.text = String(r["title"])
		l.add_theme_font_size_override("font_size", 18)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l)
		if String(r["sub"]) != "":
			var s: = Label.new()
			s.text = String(r["sub"])
			s.add_theme_font_size_override("font_size", 14)
			s.add_theme_color_override("font_color", Color(0.72, 0.78, 0.88))
			s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(s)
		container.add_child(pc)
