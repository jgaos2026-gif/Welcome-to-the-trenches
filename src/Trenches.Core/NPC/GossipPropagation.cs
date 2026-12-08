using System;
using System.Collections.Generic;

namespace Trenches.Core.NPC
{
    /// <summary>
    /// One directed, weighted social tie: Teller confides in Listener.
    /// Two different trust gauges, because they answer two different questions.
    /// </summary>
    public sealed class GossipEdge
    {
        public GossipEdge(string tellerNpcId, string listenerNpcId, float listenerTrustInTeller, float tellerTrustInListener)
        {
            TellerNpcId = tellerNpcId ?? throw new ArgumentNullException(nameof(tellerNpcId));
            ListenerNpcId = listenerNpcId ?? throw new ArgumentNullException(nameof(listenerNpcId));
            ListenerTrustInTeller = listenerTrustInTeller;
            TellerTrustInListener = tellerTrustInListener;
        }

        public string TellerNpcId { get; }

        public string ListenerNpcId { get; }

        /// <summary>How much the listener believes the teller. Maps to the reliability weight on transfer.</summary>
        public float ListenerTrustInTeller { get; }

        /// <summary>How much the teller is willing to confide in the listener. Gates whether the tie is used.</summary>
        public float TellerTrustInListener { get; }
    }

    /// <summary>
    /// Bounded neighbourhood social graph. Ties are stored once and read back in a
    /// deterministic order so two runs over the same data tell the same stories.
    /// </summary>
    public sealed class SocialGraph
    {
        private readonly List<GossipEdge> _edges = new List<GossipEdge>();
        private readonly Dictionary<string, List<GossipEdge>> _outgoing =
            new Dictionary<string, List<GossipEdge>>(StringComparer.Ordinal);

        public int EdgeCount => _edges.Count;

        public void AddEdge(GossipEdge edge)
        {
            if (edge == null) throw new ArgumentNullException(nameof(edge));
            if (string.IsNullOrWhiteSpace(edge.TellerNpcId) || string.IsNullOrWhiteSpace(edge.ListenerNpcId))
                throw new InvalidOperationException("Both ends of a gossip tie need a stable NPC id.");
            if (string.Equals(edge.TellerNpcId, edge.ListenerNpcId, StringComparison.Ordinal))
                throw new InvalidOperationException("An NPC cannot gossip to itself.");

            for (int i = 0; i < _edges.Count; i++)
            {
                if (string.Equals(_edges[i].TellerNpcId, edge.TellerNpcId, StringComparison.Ordinal) &&
                    string.Equals(_edges[i].ListenerNpcId, edge.ListenerNpcId, StringComparison.Ordinal))
                    throw new InvalidOperationException("Duplicate gossip tie: " + edge.TellerNpcId + " -> " + edge.ListenerNpcId);
            }

            _edges.Add(edge);

            List<GossipEdge> list;
            if (!_outgoing.TryGetValue(edge.TellerNpcId, out list))
            {
                list = new List<GossipEdge>();
                _outgoing[edge.TellerNpcId] = list;
            }
            list.Add(edge);
            list.Sort((a, b) => string.CompareOrdinal(a.ListenerNpcId, b.ListenerNpcId));
        }

        public void RemoveEdge(string tellerNpcId, string listenerNpcId)
        {
            for (int i = _edges.Count - 1; i >= 0; i--)
            {
                GossipEdge e = _edges[i];
                if (!string.Equals(e.TellerNpcId, tellerNpcId, StringComparison.Ordinal)) continue;
                if (!string.Equals(e.ListenerNpcId, listenerNpcId, StringComparison.Ordinal)) continue;

                _edges.RemoveAt(i);
                List<GossipEdge> list;
                if (_outgoing.TryGetValue(tellerNpcId, out list))
                {
                    list.Remove(e);
                    if (list.Count == 0) _outgoing.Remove(tellerNpcId);
                }
            }
        }

        /// <summary>Ties a teller holds, ordered by listener id. A copy, never the live list.</summary>
        public IReadOnlyList<GossipEdge> Outgoing(string tellerNpcId)
        {
            List<GossipEdge> list;
            if (tellerNpcId != null && _outgoing.TryGetValue(tellerNpcId, out list))
                return list.ToArray();
            return Array.Empty<GossipEdge>();
        }
    }

    /// <summary>Explicit limits for one propagation pass. No randomness anywhere in it.</summary>
    public sealed class GossipPolicy
    {
        public const float DefaultMinConfidenceToShare = 0.20f;
        public const float DefaultMinTellerTrustToListen = 0f;

        /// <summary>Maximum number of telling hops away from the originating witness.</summary>
        public int MaxHops { get; set; } = 3;

        /// <summary>A teller with less confidence than this does not repeat the claim.</summary>
        public float MinConfidenceToShare { get; set; } = DefaultMinConfidenceToShare;

        /// <summary>A teller with less trust than this in the listener says nothing at all.</summary>
        public float MinTellerTrustToListen { get; set; } = DefaultMinTellerTrustToListen;

        /// <summary>Hard ceiling on records written in one pass. District budgets live here.</summary>
        public int MaxTells { get; set; } = 64;

        public void Validate()
        {
            if (MaxHops < 0) throw new InvalidOperationException("MaxHops must not be negative.");
            if (MaxTells < 0) throw new InvalidOperationException("MaxTells must not be negative.");
            if (float.IsNaN(MinConfidenceToShare) || MinConfidenceToShare < 0f || MinConfidenceToShare > 1f)
                throw new InvalidOperationException("MinConfidenceToShare must be between 0 and 1.");
            if (float.IsNaN(MinTellerTrustToListen) || MinTellerTrustToListen < 0f || MinTellerTrustToListen > 100f)
                throw new InvalidOperationException("MinTellerTrustToListen must be between 0 and 100.");
        }
    }

    /// <summary>One telling in a propagation pass, kept for tests, debug display, and logs.</summary>
    public sealed class GossipTell
    {
        public GossipTell(string claim, string originEventId, string fromNpcId, string toNpcId, int hop, float confidence, long tick)
        {
            Claim = claim;
            OriginEventId = originEventId;
            FromNpcId = fromNpcId;
            ToNpcId = toNpcId;
            Hop = hop;
            Confidence = confidence;
            Tick = tick;
        }

        public string Claim { get; }

        /// <summary>Always the event that started the story, never the telling.</summary>
        public string OriginEventId { get; }

        public string FromNpcId { get; }

        public string ToNpcId { get; }

        public int Hop { get; }

        public float Confidence { get; }

        public long Tick { get; }
    }

    /// <summary>Outcome of one pass, including what the simulation refused to do and why.</summary>
    public sealed class GossipReport
    {
        public GossipReport(IReadOnlyList<GossipTell> tells, int suppressedByWitness, int suppressedByNoGain,
            int suppressedByTrust, int suppressedByBudget)
        {
            Tells = tells;
            SuppressedByWitness = suppressedByWitness;
            SuppressedByNoGain = suppressedByNoGain;
            SuppressedByTrust = suppressedByTrust;
            SuppressedByBudget = suppressedByBudget;
        }

        public IReadOnlyList<GossipTell> Tells { get; }

        /// <summary>Listeners who already saw the event. Gossip cannot override a witness.</summary>
        public int SuppressedByWitness { get; }

        /// <summary>Listeners who already held this claim at least as strongly.</summary>
        public int SuppressedByNoGain { get; }

        /// <summary>Ties the teller was unwilling to use.</summary>
        public int SuppressedByTrust { get; }

        /// <summary>Tells not written because MaxTells was reached.</summary>
        public int SuppressedByBudget { get; }

        public int RecordsWritten => Tells.Count;
    }

    /// <summary>One pending telling inside a pass. Not durable state.</summary>
    internal sealed class GossipOffer
    {
        public GossipOffer(string tellerNpcId, string listenerNpcId, float confidence, float trustInTeller)
        {
            TellerNpcId = tellerNpcId;
            ListenerNpcId = listenerNpcId;
            Confidence = confidence;
            TrustInTeller = trustInTeller;
        }

        public string TellerNpcId { get; }

        public string ListenerNpcId { get; }

        public float Confidence { get; }

        public float TrustInTeller { get; }
    }

    /// <summary>
    /// Y in the XYZ model: a witnessed event ripples outward through trusted ties as gossip.
    /// Every hop is written as Hearsay against the origin event id, so a claim that has been
    /// repeated across the block can still never be read back as a witnessed fact.
    /// </summary>
    public static class GossipPropagator
    {
        /// <summary>
        /// The witness speaks to their ties, those listeners speak to theirs, up to MaxHops.
        /// Breadth first, and each listener keeps only the strongest offer made at that hop,
        /// so the outcome depends on the graph and the tick, never on insertion order.
        /// </summary>
        public static GossipReport Propagate(BeliefLedger ledgers, SocialGraph graph, string witnessNpcId,
            string claim, long tick, GossipPolicy? policy = null)
        {
            if (ledgers == null) throw new ArgumentNullException(nameof(ledgers));
            if (graph == null) throw new ArgumentNullException(nameof(graph));
            if (string.IsNullOrWhiteSpace(witnessNpcId)) throw new InvalidOperationException("witnessNpcId is required.");
            if (string.IsNullOrWhiteSpace(claim)) throw new InvalidOperationException("claim is required.");
            if (tick < 0) throw new InvalidOperationException("tick must not be negative.");

            GossipPolicy p = policy ?? new GossipPolicy();
            p.Validate();

            var tells = new List<GossipTell>();
            int byWitness = 0, byNoGain = 0, byTrust = 0, byBudget = 0;

            Belief origin = ledgers.BeliefFor(witnessNpcId, claim, tick);
            if (origin.SupportingRecords == 0 || origin.Confidence < p.MinConfidenceToShare)
                return new GossipReport(tells, byWitness, byNoGain, byTrust, byBudget);

            // The origin event travels with the story. Everything downstream inherits it.
            string originEventId = origin.ProvenanceEventId;
            if (string.IsNullOrWhiteSpace(originEventId))
                throw new InvalidOperationException("The originating belief has no event provenance; refusing to gossip an untraceable claim.");

            var told = new HashSet<string>(StringComparer.Ordinal) { witnessNpcId };
            var frontier = new List<string> { witnessNpcId };

            for (int hop = 1; hop <= p.MaxHops && frontier.Count > 0; hop++)
            {
                var offers = new Dictionary<string, GossipOffer>(StringComparer.Ordinal);

                for (int f = 0; f < frontier.Count; f++)
                {
                    string teller = frontier[f];
                    Belief tellerBelief = ledgers.BeliefFor(teller, claim, tick);
                    if (tellerBelief.SupportingRecords == 0 || tellerBelief.Confidence < p.MinConfidenceToShare)
                        continue;

                    IReadOnlyList<GossipEdge> ties = graph.Outgoing(teller);
                    for (int e = 0; e < ties.Count; e++)
                    {
                        GossipEdge tie = ties[e];
                        string listener = tie.ListenerNpcId;

                        if (told.Contains(listener)) continue;

                        if (tie.TellerTrustInListener < p.MinTellerTrustToListen)
                        {
                            byTrust++;
                            continue;
                        }

                        // A neighbour who saw it themselves cannot be told what they saw.
                        if (ledgers.HasWitnessed(listener, claim, tick))
                        {
                            byWitness++;
                            continue;
                        }

                        float transferable = Clamp01(tellerBelief.Confidence *
                            BeliefLedger.TellerReliability(tie.ListenerTrustInTeller));
                        if (transferable >= tellerBelief.Confidence)
                            transferable = Math.Max(0f, tellerBelief.Confidence * 0.95f);

                        GossipOffer existing;
                        if (offers.TryGetValue(listener, out existing))
                        {
                            bool stronger = transferable > existing.Confidence ||
                                (transferable == existing.Confidence &&
                                 string.CompareOrdinal(teller, existing.TellerNpcId) < 0);
                            if (!stronger) continue;
                        }

                        offers[listener] = new GossipOffer(teller, listener, transferable, tie.ListenerTrustInTeller);
                    }
                }

                var listeners = new List<string>(offers.Keys);
                listeners.Sort(StringComparer.Ordinal);

                var next = new List<string>();
                for (int i = 0; i < listeners.Count; i++)
                {
                    GossipOffer offer = offers[listeners[i]];

                    if (tells.Count >= p.MaxTells)
                    {
                        byBudget++;
                        continue;
                    }

                    Belief before = ledgers.BeliefFor(offer.ListenerNpcId, claim, tick);
                    if (before.Confidence >= offer.Confidence)
                    {
                        byNoGain++;
                        continue;
                    }

                    BeliefRecord record = ledgers.HearFrom(offer.ListenerNpcId, ledgers, offer.TellerNpcId, claim,
                        originEventId, tick, string.Empty,
                        "Told by " + offer.TellerNpcId + " about " + claim + ".", offer.TrustInTeller);

                    tells.Add(new GossipTell(claim, originEventId, offer.TellerNpcId, offer.ListenerNpcId, hop,
                        record.Confidence, tick));
                    told.Add(offer.ListenerNpcId);
                    next.Add(offer.ListenerNpcId);
                }

                next.Sort(StringComparer.Ordinal);
                frontier = next;
            }

            return new GossipReport(tells, byWitness, byNoGain, byTrust, byBudget);
        }

        private static float Clamp01(float value)
        {
            if (value < 0f) return 0f;
            if (value > 1f) return 1f;
            return value;
        }
    }
}
