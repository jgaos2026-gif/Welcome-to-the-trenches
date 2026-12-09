class_name LegibilityArt
extends RefCounted
## AI legibility textures (v1.5.0 #3): readable surfaces — shop
## signage, faction turf marks, damage states. Baked and fingerprinted
## at build time (prompt + SHA-256 in data/legibility_art.json, same
## provenance as the v1.4.0 cinema art). Live state changes are DECAL
## SWAPS, never repaints: a swap follows a committed ledger receipt
## (SHOP_CLOSED / SHOP_REOPENED for the shop sign, TURF_WON for a
## faction mark). Hearsay — a rumor, an unledgered claim — never swaps.
##
## Wiring: thin QuadMesh decals a few cm in front of the street-facing
## walls of 26th St (the home district, always loaded), like the v1.4.0
## cinema decals. No new lights, no new passes. cast_shadow is OFF on
## every decal. A missing texture skips its piece silently (no crash,
## no placeholder). dress() is idempotent: rebuilding the world clears
## the old "LegibilityArt" node first.
## The decals live under the world root, NOT under a district root, so
## the v1.5.0 LOD ladder never hides or counts them.
##
## Receipt rule (the trust boundary): refresh() reads ONLY the ledger.
## The sign shows CLOSED only when the latest receipt for the shop is
## SHOP_CLOSED; it shows OPEN when the latest receipt is SHOP_REOPENED
## or SHOP_OPENED, or when there is no receipt at all (the shop starts
## open — that is the initial state, not a swap). The boarded damage
## decal is visible exactly when the sign reads CLOSED. A faction mark
## shows the gang of the latest TURF_WON receipt for its district, or
## the district's default holder when there is none.

const TEX_DIR := "res://textures/"
const PROVENANCE_PATH := "res://data/legibility_art.json"
const SHOP_ID := "taqueria"
const HOME_DISTRICT := "little_village"

static func legibility_texture(kind: String) -> Texture2D:
	var path := TEX_DIR + "ai_" + kind + ".jpg"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

static func fingerprint(kind: String) -> String:
	var path := TEX_DIR + "ai_" + kind + ".jpg"
	if not FileAccess.file_exists(path):
		return ""
	var bytes := FileAccess.get_file_as_bytes(path)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

static func provenance() -> Dictionary:
	if not FileAccess.file_exists(PROVENANCE_PATH):
		return {}
	var text := FileAccess.get_file_as_string(PROVENANCE_PATH)
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}

## Recompute every recorded hash against the file on disk.
## Returns {"ok": bool, "checked": int, "mismatched": Array[String]}.
static func verify_provenance() -> Dictionary:
	var prov := provenance()
	var texs: Dictionary = prov.get("textures", {})
	var checked := 0
	var mismatched: Array = []
	for kind in texs:
		var entry: Dictionary = texs[kind]
		checked += 1
		if fingerprint(String(kind)) != String(entry.get("sha256", "")):
			mismatched.append(String(kind))
	return {"ok": mismatched.is_empty() and checked > 0, "checked": checked, "mismatched": mismatched}

static func _quad(parent: Node, node_name: String, pos: Vector3, rot_y: float, size: Vector2, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _flat_mat(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.9
	return m

## Latest shop receipt for a business: "SHOP_CLOSED", "SHOP_REOPENED",
## "SHOP_OPENED", or "" when no receipt exists. Scans newest-first.
static func latest_shop_receipt(business_id: String) -> String:
	var ledger: Array = Game.ledger
	for i in range(ledger.size() - 1, -1, -1):
		var e: Dictionary = ledger[i]
		var t := String(e.get("type", ""))
		if t != "SHOP_CLOSED" and t != "SHOP_REOPENED" and t != "SHOP_OPENED":
			continue
		if String((e.get("data", {}) as Dictionary).get("business", "")) == business_id:
			return t
	return ""

## Latest turf receipt for a district: the gang id of the newest
## TURF_WON entry, or "" when no receipt exists.
static func latest_turf_receipt(district_id: String) -> String:
	var ledger: Array = Game.ledger
	for i in range(ledger.size() - 1, -1, -1):
		var e: Dictionary = ledger[i]
		if String(e.get("type", "")) != "TURF_WON":
			continue
		if String((e.get("data", {}) as Dictionary).get("district", "")) == district_id:
			return String((e.get("data", {}) as Dictionary).get("gang", ""))
	return ""

## Dress 26th St with the legibility decals. root is the built world node.
## Returns {"placed": int, "missing": Array[String], "state": Dictionary}.
static func dress(root: Node) -> Dictionary:
	var placed := 0
	var missing: Array = []
	var old := root.get_node_or_null("LegibilityArt")
	if old != null:
		old.queue_free()
	var holder := Node3D.new()
	holder.name = "LegibilityArt"
	root.add_child(holder)

	# Taqueria shop sign on the street wall (x=-59, the neon TACOS sign
	# sits above at y=4.9; the facade decal covers y 0-4.6 — the sign
	# sits 3 cm proud of it, below the neon, at door height).
	var sign_open := legibility_texture("sign_open")
	if sign_open == null:
		missing.append("sign_open")
	else:
		_quad(holder, "SignTaqueria", Vector3(-59, 2.0, -6.90), 0.0, Vector2(3.2, 1.6), _flat_mat(sign_open))
		placed += 1

	# Boarded damage state over the taqueria window: hidden while the
	# shop is open, shown when the sign reads CLOSED. A swap, not a
	# repaint — the decal exists from dress time; only visibility flips.
	var boarded := legibility_texture("damage_boarded")
	if boarded == null:
		missing.append("damage_boarded")
	else:
		var dmg := _quad(holder, "DamageTaqueria", Vector3(-59, 1.2, -6.89), 0.0, Vector2(4.0, 2.4), _flat_mat(boarded))
		dmg.visible = false
		placed += 1

	# Faction mark for the home district's turf (little_village, Kings
	# by default). One mark per district is the design; the streamed
	# districts have no fixed wall anchors yet (procedural builders),
	# so only the home-district mark is placed in v1.5.0 — the swap
	# function below is per-district and proven by the test suite.
	var mark := legibility_texture("faction_kings")
	if mark == null:
		missing.append("faction_kings")
	else:
		_quad(holder, "MarkLittleVillage", Vector3(-30, 2.2, -6.90), 0.0, Vector2(2.6, 2.6), _flat_mat(mark))
		placed += 1

	var state := refresh(holder)
	return {"placed": placed, "missing": missing, "state": state}

## Apply the ledger's latest receipts to the decals under holder.
## Returns the applied state {"sign": "open"/"closed",
## "damage_visible": bool, "mark_gang": String}.
static func refresh(holder: Node) -> Dictionary:
	var state := {"sign": "open", "damage_visible": false, "mark_gang": ""}
	if holder == null:
		return state
	# Shop sign: the latest receipt decides. No receipt = open (the
	# shop starts open; that is the initial state, not a swap).
	var receipt := latest_shop_receipt(SHOP_ID)
	var closed := receipt == "SHOP_CLOSED"
	state["sign"] = "closed" if closed else "open"
	var sign_node := holder.get_node_or_null("SignTaqueria") as MeshInstance3D
	if sign_node != null:
		var mat := sign_node.material_override as StandardMaterial3D
		if mat != null:
			var want := legibility_texture("sign_closed" if closed else "sign_open")
			if want != null:
				mat.albedo_texture = want
	var dmg_node := holder.get_node_or_null("DamageTaqueria") as MeshInstance3D
	if dmg_node != null:
		dmg_node.visible = closed
		state["damage_visible"] = closed
	# Faction mark: latest TURF_WON receipt for the home district, or
	# the district's default holder. An unknown gang id keeps the mark
	# as it is (never a placeholder, never a crash).
	var gang := latest_turf_receipt(HOME_DISTRICT)
	if gang == "":
		gang = Game.turf_holder(HOME_DISTRICT)
	state["mark_gang"] = gang
	var mark_node := holder.get_node_or_null("MarkLittleVillage") as MeshInstance3D
	if mark_node != null and gang != "":
		var mmat := mark_node.material_override as StandardMaterial3D
		if mmat != null:
			var want_mark := legibility_texture("faction_" + gang)
			if want_mark != null:
				mmat.albedo_texture = want_mark
	return state
