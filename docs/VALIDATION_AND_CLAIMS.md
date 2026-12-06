# Validation, Claims, and Evidence Status

This register prevents design intent, source-document claims, local tests, and shipped capability from being confused.

## Project status

| ID | Claim | Status | Evidence / next proof |
|---|---|---|---|
| TC-001 | GitHub repository exists under jgaos2026-gif | VERIFIED | Repository metadata and initial commits |
| TC-002 | Project README and architecture scaffold are present | VERIFIED | Files committed to main; contents require ongoing review |
| TC-003 | The project has a playable native Android game | PROTOTYPE | Godot 4.4.1 3D vertical slice and CI APK export exist; phone installation and runtime acceptance remain open |
| TC-004 | Seated 3DoF VR works on Android | UNVERIFIED | Requires selected phone, XR provider, and device test |
| TC-005 | AVA-Lite NPC cognition runs deterministically | PROTOTYPE TARGET | Pure domain implementation and repeatable tests required |
| TC-006 | HOT/WARM/COLD/Vault memory survives restart | NOT IMPLEMENTED | Durable store, checkpoint, migration, and recovery tests required |
| TC-007 | SB688 production integrity integration exists | NOT IMPLEMENTED | Interfaces are not a production SB688 implementation |
| TC-008 | BCT braid-specific mathematical advantage is demonstrated | NOT CERTIFIED | Requires the falsifiable matched-control research program |
| TC-009 | 60–72+ FPS is achieved on target phone | UNVERIFIED | Sustained device profiling required |
| TC-010 | Game competes feature-for-feature with GTA VI | ASPIRATIONAL | Not a measurable current capability claim |
| TC-011 | Native game timeline is Chicago Summer 2015 | PROTOTYPE | Runtime boot event, intro text, project metadata and design docs aligned; current CI test must pass |
| TC-012 | Twenty Easter eggs can be found once and restored from save state | PROTOTYPE | Manager, stable IDs, one-time reward and save integration added; current deterministic tests pending |
| TC-013 | A persistent 24-hour clock drives day/night lighting | PROTOTYPE | Clock, day counter and dynamic sun/sky/ambient/fog added; current deterministic tests pending |
| TC-014 | Current upgraded source exports a verified Android APK | UNVERIFIED | Await current commit's Godot import, test, export, signature and artifact result |

## Evidence rules

- VERIFIED means the named artifact or behavior was directly inspected or tested.
- PROTOTYPE means a limited implementation exists but is not production-proven.
- CONDITIONAL means numbered external or technical obligations remain.
- UNVERIFIED means there is not enough evidence to make the claim.
- NOT IMPLEMENTED means the repository does not currently contain the implementation.
- NOT CERTIFIED means an assurance or research claim has not passed its required independent review.

A passing unit test proves only the tested behavior under the tested conditions. It does not prove system-wide security, correctness, or performance.

## Integrity requirements

The design follows five principles from the JGA SB688/Sovereign Stitch material:
1. No bypass.
2. No silent trust.
3. No silent repair.
4. No self-certification.
5. No erased evidence.

The mandatory assurance sequence is VERIFY → VALIDATE → CERTIFY. A local prototype may exercise this sequence, but must not be labelled a certified SB688 deployment without the actual authorized verification path and evidence.

## BCT claim boundary

The BCT engineering program explicitly distinguishes exact execution history from a proposed topological equivalence signature and requires semantic guards before treating operations as equivalent. A braid relation in a diagram or class name is not sufficient. The classical software architecture does not inherit quantum fault tolerance or topological protection by analogy.

The game may use deterministic event ordering, provenance, typed trust states, and recovery controls now. Claims of braid-specific computational advantage remain research questions until compared against a hardened conventional control.

## Performance evidence template

For every target-device run, record:
- Phone model, chipset, RAM, Android version, Godot version, renderer and export configuration.
- Build configuration and graphics API.
- Scene, NPC count, active physics count, texture and mesh residency.
- Average, 95th, and 99th percentile frame time.
- Dropped frames and reprojection behavior where available.
- Managed heap, native process memory, GPU memory estimate, and storage cache.
- Device temperature, thermal throttling, battery drain, and run duration.
- Test script, commit SHA, logs, and reproducible steps.
