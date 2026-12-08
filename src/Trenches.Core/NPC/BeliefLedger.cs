using System;
using System.Collections.Generic;
using System.Globalization;

namespace Trenches.Core.NPC
{
    /// <summary>
    /// How an NPC came to hold a belief. DirectObservation is the only source that
    /// may ever be treated as witnessed fact. Hearsay and Inference are never promoted.
    /// Unknown means the NPC holds no live belief at all; it is not a way of knowing.
    /// </summary>
    public enum BeliefSource
    {
        DirectObservation = 0,
        Hearsay = 1,
        Inference = 2,
        Unknown = 3
    }

    /// <summary>Retention class. Drives the deterministic confidence half-life.</summary>
    public enum BeliefRetention
    {
        Transient = 0,
        Standard = 1,
        Durable = 2
    }

    /// <summary>
    /// One record in an NPC's belief ledger. Beliefs are per-NPC and append-only;
    /// a stale record is decayed, never rewritten into a stronger one.
    /// </summary>
    public sealed class BeliefRecord
    {
        public string Id { get; set; } = string.Empty;

        /// <summary>Owning NPC. Stable id, not a scene object reference.</summary>
        public string NpcId { get; set; } = string.Empty;

        /// <summary>What the NPC believes, as a stable claim key. Not prose.</summary>
        public string Claim { get; set; } = string.Empty;

        /// <summary>Provenance: the event that created this belief.</summary>
        public string EventId { get; set; } = string.Empty;

        public BeliefSource Source { get; set; }

        /// <summary>For Hearsay only: the NPC who told them. Null otherwise.</summary>
        public string? SourceNpcId { get; set; }

        /// <summary>0..1 at creation time. Later reads apply decay.</summary>
        public float Confidence { get; set; } = 1f;

        /// <summary>Simulation tick the belief was formed.</summary>
        public long Tick { get; set; }

        public string LocationId { get; set; } = string.Empty;

        public BeliefRetention Retention { get; set; } = BeliefRetention.Standard;

        /// <summary>Redacted summary or content reference. Never the raw sensitive record.</summary>
        public string Summary { get; set; } = string.Empty;

        public void Validate()
        {
            Require(Id, nameof(Id));
            Require(NpcId, nameof(NpcId));
            Require(Claim, nameof(Claim));
            Require(EventId, nameof(EventId));

            if (float.IsNaN(Confidence) || float.IsInfinity(Confidence) || Confidence < 0f || Confidence > 1f)
                throw new InvalidOperationException(nameof(Confidence) + " must be between 0 and 1.");

            if (Tick < 0)
                throw new InvalidOperationException(nameof(Tick) + " must not be negative.");

            if (Source == BeliefSource.Hearsay)
            {
                if (string.IsNullOrWhiteSpace(SourceNpcId))
                    throw new InvalidOperationException("Hearsay requires the telling NPC as provenance.");
                if (string.Equals(SourceNpcId, NpcId, StringComparison.Ordinal))
                    throw new InvalidOperationException("An NPC cannot tell itself a rumour.");
            }
            else if (!string.IsNullOrEmpty(SourceNpcId))
            {
                throw new InvalidOperationException("Only Hearsay carries SourceNpcId.");
            }

            if (Source == BeliefSource.DirectObservation && Confidence < 1f)
                throw new InvalidOperationException("A direct observation is recorded at full confidence; decay is computed on read.");
        }

        private static void Require(string value, string name)
        {
            if (string.IsNullOrWhiteSpace(value))
                throw new InvalidOperationException(name + " is required.");
        }
    }

    /// <summary>Decayed, aggregated view of every record an NPC holds about one claim.</summary>
    public sealed class Belief
    {
        public Belief(string claim, float confidence, BeliefSource bestSource, bool isWitnessedFact, string provenanceEventId, string? provenanceNpcId, int supportingRecords, float witnessConfidence, string witnessEventId)
        {
            Claim = claim;
            Confidence = confidence;
            BestSource = bestSource;
            IsWitnessedFact = isWitnessedFact;
            ProvenanceEventId = provenanceEventId;
            ProvenanceNpcId = provenanceNpcId;
            SupportingRecords = supportingRecords;
            WitnessConfidence = witnessConfidence;
            WitnessEventId = witnessEventId;
        }

        public string Claim { get; }

        /// <summary>Highest decayed confidence across all records for this claim.</summary>
        public float Confidence { get; }

        /// <summary>Strongest source currently held. Never upgraded by decay.</summary>
        public BeliefSource BestSource { get; }

        /// <summary>True only when a live DirectObservation record backs the claim.</summary>
        public bool IsWitnessedFact { get; }

        public string ProvenanceEventId { get; }

        public string? ProvenanceNpcId { get; }

        public int SupportingRecords { get; }

        /// <summary>
        /// Decayed confidence of the strongest live <see cref="BeliefSource.DirectObservation"/>
        /// record, or zero when the NPC has none. This is the only evidence a testimony may
        /// rest on: Confidence may come from a rumour that is fresher than the NPC's own
        /// half-remembered sighting, and a rumour must never lend its strength to an eyewitness
        /// claim to an event the NPC did not see.
        /// </summary>
        public float WitnessConfidence { get; }

        /// <summary>The event that record observed, not the event the strongest record names.</summary>
        public string WitnessEventId { get; }

        /// <summary>An NPC may act on a belief; only a witnessed fact may be testified to as one.</summary>
        public bool MayTestifyAsWitness => WitnessConfidence >= BeliefLedger.TestimonyConfidenceFloor;
    }

    /// <summary>
    /// Bounded, deterministic belief store for one NPC (or a small set, keyed by NpcId).
    /// No I/O, no randomness, no wall-clock reads: every decay query passes an explicit tick.
    /// </summary>
    public sealed class BeliefLedger
    {
        public const float ForgetConfidenceFloor = 0.05f;
        public const float TestimonyConfidenceFloor = 0.35f;

        private const float TransientHalfLifeTicks = 600f;
        private const float StandardHalfLifeTicks = 3600f;
        private const float DurableHalfLifeTicks = 86400f;

        private readonly List<BeliefRecord> _records = new List<BeliefRecord>();
        private readonly int _capacity;
        private readonly Dictionary<string, int> _sequenceByNpc = new Dictionary<string, int>(StringComparer.Ordinal);

        public BeliefLedger(int capacity = 256)
        {
            if (capacity < 1)
                throw new ArgumentOutOfRangeException(nameof(capacity), "Capacity must be at least 1.");
            _capacity = capacity;
        }

        public int Count => _records.Count;

        /// <summary>Records something the NPC perceived itself. Always full confidence.</summary>
        public BeliefRecord Observe(string npcId, string claim, string eventId, long tick, string locationId,
            string summary, BeliefRetention retention = BeliefRetention.Standard)
        {
            return Add(new BeliefRecord
            {
                Id = NextId(npcId),
                NpcId = npcId,
                Claim = claim,
                EventId = eventId,
                Source = BeliefSource.DirectObservation,
                Confidence = 1f,
                Tick = tick,
                LocationId = locationId ?? string.Empty,
                Retention = retention,
                Summary = summary ?? string.Empty
            });
        }

        /// <summary>Records a conclusion the NPC drew. Confidence must be supplied and is capped below certainty.</summary>
        public BeliefRecord Infer(string npcId, string claim, string eventId, long tick, string locationId,
            string summary, float confidence, BeliefRetention retention = BeliefRetention.Standard)
        {
            if (float.IsNaN(confidence) || float.IsInfinity(confidence))
                throw new InvalidOperationException("An inference needs a finite confidence.");
            if (confidence > 0.95f)
                throw new InvalidOperationException("An inference cannot be recorded as near-certain; that is what observation is for.");
            if (confidence <= 0f)
                throw new InvalidOperationException("An inference needs confidence above zero; a belief the NPC does not hold is not a belief.");

            return Add(new BeliefRecord
            {
                Id = NextId(npcId),
                NpcId = npcId,
                Claim = claim,
                EventId = eventId,
                Source = BeliefSource.Inference,
                Confidence = Clamp01(confidence),
                Tick = tick,
                LocationId = locationId ?? string.Empty,
                Retention = retention,
                Summary = summary ?? string.Empty
            });
        }

        /// <summary>
        /// Records something another NPC said. The resulting confidence is the telling NPC's own
        /// decayed confidence for the claim, scaled by how much this NPC trusts the teller, and is
        /// strictly below the origin. A rumour never arrives at full confidence and is never stored
        /// as an observation.
        /// </summary>
        public BeliefRecord HearFrom(string npcId, BeliefLedger tellerLedger, string tellerNpcId, string claim,
            string eventId, long tick, string locationId, string summary, float trustInTeller,
            BeliefRetention retention = BeliefRetention.Standard)
        {
            if (tellerLedger == null) throw new ArgumentNullException(nameof(tellerLedger));
            if (string.IsNullOrWhiteSpace(tellerNpcId)) throw new InvalidOperationException("tellerNpcId is required.");
            if (string.Equals(tellerNpcId, npcId, StringComparison.Ordinal))
                throw new InvalidOperationException("An NPC cannot hear a rumour from itself.");

            Belief origin = tellerLedger.BeliefFor(tellerNpcId, claim, tick);
            if (origin.SupportingRecords == 0 || origin.BestSource == BeliefSource.Unknown)
                throw new InvalidOperationException(
                    "The teller holds no live belief in '" + claim + "'; there is nothing to pass on.");

            float reliability = TellerReliability(trustInTeller);
            float transferred = Clamp01(origin.Confidence * reliability);

            if (transferred >= origin.Confidence)
                transferred = Math.Max(0f, origin.Confidence * 0.95f);

            return Add(new BeliefRecord
            {
                Id = NextId(npcId),
                NpcId = npcId,
                Claim = claim,
                EventId = eventId,
                Source = BeliefSource.Hearsay,
                SourceNpcId = tellerNpcId,
                Confidence = transferred,
                Tick = tick,
                LocationId = locationId ?? string.Empty,
                Retention = retention,
                Summary = summary ?? string.Empty
            });
        }

        /// <summary>True when a live direct observation exists for the claim. Hearsay cannot reach this state.</summary>
        public bool HasWitnessed(string npcId, string claim, long tick)
        {
            for (int i = 0; i < _records.Count; i++)
            {
                BeliefRecord r = _records[i];
                if (r.NpcId != npcId || r.Claim != claim) continue;
                if (r.Source != BeliefSource.DirectObservation) continue;
                if (Decayed(r, tick) >= ForgetConfidenceFloor) return true;
            }
            return false;
        }

        /// <summary>Aggregated, decayed belief for one claim. Unknown claims return a zero-confidence belief.</summary>
        public Belief BeliefFor(string npcId, string claim, long tick)
        {
            float best = 0f;
            BeliefSource bestSource = BeliefSource.Unknown;
            bool witnessed = false;
            string eventId = string.Empty;
            string? npcSource = null;
            float witnessConfidence = 0f;
            string witnessEventId = string.Empty;
            int count = 0;

            for (int i = 0; i < _records.Count; i++)
            {
                BeliefRecord r = _records[i];
                if (r.NpcId != npcId || r.Claim != claim) continue;

                float decayed = Decayed(r, tick);
                if (decayed < ForgetConfidenceFloor) continue;

                count++;
                if (decayed > best)
                {
                    best = decayed;
                    bestSource = r.Source;
                    eventId = r.EventId;
                    npcSource = r.SourceNpcId;
                }
                if (r.Source == BeliefSource.DirectObservation)
                {
                    witnessed = true;
                    if (decayed > witnessConfidence)
                    {
                        witnessConfidence = decayed;
                        witnessEventId = r.EventId;
                    }
                }
            }

            // A stale record must never leave a claim looking stronger than its evidence.
            if (count == 0)
            {
                return new Belief(claim, 0f, BeliefSource.Unknown, false, string.Empty, null, 0, 0f, string.Empty);
            }

            return new Belief(claim, best, bestSource, witnessed, eventId, npcSource, count, witnessConfidence, witnessEventId);
        }

        /// <summary>Every claim this NPC currently holds above the forget floor, in deterministic order.</summary>
        public IReadOnlyList<Belief> Snapshot(string npcId, long tick)
        {
            var claims = new List<string>();
            for (int i = 0; i < _records.Count; i++)
            {
                BeliefRecord r = _records[i];
                if (r.NpcId != npcId) continue;
                if (!claims.Contains(r.Claim)) claims.Add(r.Claim);
            }
            claims.Sort(StringComparer.Ordinal);

            var result = new List<Belief>(claims.Count);
            for (int i = 0; i < claims.Count; i++)
            {
                Belief b = BeliefFor(npcId, claims[i], tick);
                if (b.SupportingRecords > 0) result.Add(b);
            }
            return result;
        }

        /// <summary>
        /// Drops records that have decayed below the forget floor. Called on the same
        /// deterministic cadence as the sim tick, never on a timer.
        /// </summary>
        public int Forget(string npcId, long tick)
        {
            int removed = 0;
            for (int i = _records.Count - 1; i >= 0; i--)
            {
                BeliefRecord r = _records[i];
                if (r.NpcId != npcId) continue;
                if (Decayed(r, tick) >= ForgetConfidenceFloor) continue;
                _records.RemoveAt(i);
                removed++;
            }
            return removed;
        }

        /// <summary>Deterministic decay: confidence halves every retention-class half-life.</summary>
        public static float Decayed(BeliefRecord record, long tick)
        {
            if (record == null) throw new ArgumentNullException(nameof(record));

            long elapsed = tick - record.Tick;
            if (elapsed <= 0) return record.Confidence;

            float halfLife = HalfLife(record.Retention);
            double factor = Math.Pow(0.5, elapsed / halfLife);
            return Clamp01((float)(record.Confidence * factor));
        }

        private static float HalfLife(BeliefRetention retention)
        {
            switch (retention)
            {
                case BeliefRetention.Transient: return TransientHalfLifeTicks;
                case BeliefRetention.Durable: return DurableHalfLifeTicks;
                default: return StandardHalfLifeTicks;
            }
        }

        /// <summary>Trust is a 0..100 gauge; reliability is the 0.30..0.90 band it maps into.</summary>
        public static float TellerReliability(float trustInTeller)
        {
            if (float.IsNaN(trustInTeller) || float.IsInfinity(trustInTeller))
                throw new InvalidOperationException("trustInTeller must be a finite number.");
            float trust = trustInTeller < 0f ? 0f : trustInTeller > 100f ? 100f : trustInTeller;
            return 0.30f + (trust / 100f) * 0.60f;
        }

        private BeliefRecord Add(BeliefRecord record)
        {
            record.Validate();
            _records.Add(record);
            try
            {
                EvictIfNeeded();
            }
            catch
            {
                // Refuse the write rather than leave the ledger over capacity.
                _records.Remove(record);
                throw;
            }
            return record;
        }

        private void EvictIfNeeded()
        {
            while (_records.Count > _capacity)
            {
                int victim = -1;
                for (int i = 0; i < _records.Count; i++)
                {
                    if (_records[i].Retention == BeliefRetention.Durable) continue;
                    if (victim < 0) { victim = i; continue; }
                    BeliefRecord a = _records[i];
                    BeliefRecord b = _records[victim];
                    if (a.Tick < b.Tick || (a.Tick == b.Tick && string.CompareOrdinal(a.Id, b.Id) < 0))
                        victim = i;
                }

                if (victim < 0)
                    throw new InvalidOperationException("Belief ledger is over capacity with only durable records; raise the capacity rather than discarding committed state.");

                _records.RemoveAt(victim);
            }
        }

        private string NextId(string npcId)
        {
            int next;
            _sequenceByNpc.TryGetValue(npcId, out next);
            next++;
            _sequenceByNpc[npcId] = next;
            return npcId + ":belief:" + next.ToString(CultureInfo.InvariantCulture);
        }

        private static float Clamp01(float value)
        {
            if (value < 0f) return 0f;
            if (value > 1f) return 1f;
            return value;
        }
    }

    /// <summary>
    /// Player-to-NPC and NPC-to-player relationship state kept apart. The game may show,
    /// change, or reset one without silently moving the other.
    /// </summary>
    public sealed class AsymmetricRelationship
    {
        public NpcRelationship PlayerToNpc { get; } = new NpcRelationship();
        public NpcRelationship NpcToPlayer { get; } = new NpcRelationship();

        public void Validate()
        {
            PlayerToNpc.Validate();
            NpcToPlayer.Validate();
        }
    }
}
