# Project Decisions

This file records current architectural decisions. Revisit them through dated additions rather than silently rewriting history.

## DEC-001 — Domain core before Unity-specific implementation

**Decision:** Start with engine-independent C# domain contracts, then connect Unity through adapters.

**Reason:** Unity editor and XR package versions are not yet selected. Core rules should remain testable without a headset or scene.

**Consequences:** The initial repository is not yet a complete Unity project. Unity-specific packages, scenes, prefabs, and ProjectSettings follow after the device/toolchain decision.

## DEC-002 — Phone viewer is treated as 3DoF

**Decision:** Treat the inexpensive phone viewer as stereoscopic display plus orientation tracking, not positional 6DoF.

**Reason:** Do not design movement or camera behavior around unsupported positional tracking.

## DEC-003 — Durable storage is authoritative

**Decision:** HOT and WARM are caches. COLD is durable history. VAULT is protected checkpoint/evidence storage.

**Reason:** Cache eviction and app termination must not destroy committed game state.

## DEC-004 — Prediction cannot commit story outcomes

**Decision:** The predictor may rank encounters and stage assets only. The authoritative story system validates and commits events.

**Reason:** A forecast must not become a fact merely because it was prefetched.

## DEC-005 — Reputation and Fear are independent

**Decision:** Keep player Reputation and Fear as separate gauges and keep NPC relationship dimensions separate.

**Reason:** Respect, intimidation, trust, and suspicion can coexist and produce different outcomes.

## DEC-006 — BCT advantage remains an empirical question

**Decision:** Use verification-first state boundaries now, but do not claim braid-specific superiority, quantum protection, or formal certification.

**Reason:** The supplied BCT engineering program requires matched conventional controls and falsifiable evidence.
