using System;
using Trenches.Core.NPC;
using Xunit;

namespace Trenches.Core.Tests
{
    public sealed class BeliefLedgerTests
    {
        [Fact]
        public void ObservationIsFullConfidenceAndWitnessed()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-maria", "player_is_officer", "evt-1", 10, "26th-st", "Saw a uniform.");

            Belief belief = ledger.BeliefFor("npc-maria", "player_is_officer", 10);

            Assert.Equal(1f, belief.Confidence);
            Assert.Equal(BeliefSource.DirectObservation, belief.BestSource);
            Assert.True(belief.IsWitnessedFact);
            Assert.True(belief.MayTestifyAsWitness);
            Assert.Equal("evt-1", belief.ProvenanceEventId);
        }

        [Fact]
        public void HearsayNeverBecomesAWitnessedFact()
        {
            var origin = new BeliefLedger();
            origin.Observe("npc-maria", "player_is_officer", "evt-1", 10, "26th-st", "Saw a uniform.");

            var listener = new BeliefLedger();
            listener.HearFrom("npc-tony", origin, "npc-maria", "player_is_officer", "evt-9", 12, "26th-st",
                "Maria says the player is a cop.", trustInTeller: 80f);

            Belief belief = listener.BeliefFor("npc-tony", "player_is_officer", 12);

            Assert.False(belief.IsWitnessedFact);
            Assert.False(belief.MayTestifyAsWitness);
            Assert.Equal(BeliefSource.Hearsay, belief.BestSource);
            Assert.Equal("npc-maria", belief.ProvenanceNpcId);
            Assert.True(belief.Confidence < 1f);
        }

        [Fact]
        public void TestimonyRestsOnTheWitnessEvidenceNotTheStrongestRecord()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-rosa", "player_acted_rough", "evt-old", 100, "26th-st", "Saw it myself.");
            ledger.Observe("npc-nia", "player_acted_rough", "evt-fresh", 8000, "26th-st", "Saw it myself.");
            ledger.HearFrom("npc-rosa", ledger, "npc-nia", "player_acted_rough", "evt-fresh", 8000, "26th-st",
                "Nia told me.", trustInTeller: 80f);

            Belief belief = ledger.BeliefFor("npc-rosa", "player_acted_rough", 8000);

            Assert.True(belief.IsWitnessedFact);
            Assert.Equal("evt-fresh", belief.ProvenanceEventId);
            Assert.Equal("npc-nia", belief.ProvenanceNpcId);
            Assert.Equal("evt-old", belief.WitnessEventId);
            Assert.True(belief.WitnessConfidence < belief.Confidence);
            Assert.False(belief.MayTestifyAsWitness);
        }

        [Fact]
        public void HearsayConfidenceIsStrictlyBelowTheOrigin()
        {
            var origin = new BeliefLedger();
            origin.Observe("npc-a", "player_has_gun", "evt-1", 0, "block-4", "Saw a gun.");

            var listener = new BeliefLedger();
            BeliefRecord heard = listener.HearFrom("npc-b", origin, "npc-a", "player_has_gun", "evt-2", 1, "block-4",
                "A says the player is armed.", trustInTeller: 100f);

            Belief originBelief = origin.BeliefFor("npc-a", "player_has_gun", 1);

            Assert.True(heard.Confidence < originBelief.Confidence);
            Assert.True(heard.Confidence <= 0.90f);
        }

        [Fact]
        public void LowTrustProducesWeakerHearsayThanHighTrust()
        {
            var origin = new BeliefLedger();
            origin.Observe("npc-a", "player_is_officer", "evt-1", 0, "block-4", "Saw a uniform.");

            var trusting = new BeliefLedger();
            BeliefRecord warm = trusting.HearFrom("npc-warm", origin, "npc-a", "player_is_officer", "evt-2", 1, "block-4", "", 90f);

            var wary = new BeliefLedger();
            BeliefRecord cold = wary.HearFrom("npc-cold", origin, "npc-a", "player_is_officer", "evt-3", 1, "block-4", "", 5f);

            Assert.True(warm.Confidence > cold.Confidence);
        }

        [Fact]
        public void NpcCannotTellItselfARumour()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-a", "player_is_officer", "evt-1", 0, "block-4", "Saw a uniform.");

            Assert.Throws<InvalidOperationException>(() =>
                ledger.HearFrom("npc-a", ledger, "npc-a", "player_is_officer", "evt-2", 1, "block-4", "", 50f));
        }

        [Fact]
        public void HearsayWithoutATellerIsRejected()
        {
            var record = new BeliefRecord
            {
                Id = "npc-a:belief:1",
                NpcId = "npc-a",
                Claim = "player_is_officer",
                EventId = "evt-1",
                Source = BeliefSource.Hearsay,
                Confidence = 0.5f,
                Tick = 0
            };

            Assert.Throws<InvalidOperationException>(() => record.Validate());
        }

        [Fact]
        public void DirectObservationCannotBeFiledBelowFullConfidence()
        {
            var record = new BeliefRecord
            {
                Id = "npc-a:belief:1",
                NpcId = "npc-a",
                Claim = "player_is_officer",
                EventId = "evt-1",
                Source = BeliefSource.DirectObservation,
                Confidence = 0.6f,
                Tick = 0
            };

            Assert.Throws<InvalidOperationException>(() => record.Validate());
        }

        [Fact]
        public void ConfidenceDecaysByRetentionHalfLife()
        {
            var ledger = new BeliefLedger();
            var record = new BeliefRecord
            {
                Id = "x",
                NpcId = "npc-a",
                Claim = "c",
                EventId = "e",
                Source = BeliefSource.Inference,
                Confidence = 0.8f,
                Tick = 0,
                Retention = BeliefRetention.Standard
            };

            Assert.Equal(0.8f, BeliefLedger.Decayed(record, 0), 3);
            Assert.Equal(0.4f, BeliefLedger.Decayed(record, 3600), 3);
            Assert.Equal(0.2f, BeliefLedger.Decayed(record, 7200), 3);

            record.Retention = BeliefRetention.Transient;
            Assert.True(BeliefLedger.Decayed(record, 600) < BeliefLedger.Decayed(record, 0));
        }

        [Fact]
        public void WitnessedFactStopsBeingTestimonyOnceDecayed()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-a", "player_is_officer", "evt-1", 0, "block-4", "Saw a uniform.",
                BeliefRetention.Transient);

            Belief fresh = ledger.BeliefFor("npc-a", "player_is_officer", 0);
            Belief stale = ledger.BeliefFor("npc-a", "player_is_officer", 2400);

            Assert.True(fresh.MayTestifyAsWitness);
            Assert.False(stale.MayTestifyAsWitness);
        }

        [Fact]
        public void ForgettingRemovesOnlyDecayedRecords()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-a", "player_is_officer", "evt-1", 0, "block-4", "", BeliefRetention.Transient);
            ledger.Observe("npc-a", "player_helped_me", "evt-2", 0, "block-4", "", BeliefRetention.Durable);

            int removed = ledger.Forget("npc-a", 4000);

            Assert.Equal(1, removed);
            Assert.True(ledger.BeliefFor("npc-a", "player_is_officer", 4000).SupportingRecords == 0);
            Assert.True(ledger.BeliefFor("npc-a", "player_helped_me", 4000).SupportingRecords > 0);
        }

        [Fact]
        public void InferenceCannotBeNearCertain()
        {
            var ledger = new BeliefLedger();
            Assert.Throws<InvalidOperationException>(() =>
                ledger.Infer("npc-a", "player_is_officer", "evt-1", 0, "block-4", "", 0.99f));
        }

        [Fact]
        public void DurableRecordsSurviveCapacityPressure()
        {
            var ledger = new BeliefLedger(capacity: 2);
            ledger.Observe("npc-a", "kept", "evt-0", 0, "block-4", "", BeliefRetention.Durable);
            ledger.Observe("npc-a", "old", "evt-1", 1, "block-4", "", BeliefRetention.Standard);
            ledger.Observe("npc-a", "new", "evt-2", 2, "block-4", "", BeliefRetention.Standard);

            Assert.True(ledger.BeliefFor("npc-a", "kept", 2).SupportingRecords > 0);
            Assert.True(ledger.BeliefFor("npc-a", "old", 2).SupportingRecords == 0);
            Assert.True(ledger.BeliefFor("npc-a", "new", 2).SupportingRecords > 0);
        }

        [Fact]
        public void LedgerRefusesToDiscardCommittedDurableState()
        {
            var ledger = new BeliefLedger(capacity: 1);
            ledger.Observe("npc-a", "kept", "evt-0", 0, "block-4", "", BeliefRetention.Durable);

            Assert.Throws<InvalidOperationException>(() =>
                ledger.Observe("npc-a", "another", "evt-1", 1, "block-4", "", BeliefRetention.Durable));
        }

        [Fact]
        public void SnapshotIsDeterministicAndOrdered()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-a", "zeta", "evt-1", 0, "b", "");
            ledger.Observe("npc-a", "alpha", "evt-2", 0, "b", "");
            ledger.Observe("npc-b", "other", "evt-3", 0, "b", "");

            var snapshot = ledger.Snapshot("npc-a", 0);

            Assert.Equal(2, snapshot.Count);
            Assert.Equal("alpha", snapshot[0].Claim);
            Assert.Equal("zeta", snapshot[1].Claim);
        }

        [Fact]
        public void PlayerAndNpcRelationshipStateStayIndependent()
        {
            var relationship = new AsymmetricRelationship();
            relationship.NpcToPlayer.Trust = 80f;
            relationship.PlayerToNpc.Trust = 10f;

            relationship.Validate();

            Assert.Equal(80f, relationship.NpcToPlayer.Trust);
            Assert.Equal(10f, relationship.PlayerToNpc.Trust);
        }

        [Fact]
        public void RelationshipGaugesAreStillValidated()
        {
            var relationship = new AsymmetricRelationship();
            relationship.NpcToPlayer.Grudge = 140f;

            Assert.Throws<InvalidOperationException>(() => relationship.Validate());
        }

        [Fact]
        public void InferenceRejectsNegativeAndZeroConfidenceInsteadOfClamping()
        {
            var ledger = new BeliefLedger();

            Assert.Throws<InvalidOperationException>(() =>
                ledger.Infer("npc-a", "player_is_officer", "evt-1", 0, "block-4", "", -0.2f));
            Assert.Throws<InvalidOperationException>(() =>
                ledger.Infer("npc-a", "player_is_officer", "evt-1", 0, "block-4", "", 0f));
            Assert.Throws<InvalidOperationException>(() =>
                ledger.Infer("npc-a", "player_is_officer", "evt-1", 0, "block-4", "", float.NaN));

            Assert.Equal(0, ledger.BeliefFor("npc-a", "player_is_officer", 0).SupportingRecords);
        }

        [Fact]
        public void CannotHearARumourTheTellerDoesNotHold()
        {
            var origin = new BeliefLedger();
            var listener = new BeliefLedger();

            // The teller has never heard of this claim; there is nothing to pass on.
            Assert.Throws<InvalidOperationException>(() =>
                listener.HearFrom("npc-b", origin, "npc-a", "player_has_gun", "evt-2", 1, "block-4", "", 90f));

            Assert.Equal(0, listener.BeliefFor("npc-b", "player_has_gun", 1).SupportingRecords);
        }

        [Fact]
        public void AClaimTheNpcNeverHeardIsUnknownNotAnInference()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-a", "player_is_officer", "evt-1", 0, "block-4", "");

            Belief nothing = ledger.BeliefFor("npc-a", "player_is_armed", 0);

            Assert.Equal(BeliefSource.Unknown, nothing.BestSource);
            Assert.Equal(0f, nothing.Confidence);
            Assert.False(nothing.IsWitnessedFact);
            Assert.Equal(0, nothing.SupportingRecords);
        }

        [Fact]
        public void DecayedToNothingIsAlsoUnknown()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-a", "player_is_officer", "evt-1", 0, "block-4", "", BeliefRetention.Transient);

            Belief stale = ledger.BeliefFor("npc-a", "player_is_officer", 100000);

            Assert.Equal(BeliefSource.Unknown, stale.BestSource);
            Assert.Equal(0, stale.SupportingRecords);
        }
    }
}
