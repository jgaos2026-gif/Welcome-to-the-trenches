# Trench City — Zero-Cost / Open-Source BCT Living World Engine Architecture v1.1 (filed verbatim)

Filed verbatim from John's paste, Dec 3, 2026. Source: pasted by John (appears agent-generated). Rumi's note: this is the architecture doc for what comes AFTER the running Demo 1.0 merge — the 0.9.2 living-world systems (NPC social graph, hearsay/witness separation, five-shop economy, emergent leads, AVA read-only, Hot/Warm/Cold tiers) plus an integrity upgrade. FLAGS: (1) the doc recommends Godot as an option — Godot stays CLOSED per John's Dec 3 21:54 decision ("Forget godot we build ourselves") unless he reopens it; the locked path is Three.js/WebGL + UE5. (2) The Demo 1.0 fragment's start-modal Tailwind utility classes are inert without Tailwind loaded (no Tailwind in the file) — either load it or replace with real CSS. (3) ATOMIC STAGED PHOENIX RESTORE is a genuine improvement over the current phoenixRecover: the current code restores state + truncates the spine BEFORE the PHOENIX_RESTORE receipt commits, so a failed receipt leaves the restore half-done; the staged version commits only after staging + post-restore checks succeed, leaving quarantined state + ledger intact on failure. That is the next integrity upgrade, not part of the running merge.

---

Welcome to the Trenches: Chicago Barrios
​Zero-Cost / Open-Source BCT Living World Engine Architecture (v1.1)
​1. 100% Free & Open-Source Stack Philosophy
​Every layer of Welcome to the Trenches: Chicago Barrios—from rapid browser/Android VR testing to high-fidelity 3D world presentation—can run on free and open-source software (FOSS) without paid asset subscriptions, commercial middleware licenses, or proprietary cloud dependencies:
​Browser & Budget Mobile VR Runtime (Zero-Cost / Immediate):
​HTML5 Canvas / WebGL + Three.js (MIT License): Runs in mobile/desktop browsers and Android WebViews for 2D play and side-by-side stereo VR on budget smartphone headsets with Bluetooth controllers/remotes.
​Tailwind CSS / Vanilla JS (MIT / Open Web): Lightweight UI and drawers with zero licensing overhead.
​High-Fidelity 3D Engine Option (Free to Use):
​Unreal Engine (Free to download and use for game development under Epic's royalty/licensing terms) OR Godot Engine (MIT License — 100% free and open-source with zero royalties).
​Recommendation for zero-cost iteration: Use Godot (MIT) or Three.js / WebGL for completely unrestricted open-source tooling alongside Unreal Engine where its free tier fits your release plan.
​Free Art, Audio, Shader & Pipeline Tools:
​Blender (GPL — Free): 3D modeling, storefronts, vehicles, character meshes, UV mapping, and glTF/FBX export.
​GIMP / Krita (GPL — Free): Textures, storefront signs, murals, and UI art.
​Audacity / LMMS (GPL — Free): Street ambience, shop audio, and sound effects.
​Open-Source Crypto / Integrity Libraries (MIT / Apache-2.0): Standard WebCrypto (crypto.subtle) or audited open-source libraries for production signing once moving past local prototype integrity checks.
​2. Separation of Concerns: 3D Presentation vs. BCT Governance
​To keep world simulation trustworthy and deterministic across 2D, mobile VR, and desktop/console 3D:
​3D Presentation & Physics Layer (Three.js / Godot / Unreal):
​Renders 26th Street (Little Village, Summer 2015), the five storefronts (Panaderia Luz, Taqueria El Sol, Botas Norte, Discos 26, Lavanderia), vehicles, character movement, lighting, and stereo VR eye projection.
​Captures player, vehicle, touch, keyboard, and Bluetooth remote/gamepad inputs and sends typed command proposals.
​Never mutates authoritative economy, relationship, mission, or reputation state directly.
​BCT Living World Engine (Governance, Memory & Integrity Layer):
​Enforces OBSERVED → VERIFY → VALIDATE → CERTIFY → COMMIT on every consequential event.
​Maintains Hot / Warm / Cold memory braids, NPC memory & social ties, five-shop economy rules, emergent leads, AVA state queries, and atomic Phoenix checkpoint recovery.
​3. The Universal Braid Pipeline
​Every consequential world change follows one deterministic pipeline:
​1. OBSERVED: An action or world event occurs (player movement/driving, entering a shop, buying/disrupting stock, talking to an NPC, heat change, or clock tick) and forms a typed envelope (actor, type, nonce, payload, payloadHash).
​2. VERIFY: Checks envelope structure, actor capability grant, nonce uniqueness, strict payload schema keys, and integrity digest.
​3. VALIDATE: Checks deterministic world rules—cash balance, shop stock, operating hours, NPC trust/ties, spawn clearance, and step/collision bounds.
​4. CERTIFY: Produces a sequential receipt (seq, actor, type, nonce, payloadHash, stateHash, prevHash, hash, seal) linked to the spine head.
​5. COMMIT: Updates authoritative state, propagates Hot/Warm/Cold memory, and refreshes UI, AVA, and 3D/VR views.
​4. Core Systems & Data Contracts
​A. NPC Memory & Social Graph
​Residents (Don Mateo, Sofia, Hector, DJ Rey, Doña Rosa, Cruz) track trust (-100 to 100), directed inter-NPC ties, and bounded memory entries ({ t, note, witness }) separating direct witness events from hearsay.
​Player actions—helping a shop, buying goods, or causing trouble—shift trust, alter prices/terms, and spread word across connected residents.
​B. Living Five-Shop Economy
​Panaderia Luz, Taqueria El Sol, Botas Norte, Discos 26, and Lavanderia each track stock, cash, health, demandMult, operating hours, and status (OPEN, CLOSED_HOURS, STRAINED).
​Clock ticks update operating hours and gradual demand relaxation consistently.
​C. Persistent World, Emergent Leads & AVA
​Emergent Leads: Evaluated dynamically from live state conditions (such as high trust unlocking introductions or low stock enabling restock runs).
​AVA Intelligence: Queries certified BCT state, NPC memories, shop metrics, and spine receipts so answers reflect recorded history rather than invented facts.
​Hot / Warm / Cold Tiers:
​Hot: Active zone/block gameplay and immediate interactions.
​Warm: Off-zone shop hours/status, demand relaxation, and relationship propagation.
​Cold: Receipt spine, certified checkpoints, and localStorage / JSON save-load bundles.
​5. Integrity, Quarantine & Atomic Phoenix Recovery
​Strict Validation & Quarantine: Unknown envelope/payload keys, replay nonces, invalid bounds, or spine/state mismatches are rejected or trigger quarantine (SYSTEM_QUARANTINED / invariant reason).
​Atomic Staged Phoenix Restore: Stages the restored state, truncated spine, and PHOENIX_RESTORE receipt against a verified checkpoint—committing only after staging and post-restore checks succeed, leaving quarantined state and ledger intact if recovery fails.
​Prototype vs. Production Note: FNV-1a and client-side sealing serve local prototype integrity and tamper testing only; replace with standard open-source cryptographic signing (crypto.subtle or audited FOSS libraries) before treating as a production security boundary.
​6. Zero-Cost Build & Verification Roadmap
​1. Free Browser / Android VR Build (Immediate): Iterate in single-file HTML/JS/Three.js with 2D + VR headset mode and Bluetooth remote support using free browser tools and local storage.
​2. Free Asset & 3D Pass (Blender + GIMP + Audacity): Create custom 26th Street props, storefront textures, and ambient audio using completely free open-source tools.
​3. Dual-Playthrough & Recovery Audit: Run "A Day on 26th Street" with contrasting choices, save/reload checks, and Phoenix fault/recovery tests before scaling to a larger 3D engine target.
