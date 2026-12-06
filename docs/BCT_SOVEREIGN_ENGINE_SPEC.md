# BCT Sovereign Engine — Trench City Technical Design

**Status:** Target architecture / engineering specification  
**Project:** Welcome to the Trenches (Chicago, Summer 2015)  
**Current runtime:** Godot 4.4.1, GDScript, Android export pipeline  
**Primary target:** Budget Android phones  
**Secondary research target:** Mobile VR presentation prototype  
**Evidence rule:** A design statement is not an implemented capability. Every capability must carry a status and reproducible evidence before it is promoted.

## 1. Product definition

BCT Sovereign Engine is the proposed simulation and integrity architecture for a dense, consequence-driven neighborhood game. Its defining priorities are:

- Density over map sprawl.
- Persistent consequences and legible world state.
- Verification before consequential state commits.
- A shared simulation model with replaceable presentation layers.
- Graceful operation under tight memory, thermal, battery, and storage limits.

This is an engine architecture for Trench City, not a claim that a new general-purpose engine or certified BCT system already exists. The first implementation remains a Godot game project.

## 2. One simulation, multiple presentations

### 2.1 Simulation core

The simulation core owns authoritative gameplay state and must not depend on rendering or device input. Its proposed responsibilities are:

- Fixed-step world clock and day progression.
- Player state, inventory, economy, and progression.
- NPC schedules, knowledge, relationships, and witness records.
- Vehicle and traffic state.
- Police attention / wanted state.
- Mission and consequence state.
- Deterministic event processing and save snapshots.

Input devices submit normalized commands. Presentation layers render snapshots and send commands; they do not directly mutate authoritative state.

### 2.2 Presentation adapters

**Android 2D (first production target):** top-down or isometric presentation, touch controls, Compatibility renderer, adaptive resolution and effect budgets.

**Android 3D (later target):** low-poly first-person or third-person view driven by the same simulation state. This is not a second simulation.

**Mobile VR (research target):** stereoscopic presentation adapter with head tracking and controller input. Cardboard/WebXR support must be proven against the actual target browser/device matrix before commitment. Native OpenXR is a separate later adapter, not an assumed feature of the Android 2D build.

The first release must not carry VR dependencies or costs that threaten Android stability.

## 3. Deterministic simulation contract

A fixed seed is insufficient for determinism. The implementation contract is:

1. Run authoritative simulation at a fixed tick rate, independent of rendered frame rate.
2. Use explicit seeded random streams, separated by subsystem.
3. Normalize inputs into timestamped, sequenced commands.
4. Apply commands in a stable ordering.
5. Avoid wall-clock reads, unordered iteration, and frame-delta-dependent authoritative decisions inside the simulation.
6. Record simulation version, seed, command stream, and relevant configuration with replay fixtures.
7. Compare canonical state hashes after replay.

**Acceptance tests:**
- Same initial snapshot + same command stream + same simulation version produces the same canonical state hash.
- Replays at different render frame rates produce the same authoritative result.
- Save/load followed by replay matches uninterrupted execution.
- Invalid, duplicate, stale, or out-of-order commands are rejected or quarantined without partial state mutation.

Floating-point physics and platform-specific behavior must be isolated from the deterministic core or explicitly excluded from deterministic guarantees until cross-device tests prove otherwise.

## 4. Memory tiers: Hot, Warm, Cold, Vault

These are logical lifecycle tiers, not a promise of fixed memory capacity.

| Tier | Purpose | Proposed contents | Required controls |
|---|---|---|---|
| Hot | Current simulation neighborhood | Nearby actors, active interactions, immediate physics | Hard item and byte budgets; eviction rules |
| Warm | Adjacent / likely next regions | Compact state and prefetch hints | Predictive prefetch must be cancellable and lower priority |
| Cold | Persistent history and inactive world state | Versioned save records and event history | Atomic writes, schema versioning, integrity checks |
| Vault | Recovery checkpoints | Last known-good snapshots and manifests | Separate generations, verified restore, no silent overwrite |

The initial 2 MB / 500-item Hot target is a hypothesis, not a measured budget. It must be measured on named Android devices with representative scenes. The Warm tier must never evict Hot data or starve gameplay. The ABC × XYZ predictive model is a research label until an algorithm, input features, resource ceiling, and benchmark are documented.

## 5. Integrity envelope and state transaction

Every consequential gameplay action should pass through a transaction boundary.

Proposed envelope fields:

- schema version
- session identifier
- monotonically increasing sequence
- simulation tick
- action type
- actor / target identifiers
- bounded payload
- prior event digest
- validation result and reason codes

Transaction flow:

1. **Observe:** receive and normalize a player or simulation command.
2. **Validate:** check schema, bounds, permissions, sequence, replay status, and preconditions.
3. **Stage:** calculate the proposed state transition without mutating committed state.
4. **Verify:** run deterministic invariants and policy checks.
5. **Commit:** atomically append the event and publish the new state.
6. **Quarantine:** on rejection or integrity failure, preserve the evidence and leave committed state unchanged.

The game must never silently repair, silently trust, or partially commit a rejected action. A failed commit must be observable in a local diagnostic record.

## 6. Triad: honest trust boundaries

A local game engine, local AI director, and local save file are not independent authorities. A 2-of-3 vote among them is useful only as an internal consistency check; it is not secure anti-cheat against a player controlling the device.

For offline play, the engine can provide tamper-evident local records and restore a known-good local checkpoint, with the explicit limitation that a determined device owner can alter the client and its local secrets.

For competitive, account-bound, or cross-device trust, a server-side authority is required. The server must validate signed session events and enforce replay / sequence rules. Administrative recertification must be a real authenticated service workflow, not an imaginary local Triad action.

## 7. Persistence, ledger, and recovery

The proposed Cold ledger may use SQLite with append-oriented event records. Encryption at rest and event authentication are separate requirements:

- AES-256-GCM provides authenticated encryption when keys, nonces, and lifecycle are handled correctly.
- A hash chain can make accidental or unsophisticated modification detectable, but a client-held key does not make the client tamper-proof.
- A signature is meaningful only when the signing key is protected outside the threat boundary being evaluated.
- SQLite is not inherently immutable or append-only. Enforce append-oriented application APIs, transaction boundaries, schema migrations, and integrity checks.

Vault checkpoints must include a manifest with schema version, simulation version, event sequence, snapshot digest, and creation reason. Recovery must verify the checkpoint before restoring it, preserve the failed data for diagnosis where possible, and record the rollback decision. No silent data deletion.

## 8. AVA AI Director

AVA is a bounded director, not the authority over game state.

Permitted initial role:
- Analyze player behavior from explicitly collected gameplay signals.
- Recommend mission seeds, ambient events, NPC schedule variations, and difficulty adjustments.
- Generate proposals within designer-defined content and performance budgets.
- Explain which signals influenced a proposal.
- Submit proposals to the simulation's validation boundary.

Not permitted without a separately reviewed feature:
- Directly write money, inventory, mission completion, police state, or save data.
- Execute external actions or communicate with third parties.
- Learn or alter its own authority boundaries.
- Bypass validation because a recommendation is AI-generated.

The deterministic simulation decides whether an AVA proposal is valid and commits it through the same transaction path as other world events. The first director can be rule-based; online model inference is not a dependency for core gameplay.

## 9. Anti-cheat and threat model

Threat classes include malformed inputs, replayed commands, save corruption, accidental data loss, version mismatch, and modified clients.

Offline protections can detect some inconsistencies and recover from corruption. They cannot guarantee prevention of save editing or APK modification when the player controls the device.

A server-authoritative mode, if later introduced, must define:
- authenticated accounts and sessions
- server-held signing keys
- event sequence and replay protection
- authoritative economy and progression
- client/server version compatibility
- privacy and retention policy
- appeal and recovery process for false positives

No claim of “unhackable,” absolute anti-cheat, or guaranteed detection is permitted.

## 10. BCT mathematics boundary

Artin braid groups and related algebra may be investigated as a formal representation of event ordering and equivalence. They are not currently an established gameplay compression or security primitive in this project.

Before a BCT/TES implementation can be used for certification, compression, or recovery, the engineering program must publish:

1. The exact algebraic object and generators.
2. The mapping from gameplay events to braid words.
3. The equivalence relation and canonicalization procedure.
4. Proof obligations for invariance under the claimed transformations.
5. Complexity and memory bounds.
6. Collision / ambiguity analysis for any compact signature.
7. Independent reference implementation and adversarial test vectors.
8. A clear statement of what the signature proves and what it does not prove.

The phrase “V6 Monoid fix” is not an implementation requirement until its mathematical definition, defect, and corrected property are specified. Until then, BCT is an experimental verification layer and must not be represented as cryptographic security.

## 11. Mobile performance contract

Performance targets are hypotheses until measured on physical devices.

Initial target profile:
- 60 FPS goal on supported mid-range devices; graceful 30 FPS fallback on lower-end devices.
- Adaptive render scale and optional effects.
- Bounded active NPC and vehicle counts.
- Budgeted simulation work per tick.
- Background prefetch yields to gameplay and is cancellable.
- Thermal and battery governor reduces nonessential work before frame stability collapses.
- No unbounded queues, unbounded event logs in RAM, or full-world scene loading.

Record device model, Android version, renderer, resolution, scene population, median / p95 frame time, memory peak, thermal state, and battery drain for each benchmark. “Snapdragon 7-class” is not a sufficient device specification by itself.

## 12. Development phases and exit gates

### Phase 0 — Grey-box foundation
**Status:** Existing prototype foundation; scope must be verified against current repo.
- One neighborhood slice.
- Player movement and interaction.
- Save/load.
- 2015 world framing.

### Phase 1 — Deterministic 2D vertical slice
- Extract simulation state from presentation scripts.
- Fixed-step clock and command queue.
- Basic economy and inventory.
- One witness-based wanted-state loop.
- Replay and save/load determinism tests.

**Exit gate:** replay tests pass; no partial commit on rejected actions; Android scene performance recorded.

### Phase 2 — Android native 2D
- Signed/debug and release export configuration.
- Install/upgrade test on physical Android devices.
- Touch usability, lifecycle pause/resume, save durability.
- Performance and thermal profiles.

**Exit gate:** APK package verified, install and upgrade verified, no data loss in lifecycle tests.

### Phase 3 — Consequence systems
- Second playable character (Marcus / Renee) only after narrative and state model are ready.
- NPC knowledge and witness memory.
- Jobs, businesses, and branching missions.
- Heat response and recovery rules.

**Exit gate:** deterministic tests for each consequential state transition.

### Phase 4 — Neighborhood expansion
- Expand from Little Village to Pilsen and Englewood only when the first neighborhood meets density, performance, and content quality gates.

### Phase 5 — Mobile VR research
- Separate presentation prototype using shared simulation snapshots.
- Device/browser compatibility matrix.
- Comfort, frame pacing, input, and thermal tests.

**Exit gate:** no impact on the 2D release; sustained target frame rate on named hardware.

### Phase 6 — Native headset VR
- OpenXR adapter, controller mapping, comfort options, and platform certification work.
- Only proceed after a funded hardware test matrix exists.

## 13. Current implementation versus target

| Capability | Current evidence status |
|---|---|
| Godot 4.4.1 Android project pipeline | Present in repository workflow; latest run must be checked per commit |
| Chicago / Summer 2015 framing | Implemented in project content and documentation |
| In-game clock and day/night presentation | Implemented prototype; runtime acceptance still required |
| 20 Easter egg collectibles | Implemented prototype; device playtest required |
| Local BCT-style reward gate | Prototype only; not independent security |
| Headless deterministic simulation core | Not yet established |
| Fixed-tick cross-device determinism | Not proven |
| NPC persistent memory / witness system | Planned |
| SQLite encrypted append-only ledger | Not implemented / not verified |
| Vault and Phoenix recovery | Not implemented / not verified |
| Server-side anti-cheat authority | Not implemented |
| AVA learning director | Not implemented; bounded design only |
| Artin braid / TES certification | Research specification required; not proven |
| Mobile VR / OpenXR | Not implemented |
| 60 FPS on Snapdragon 7-class hardware | Not measured |

## 14. Release and claims policy

A feature may be called:
- **DESIGNED** when its interface and behavior are specified.
- **IMPLEMENTED** when code exists in the target branch.
- **TESTED** when reproducible tests pass for the stated scope.
- **DEVICE-VERIFIED** when the exact build is installed and exercised on named hardware.
- **PROVEN** only for a precisely stated property with an adequate proof and independent review where appropriate.

Do not combine these statuses. A successful CI build does not prove physical-device performance, VR support, anti-cheat security, or mathematical correctness.

## 15. Immediate engineering priorities

1. Finish and verify the current Android 0.2.0 build.
2. Install and playtest on the target Android phone.
3. Extract a presentation-independent simulation state model.
4. Add fixed-step command processing and deterministic replay fixtures.
5. Implement transaction staging / commit / quarantine around one real economy action.
6. Add NPC witness memory only after persistence and replay tests exist.
7. Measure memory and frame budgets on actual devices.
8. Keep VR, server authority, cryptographic ledger, and BCT/TES research behind separate acceptance gates.


## 16. Five-dollar VR: phone-as-display, not a remote-rendering miracle

A low-cost Cardboard-style viewer is a passive optical holder. The phone supplies the display, sensors, rendering, and most compute. The lenses separate the left/right images; they do not create 3D detail or reduce rendering cost.

The viable first experiment is local split-screen stereoscopic rendering of a compact, low-poly scene:

- Render a left-eye and right-eye camera with a calibrated interpupillary offset.
- Use the phone gyroscope for 3DoF orientation tracking (yaw, pitch, roll).
- Recenter orientation and provide a comfort / vignette option.
- Support gaze selection first; add Bluetooth gamepad input after mapping and reconnect tests.
- Reuse the same simulation state and map data as the 2D game, but use a dedicated 3D presentation adapter.
- Keep view distance, draw calls, shadows, particles, and NPC counts within a measured mobile budget.

The phone is not merely a passive screen. It must render both eye views and run the input / presentation loop. A remote server may optionally provide non-authoritative content or simulation proposals, but network latency and availability must not be required for basic movement or comfort-critical head tracking.

Important limitation: 3DoF tracks head rotation, not physical position. The player cannot lean or walk through the virtual world with true positional tracking. A $5 viewer does not guarantee a universal fit, lens alignment, safe comfort, or compatible phone sensors. Test named viewer/phone combinations before claiming support.

VR acceptance gates:
1. Confirm gyroscope availability and stable sensor sampling on each target phone.
2. Measure sustained frame time for both eye views on named hardware.
3. Verify correct eye order, lens alignment, distortion profile, and recenter behavior.
4. Test pause/resume, incoming calls, thermal throttling, and controller disconnects.
5. Provide a seated mode, comfort settings, and a clear stop instruction if the user feels discomfort.
6. Publish a compatibility list. Do not claim generic Cardboard/WebXR support from a single device test.

This is a later prototype track. It must not delay or destabilize the Android 2D build.

## 17. Combat feedback: BELOW_MINIMUM_EFFECT

The proposed BELOW_MINIMUM_EFFECT mechanic is a combat-resolution and feedback rule, not an implementation currently present in the playable slice.

A combat event must distinguish at least these outcomes:

- MISS: no valid contact was registered.
- CONTACT_BELOW_MINIMUM_EFFECT: contact was registered, but the calculated effect did not meet the configured threshold. Example feedback: “The round struck the armor, but did not penetrate.”
- EFFECT_APPLIED: contact and effect resolution passed the configured threshold.
- BLOCKED_OR_INVALID: the event failed validation or was rejected before gameplay resolution; it must not be described as a hit.

The resolver should record the relevant event inputs (attack identifier, target identifier, simulation tick, hit location / armor zone if modeled, effect score, threshold version, and outcome) in a bounded event record. Player-facing text must be generated from the resolved outcome, not from the initial hit animation.

Thresholds are game-balance parameters, not real-world ballistic claims. They must be authored for fictional gameplay, versioned, and covered by tests for boundary values:

- effect below threshold => CONTACT_BELOW_MINIMUM_EFFECT
- effect equal to threshold => documented inclusive/exclusive rule, tested
- effect above threshold => EFFECT_APPLIED
- no contact => MISS
- malformed or stale event => rejected with no partial state change

Do not introduce this system as active combat until a combat feature is actually implemented and its acceptance tests pass. The current playable slice does not yet establish weapon, armor, or combat-resolution support.

## 18. Revised implementation status for the newly proposed systems

| Capability | Status |
|---|---|
| Passive low-cost VR viewer concept | DESIGNED |
| Phone-rendered stereoscopic two-eye presentation | NOT IMPLEMENTED |
| Gyroscope 3DoF tracking and recenter | NOT IMPLEMENTED |
| Bluetooth gamepad VR input | NOT IMPLEMENTED |
| Shared simulation data feeding 2D and VR adapters | TARGET ARCHITECTURE; simulation extraction not complete |
| BELOW_MINIMUM_EFFECT combat outcome model | DESIGNED |
| Weapon / armor effect resolver | NOT IMPLEMENTED |
| Combat feedback driven by resolved outcome | NOT IMPLEMENTED |
| $5 headset compatibility and sustained performance | NOT DEVICE-VERIFIED |

## 19. Investor / reviewer wording that is supportable today

Supportable: “Trench City is a Godot-based Android game prototype set in Chicago in 2015. Its current foundation includes a neighborhood-scale playable slice, an in-game clock, day/night presentation, and collectible Easter eggs. JGA is designing a verification-first simulation architecture intended to support persistent consequences and future presentation modes, including an experimental low-cost mobile VR adapter.”

Not supportable yet: “The game is already powered by a completed BCT Sovereign Engine,” “the security backend is operational,” “the client is unhackable,” “the ledger is cryptographically immutable,” “the AI director learns and controls the world,” “the $5 headset runs a verified VR build,” or “60 FPS is guaranteed on Snapdragon 7 devices.”

The design is ambitious. The commercial advantage will come from proving a small, dense, reliable slice first, then expanding the claims only as the evidence grows.
