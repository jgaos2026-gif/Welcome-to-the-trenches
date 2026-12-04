# Technical Architecture

## Architectural stance

The game is built as a deterministic simulation core surrounded by platform adapters. Domain rules should not depend on Unity scene objects, XR SDKs, audio devices, network services, or UI widgets.

The first implementation uses ordinary typed C# state and explicit event contracts. BCT concepts guide trust boundaries and evidence flow, but braid-specific algebra is not treated as implemented merely because the architecture uses the word braid.

## Major layers

1. **Input adapters:** Bluetooth controller, XR head pose, keyboard/gamepad for editor testing.
2. **Presentation:** Unity scenes, character rigs, animation, UI, audio, stereoscopic rendering.
3. **Simulation:** Fixed-tick movement, body condition, schedules, vehicle state, NPC cognition, encounter prediction.
4. **Domain state:** Characters, NPCs, households, vehicles, inventory, buildings, factions, world clock.
5. **Persistence:** Versioned save snapshots, durable event records, migration, atomic checkpointing.
6. **Integrity boundary:** Candidate events, validation, authorization, evidence receipts, quarantine/recovery hooks.
7. **Platform services:** Android lifecycle, storage, memory-pressure notifications, haptics, audio focus.

## Stitch Brick expansion policy

Whole gameplay systems attach as independently testable Stitch Bricks. Brick 1 must first stand alone as a proven playable slice: core simulation, one bounded neighborhood block, working save/load, and a repeatable restart-and-continue path. Later systems are added one whole brick at a time, never as a pile of unfinished dependencies.

Every brick must satisfy seven acceptance rules: (1) whole-system boundary, (2) explicit versioned contract, (3) independent verification, (4) safe attachment, (5) safe detachment and failure isolation, (6) regression and data protection, and (7) evidence-based acceptance. A failed or unaccepted brick must not take down Brick 1, corrupt accepted saves, or silently alter another accepted brick's contract.

The detailed requirements, expansion sequence, evidence record, and candidate system boundaries are defined in [Stitch Brick Expansion Protocol](STITCH_BRICK_PROTOCOL.md). This is an architecture requirement, not a claim that the protocol has already been implemented or that Brick 1 has passed its acceptance gate.

## BCT relationship

The canonical BCT material describes six persistent strands: Execution, Memory, Verification, Evidence, Recovery, and Governance. Each strand state is described as payload/data, metadata/provenance, evidence, and trust state. The game maps these concerns as follows:

| BCT concern | Game responsibility |
|---|---|
| Execution | Apply deterministic simulation commands |
| Memory | HOT/WARM caches and durable COLD state |
| Verification | Validate schemas, invariants, and event preconditions |
| Evidence | Record consequential state transitions |
| Recovery | Restore the last valid checkpoint and replay accepted events |
| Governance | Define which subsystem may authorize a state transition |

The intended trust states are UNTRUSTED, PROPOSED, VERIFIED, CERTIFIED, QUARANTINED, and REJECTED. No subsystem promotes its own output to CERTIFIED.

The state transition path is OBSERVED → VERIFY → VALIDATE → CERTIFY → COMMIT. This is a target contract. A production-grade SB688/SB689 integration is not present in the initial scaffold.

## Event processing

A gameplay input is not itself a committed world event. The pipeline is:

1. Capture input and current simulation tick.
2. Build a typed candidate command.
3. Check identity, preconditions, policy, and relevant state revision.
4. Validate the proposed effects.
5. Obtain authorization from the configured consequence gate.
6. Atomically persist the accepted event and resulting state.
7. Publish the committed result to presentation and NPC memory systems.

Rejected candidates may produce bounded diagnostic records, but raw per-frame input should not flood the durable ledger.

## Determinism

For replayable systems:
- Use a fixed logical simulation tick.
- Pass time and random seeds explicitly.
- Avoid unordered iteration when it affects outcomes.
- Sort competing events by a stable key.
- Version state and rules.
- Keep wall-clock time out of deterministic decision functions.
- Treat floating-point tolerances and platform differences as test concerns.

## Mobile performance

The renderer is not the simulation authority. Background NPCs should advance through compact schedule and relationship updates. Full rigs, detailed animation, lip-sync, and voice are promoted only for nearby relevant actors. Asset eviction must respect references held by missions, active NPCs, the player, spouse, and current interactions.

Performance targets are provisional until measured on a named Android phone. Frame rate, process memory, thermal behavior, and battery use require repeatable device tests.
