using System;
using System.Collections.Generic;
using Trenches.Core.NPC;
using Xunit;

namespace Trenches.Core.Tests
{
    public sealed class GossipPropagationTests
    {
        private const string Claim = "player_is_officer";
        private const string Origin = "evt-uniform-sighting";

        private static BeliefLedger WitnessLedger(out string witness)
        {
            witness = "npc-maria";
            var ledger = new BeliefLedger();
            ledger.Observe(witness, Claim, Origin, 0, "26th-st", "Saw a uniform at the payphone.");
            return ledger;
        }

        private static SocialGraph Line(params string[] npcIds)
        {
            var graph = new SocialGraph();
            for (int i = 0; i < npcIds.Length - 1; i++)
                graph.AddEdge(new GossipEdge(npcIds[i], npcIds[i + 1], listenerTrustInTeller: 80f, tellerTrustInListener: 80f));
            return graph;
        }

        [Fact]
        public void OneHopIsHearsayWithTheOriginEvent()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            SocialGraph graph = Line(witness, "npc-tony");

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 5);

            Assert.Single(report.Tells);
            GossipTell tell = report.Tells[0];
            Assert.Equal(witness, tell.FromNpcId);
            Assert.Equal("npc-tony", tell.ToNpcId);
            Assert.Equal(1, tell.Hop);
            Assert.Equal(Origin, tell.OriginEventId);

            Belief held = ledger.BeliefFor("npc-tony", Claim, 5);
            Assert.Equal(BeliefSource.Hearsay, held.BestSource);
            Assert.Equal(Origin, held.ProvenanceEventId);
            Assert.Equal(witness, held.ProvenanceNpcId);
            Assert.False(held.IsWitnessedFact);
        }

        [Fact]
        public void ARumourStaysARumourAlongTheWholeChain()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            SocialGraph graph = Line(witness, "npc-a", "npc-b", "npc-c", "npc-d", "npc-e");

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 10,
                new GossipPolicy { MaxHops = 5 });

            Assert.Equal(5, report.Tells.Count);

            float previous = ledger.BeliefFor(witness, Claim, 10).Confidence;
            foreach (string listener in new[] { "npc-a", "npc-b", "npc-c", "npc-d", "npc-e" })
            {
                Belief b = ledger.BeliefFor(listener, Claim, 10);
                Assert.Equal(BeliefSource.Hearsay, b.BestSource);
                Assert.False(b.IsWitnessedFact);
                Assert.False(b.MayTestifyAsWitness);
                Assert.Equal(Origin, b.ProvenanceEventId);
                Assert.True(b.Confidence < previous, "Each hop must weaken the claim.");
                previous = b.Confidence;
            }
        }

        [Fact]
        public void AConfidentNeighbourNeverRecoversTheMissedConfidence()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            SocialGraph graph = Line(witness, "npc-a", "npc-b");

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 3,
                new GossipPolicy { MaxHops = 2 });

            Assert.Equal(2, report.Tells.Count);
            Assert.True(report.Tells[1].Confidence < report.Tells[0].Confidence);
            Assert.True(report.Tells[1].Confidence <= 0.90f * 0.90f + 0.0001f);
        }

        [Fact]
        public void AWitnessCannotBeToldWhatTheySaw()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            ledger.Observe("npc-tony", Claim, "evt-tony-own-sighting", 1, "26th-st", "Saw the uniform himself.");

            SocialGraph graph = Line(witness, "npc-tony");

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 5);

            Assert.Empty(report.Tells);
            Assert.Equal(1, report.SuppressedByWitness);

            Belief held = ledger.BeliefFor("npc-tony", Claim, 5);
            Assert.Equal(BeliefSource.DirectObservation, held.BestSource);
            Assert.Equal(1, held.SupportingRecords);
        }

        [Fact]
        public void ASecondPassAddsNothingAndReportsNoGain()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            SocialGraph graph = Line(witness, "npc-a", "npc-b");

            GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 4, new GossipPolicy { MaxHops = 2 });
            int before = ledger.Count;

            GossipReport second = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 4,
                new GossipPolicy { MaxHops = 2 });

            Assert.Empty(second.Tells);
            Assert.True(second.SuppressedByNoGain > 0);
            Assert.Equal(before, ledger.Count);
        }

        [Fact]
        public void LoopBackToTheWitnessIsNoGain()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            var graph = new SocialGraph();
            graph.AddEdge(new GossipEdge(witness, "npc-a", 90f, 90f));
            graph.AddEdge(new GossipEdge("npc-a", witness, 90f, 90f));

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 6,
                new GossipPolicy { MaxHops = 3 });

            Assert.Single(report.Tells);
            Assert.Equal("npc-a", report.Tells[0].ToNpcId);
            Assert.Equal(BeliefSource.DirectObservation, ledger.BeliefFor(witness, Claim, 6).BestSource);
            Assert.True(ledger.BeliefFor(witness, Claim, 6).Confidence > 0.99f);
        }

        [Fact]
        public void HopBudgetStopsTheStoryAtTheBoundary()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            SocialGraph graph = Line(witness, "npc-a", "npc-b", "npc-c");

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 2,
                new GossipPolicy { MaxHops = 1 });

            Assert.Single(report.Tells);
            Assert.Equal(0, ledger.BeliefFor("npc-b", Claim, 2).SupportingRecords);
            Assert.Equal(0, ledger.BeliefFor("npc-c", Claim, 2).SupportingRecords);
        }

        [Fact]
        public void AnUntrustedListenerIsNotTold()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            var graph = new SocialGraph();
            graph.AddEdge(new GossipEdge(witness, "npc-stranger", listenerTrustInTeller: 90f, tellerTrustInListener: 5f));

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 3,
                new GossipPolicy { MinTellerTrustToListen = 25f });

            Assert.Empty(report.Tells);
            Assert.Equal(1, report.SuppressedByTrust);
            Assert.Equal(0, ledger.BeliefFor("npc-stranger", Claim, 3).SupportingRecords);
        }

        [Fact]
        public void ATellerWhoBarelyBelievesItStopsTalking()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            SocialGraph graph = Line(witness, "npc-a", "npc-b");

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 1,
                new GossipPolicy { MaxHops = 2, MinConfidenceToShare = 0.95f });

            Assert.Single(report.Tells);
            Assert.Equal(0, ledger.BeliefFor("npc-b", Claim, 1).SupportingRecords);
        }

        [Fact]
        public void DecaySilencesAnOldRumourBeforeItSpreads()
        {
            var ledger = new BeliefLedger();
            ledger.Observe("npc-maria", Claim, Origin, 0, "26th-st", "Saw a uniform.", BeliefRetention.Transient);
            SocialGraph graph = Line("npc-maria", "npc-a");

            long later = 600L * 6; // six half-lives of a transient belief
            GossipReport report = GossipPropagator.Propagate(ledger, graph, "npc-maria", Claim, later);

            Assert.Empty(report.Tells);
            Assert.Equal(0, ledger.BeliefFor("npc-a", Claim, later).SupportingRecords);
        }

        [Fact]
        public void MaxTellsCapsTheWorkDoneInOnePass()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            var graph = new SocialGraph();
            for (int i = 0; i < 10; i++)
                graph.AddEdge(new GossipEdge(witness, "npc-" + i.ToString("00"), 80f, 80f));

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 2,
                new GossipPolicy { MaxHops = 1, MaxTells = 4 });

            Assert.Equal(4, report.Tells.Count);
            Assert.True(report.SuppressedByBudget >= 6);
            Assert.Equal(5, ledger.Count);
        }

        [Fact]
        public void EdgeInsertionOrderDoesNotChangeTheStory()
        {
            string witness;
            BeliefLedger forward = WitnessLedger(out witness);
            BeliefLedger backward = new BeliefLedger();
            backward.Observe(witness, Claim, Origin, 0, "26th-st", "Saw a uniform at the payphone.");

            var a = new GossipEdge(witness, "npc-a", 80f, 80f);
            var b = new GossipEdge(witness, "npc-b", 80f, 80f);
            var c = new GossipEdge("npc-b", "npc-c", 70f, 70f);
            var d = new GossipEdge("npc-a", "npc-c", 60f, 60f);

            var graphOne = new SocialGraph();
            graphOne.AddEdge(d);
            graphOne.AddEdge(a);
            graphOne.AddEdge(c);
            graphOne.AddEdge(b);

            var graphTwo = new SocialGraph();
            graphTwo.AddEdge(a);
            graphTwo.AddEdge(b);
            graphTwo.AddEdge(c);
            graphTwo.AddEdge(d);

            GossipReport one = GossipPropagator.Propagate(forward, graphOne, witness, Claim, tick: 7,
                new GossipPolicy { MaxHops = 3 });
            GossipReport two = GossipPropagator.Propagate(backward, graphTwo, witness, Claim, tick: 7,
                new GossipPolicy { MaxHops = 3 });

            Assert.Equal(one.Tells.Count, two.Tells.Count);
            for (int i = 0; i < one.Tells.Count; i++)
            {
                Assert.Equal(one.Tells[i].FromNpcId, two.Tells[i].FromNpcId);
                Assert.Equal(one.Tells[i].ToNpcId, two.Tells[i].ToNpcId);
                Assert.Equal(one.Tells[i].Hop, two.Tells[i].Hop);
                Assert.Equal(one.Tells[i].Confidence, two.Tells[i].Confidence, 5);
            }

            Assert.Equal(forward.BeliefFor("npc-c", Claim, 7).Confidence,
                backward.BeliefFor("npc-c", Claim, 7).Confidence, 5);
        }

        [Fact]
        public void ATieCannotPointAtItselfAndDuplicatesAreRejected()
        {
            var graph = new SocialGraph();
            graph.AddEdge(new GossipEdge("npc-a", "npc-b", 50f, 50f));

            Assert.Throws<InvalidOperationException>(() => graph.AddEdge(new GossipEdge("npc-a", "npc-a", 50f, 50f)));
            Assert.Throws<InvalidOperationException>(() => graph.AddEdge(new GossipEdge("npc-a", "npc-b", 10f, 10f)));
        }

        [Fact]
        public void RemovingATieStopsTheSpread()
        {
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            SocialGraph graph = Line(witness, "npc-a", "npc-b");

            graph.RemoveEdge(witness, "npc-a");

            GossipReport report = GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 2);

            Assert.Empty(report.Tells);
            Assert.Equal(1, graph.EdgeCount);
        }

        [Fact]
        public void ASilentWitnessPropagatesNothing()
        {
            var ledger = new BeliefLedger();
            SocialGraph graph = Line("npc-maria", "npc-tony");

            GossipReport report = GossipPropagator.Propagate(ledger, graph, "npc-maria", Claim, tick: 1);

            Assert.Empty(report.Tells);
            Assert.Equal(0, ledger.Count);
        }

        [Fact]
        public void FullNeighbourhoodStillCannotBreakTheWitnessLine()
        {
            // Four neighbours all telling each other about one event. Nobody is a witness but Maria.
            string witness;
            BeliefLedger ledger = WitnessLedger(out witness);
            var graph = new SocialGraph();
            string[] neighbours = { "npc-tony", "npc-rosa", "npc-johnson", "npc-nia" };
            for (int i = 0; i < neighbours.Length; i++)
            {
                graph.AddEdge(new GossipEdge(witness, neighbours[i], 85f, 85f));
                graph.AddEdge(new GossipEdge(neighbours[i], neighbours[(i + 1) % neighbours.Length], 75f, 75f));
            }

            GossipPropagator.Propagate(ledger, graph, witness, Claim, tick: 20, new GossipPolicy { MaxHops = 4 });

            foreach (string npc in neighbours)
            {
                Belief b = ledger.BeliefFor(npc, Claim, 20);
                Assert.False(b.IsWitnessedFact);
                Assert.False(b.MayTestifyAsWitness);
                Assert.Equal(Origin, b.ProvenanceEventId);
            }
        }
    }
}
