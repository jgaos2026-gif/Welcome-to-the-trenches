# Development Roadmap

This roadmap describes the active native Godot 4.4.1 Android track. Checked boxes mean implemented in source; they do not imply physical-device acceptance. Planned work is not completed work.

## Current playable foundation

- [x] Native Godot 4.4.1 project and Android ARM64 export preset.
- [x] Procedural 3D Little Village / West 26th Street block.
- [x] Third-person player controller and touch joystick / look / interaction controls.
- [x] VehicleBody3D prototype with wheel nodes, steering, throttle, braking, fuel, and condition state.
- [x] Five interaction actors: Rosa, Mr. Johnson, Tony, Nia, and the payphone.
- [x] Opening mission: payphone -> Rosa -> Mr. Johnson -> Rosa.
- [x] Separate Marcus / Renee cash, reputation, fear, energy, inventory, and positions.
- [x] NPC relationship dimensions: trust, loyalty, grudge, and suspicion.
- [x] Local save envelope, hash-chained event ledger, and snapshot integrity checks.
- [x] Local BCT-inspired transition gate with evidence checks and quarantine behavior.
- [x] Mobile quality governor with frame-time / process-memory tiers.
- [x] Twenty discoverable Easter eggs with stable IDs, one-time rewards, save persistence, and a collection completion bonus.
- [x] Automated Godot project and gameplay checks (latest recorded baseline: 38 checks, 0 failures).

## Gate 1 — Android build and first-phone acceptance

- [ ] Godot editor import and script parse pass in CI.
- [ ] Deterministic gameplay test suite passes in CI.
- [ ] Android ARM64 APK exports successfully.
- [ ] APK archive, package ID, and signature are verified.
- [ ] APK artifact is uploaded and downloadable.
- [ ] Install and launch on the target Android phone.
- [ ] Verify touch movement, camera look, dialogue, character switching, vehicle entry/exit, and save/reload on device.
- [ ] Record device frame time, memory, thermal behavior, and battery drain.

**Exit gate:** A verified APK launches on the target phone and completes the opening mission using touch controls without a blocker.

## Gate 2 — Complete the Little Village vertical slice

- [ ] Replace placeholder capsule residents with authored character models, rigs, and animations.
- [ ] Add full collision-tested building fronts, accessible interiors, and usable shop / gym / mechanic interactions.
- [ ] Implement a repeatable job loop with clear requirements, time cost, payout, and failure conditions.
- [ ] Implement real purchase / sale transactions and inventory capacity rules.
- [ ] Implement vehicle trunk storage, fuel purchase, repair, and persistence.
- [x] Add a persistent 24-hour game clock and dynamic day/night lighting cycle.
- [ ] Add NPC routines with deterministic catch-up.
- [ ] Add the full Summer 2015 neighborhood event calendar and period-appropriate ambient media.
- [ ] Add mission branching and consequences beyond the opening errand.
- [ ] Add sound effects, ambient neighborhood audio, and original music.
- [ ] Add accessibility settings, pause menu, settings, and tutorial onboarding.
- [ ] Test save migration, interrupted writes, corrupted files, rollback, and duplicate rewards.

**Exit gate:** A new player can complete the slice, earn and spend money, use services, make consequential choices, save, quit, relaunch, and observe consistent world state.

## Gate 3 — Neighborhood simulation

- [ ] Add traffic lanes, vehicle spawning, traffic rules, and collision avoidance.
- [ ] Add pedestrian schedules and non-player vehicle behavior.
- [ ] Add witness observations, evidence confidence, and regional heat as explicit gameplay abstractions.
- [ ] Add gossip propagation and relationship changes between NPCs.
- [ ] Add district streaming states: LOAD / HOLD / UNLOAD / DISTRIBUTE.
- [ ] Add memory-pressure asset eviction that protects active mission and actor references.
- [ ] Add deterministic world-event staging; prediction must not commit events.

**Exit gate:** A measured resident / traffic population runs within explicit frame-time and memory budgets on the target phone.

## Gate 4 — City and career expansion

- [ ] Expand from the first block into connected Little Village districts.
- [ ] Add authored landmarks, interiors, storefronts, parks, transit, and district boundaries.
- [ ] Add construction / skilled trades, neighborhood business, CPD, CFD, and street-story career tracks.
- [ ] Add branching missions with cross-career consequences.
- [ ] Add properties, businesses, banking, debt, and explicit household accounts.
- [ ] Add dating, family, marriage, and independent spouse simulation.
- [ ] Add safe Marcus / Renee protagonist switching and bounded offline progression.
- [ ] Add clothing, appearance customization, vehicle selection, and progression.

**Exit gate:** Each career has a playable progression arc and the world retains consequences across districts and protagonist switching.

## Gate 5 — Production quality and release

- [ ] Replace procedural placeholder assets with cohesive original production art.
- [ ] Add polished animation, facial expression, cinematic camera work, voice, and sound design.
- [ ] Profile and optimize draw calls, shaders, texture memory, CPU, GPU, and loading.
- [ ] Measure thermal throttling and battery impact on supported Android devices.
- [ ] Complete accessibility, privacy, security, and content reviews.
- [ ] Verify release signing, versioning, crash reporting policy, and store assets.
- [ ] Run regression, soak, and real-device acceptance tests.

**Exit gate:** Release claims match reproducible CI evidence and named-device acceptance results.

## Engineering boundaries

- Godot is the active Android implementation engine. Unreal Engine 5-level visual quality is an art / rendering target, not a claim that this project is running Unreal Engine.
- The current BCT gate is a local BCT-inspired prototype. It is not a certified SB688/SB689 deployment, external trust anchor, or security guarantee.
- The local SHA-256 ledger is tamper-evident within the prototype. It is not a signed external audit service.
- The current mobile governor uses measured frame time and process memory. Thermal and battery sensing remain unimplemented until verified on device.
- An exported APK is not proof of successful installation, stable gameplay, or acceptable performance. Those require the actual phone.
