# Validation, Claims, and Evidence Status

This register separates design intent, source files, engine compilation, editor playtests and shipped capability.

## Current project status

| ID | Claim | Status | Evidence / next proof |
|---|---|---|---|
| TC-001 | GitHub repository exists under jgaos2026-gif | VERIFIED | Repository and branch are accessible |
| TC-002 | New Chicago 2015 UE5 project descriptor and C++ source exist | VERIFIED IN REPO | Files committed on `ue5-chicago-2015-first-person` |
| TC-003 | First-person controller source exists | VERIFIED IN REPO | Character, camera, movement, look, jump and interaction source |
| TC-004 | Runtime Little Village greybox source exists | VERIFIED IN REPO | GameMode spawns primitive street/building geometry and landmarks |
| TC-005 | UE5 project compiles | UNVERIFIED | Requires build with a named installed UE5 version and supported C++ toolchain |
| TC-006 | First-person demo runs in UE5 Editor | UNVERIFIED | Requires editor launch and manual acceptance test |
| TC-007 | GTA VI-level visuals or feature parity exists | NOT IMPLEMENTED | Current slice is primitive greybox source |
| TC-008 | Chicago geography is accurately reconstructed | NOT IMPLEMENTED | Current blockout is approximate, not surveyed |
| TC-009 | Autonomous NPC schedules and persistent social simulation run | NOT IMPLEMENTED | Design only at this stage |
| TC-010 | Save/load and durable world ledger work | NOT IMPLEMENTED | Design only at this stage |
| TC-011 | Android or VR build works | NOT IMPLEMENTED | No Android packaging or XR integration in this branch |
| TC-012 | Production SB688/SB689 integrity integration exists | NOT IMPLEMENTED | Architecture direction only; no production integration claim |
| TC-013 | BCT braid-specific computational advantage is demonstrated | NOT CERTIFIED | Requires matched-control falsifiable research |
| TC-014 | Game matches GTA VI production scale | ASPIRATIONAL | Quality ambition, not a current capability claim |

## Evidence rules

- VERIFIED IN REPO means the named source/configuration file was inspected in the branch. It does not mean the program compiles or runs.
- COMPILED requires a successful build from a named UE5 version and compiler.
- PLAYABLE requires a recorded editor or packaged-build acceptance run.
- CONDITIONAL means numbered technical or external obligations remain.
- UNVERIFIED means there is not enough evidence to make the claim.
- NOT IMPLEMENTED means the repository does not currently contain the implementation.
- NOT CERTIFIED means an assurance or research claim has not passed its required independent review.

A passing test proves only the tested behavior under the tested conditions. It does not prove system-wide correctness, security or performance.

## Integrity requirements

The design follows five principles from the JGA SB688/Sovereign Stitch material:
1. No bypass.
2. No silent trust.
3. No silent repair.
4. No self-certification.
5. No erased evidence.

The target event lifecycle is OBSERVED → VERIFY → VALIDATE → CERTIFY → COMMIT. This is a target contract, not proof of production SB688/SB689 integration.

## BCT claim boundary

The game may use deterministic event ordering, provenance, typed trust states and recovery controls. Claims of braid-specific computational advantage remain research questions until compared against a hardened conventional control.

## UE5 performance evidence template

For every target run, record:
- UE5 exact version, compiler/toolchain, OS, CPU, GPU and RAM.
- Build configuration, graphics API, resolution and scalability settings.
- Scene, NPC count, active physics count, texture and mesh residency.
- Average, 95th and 99th percentile frame time.
- Dropped frames, CPU/GPU utilization and memory.
- Device temperature, thermal throttling, battery drain and run duration for mobile targets.
- Test script, commit SHA, logs and reproducible steps.

Do not publish frame-rate, device compatibility or visual-parity claims without these records.
