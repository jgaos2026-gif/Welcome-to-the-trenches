# Development Roadmap

Roadmap items are planned work, not completed features. Each phase has an exit gate.

## Phase 0 — Repository and domain foundation

- [x] Establish repository and README.
- [x] Record game design, architecture, memory, NPC, VR, and claim boundaries.
- [ ] Add compilable C# domain library and tests.
- [ ] Add CI build/test workflow.
- [ ] Select Unity editor version and Android target phone.

**Exit gate:** Clean command-line build, automated tests, and a reviewed data contract.

## Phase 1 — Deterministic simulation core

- [ ] Character and household state.
- [ ] Inventory containers and capacity validation.
- [ ] Vehicle fuel, condition, ownership, and trunk container.
- [ ] World clock and deterministic schedule advancement.
- [ ] NPC ABC decision function and XYZ schedule model.
- [ ] Conversation choice resolver and relationship effects.
- [ ] Versioned save format and atomic checkpoint strategy.

**Exit gate:** Repeatable tests prove the same inputs and tick sequence produce the same committed state.

## Phase 2 — Unity and seated VR shell

- [ ] Pin Unity editor version.
- [ ] Select and pin XR provider after device compatibility check.
- [ ] Create Android build target and controller input adapter.
- [ ] Implement independent body yaw and 3DoF head-look.
- [ ] Implement recenter and comfort options.
- [ ] Measure baseline render and memory cost in an empty scene.

**Exit gate:** Stable seated headset test on the named phone for a sustained run.

## Phase 3 — Little Village vertical slice

- [ ] Greybox the Arch and one street segment.
- [ ] Add three authored NPCs using shared cognition contracts.
- [ ] Add taqueria and gym interactions.
- [ ] Add one vehicle and trunk inventory.
- [ ] Add D-pad conversation and independent Reputation/Fear.
- [ ] Add one career introduction and one branching incident.
- [ ] Add persistence and restart recovery.

**Exit gate:** A new player can complete the slice, quit, relaunch, and observe consistent consequences.

## Phase 4 — Neighborhood simulation

- [ ] Add district schedules and gossip propagation.
- [ ] Add witnesses, incident evidence, and regional heat.
- [ ] Add streaming states LOAD/HOLD/UNLOAD/DISTRIBUTE.
- [ ] Add reference-protected asset eviction and memory-pressure handling.
- [ ] Add story prediction that stages but never commits events.

**Exit gate:** NPC/world simulation scales to a measured target population without violating frame-time or memory budgets.

## Phase 5 — Household and broader careers

- [ ] Add dating, marriage, shared household account, and children.
- [ ] Add spouse as independent protagonist.
- [ ] Add safe character switching and background catch-up.
- [ ] Expand career paths and intersecting storylines.
- [ ] Add properties, businesses, and city expansion.

**Exit gate:** Both household protagonists retain independent state across switching, saving, and recovery.

## Phase 6 — Integrity hardening and release preparation

- [ ] Integrate authorized SB688/SB689 boundary where appropriate.
- [ ] Add tamper, replay, interrupted-save, corruption, and rollback tests.
- [ ] Run accessibility, comfort, privacy, and security reviews.
- [ ] Profile battery, thermals, memory, and frame times on supported devices.
- [ ] Prepare store assets, privacy disclosures, device compatibility, and release pipeline.

**Exit gate:** Release claims match reproducible evidence and supported-device results.
