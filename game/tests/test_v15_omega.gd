extends Node
## v1.5.0 fix #2 — actionable Ω tests.
## Every MIND-OMEGA record carries the blocked crossing id + the
## witness-set; an Ω closes only on a valid witness, never on hearsay;
## closing writes OMEGA_CLOSED. Shopkeeper dialogue offers
## "Tell them what you saw" for open Ωs about its shop.
## Run: godot --headless --path <project> res://tests/test_v15_omega.tscn
## Exits 0 when all pass, 1 when any fail. No rendering, no device needed.

var _passed := 0
var _failed := 0

func _check(name: String, cond: bool, extra: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: %s" % name)
	else:
		_failed += 1
		print("FAIL: %s %s" % [name, extra])

func _ready() -> void:
	Game.new_game()
	var c := Game.active_char()
	c["cash"] = 500.0
	c["favors"] = 10
	_test_records_carry_fields()
	_test_rumor_omega_fields()
	_test_shop_state_close()
	_test_witness_amends_hearsay_never_closes()
	_test_shop_negative_then_reopen()
	_test_crime_share_path()
	_test_make_amends_guards()
	_test_shopkeeper_dialogue_choice()
	print("V15 OMEGA TESTS DONE: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _gap_entries() -> Array:
	var out: Array = []
	for e in Game.ledger:
		if String(e.get("type", "")) == "OMEGA_GAP":
			out.append(e)
	return out

func _closed_entries() -> Array:
	var out: Array = []
	for e in Game.ledger:
		if String(e.get("type", "")) == "OMEGA_CLOSED":
			out.append(e)
	return out

func _find_open_omega(gap: String, actor: String = "") -> Dictionary:
	for rec in Game.omega_open_list():
		var r := rec as Dictionary
		if String(r.get("gap", "")) == gap and (actor == "" or String(r.get("actor", "")) == actor):
			return r
	return {}

func _test_records_carry_fields() -> void:
	Game.note_witness("rosa", "car_theft")
	Game.start_rumor("taqueria")
	var entries := _gap_entries()
	_check("omega gaps were recorded", entries.size() >= 4, "got %d" % entries.size())
	var all_ok := true
	for e in entries:
		var d: Dictionary = e.get("data", {})
		if String(d.get("blocked_crossing", "")) == "" or not (d.get("witness_set", null) is Array):
			all_ok = false
	_check("every OMEGA_GAP carries blocked_crossing + witness_set", all_ok)

func _test_rumor_omega_fields() -> void:
	var rec := _find_open_omega("whether anyone believes it")
	_check("rumor omega is open", not rec.is_empty())
	_check("rumor omega blocks MIND-WITNESS|LEDGER-WITNESS", String(rec.get("blocked_crossing", "")) == "MIND-WITNESS|LEDGER-WITNESS")
	var ws: Array = rec.get("witness_set", [])
	_check("rumor omega names a shop_state witness", ws.size() == 1 and String((ws[0] as Dictionary).get("kind", "")) == "shop_state" and String((ws[0] as Dictionary).get("fact", "")) == "taqueria")

func _test_shop_state_close() -> void:
	var rec := _find_open_omega("whether anyone believes it")
	var oid := String(rec.get("id", ""))
	var before := _closed_entries().size()
	var res := Game.supply_witness(oid, "show")
	_check("shop_state omega closes by showing the open shop", bool(res.get("ok", false)), str(res.get("reason", "")))
	_check("closing writes OMEGA_CLOSED", _closed_entries().size() == before + 1)
	_check("closed omega leaves omega_open", not Game.omega_open.has(oid))
	var closed: Dictionary = _closed_entries()[_closed_entries().size() - 1]
	_check("OMEGA_CLOSED names the gap + blocked crossing", String((closed.get("data", {}) as Dictionary).get("gap", "")) == "whether anyone believes it" and String((closed.get("data", {}) as Dictionary).get("blocked_crossing", "")) == "MIND-WITNESS|LEDGER-WITNESS")

func _test_witness_amends_hearsay_never_closes() -> void:
	var rec := _find_open_omega("whether the player will strike again", "rosa")
	_check("witness omega is open for rosa", not rec.is_empty())
	_check("witness omega blocks MIND-PROPOSE|SPINE-ADMIT", String(rec.get("blocked_crossing", "")) == "MIND-PROPOSE|SPINE-ADMIT")
	var ws: Array = rec.get("witness_set", [])
	_check("witness omega names an amends witness", ws.size() == 1 and String((ws[0] as Dictionary).get("kind", "")) == "amends" and String((ws[0] as Dictionary).get("fact", "")) == "rosa")
	var oid := String(rec.get("id", ""))
	var no_receipt := Game.supply_witness(oid, "show")
	_check("no receipt -> refused, omega stays open", not bool(no_receipt.get("ok", true)) and Game.omega_open.has(oid))
	Game.start_rumor("rosa")
	var hearsay := Game.supply_witness(oid, "show")
	_check("hearsay (a rumor) never closes it", not bool(hearsay.get("ok", true)) and Game.omega_open.has(oid))
	var amends := Game.make_amends("rosa")
	_check("making amends closes it", bool(amends.get("ok", false)), str(amends.get("msg", "")))
	_check("amends omega is gone", not Game.omega_open.has(oid))
	_check("amends wrote AMENDS_MADE", _has_entry("AMENDS_MADE"))

func _has_entry(entry_type: String) -> bool:
	for e in Game.ledger:
		if String(e.get("type", "")) == entry_type:
			return true
	return false

func _test_shop_negative_then_reopen() -> void:
	# Rob "botas" (closes it), then open a fresh rumor gap about it.
	# The gap is opened directly: the watcher flags each gap text once
	# per session (v1.4.0), so the taqueria rumor gaps from the first
	# test cannot re-open here — a known limit, documented in the
	# build report. open_omega is the public opener abc_observe uses.
	var rob := Game.rob_shop("botas", false)
	_check("robbery lands", bool(rob.get("ok", false)), str(rob.get("msg", "")))
	_check("shop is closed after robbery", not Game.shop_is_open("botas"))
	var rec := Game.open_omega("whether the rumor is true", "rumor", "", "botas")
	_check("rumor omega opens for the closed shop", not rec.is_empty())
	_check("rumor omega names the closed shop", String((((rec.get("witness_set", []) as Array)[0] as Dictionary).get("fact", ""))) == "botas")
	var refused := Game.supply_witness(String(rec.get("id", "")), "show")
	_check("cannot show an open shop when it is closed", not bool(refused.get("ok", true)) and Game.omega_open.has(String(rec.get("id", ""))))
	# 3 days pass: the shop reopens, and showing it now closes the omega.
	Game.world["minutes"] = int(Game.world["minutes"]) + 3 * 1440
	_check("shop reopened after 3 days", Game.shop_is_open("botas"))
	var res := Game.supply_witness(String(rec.get("id", "")), "show")
	_check("showing the reopened shop closes it", bool(res.get("ok", false)), str(res.get("reason", "")))

func _test_crime_share_path() -> void:
	# Rob the panaderia: the player does not know if anyone saw it.
	var rob := Game.rob_shop("panaderia", false)
	_check("panaderia robbery lands", bool(rob.get("ok", false)))
	var rec := _find_open_omega("whether anyone saw it", "marcus")
	_check("crime omega is open for the player", not rec.is_empty())
	var oid := String(rec.get("id", ""))
	_check("crime omega blocks MIND-WITNESS|LEDGER-WITNESS", String(rec.get("blocked_crossing", "")) == "MIND-WITNESS|LEDGER-WITNESS")
	var ws: Array = rec.get("witness_set", [])
	_check("crime omega names a crime witness", ws.size() == 1 and String((ws[0] as Dictionary).get("kind", "")) == "crime" and String((ws[0] as Dictionary).get("fact", "")) == "robbery")
	var no_receipt := Game.supply_witness(oid, "show")
	_check("no witness receipt -> refused", not bool(no_receipt.get("ok", true)))
	var wrong_share := Game.share_witness_with(oid, "rosa")
	_check("sharing from someone who did not witness -> refused", not bool(wrong_share.get("ok", true)))
	Game.note_witness("marta", "robbery")
	var bring := Game.supply_witness(oid, "bring")
	_check("bring cannot bring anyone to a past event", not bool(bring.get("ok", true)))
	var shared := Game.share_witness_with(oid, "marta")
	_check("the real witness sharing closes it", bool(shared.get("ok", false)), str(shared.get("reason", "")))
	var closed: Dictionary = _closed_entries()[_closed_entries().size() - 1]
	_check("OMEGA_CLOSED records via share", String((closed.get("data", {}) as Dictionary).get("via", "")) == "share")

func _test_make_amends_guards() -> void:
	var no_omega := Game.make_amends("don_mateo")
	_check("make amends with no open wrong -> refused", not bool(no_omega.get("ok", true)))
	var already := Game.make_amends("rosa")
	_check("make amends twice -> refused (already forgiven)", not bool(already.get("ok", true)))
	var c := Game.active_char()
	c["cash"] = 10.0
	# Marta has an open amends omega (she witnessed the robbery) but
	# the player is broke now.
	var broke := Game.make_amends("marta")
	_check("make amends broke -> refused", not bool(broke.get("ok", true)))
	c["cash"] = 500.0

func _test_shopkeeper_dialogue_choice() -> void:
	Game.start_rumor("taqueria")
	var open_now := Game.omega_for_shop("taqueria")
	_check("taqueria has open omegas for the keeper", open_now.size() >= 1)
	var keeper := ShopkeeperNPC.new()
	keeper.business_id = "taqueria"
	keeper.keeper_name = "Rosa"
	keeper.shop_title = "Taqueria El Sol"
	add_child(keeper)
	var panel := VBoxContainer.new()
	add_child(panel)
	keeper.choices_container = panel
	var body := Label.new()
	add_child(body)
	keeper.body_label = body
	keeper._build_choices()
	var omega_btns: Array = []
	for child in panel.get_children():
		if child is Button and "Tell them what you saw" in (child as Button).text:
			omega_btns.append(child)
	_check("keeper offers one Tell-them choice per open omega", omega_btns.size() == open_now.size(), "buttons %d omegas %d" % [omega_btns.size(), open_now.size()])
	var names_gap := false
	var names_need := false
	for b in omega_btns:
		var t := (b as Button).text
		if "whether anyone believes it" in t or "whether it backfires" in t or "no direct observation" in t:
			names_gap = true
		if "seeing the shop open and trading" in t:
			names_need = true
	_check("choice names the unknown", names_gap)
	_check("choice names what would resolve it", names_need)
	var before := _closed_entries().size()
	(omega_btns[0] as Button).pressed.emit()
	_check("pressing the choice closes an omega", _closed_entries().size() == before + 1)
	_check("keeper reports the close", "now knows" in body.text)
	keeper.queue_free()
	panel.queue_free()
	body.queue_free()
