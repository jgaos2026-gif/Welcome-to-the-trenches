# BCT Sovereign Game Engine — Build Plan v1.0

Dec 3, 2026. John's directive: "Let's build the engine that will run it use everything we have to create a new way for gaming."

## What it is

A reusable, self-contained game engine — not a demo, not the game — that runs Welcome to the Trenches, and any game built on the same contract. It separates what the game IS (governed state) from what the player SEES (presentation). It runs offline on a phone, proves every consequential change, thinks ahead, and never lets the presentation touch the truth.

## The new way (why it's different)

- **Deterministic governance:** every consequential change is a verified, receipted, replayable transition. The game can PROVE what happened — no silent mutation, no invented events, no rolled-back save ever trusted.
- **Predictive thinking:** ABC × XYZ evaluates candidate beats across Self, Other, and Relationship, and pre-stages the world before the player arrives. The world is already thinking when you turn the corner.
- **Tiered memory:** Hot/Warm/Cold keeps a phone's RAM honest — only the active block is hot.
- **AVA as judgment, not trust:** the intelligence reads certified state and can never write it.
- **Zero-cost, offline, self-contained:** free tools, no cloud, no subscriptions.

## The bricks (build order — one at a time, each proven before the next)

### Brick 1 — Engine Core (the governor)
What: Sovereign Game Core v1.0 (Airlock → VERIFY → VALIDATE → CERTIFY → COMMIT) + atomic staged Phoenix restore + the JSON transition contract + Python oracle cross-check.
Reuses: Demo 1.0 core (8/8 tests), the canonical Python spine (sha256 `edf4abbdc5ebc26b668b743f7633e844732481fb0ceb2df3a3d0e3a7681c11f7`), the v1.1 pipeline spec, the sovereign scope doc.
Proves: the 8 existing tests + new tests for atomic staged restore (a failed restore leaves quarantined state + ledger intact), the transition contract (all types round-trip through the oracle), WebCrypto signing path stubbed (FNV-1a stays, honestly labeled prototype-only).

### Brick 2 — Living World
What: NPC memory + social graph (trust -100..100, directed ties, `{t, note, witness}`), rumors through ties (source + confidence retained; hearsay never becomes witnessed fact by repetition), five-shop economy (stock/cash/health/demandMult/hours/status), emergent leads (evaluated from live conditions), clock (hours + demand relaxation).
Reuses: the 0.9.2 spec, the v1.1 data contracts.
Proves: the 0.9.2 acceptance gates (NPC memory, rumor propagation, economy bounds, emergent leads).

### Brick 3 — Tiered Memory
What: Hot (active zone/block), Warm (off-zone hours/status, demand relaxation, relationship propagation), Cold (spine, checkpoints, save bundles). Explicit promotion/demotion rules.
Reuses: v1.1 Hot/Warm/Cold tiers, the engine infographic.
Proves: a memory-budget test (only the active block is hot; off-zone state demotes; cold restores exactly).

### Brick 4 — ABC × XYZ Predictive Thinking
What: evaluate candidate narrative beats across Self/Other/Relationship; pre-stage upcoming world tiles before activation; bounded (never pre-stages more than N tiles; staging is not state — it never commits anything).
Reuses: the predictive tree prototype (23/23), the AVA design law's ABC × XYZ challenge.
Proves: the tree's own suite + a staging test (pre-staged tiles match what the world actually needs when the player arrives; staging never mutates governed state).

### Brick 5 — AVA Read-Only Interface
What: AVA queries certified state, NPC memories, shop metrics, spine receipts. Answers reflect recorded history, never invented facts. AVA cannot write, verify its own proposals, move money, or override the spine.
Reuses: the 0.9.2 AVA boundary, the grounding harness (19/19 logic).
Proves: a query test (answers cite receipts; an invented event is refused, not answered).

### Brick 6 — Presentation (3D / 2D / VR)
What: the Demo 1.0 presentation layer, separated from game content: Three.js 3D world + raycast 2D fallback + VR stereo + gyro + gamepad/touch/keyboard. Presentation renders + captures input, never mutates state.
Reuses: Demo 1.0 (already built — this brick is separation + cleanup, not new rendering).
Proves: the Droid on-device test (FPS, stutters, heat, crashes) — the gate that has never run. Measurement: Android Studio profilers (system/CPU/memory) on the Droid; Play compatibility (API 36 target, 64-bit) is a release gate, not a build gate.

### Brick 7 — UE5 Bridge
What: the transition contract as the UE5 interface (the engine's state out, UE5's presentation in). The UE5 compile fixes + Android workflow from the parked track.
Reuses: the UE5 first-compile review, the Android workflow.
Proves: a UE5 project that reads engine state (the destination, not the start).

### Brick 8 — Online Multiplayer: Meet a Friend
What: two players, same 26th Street, each on their own phone. You meet your friend in the game — see their avatar, walk together, text chat. Transport is WebRTC data channels, peer-to-peer, zero-cost, no game server. One player creates a session and shares a short invite code; the friend joins with it. Trust: each client keeps its own spine and sends SIGNED receipts for presence and movement; the other client verifies the receipt chain before rendering the friend — a forged or replayed receipt is rejected and the friend's avatar freezes rather than trusting a lie. Money, missions, and shops stay LOCAL to each player (your money is yours; the friend can't spend it) — shared state is presence + movement + chat first.
Depends on: Brick 1 (core) + real signing — FNV-1a cannot authenticate a remote peer, so multiplayer pulls the WebCrypto signing upgrade into the build order.
Reuses: the Demo 1.0 presentation layer (the friend is rendered like an NPC mesh, driven by verified receipts), the spine's hash-chained receipts.
Proves: a two-phone test — two Droids, one session, each sees the other's avatar move in real time; a forged receipt is rejected; a dropped connection degrades gracefully (friend marked offline, local game unaffected).
Not in v1: voice chat, matchmaking, lobbies, randoms, shared economy, more than 2 players.

## Gates (non-negotiable)

- The five Sovereign rules: no regenerated keys; no subsystem writes around the spine; no unverified save authoritative; no recovery without verification; no claiming without tests.
- Each brick proven before the next clips in. Adding a brick never silently changes an existing one.
- Proof levels: PROVEN (tests run) / PROTOTYPE (built, not device-tested) / VISION (planned).
- FNV-1a + client-side sealing stay labeled prototype-only; production signing is WebCrypto/audited FOSS — and multiplayer (Brick 8) is what pulls it forward, because it cannot ship on FNV-1a.

## What it is NOT

- Not the game content (Marcus/Renee/$500/Rosa stay the game's job, not the engine's).
- Not a server, not matchmaking, not randoms. Multiplayer is peer-to-peer, friend-only, invite code (Brick 8).
- Not UE5 yet (Brick 7 is the bridge, not the destination).

## First step (recommended)

Brick 1 — Engine Core. Everything else stands on it, and it's the smallest step that makes the rest possible.
