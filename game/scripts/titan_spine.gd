class_name TitanSpine
extends RefCounted
## TITAN spine admission gate (v1.2.0, GDScript port of TITAN Stages 1–2).
## Every consequential game action goes PROPOSED → VALIDATED → COMMITTED
## or DISCARDED through this gate. A refused action never mutates game
## state and never enters the ledger; the refusal is recorded in the
## in-memory decision log only (the ledger stays append-only for commits).
##
## Honest limits of this port, also stated in the v1.2.0 build report:
## - No Ed25519: Godot has no Ed25519. Checkpoint signatures are
##   HMAC-SHA256 over the ledger head hash + entry count, keyed by a
##   per-build key (CHECKPOINT_KEY, rotated per release — v1.5.0 key id
##   titan-trenches-checkpoint-v15-2026-12-09, recorded in
##   data/key_manifest.json). That proves tamper-evidence of a save
##   on this device — it does NOT prove authenticity against anyone who
##   has the APK, because the key ships in the build. The Python/Rust
##   TITAN core (reference at titan-full-engine-upgrade-2026-12-08/) uses
##   real Ed25519; this APK port cannot. Checkpoints from an older build
##   do NOT verify under a newer build's key, by design.
## - No Python/Rust core runs inside the APK. This is a GDScript
##   implementation of the same rules, verified by the in-game test suite.
## - No disk persistence of the spine itself: the decision log is
##   session-only. The hash-chained ledger (TrenchesLedger) is the durable
##   record; it is saved with the game as before.

## Per-build checkpoint HMAC key (v1.5.0, rotated from the v1.2.0 value
## "titan-v1.2.0-trenches-checkpoint"). NOT a secret — it ships in the
## APK and anyone with the APK can read it. Its job is tamper-evidence
## within a save file, not authentication. A fresh random key is generated
## per release; key id + fingerprint are recorded in
## data/key_manifest.json. Custody: PENDING — generated at build time;
## John has not confirmed custody, and this file does not claim he holds
## it. Checkpoints signed under an older build's key do NOT verify here.
const CHECKPOINT_KEY := "titan-v1.5.0-trenches-checkpoint-edd81ae2c124ec7d997d7dbc807a0614aca84c7853346d20d1e0406f9d8ac995"

## sub_tick is NON-AUTHORITATIVE (v1.5.0, mirrors engine
## gate.SUB_TICK_NON_AUTHORITATIVE): intra-tick ordering metadata only.
## No trust decision in this gate — admit, cap, human-gate, checkpoint
## verification — may read it. propose() and request_human_gate() strip
## any "sub_tick" key from the action before deciding, so a tampered
## sub_tick value cannot change any outcome, and the key never reaches
## the decision log. Proven by tests/test_v15_spine.gd.
const SUB_TICK_NON_AUTHORITATIVE := true

var bricks: TitanClipBricks = null
var decisions: Array = []
var _seq := 0

func _init(b: TitanClipBricks) -> void:
	bricks = b

func _log(kind: String, state: String, data: Dictionary, reason: String) -> Dictionary:
	var rec := {
		"seq": _seq, "kind": kind, "state": state,
		"data": data.duplicate(true), "reason": reason,
		"at": int(Time.get_unix_time_from_system()),
	}
	_seq += 1
	decisions.append(rec)
	return rec

## The gate. action = {"kind": String, "amount": float (optional),
## "owner_approved": bool (optional, default false)}.
## Returns {"ok": true, "state": "COMMITTED", "brick": id} or
## {"ok": false, "state": "DISCARDED", "reason": ...}.
func propose(action: Dictionary) -> Dictionary:
	# Fence (v1.5.0): strip sub_tick before ANY decision reads the
	# action. The gate never sees it, the decision log never stores it.
	var clean := action.duplicate(true)
	clean.erase("sub_tick")
	action = clean
	var kind := String(action.get("kind", ""))
	if kind == "":
		_log(kind, "DISCARDED", action, "empty action kind")
		return {"ok": false, "state": "DISCARDED", "reason": "empty action kind"}
	# Human gates first: never auto-approved, even with owner_approved set
	# in the action — there is no in-game owner-approval UI, so the stub
	# always refuses. (TITAN Stage 4: publish / first_contact / charge /
	# consequential_act stay human-gated.)
	if kind in TitanClipBricks.HUMAN_GATES:
		_log(kind, "DISCARDED", action, "human gate: requires owner approval")
		return {"ok": false, "state": "DISCARDED", "reason": "human gate: requires owner approval"}
	var perm: Dictionary = bricks.permits(kind)
	if not bool(perm.get("ok", false)):
		_log(kind, "DISCARDED", action, String(perm.get("reason", "not permitted")))
		return {"ok": false, "state": "DISCARDED", "reason": String(perm.get("reason", "not permitted"))}
	# Amount caps: the tightest cap among permitting bricks.
	if action.has("amount"):
		var amount := float(action["amount"])
		if not is_finite(amount) or amount < 0.0:
			_log(kind, "DISCARDED", action, "amount not finite/non-negative")
			return {"ok": false, "state": "DISCARDED", "reason": "amount not finite/non-negative"}
		var cap_key := ""
		if kind == "MONEY_SPEND" or kind == "ITEM_BUY" or kind == "SHOP_BUY" or kind == "CAR_BOUGHT" or kind == "BUSINESS_BUY" or kind == "STOCK_BUY" or kind == "GAMBLE":
			cap_key = "max_single_spend"
		elif kind == "MONEY_PAY" or kind == "LOOT_FENCED":
			cap_key = "max_single_pay"
		if cap_key != "":
			var cap := bricks.cap_for(kind, cap_key)
			if cap > 0.0 and amount > cap:
				_log(kind, "DISCARDED", action, "amount %.2f exceeds cap %.2f" % [amount, cap])
				return {"ok": false, "state": "DISCARDED", "reason": "amount exceeds cap"}
	_log(kind, "COMMITTED", action, "")
	return {"ok": true, "state": "COMMITTED", "brick": String(perm.get("brick", ""))}

## Human-gate request. Always DISCARDED: the owner must approve in person
## and there is no approval UI in the game. Never auto-approves.
func request_human_gate(kind: String, data: Dictionary = {}) -> Dictionary:
	# Fence (v1.5.0): same strip as propose() — sub_tick never reaches
	# the decision log.
	var clean := data.duplicate(true)
	clean.erase("sub_tick")
	data = clean
	_log(kind, "DISCARDED", data, "human gate: requires owner approval (no auto-approve)")
	return {"ok": false, "state": "DISCARDED", "reason": "human gate: requires owner approval (no auto-approve)"}

## Checkpoint: HMAC-SHA256 over canonical ledger-head material.
## Returns {"head": String, "count": int, "sig": String}.
func checkpoint(head_hash: String, count: int) -> Dictionary:
	var payload := "titan-checkpoint-v1|%s|%d" % [head_hash, count]
	var ctx := HMACContext.new()
	ctx.start(HashingContext.HASH_SHA256, CHECKPOINT_KEY.to_utf8_buffer())
	ctx.update(payload.to_utf8_buffer())
	var sig := ctx.finish().hex_encode()
	return {"head": head_hash, "count": count, "sig": sig}

## Verify a checkpoint dict against the current ledger head. True only
## when head, count AND signature all match — a tampered head or count
## fails the signature check.
func verify_checkpoint(cp: Dictionary, head_hash: String, count: int) -> bool:
	if String(cp.get("head", "")) != head_hash:
		return false
	if int(cp.get("count", -1)) != count:
		return false
	var expected: Dictionary = checkpoint(head_hash, count)
	return String(cp.get("sig", "")) == String(expected["sig"])

func decisions_for(kind: String) -> Array:
	var out: Array = []
	for d in decisions:
		if String(d["kind"]) == kind:
			out.append(d)
	return out
