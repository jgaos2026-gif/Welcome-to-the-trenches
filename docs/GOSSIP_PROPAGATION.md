# Gossip Propagation

How a witnessed event becomes neighbourhood talk, and why talk never becomes testimony.

This document covers `src/Trenches.Core/NPC/GossipPropagation.cs` and the belief rules it
writes into `BeliefLedger`. It is a simulation design note, not a claim that the behaviour
is tuned. **Every constant below is provisional and needs playtest calibration.**

## The rule the propagation layer exists to protect

`docs/NPC_COGNITION.md` requires that a rumour never silently become a witnessed fact.
The belief ledger enforces that per record. Propagation is where the rule is actually
under pressure, because it is the code that copies a claim from NPC to NPC.

So every hop is written as `BeliefSource.Hearsay`, with:

- `SourceNpcId` = the teller, so the last hop is never mistaken for the origin;
- `EventId` = the event that started the story, preserved unchanged through every hop,
  so a claim copied five times still points at one real event;
- a confidence strictly below the teller's own decayed confidence.

`Belief.IsWitnessedFact` and `Belief.MayTestifyAsWitness` therefore stay false for every
listener in the chain, no matter how many neighbours agree.

## Testimony rests on the witness evidence, not on the strongest record

An aggregated belief holds up to two kinds of evidence at once, and they are reported
separately on purpose:

- `Confidence` / `ProvenanceEventId` / `ProvenanceNpcId` describe the strongest live
  record held, which may be a rumour.
- `WitnessConfidence` / `WitnessEventId` describe the strongest live
  `DirectObservation` the NPC holds, which may be older and weaker, or absent.

`MayTestifyAsWitness` reads only the second pair. It used to read the aggregate, and
that was wrong in a way no test caught: a resident with one half-remembered sighting
(confidence 0.22) who is then told a fresh story (0.78) passed the testimony floor at
0.78 and would have testified as an eyewitness to the teller's event, naming the teller
as provenance. A rumour lending its strength to an eyewitness claim is exactly the
promotion this layer exists to prevent, arriving through the back door of aggregation.
The regression test builds that ledger in both languages.

## What one pass does

`GossipPropagator.Propagate(ledgers, graph, witnessNpcId, claim, tick, policy)`

Breadth first from the witness, hop by hop, up to `MaxHops`. At each hop:

1. A teller only speaks if their own decayed confidence is at or above
   `MinConfidenceToShare`. An NPC who half-remembers something does not repeat it.
2. A tie is only used if the teller's trust in the listener is at least
   `MinTellerTrustToListen`. Guards do not confide in strangers.
3. A listener who has their own live `DirectObservation` of the claim is skipped.
   You cannot be told what you saw. `SuppressedByWitness` counts these.
4. Each listener keeps the strongest offer at that hop, not the first one walked.
   Getting the same story from two people gives you the version you trust more.
   Ties break on teller id, so the result does not depend on graph insertion order.
5. No gain, no write. If the listener already holds the claim at least as strongly,
   nothing is recorded. `SuppressedByNoGain` counts these, and a second pass over the
   same graph writes nothing.
6. `MaxTells` caps records written in one pass. This is the district budget hook:
   one loud event must not cost unbounded work.

Nothing in the pass reads a clock, uses randomness, or allocates scene objects.

## Deliberate limits

These are known and are not bugs. They are the next decisions, not hidden assumptions.

- **No independent witness relay.** A listener who witnessed the event is not recruited
  as a teller in a pass seeded from someone else's telling. Their own observation seeds
  its own pass. The alternative (letting them relay under *their* event id) is defensible
  and would spread news further, but it changes what the origin event id means, so it
  should be a deliberate choice, not a side effect.
- **Gossip does not yet move relationships.** Suspicion, grudge, and trust are unchanged
  by being told something, or by being the one who told. The roadmap line "gossip
  propagation and relationship changes between NPCs" is half done until it does.
- **Willingness is not stochastic.** Whether an NPC talks is decided by a threshold on
  trust and on their own confidence, not by a roll. Determinism first; a seeded roll can
  be added on top later without changing the invariants.
- **No memory-tier integration.** Records are written through `BeliefLedger`, which is
  already bounded, but nothing here marks a spreading claim HOT or WARM or schedules it
  for COLD. Streaming policy stays in `docs/MEMORY_AND_STREAMING.md`.
- **Retention is per hop, caller-supplied.** A rumour told about a durable event is not
  automatically durable. That is a design question for the caller, not a default.

## Calibration debt

The numbers currently in code were chosen to make the tests meaningful, not because the
game has been measured. They need a playtest answer:

| Constant | Current | Needs |
|---|---|---|
| `BeliefLedger.TestimonyConfidenceFloor` | 0.35 | the confidence at which an NPC will say "I saw it" in a way the player can rely on |
| `BeliefLedger.ForgetConfidenceFloor` | 0.05 | how long a face, a car, a uniform stays worth remembering |
| Transient half-life | 600 ticks | roughly one in-game hour if a tick is six seconds; verify against the 24-hour clock |
| Standard half-life | 3600 ticks | a story that lasts a day |
| Durable half-life | 86400 ticks | a story that lasts a year |
| `GossipPolicy.MaxHops` | 3 | how far a block should carry a rumour before it stops being useful to the player |
| `GossipPolicy.MinConfidenceToShare` | 0.20 | the point where "I heard something" becomes "let me tell you something" |
| `GossipPolicy.MaxTells` | 64 | frame-time budget, measured on the target phone, not guessed |

The honest ordering is: get the opening mission onto the phone (Gate 1), then tune these
against a measured loop, then claim anything about emergent neighbourhood behaviour.

## Tests

`tests/Trenches.Core.Tests/GossipPropagationTests.cs` covers the chain of custody:
one hop keeps the origin event, a five-hop chain weakens at every step and never becomes
witnessed, a witness cannot be told what they saw, a repeat pass writes nothing, a loop
back to the witness does not strengthen them, hop and tell budgets hold, an untrusted
listener is skipped, a decayed rumour is not repeated, and edge insertion order does not
change the outcome.
