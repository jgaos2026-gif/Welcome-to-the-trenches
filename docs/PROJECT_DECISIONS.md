# Project Decisions

This file records architectural decisions. Earlier decisions describe the original Chicago 1998 prototype; later dated decisions supersede them for the new Chicago 2015 game. Do not silently erase historical decisions.

## Historical decisions for the original prototype

### DEC-001 — Domain core before Unity-specific implementation

**Decision:** Start with engine-independent C# domain contracts, then connect Unity through adapters.

**Reason:** The original prototype had not selected a Unity editor or XR package.

**Status:** SUPERSEDED for the new full game by DEC-007.

### DEC-002 — Phone viewer is treated as 3DoF

**Decision:** Treat the inexpensive phone viewer as stereoscopic display plus orientation tracking, not positional 6DoF.

**Status:** Historical VR design note. No VR implementation is currently verified.

### DEC-003 — Durable storage is authoritative

**Decision:** HOT and WARM are caches. COLD is durable history. VAULT is protected checkpoint/evidence storage.

**Status:** Retained as a future persistence requirement.

### DEC-004 — Prediction cannot commit story outcomes

**Decision:** The predictor may rank encounters and stage assets only. The authoritative story system validates and commits events.

**Status:** Retained as a future simulation requirement.

### DEC-005 — Reputation and Fear are independent

**Decision:** Keep player Reputation and Fear as separate gauges and keep NPC relationship dimensions separate.

**Status:** Retained in the game design.

### DEC-006 — BCT advantage remains an empirical question

**Decision:** Use verification-first state boundaries, but do not claim braid-specific superiority, quantum protection, or formal certification.

**Status:** Retained.

## Active decisions for the new full game

### DEC-007 — Unreal Engine 5 is the actual game engine

**Date:** 2026-12-04

**Decision:** Build the new full game as a real Unreal Engine 5 project with C++ gameplay code. The old browser prototype is not the foundation.

**Reason:** The intended product is a first-person 3D open-world game, not a top-down browser simulation.

**Consequences:** The active project lives in `Unreal/`. The first UE5 greybox must compile and pass an editor playtest before it can be called playable.

### DEC-008 — First-person game perspective

**Date:** 2026-12-04

**Decision:** The game is designed around first-person play.

**Reason:** The player should experience the city from the character's physical point of view.

**Consequences:** Movement, camera, interaction, interiors, driving and later VR work must preserve first-person embodiment. The current C++ source only establishes the initial camera and controller.

### DEC-009 — Chicago, Summer 2015

**Date:** 2026-12-04

**Decision:** The full game setting is Chicago in Summer 2015.

**Consequences:** New story continuity, prices, wages, vehicles, phones, CTA details and calendar references must be researched and authored for 2015. Do not carry the old 1998 setting into the new version.

### DEC-010 — GTA VI is an ambition benchmark, not a parity claim

**Date:** 2026-12-04

**Decision:** Use premium open-world games as quality references while measuring this project's actual scope and performance.

**Consequences:** Never claim GTA VI-level graphics, feature parity or production scale without direct, defensible evidence.
