namespace Trenches.Core.Integrity
{
    public enum TrustState
    {
        Untrusted,
        Proposed,
        Verified,
        Certified,
        Quarantined,
        Rejected
    }

    public sealed class ConsequenceCandidate
    {
        public string CandidateId { get; set; } = string.Empty;
        public string EventType { get; set; } = string.Empty;
        public string ActorId { get; set; } = string.Empty;
        public long ExpectedStateRevision { get; set; }
        public long LogicalTick { get; set; }
        public string PayloadDigest { get; set; } = string.Empty;
        public TrustState State { get; set; } = TrustState.Proposed;
    }

    public sealed class ConsequenceDecision
    {
        public bool Accepted { get; set; }
        public TrustState ResultingState { get; set; } = TrustState.Rejected;
        public string ReasonCode { get; set; } = string.Empty;
        public string EvidenceReference { get; set; } = string.Empty;
    }

    // Implementations must be external to the component proposing the state change.
    // A local prototype gate is not a production SB688/SB689 certification service.
    public interface IConsequenceGate
    {
        ConsequenceDecision Evaluate(ConsequenceCandidate candidate);
    }

    // Append accepted, consequential events only. Never treat this interface as tamper-proof
    // until signing, durable storage, anchoring, and independent verification are implemented.
    public interface IConsequenceLedger
    {
        void AppendAccepted(ConsequenceCandidate candidate, ConsequenceDecision decision);
    }
}
