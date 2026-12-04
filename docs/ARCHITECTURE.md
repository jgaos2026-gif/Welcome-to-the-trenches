# Technical Architecture: UE5 First-Person Game

## Architectural stance

Unreal Engine 5 is the actual game engine and presentation runtime. The current branch starts with a C++ first-person character and a runtime-generated greybox. Future simulation and persistence systems should remain separated from rendering and input where practical.

## Layers

1. **Input:** keyboard/mouse, gamepad, later touch and VR adapters.
2. **Presentation:** UE5 world, camera, character rigs, animation, lighting, audio and UI.
3. **Simulation:** movement rules, body condition, schedules, vehicles, NPC behavior and world clock.
4. **Domain state:** characters, relationships, households, inventory, buildings, vehicles and factions.
5. **Persistence:** versioned saves, durable event records, migrations and atomic checkpoints.
6. **Integrity boundary:** candidate events, validation, authorization, evidence receipts and recovery hooks.

## Current code

- `ATrenchesPlayerCharacter`: first-person camera, movement, look, jump and interaction trace.
- `ATrenchesInteractable`: a traceable landmark with a display name and interaction feedback.
- `ATrenchesCityGameMode`: runtime street/building blockout and player spawn.
- `DefaultInput.ini`: keyboard/mouse and basic gamepad mappings.

## BCT / Stitch Brick relationship

The intended BCT strands map to game responsibilities:

| Concern | Game responsibility |
|---|---|
| Execution | Apply deterministic simulation commands |
| Memory | Active state, bounded caches and durable history |
| Verification | Validate schemas, invariants and preconditions |
| Evidence | Record consequential state transitions |
| Recovery | Restore valid checkpoints and replay accepted events |
| Governance | Define which subsystem may authorize state changes |

The target event lifecycle is OBSERVED → VERIFY → VALIDATE → CERTIFY → COMMIT. This is an architecture direction, not proof of production SB688/SB689 integration. No subsystem may self-certify its own output.

## World scale and streaming

The first greybox is one block. Expanding to multiple Chicago districts requires world partitioning/streaming, asset budgets, collision and navigation validation, deterministic state catch-up, and reference-safe asset eviction. Performance must be measured on named hardware.

## Validation boundaries

- Source present in Git is not proof of compilation.
- Compilation is not proof of correct gameplay.
- A greybox is not final art or geographic accuracy.
- UE5 desktop success is not Android or VR validation.
- GTA VI is an ambition benchmark, not a verified parity claim.
