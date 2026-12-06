# Welcome to the Trenches: Chicago Summer 2015

**A JGA Enterprises game project**  
An Android-first, neighborhood-scale open-world life-sim prototype set in a stylized Chicago in Summer 2015. Low-cost mobile VR is a later research target, not a current playable build.

> **Project status:** The repository preserves the original browser prototype and C# domain foundation, and now contains a separate native Godot 4.4.1 3D Android implementation under [game/](game/README.md). The native Android export pipeline is being validated; no physical-device acceptance is claimed yet. See [Native Godot Edition](game/README.md) for the current playable slice, build pipeline, and limitations.

## Vision

Build a persistent neighborhood-scale world where ordinary routines, work, relationships, money, physical condition, vehicles, and difficult choices produce lasting consequences. The first playable district is Little Village, with the 26th Street corridor as its social and geographic anchor.

The design target is an affordable phone-based stereoscopic viewer and Bluetooth controller. The headset is treated as **3DoF head-look**, not positional 6DoF tracking. The player remains seated; body heading is controlled by the controller while head-look remains independent.

The ambition is a deep, reactive open-world experience. Competing with a large console title is a creative ambition, not a current performance or feature claim. The project will earn scope through measured vertical slices rather than promises.

## Design pillars

1. **A living neighborhood:** NPCs have identities, schedules, relationships, memories, work, and evolving goals.
2. **Consequences persist:** Character condition, money, inventory, vehicles, reputation, fear, evidence, and relationships survive sessions.
3. **Choice without a menu maze:** Contextual D-pad interactions are readable inside the headset and never require phone-screen interaction during play.
4. **Simulation before spectacle:** Background lives advance through compact deterministic state updates; expensive animation and dialogue are reserved for relevant nearby actors.
5. **Evidence before trust:** State changes have provenance and validation boundaries. A candidate event is not a committed consequence.
6. **Mobile-first discipline:** Memory, thermal load, frame time, battery use, and comfort are measured on actual target hardware.

## Core systems

- Character creation, body condition, nutrition, exercise, fatigue, and sleep.
- Career paths: CPD, CFD, neighborhood business, trades, and street-life storylines.
- Cash-on-hand, bank, household finances, bounded inventory, vehicle trunks, and home storage.
- Vehicle ownership, fuel, condition, maintenance, and impound/recovery.
- Witness descriptions, incident evidence, investigation state, and regional heat.
- AVA-Lite NPC cognition: ABC immediate response and XYZ autonomous life.
- Reputation and Fear as independent player gauges; NPC Trust, Grudge, Loyalty, and Suspicion as individual relationship values.
- HOT/WARM/COLD/Vault memory tiers and priority-based world streaming.
- Two-protagonist household framework, with independent character state and schedules.

## Native Android game track

A separate Godot 4.4.1 project now lives in `game/`. It is an Android-first 3D vertical slice, not a Unity/XR build and not a claim of console-scale completion. It currently contains a procedural Little Village block, third-person collision, a drivable sedan, four NPCs plus the payphone, the opening neighborhood mission, touch/controller input, local save integrity checks, and an adaptive frame-time/process-memory quality governor. Thermal and battery telemetry remain unavailable until a tested Android platform bridge exists.

The browser prototype and C# domain code remain preserved. The native track now uses the canonical Summer 2015 setting across the design documents and runtime. See [20 expansion ideas and 20 Easter eggs](docs/TRENCH_CITY_EXPANSION_IDEAS.md) for the next gameplay backlog and current collectible set. The [BCT Sovereign Engine specification](docs/BCT_SOVEREIGN_ENGINE_SPEC.md) defines the proposed simulation, integrity, mobile VR, and combat-resolution architecture, with implemented and unverified capabilities clearly separated.

## Technical direction

The original domain foundation is engine-independent C# intended for a future adapter layer. The current native mobile implementation is a separate Godot 4.4.1 GDScript project. It does not yet provide a Unity integration layer or an XR/VR build.

BCT is used as a verification-first architecture direction: execution, memory, verification, evidence, recovery, and governance are treated as related state concerns. The project does not claim that braid mathematics automatically proves software correctness or gives classical software quantum protection.

### Memory model

| Tier | Purpose | Expected backing |
|---|---|---|
| HOT | Current player, nearby actors, active interaction | RAM |
| WARM | Nearby blocks, likely encounters, recently used state | RAM cache / fast local storage |
| COLD | Long-term world history, schedules, durable records | Persistent storage |
| VAULT | Sealed checkpoints and protected evidence anchors | Durable, separately protected storage |

The durable store is the source of truth. RAM is a bounded cache. Eviction must never discard the only copy of committed state. Cache percentages are profiling parameters, not fixed guarantees about physical RAM.

### Consequence and integrity boundary

The intended state lifecycle is:

`OBSERVED \u2192 VERIFY \u2192 VALIDATE \u2192 CERTIFY \u2192 COMMIT`

The game may simulate and stage candidate events, but only the authoritative consequence layer may commit world-changing outcomes. SB688-style integrity interfaces must not self-certify. The first prototype will use explicit interfaces and local test implementations; production signing, external anchoring, and independent certification are not claimed.

## Repository map

```text
.
├── README.md
├── .gitignore
├── docs/
│   ├── GAME_DESIGN.md
│   ├── ARCHITECTURE.md
│   ├── NPC_COGNITION.md
│   ├── MEMORY_AND_STREAMING.md
│   ├── VR_AND_INPUT.md
│   ├── VALIDATION_AND_CLAIMS.md
│   └── ROADMAP.md
├── src/
│   └── Trenches.Core/
│       ├── Domain/
│       ├── NPC/
│       ├── World/
│       └── Integrity/
└── tests/
    └── Trenches.Core.Tests/
```

## Build and test

The domain library targets **.NET Standard 2.1** as a Unity-compatible baseline. A .NET SDK is required for command-line tests.

```powershell
dotnet test .\WelcomeToTheTrenches.sln
```

Unity project packaging and XR dependencies will be added after the Unity editor version and target phone are confirmed. This avoids silently pinning incompatible packages or pretending an unconfigured repository is already a runnable headset build.

## First vertical slice

The first slice is deliberately small:

1. Little Village Arch starting point and one walkable street segment.
2. Seated controller movement, independent 3DoF head-look, recenter, and comfort settings.
3. One player character with persistent body, finance, inventory, and location state.
4. Three authored NPCs using the same AVA-Lite cognitive contracts.
5. Contextual D-pad conversation choices with separate Reputation and Fear changes.
6. One taqueria, one gym, one vehicle, and one career introduction.
7. Save/reload, event replay, memory-pressure behavior, and sustained device profiling.

## Engineering rules

- Do not overwrite existing work without inspecting it first.
- Do not claim a feature is implemented because it appears in a design document.
- Keep candidate, verified, certified, quarantined, and rejected states distinct.
- Preserve an append-only record of committed consequences; do not log every joystick sample.
- Make simulation deterministic where practical: fixed logical ticks, explicit inputs, stable ordering, and versioned state.
- Keep Unity/XR, storage, audio, and platform APIs behind adapters.
- Measure on the actual Android target before claiming frame rate, memory use, battery life, or thermal stability.
- No autonomous real-world calls, payments, messages, or external actions are part of this game architecture.

## Current status

The repository preserves the original browser-playable 2D prototype and C# simulation foundation, and now includes a separate native Godot 4.4.1 3D Android vertical slice under game/. The native slice has a procedural Little Village block, player collision, a drivable sedan, authored NPC interactions, a mission path, touch/controller input, save integrity checks, and a measured frame-time/process-memory quality governor. Full open-city simulation, autonomous NPC schedules, interiors, combat, careers, production assets, thermal/battery telemetry, and device acceptance remain incomplete. See [Native Godot Edition](game/README.md), [Playable Prototype](docs/PLAYABLE_PROTOTYPE.md), [Validation and Claims](docs/VALIDATION_AND_CLAIMS.md), and [Roadmap](docs/ROADMAP.md).

## Ownership and credits

Project: **Welcome to the Trenches: Chicago Summer 2015**  
Developer: **JGA Enterprises (Jay's Graphic Arts)**  
Repository owner: **jgaos2026-gif**
