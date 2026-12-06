extends RefCounted
class_name TrenchesBCTGate

const POLICY_VERSION := "TRENCHES-BCT-POLICY-0.1"
const CANONICAL_STRANDS := [
	"EXECUTION",
	"MEMORY",
	"VERIFICATION",
	"EVIDENCE",
	"RECOVERY",
	"GOVERNANCE"
]

enum RiskTier { T0, T1, T2, T3, T4 }
enum TrustState { PROPOSED, LOCAL_VERIFIED, QUARANTINED }

var logical_clock := 0
var previous_record_hash := "GENESIS"
var records: Array[Dictionary] = []

func restore_checkpoint(clock: int, head: String) -> void:
	logical_clock = maxi(0, clock)
	previous_record_hash = head if not head.is_empty() else "GENESIS"

func hash_state(state: Dictionary) -> String:
	var canonical := JSON.stringify(state, "", true, true)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical.to_utf8_buffer())
	return ctx.finish().hex_encode()

func assess_transition(
	event_type: String,
	source_strand: String,
	destination_strand: String,
	risk_tier: int,
	evidence_refs: Array[String],
	authorization_refs: Array[String],
	pre_state_hash: String,
	post_state_hash: String,
	actor_id: String
) -> Dictionary:
	logical_clock += 1
	var reasons: Array[String] = []
	if source_strand not in CANONICAL_STRANDS or destination_strand not in CANONICAL_STRANDS:
		reasons.append("UNKNOWN_STRAND")
	if risk_tier < RiskTier.T0 or risk_tier > RiskTier.T4:
		reasons.append("INVALID_RISK_TIER")
	if evidence_refs.is_empty():
		reasons.append("EVIDENCE_REQUIRED")
	if risk_tier >= RiskTier.T2 and authorization_refs.is_empty():
		reasons.append("AUTHORIZATION_REQUIRED")
	if risk_tier == RiskTier.T4 and "HUMAN_OWNER" not in authorization_refs:
		reasons.append("HUMAN_OWNER_AUTHORITY_REQUIRED")
	if pre_state_hash.is_empty() or post_state_hash.is_empty():
		reasons.append("STATE_HASH_REQUIRED")
	var trust_state := TrustState.QUARANTINED if not reasons.is_empty() else TrustState.LOCAL_VERIFIED
	var participants := [source_strand, destination_strand, "VERIFICATION", "EVIDENCE", "GOVERNANCE"]
	if trust_state == TrustState.QUARANTINED:
		participants.append("RECOVERY")
	var record := {
		"schema_version": 1,
		"run_id": "LOCAL_GAME_SESSION",
		"transaction_id": "TRENCHES-%06d" % logical_clock,
		"retry_generation": 0,
		"event_type": event_type,
		"object_id": event_type,
		"operation": event_type,
		"read_set": ["PRE_STATE"],
		"write_set": ["POST_STATE"],
		"side_effect_class": "LOCAL_GAME_STATE",
		"logical_clock": logical_clock,
		"causal_parents": [previous_record_hash],
		"strand_registry": CANONICAL_STRANDS.duplicate(),
		"source_strand_id": source_strand,
		"destination_strand_id": destination_strand,
		"participating_strands": participants,
		"crossing_kind": "STAGE_TRANSITION",
		"braid_generator": "UNMAPPED",
		"risk_tier": "T%d" % risk_tier,
		"trust_state": "LOCAL_VERIFIED" if trust_state == TrustState.LOCAL_VERIFIED else "QUARANTINED",
		"state_history": ["PROPOSED", "LOCAL_VERIFIED"] if trust_state == TrustState.LOCAL_VERIFIED else ["PROPOSED", "QUARANTINED"],
		"actor_id": actor_id,
		"actor_role": "PLAYER",
		"policy_version": POLICY_VERSION,
		"pre_state_hash": pre_state_hash,
		"post_state_hash": post_state_hash,
		"evidence_refs": evidence_refs.duplicate(),
		"authorization_refs": authorization_refs.duplicate(),
		"verifier_verdicts": ["STRANDS_VALID" if reasons.is_empty() else "STRAND_OR_POLICY_FAILURE", "EVIDENCE_PRESENT" if not evidence_refs.is_empty() else "EVIDENCE_MISSING"],
		"rejection_reasons": reasons,
		"certification_scope": "LOCAL_GAME_STATE_TRANSITION",
		"recovery_parent": previous_record_hash if trust_state == TrustState.QUARANTINED else "",
		"previous_record_hash": previous_record_hash
	}
	var canonical := JSON.stringify(record, "", true, true)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical.to_utf8_buffer())
	var digest := ctx.finish().hex_encode()
	record["exact_record_hash"] = digest
	previous_record_hash = digest
	records.append(record)
	return record

func verify_local_record(record: Dictionary) -> bool:
	if record.get("policy_version") != POLICY_VERSION:
		return false
	if record.get("trust_state") != "LOCAL_VERIFIED":
		return false
	if record.get("evidence_refs", []).is_empty():
		return false
	if int(record.get("logical_clock", 0)) < 1:
		return false
	if record.get("source_strand_id") not in CANONICAL_STRANDS or record.get("destination_strand_id") not in CANONICAL_STRANDS:
		return false
	var expected_hash := str(record.get("exact_record_hash", ""))
	var unsigned_record := record.duplicate(true)
	unsigned_record.erase("exact_record_hash")
	var canonical := JSON.stringify(unsigned_record, "", true, true)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical.to_utf8_buffer())
	return ctx.finish().hex_encode() == expected_hash
