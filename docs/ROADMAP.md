# Development Roadmap

All items are planned until their exit evidence is recorded. The active game is the UE5 first-person version set in Chicago, Summer 2015.

## Phase 0 — UE5 project foundation

- [x] Create separate branch for the Chicago 2015 UE5 version.
- [x] Add UE5 project descriptor, C++ game/editor targets and module.
- [x] Add first-person character, camera, movement and interaction source.
- [x] Add runtime-generated Little Village greybox source.
- [x] Correct repository identity and archive the old 2D browser prototype.
- [ ] Compile in a named Unreal Engine 5 installation.
- [ ] Complete the first editor-play acceptance test.

**Exit gate:** Clean UE5 compile and recorded first-person movement/interaction test.

## Phase 1 — First playable street

- [ ] Replace primitive cubes with a properly proportioned 26th Street blockout.
- [ ] Add sidewalk, curb, street markings, lighting and readable signage.
- [ ] Add player collision tuning, sprint, crouch and interaction prompt UI.
- [ ] Add first authored storefront exterior and one enterable interior.
- [ ] Add basic audio ambience and a working pause/settings menu.

**Exit gate:** A player can explore the block, enter a building and complete a small interaction loop.

## Phase 2 — Character and world foundation

- [ ] Establish Marcus and Renee as separate persistent protagonists.
- [ ] Add world clock, day/night and weather baseline.
- [ ] Add inventory, cash, body condition and save/load.
- [ ] Add NPC identity, schedules, relationship state and simple reactions.
- [ ] Add deterministic event records for consequential actions.

**Exit gate:** Save/reload preserves character and world state with automated tests.

## Phase 3 — Living neighborhood

- [ ] Add pedestrian navigation, daily routines and local traffic.
- [ ] Add businesses, jobs, purchases and vehicle ownership.
- [ ] Add witness memory, reputation, fear and character-specific heat.
- [ ] Add branching story events and neighborhood gossip.
- [ ] Expand the playable area beyond the first block.

**Exit gate:** A repeatable neighborhood session demonstrates persistent consequences.

## Phase 4 — District-scale world

- [ ] Build Little Village streets and landmarks from verified geographic references.
- [ ] Add streaming and bounded simulation for distant actors.
- [ ] Add enterable interiors, transit and vehicle gameplay.
- [ ] Add Cook County Jail as a playable custody/life system.
- [ ] Profile memory, CPU, GPU and frame time.

**Exit gate:** District traversal and simulation meet measured performance budgets.

## Phase 5 — BCT integrity and recovery

- [ ] Define versioned event and save schemas.
- [ ] Implement OBSERVED → VERIFY → VALIDATE → CERTIFY → COMMIT boundaries.
- [ ] Add interrupted-save, corruption, replay and rollback tests.
- [ ] Integrate SB688/SB689 only behind explicit, testable interfaces.
- [ ] Keep cache state separate from durable committed records.

**Exit gate:** Repeatable tests demonstrate recovery and reject invalid state transitions.

## Phase 6 — Platform and release

- [ ] Evaluate Android native and streamed UE5 delivery separately.
- [ ] Evaluate first-person VR comfort and supported hardware.
- [ ] Add accessibility, remappable controls and subtitles.
- [ ] Profile battery, thermals, memory and frame time on named devices.
- [ ] Complete privacy, security, compatibility and release reviews.

**Exit gate:** Every public feature claim is backed by reproducible tests on named supported hardware.
