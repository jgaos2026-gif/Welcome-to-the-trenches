extends Node
## v1.5.0 fix #3 — legibility texture tests.
## Each legibility texture loads, is fingerprinted against its recorded
## prompt + SHA-256 provenance, and every swap follows a committed
## ledger receipt (SHOP_CLOSED / SHOP_REOPENED, TURF_WON) — never
## hearsay. End-to-end: the taqueria sign reads OPEN/CLOSED from the
## shopkeeper's gated state, and the home-district faction mark follows
## the ledgered turf holder.
## Run: godot --headless --path <project> res://tests/test_v15_legibility.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.

var _passed := 0
var _failed := 0
var _root: Node3D
var _holder: Node

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	Game.new_game()
	_root = Node3D.new()
	add_child(_root)
	_test_textures_load()
	_test_provenance()
	_test_dress_initial()
	_test_hearsay_never_swaps()
	_test_shop_sign_end_to_end()
	_test_faction_mark_swap()
	print("V15 LEGIBILITY TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _sign_tex() -> Texture2D:
	var sign := _holder.get_node_or_null("SignTaqueria") as MeshInstance3D
	return (sign.material_override as StandardMaterial3D).albedo_texture

func _mark_tex() -> Texture2D:
	var mark := _holder.get_node_or_null("MarkLittleVillage") as MeshInstance3D
	return (mark.material_override as StandardMaterial3D).albedo_texture

func _damage_visible() -> bool:
	var dmg := _holder.get_node_or_null("DamageTaqueria") as MeshInstance3D
	return dmg.visible

func _test_textures_load() -> void:
	for kind in ["sign_open", "sign_closed", "faction_kings", "faction_vipers", "faction_saints", "damage_boarded"]:
		_check("texture loads: " + kind, LegibilityArt.legibility_texture(kind) != null)

func _test_provenance() -> void:
	var prov := LegibilityArt.provenance()
	var texs: Dictionary = prov.get("textures", {})
	_check("provenance lists all 6 textures", texs.size() == 6, "got %d" % texs.size())
	var all_fields := true
	for kind in texs:
		var e: Dictionary = texs[kind]
		if String(e.get("prompt", "")) == "" or String(e.get("sha256", "")) == "" or not bool(e.get("verified", false)):
			all_fields = false
	_check("every texture has prompt + sha256 + verified", all_fields)
	var ver := LegibilityArt.verify_provenance()
	_check("fingerprints match the recorded hashes", bool(ver.get("ok", false)), "mismatched: %s" % str(ver.get("mismatched", [])))
	_check("all 6 fingerprints checked", int(ver.get("checked", 0)) == 6)
	_check("fingerprint() matches the JSON hash", LegibilityArt.fingerprint("sign_open") == String((texs["sign_open"] as Dictionary).get("sha256", "")))

func _test_dress_initial() -> void:
	var res := LegibilityArt.dress(_root)
	_holder = _root.get_node_or_null("LegibilityArt")
	_check("dress places 3 decals", int(res.get("placed", 0)) == 3, "placed %d" % int(res.get("placed", 0)))
	_check("dress reports no missing textures", ((res.get("missing", []) as Array).is_empty()))
	_check("sign starts OPEN", _sign_tex() == LegibilityArt.legibility_texture("sign_open"))
	_check("damage decal starts hidden", not _damage_visible())
	_check("faction mark starts Kings (default holder)", _mark_tex() == LegibilityArt.legibility_texture("faction_kings"))
	var state: Dictionary = res.get("state", {})
	_check("dress state reports open/kings", String(state.get("sign", "")) == "open" and String(state.get("mark_gang", "")) == "kings")
	_check("no shop receipt yet", LegibilityArt.latest_shop_receipt("taqueria") == "")
	# Idempotent: dressing again replaces, never duplicates.
	LegibilityArt.dress(_root)
	_holder = _root.get_node_or_null("LegibilityArt")
	var count := 0
	for ch in _root.get_children():
		if String(ch.name) == "LegibilityArt":
			count += 1
	_check("re-dress keeps exactly one holder", count == 1)

func _test_hearsay_never_swaps() -> void:
	# A rumor that the taqueria is done for is hearsay: no SHOP_CLOSED
	# receipt exists, so the sign must stay OPEN.
	Game.start_rumor("taqueria")
	var state := LegibilityArt.refresh(_holder)
	_check("rumor does not close the sign", String(state.get("sign", "")) == "open" and _sign_tex() == LegibilityArt.legibility_texture("sign_open"))
	_check("rumor does not board the window", not _damage_visible())
	_check("still no shop receipt after the rumor", LegibilityArt.latest_shop_receipt("taqueria") == "")

func _test_shop_sign_end_to_end() -> void:
	var rob := Game.rob_shop("taqueria", false)
	_check("robbery lands", bool(rob.get("ok", false)), str(rob.get("msg", "")))
	_check("latest receipt is SHOP_CLOSED", LegibilityArt.latest_shop_receipt("taqueria") == "SHOP_CLOSED")
	var closed := LegibilityArt.refresh(_holder)
	_check("sign swaps to CLOSED after the robbery receipt", String(closed.get("sign", "")) == "closed" and _sign_tex() == LegibilityArt.legibility_texture("sign_closed"))
	_check("damage decal shows when closed", bool(closed.get("damage_visible", false)) and _damage_visible())
	# 3 days pass: the shop reopens (SHOP_REOPENED receipt) and the
	# sign swaps back — a swap, not a repaint.
	Game.world["minutes"] = int(Game.world["minutes"]) + 3 * 1440
	_check("shop reopened after 3 days", Game.shop_is_open("taqueria"))
	_check("latest receipt is SHOP_REOPENED", LegibilityArt.latest_shop_receipt("taqueria") == "SHOP_REOPENED")
	var opened := LegibilityArt.refresh(_holder)
	_check("sign swaps back to OPEN after the reopen receipt", String(opened.get("sign", "")) == "open" and _sign_tex() == LegibilityArt.legibility_texture("sign_open"))
	_check("damage decal hides when open", not bool(opened.get("damage_visible", true)) and not _damage_visible())

func _test_faction_mark_swap() -> void:
	_check("no turf receipt yet", LegibilityArt.latest_turf_receipt("little_village") == "")
	var joined := Game.join_gang("vipers")
	_check("player joins the Vipers", bool(joined.get("ok", false)))
	var war := Game.start_turf_war("little_village")
	_check("war starts for the Kings-held home district", bool(war.get("ok", false)), str(war.get("msg", "")))
	var won := Game.win_turf_war()
	_check("war won", bool(won.get("ok", false)))
	_check("latest turf receipt names vipers", LegibilityArt.latest_turf_receipt("little_village") == "vipers")
	var state := LegibilityArt.refresh(_holder)
	_check("faction mark swaps to the new holder", String(state.get("mark_gang", "")) == "vipers" and _mark_tex() == LegibilityArt.legibility_texture("faction_vipers"))
	_check("mark is no longer the Kings mark", _mark_tex() != LegibilityArt.legibility_texture("faction_kings"))
