# AVA-Lite NPC Cognition

## Purpose

Each NPC uses a small deterministic decision model for routine reactions. This avoids running a large language model for every pedestrian. Full authored dialogue, voice, gesture, and richer reasoning are reserved for a focused interaction or story-critical character.

AVA-Lite is a game simulation component, not a claim that an NPC is conscious or independently intelligent.

## ABC: immediate perception and response

- **A — Antecedent:** Typed observations available to the NPC now: visible uniform, known face, vehicle cue, weapon display, siren, distress call, time, location, or interaction choice.
- **B — Belief and appraisal:** Evaluate observations against the NPC's current context, personal memory, relationship dimensions, role, schedule, and faction.
- **C — Consequence:** Produce a bounded behavior proposal: greet, assist, disengage, warn, seek help, report, challenge, or continue routine.

Perception must be separated from inference. "Saw a uniform" is an observation. "Believes the player is an officer" is an appraisal with confidence and possible error.

## XYZ: autonomous life

- **X — Schedule and ambition:** Work, commute, home, errands, recreation, rest, personal goals.
- **Y — Social ripple:** Share selected events through bounded neighborhood relationships and gossip propagation.
- **Z — Life evolution:** Long-term changes to job, relationships, skills, faction position, and life stage.

Background updates are time-step calculations over compact state. NPCs do not need to simulate every second while off-screen. Use scheduled transitions and elapsed-time catch-up with caps and deterministic ordering.

## Personal memory

Memory records should carry:
- stable event and NPC IDs;
- simulation tick and location;
- source (direct observation, told by another NPC, or inferred);
- confidence and decay policy;
- sensitivity/retention class;
- content reference or redacted summary;
- provenance to the event that created it.

A rumor must not silently become a witnessed fact. An NPC can believe something false; the simulation should preserve the difference between event truth, observation, hearsay, and belief.

## Relationship state

Track Trust, Grudge, Loyalty, and Suspicion independently. Store the player-to-NPC relationship and NPC-to-player relationship separately if the game requires asymmetry.

## Dialogue control contract

- D-pad Left: respectful/helpful intent.
- D-pad Right: aggressive/ruthless intent.
- D-pad Up: contextual credential, badge, colors, or offer action when the current interaction permits it.
- D-pad Down: exit or end the conversation.

The button expresses intent, not a guaranteed outcome. The NPC's appraisal, context, and authoritative event rules determine the result. Reputation and Fear are separate player gauges and change only through accepted consequences.

## Scheduling and scale

Use simulation levels:
1. Focused: active conversation and nearby story actors.
2. Local: nearby NPCs with reduced update frequency.
3. District: schedule transitions, relationship and faction summaries.
4. Dormant: durable state only, with bounded catch-up on reactivation.

Never instantiate a full GameObject, Animator, NavMeshAgent, or voice source for every background NPC.
