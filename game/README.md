# Welcome to the Trenches — Native Godot Edition

**JGA Enterprises | Chicago, Summer 2015 | Little Village / West 26th Street**

This folder is the new native 3D Android game track. The browser prototype and C# domain foundation remain preserved beside it.

## Design authority

The repository README and docs/GAME_DESIGN.md, docs/ARCHITECTURE.md, docs/NPC_COGNITION.md, docs/MEMORY_AND_STREAMING.md, docs/ROADMAP.md, and docs/VALIDATION_AND_CLAIMS.md are the primary design references. They establish a persistent neighborhood life simulator, Little Village and the 26th Street corridor, independent Reputation/Fear gauges, NPC Trust/Grudge/Loyalty/Suspicion, a lightweight AVA-Lite cognition model, and evidence-bound state changes.

**Canonical timeline:** Chicago, Summer 2015. The native runtime, game design, and project overview use the same setting.

## Current native slice

- Procedural 3D Little Village street block, storefronts, sidewalks, road markings, arch, trees, and streetlights.
- Third-person CharacterBody3D controller with physical collision and camera follow.
- Four named residents plus an interactable payphone.
- Twenty hidden Little Village keepsakes with one-time discovery rewards, persistent IDs, and a full-set bonus.
- Persistent 24-hour game clock beginning at 09:30, dynamic sun/sky/ambient/fog lighting, day counter, and HUD clock.
- Individual NPC trust, loyalty, grudge, and suspicion values with deterministic reaction rules.
- Drivable VehicleBody3D sedan with VehicleWheel3D suspension/steering nodes, collision shape, throttle, braking, fuel, and trunk-capacity data.
- Introductory payphone → Rosa → Mr. Johnson → Rosa story path with a bounded reward.
- Marcus/Renee character switching, independent money/reputation/fear/energy values.
- Touch joystick, interaction, switch, and save controls; keyboard and gamepad fallback.
- Local save envelope and SHA-256 chained event ledger with canonical payloads, snapshot commitments, tamper detection, and interrupted-save recovery.
- BCT-inspired six-strand registry (Execution, Memory, Verification, Evidence, Recovery, Governance), T0–T4 risk tiers, logical clock/causal ancestry, evidence-bearing state transitions, and quarantine on missing evidence or required authority.
- Local transition state is PROPOSED → LOCAL_VERIFIED or QUARANTINED. The gate deliberately labels ordinary handoffs STAGE_TRANSITION and the braid generator UNMAPPED rather than pretending a mathematical Artin crossing has been proven.
- Mobile GL Compatibility renderer, fog, sky, directional light and bounded shadow distance.
- Adaptive mobile quality governor using measured frame time and process-memory pressure, with HIGH / BALANCED / PERFORMANCE tiers and hysteresis. Thermal and battery telemetry are explicitly UNAVAILABLE in this pure-GDScript build; they are not simulated or claimed.

## Controls

| Action | Touch | Keyboard / controller |
|---|---|---|
| Move / drive | Lower-left virtual stick | WASD / arrows / left stick |
| Interact / enter / exit | INTERACT | E |
| Switch protagonist | SWITCH | Tab |
| Save | SAVE | SAVE button |

The game opens in landscape orientation. For driving, walk close to the sedan and interact to enter. Interact again to exit.

## Build

Open game/project.godot with Godot 4.4.1 or later in the 4.4 line.

Headless validation:

```bash
godot --headless --editor --path game --quit
godot --headless --path game --script res://tests/run_tests.gd
```

Android export is automated by .github/workflows/android-godot.yml. The workflow installs matching export templates, configures Android SDK/JDK paths, runs project checks, exports an ARM64 APK, validates the APK ZIP, computes SHA-256, and uploads the artifact.

## Not yet implemented / not yet proven

- No final authored character, vehicle, building, animation, voice, music, or cinematic art assets. The first 3D district is procedural greybox/stylized geometry.
- No full open city, streaming district graph, interiors, traffic simulation, pedestrians at scale, or autonomous daily schedules.
- No combat, weapons, police/EMS career gameplay, jail system, multiplayer, or full career branches in this native slice.
- The twenty Easter egg objects are a first collectible pass, not a complete side-quest or collectible archive system.
- NPC work, school, shop and sleep schedules are not yet driven by the new game clock.
- No production asset pipeline, professional animation, lip sync, or cinematic cutscenes.
- No production SB688/SB689 integration, independent verifier, external anchor, TES normal-form computation, mathematical braid-generator mapping, digital signature, or certified BCT deployment. The local gate is a BCT-informed game policy prototype, not proof of BCT, and LOCAL_VERIFIED is not a formal certification.
- No physical Android installation, target-device performance, thermal, battery, controller, accessibility, or long-session test has yet been recorded. The governor currently reacts to frame-time and process-memory measurements only.

A green export is not a release certification. APK installation and runtime acceptance must still be completed on the actual Android phone.