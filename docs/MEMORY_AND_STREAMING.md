# Memory, Streaming, and World Simulation

## HOT / WARM / COLD / VAULT

The project follows the BCT dossier's disk-first rule: durable storage is the source of truth; RAM is a bounded cache.

| Tier | Game contents | Runtime behavior |
|---|---|---|
| HOT | Player, active NPCs, current interaction, nearby physics, current tile | Resident in RAM |
| WARM | Adjacent tiles, likely encounters, nearby schedules, pre-decompressed assets | Bounded RAM / fast local cache |
| COLD | Long-term schedules, history, property and faction records, dormant NPC state | Durable local storage |
| VAULT | Sealed checkpoints, protected evidence anchors, recovery metadata | Durable protected storage; never ordinary cache eviction |

The tiers are residency and retention policies, not four claims of special hardware. A cache entry can move between tiers, but a committed record must remain durable before its cache copy is evicted.

## Spatial streaming states

- **LOAD:** Request a tile or asset and validate its identity/version.
- **HOLD:** Keep assets resident while referenced by player, mission, NPC, spouse, or active interaction.
- **UNLOAD:** Evict only when no protected references remain and durable state is safe.
- **DISTRIBUTE:** Advance off-screen schedules, timers, and district summaries using compact deterministic updates.

The state machine must reject unsafe unload requests. Use reference tracking, priority, recency, memory-pressure signals, and a recovery path.

## Prediction

The predictor may rank likely next tiles and encounter candidates using position, heading, velocity, time, career, relationships, and recent events. Prediction only stages resources. It does not commit missions, spawn a hostile event, alter reputation, or decide story outcomes.

The authoritative story system validates the trigger when the player reaches the event boundary.

## Budgeting and profiling

Do not hard-code a promise such as 65% HOT / 25% WARM / 10% COLD as a device-wide RAM guarantee. Configure budgets per tested device and include Unity managed heap, native allocations, textures, meshes, render targets, XR buffers, audio, physics, and OS pressure. COLD and VAULT are durable storage classes, not allocations to keep resident in RAM.

## Required tests

- WARM eviction under memory pressure never removes referenced assets.
- A mission or spouse reference prevents unsafe unload.
- Restart reconstructs HOT/WARM caches from durable records.
- Prediction misses do not alter authoritative world state.
- A failed tile load leaves the previous playable tile valid.
- Save interruption recovers to a validated checkpoint.
