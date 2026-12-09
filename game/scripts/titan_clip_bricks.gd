class_name TitanClipBricks
extends RefCounted
## TITAN clip bricks (v1.2.0, GDScript port of the TITAN Stage 2 clip-brick
## loader). A clip brick is a declaration-driven capability unit: identity,
## permitted/prohibited action kinds, amount caps, and owner gates live in
## a JSON declaration — adding a brick means dropping a new .json file in
## res://data/clip_bricks/ and restarting. No code change is required, and
## no code is read from a declaration (declarations are data only).
##
## The Python/Rust TITAN build is the reference implementation; this file
## is the in-APK port. Differences from the reference, stated honestly:
## - No Ed25519 signatures: Godot has no Ed25519. Declarations are NOT
##   signed here; a malformed or hostile declaration is refused by schema
##   validation (below), and the loader never executes declaration content.
## - The spine's checkpoint signature is HMAC-SHA256 (see titan_spine.gd),
##   not Ed25519.

const BRICKS_DIR := "res://data/clip_bricks"

## Fallback brick set, compiled in. Used ONLY when the data directory is
## missing or empty (e.g. a stripped install) so the game stays playable.
## The JSON files in res://data/clip_bricks/ are the source of truth when
## present; this fallback mirrors them exactly. v1.5.0 fixed a drift:
## the JSON permitted CUTSCENE_PLAY but the fallback did not — the two
## are now in sync, and CROSSING_ADD (the #6 table-addition permit)
## was added to both at the same time.
const FALLBACK_BRICKS := [
	{
		"id": "core_play", "name": "Core Play", "version": 1,
		"permits": ["MONEY_PAY", "MONEY_SPEND", "ITEM_BUY", "ITEM_USE",
			"JOB_TAKE", "JOB_SHIFT", "HUSTLE", "MONEY_BANKED", "MONEY_WITHDRAWN",
			"CUTSCENE_PLAY", "CROSSING_ADD"],
		"prohibits": ["LEDGER_REWRITE", "SAVE_EDIT"],
		"caps": {"max_single_spend": 25000.0, "max_single_pay": 25000.0},
		"owner_gates": [],
	},
	{
		"id": "commerce", "name": "Commerce", "version": 1,
		"permits": ["SHOP_BUY", "STOCK_BUY", "STOCK_SELL", "GAMBLE",
			"LOOT_FENCED", "BUSINESS_BUY", "CAR_BOUGHT"],
		"prohibits": ["LEDGER_REWRITE", "SAVE_EDIT"],
		"caps": {"max_single_spend": 25000.0, "max_single_pay": 25000.0},
		"owner_gates": [],
	},
	{
		"id": "street", "name": "Street", "version": 1,
		"permits": ["ROB_SHOP", "TURF_WAR", "GANG_JOIN", "CRIME"],
		"prohibits": ["LEDGER_REWRITE", "SAVE_EDIT"],
		"caps": {"max_single_spend": 25000.0, "max_single_pay": 25000.0},
		"owner_gates": [],
	},
]

## Human-gated action kinds. These are NEVER permitted by any brick and
## NEVER auto-approved by the spine — they always need the owner's explicit
## approval, which has no in-game UI, so the stub always refuses.
## (TITAN Stage 4 human gates: publish, first_contact, charge,
## consequential_act.)
const HUMAN_GATES := ["PUBLISH", "FIRST_CONTACT", "CHARGE", "CONSEQUENTIAL_ACT"]

var bricks: Array = []
var load_errors: Array = []

func load_from_dir(dir_path: String = BRICKS_DIR) -> Dictionary:
	bricks = []
	load_errors = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		load_errors.append("no brick directory at %s — using compiled-in fallback" % dir_path)
		bricks = FALLBACK_BRICKS.duplicate(true)
		return {"ok": true, "loaded": bricks.size(), "errors": load_errors, "fallback": true}
	var files: Array = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	files.sort()
	for f in files:
		var err := _load_one(dir_path.path_join(f))
		if err != "":
			load_errors.append("%s: %s" % [f, err])
	if bricks.is_empty():
		load_errors.append("no valid bricks in %s — using compiled-in fallback" % dir_path)
		bricks = FALLBACK_BRICKS.duplicate(true)
		return {"ok": true, "loaded": 0, "errors": load_errors, "fallback": true}
	return {"ok": true, "loaded": bricks.size(), "errors": load_errors, "fallback": false}

func _load_one(path: String) -> String:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return "empty or unreadable file"
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return "not a JSON object"
	var d: Dictionary = parsed
	var reason := validate_declaration(d)
	if reason != "":
		return reason
	bricks.append(d)
	return ""

## Schema validation for one declaration. Returns "" when valid, else the
## reason it was refused. A refused declaration never enters the active set.
static func validate_declaration(d: Dictionary) -> String:
	for k in ["id", "name", "version", "permits", "prohibits", "caps", "owner_gates"]:
		if not d.has(k):
			return "missing field: " + k
	if String(d["id"]) == "":
		return "empty brick id"
	if int(d["version"]) < 1:
		return "version must be >= 1"
	if not (d["permits"] is Array) or (d["permits"] as Array).is_empty():
		return "permits must be a non-empty array"
	for kind in d["permits"]:
		if not (kind is String) or String(kind) == "":
			return "permits contains a non-string kind"
		if String(kind) in HUMAN_GATES:
			return "brick must not permit human-gated kind: " + String(kind)
	if not (d["prohibits"] is Array):
		return "prohibits must be an array"
	for kind in d["prohibits"]:
		if not (kind is String) or String(kind) == "":
			return "prohibits contains a non-string kind"
	if not (d["caps"] is Dictionary):
		return "caps must be an object"
	for cap_key in ["max_single_spend", "max_single_pay"]:
		if d["caps"].has(cap_key):
			var v := float(d["caps"][cap_key])
			if not is_finite(v) or v <= 0.0:
				return "cap %s must be a positive number" % cap_key
	if not (d["owner_gates"] is Array):
		return "owner_gates must be an array"
	return ""

func permits(kind: String) -> Dictionary:
	# Returns {"ok": true, "brick": id} when at least one active brick
	# permits the kind and none prohibits it; else {"ok": false, "reason"}.
	for b in bricks:
		if String(kind) in (b["prohibits"] as Array):
			return {"ok": false, "reason": "prohibited by brick " + String(b["id"])}
	var found := ""
	for b in bricks:
		if String(kind) in (b["permits"] as Array):
			found = String(b["id"])
			break
	if found == "":
		return {"ok": false, "reason": "no active brick permits " + kind}
	return {"ok": true, "brick": found}

func cap_for(kind: String, cap_key: String) -> float:
	# The tightest cap among bricks that permit the kind; -1 when none set.
	var best := -1.0
	for b in bricks:
		if String(kind) in (b["permits"] as Array):
			var caps: Dictionary = b["caps"]
			if caps.has(cap_key):
				var v := float(caps[cap_key])
				if best < 0.0 or v < best:
					best = v
	return best

func brick_ids() -> Array:
	var ids: Array = []
	for b in bricks:
		ids.append(String(b["id"]))
	return ids
