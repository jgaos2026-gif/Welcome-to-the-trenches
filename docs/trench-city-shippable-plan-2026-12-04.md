# Welcome to the Trenches: Chicago Barrios — Shippable Plan

Date: 2026-12-04. John selected "Finish Trenches into a shippable game" (Dec 4 01:49 CST).
Status: plan only. No code was written for this plan, no file was changed, nothing was pushed.

How to read this plan: every claim names its source. **PROVEN** means a test was run and passed. **PROTOTYPE** means built, not device-tested. **VISION** means planned, not built. Nothing in this plan invents a measurement or claims coverage beyond what was read or run.

---

## 1. What "shippable" means for this game

A build is shippable when **all four** of these are true at the same time:

1. **Playable start-to-pay loop.** A new player opens the game on the Droid, finishes the opening (gate → payphone → Rosa's work), takes a job, gets paid, spends at a shop, and saves — in one 15–20 minute session, with no fail state that costs progress. Proof: a timed first-session playthrough on the Droid plus a playtester describing the game in one sentence after that session ("I worked, got paid, and now I can get better work").
2. **Locked content is in the build.** $500 each for Marcus and Renee, two characters with separate finances, the locked opening, and the five-step Mission 001 onboarding — all actually present in the file the player opens, not only in a design document.
3. **Droid performance gate met.** 30 FPS minimum, 60 FPS stretch, no crashes or freezes, heat acceptable — **measured on the Droid**, never guessed. The gate comes from the Demo 0.6 acceptance gate (`trench-city-demo-06-acceptance-test-2026-12-03.md`).
4. **Store listing requirements met.** Every item in §3.4 is done and the listing is complete and submittable.

**Target store:** Google Play, Android. **Target build:** the self-built Sovereign prototype (Demo 1.0 lineage → Demo 1.1) as the **first shippable**. UE5 is the **later full game** — a separate track with its own proof. The two tracks are never merged: the Play shippable does not wait for UE5, and UE5 work does not change the prototype.

**Target device:** the Droid (Galaxy A17 5G) is the primary dev/playtest/validation machine. The shippable gate is the phone 2D session. VR mode ships in the same file (Demo 1.0 already has it), but its gate — gyro + recenter on device — is a separate device check, not a blocker for the Play listing.

**What the shippable is not:** it is not the full GDD game (ten life paths, jail, the full map, the five chapters). It is one complete loop, done properly: "Walk 26th Street, find work, do the job, get paid, decide what the money is for."

---

## 2. What exists today (verified baseline)

**Current build: `trenches_demo_1_0.html` — 1,803 lines, 681,626 bytes, self-contained, Three.js r128 inlined, zero `<script src>` tags.** Verified by Rumi Dec 3 (merge notes, `trench-city-demo-10-merge-notes-2026-12-03.md`):

- Boot suite **8/8 PASS by node run, exit 0** (5 original Sovereign core tests + save/load round-trip + vehicle governance + quarantine null safety). `node --check` OK on both script blocks. 0 TODO/FIXME/placeholder matches.
- Governed vehicle state (VEHICLE_ENTER/EXIT/MOVE through `propose()`), certified save bundles (`trenches_demo_1_0_save_v1`, verify-before-apply, tamper rejected), VR stereo + gyro head tracking with recenter and a 2-second no-sensor fallback to drag-look, first-person default with camera toggle, raycast 2D fallback kept whole for when WebGL is unavailable.
- Content as built (verified by reading the file, Dec 4): **$140 start, one unnamed player**, Don Mateo check-in mission at Panaderia Luz, six NPCs, five shops (static item + price + repGain lists). "Rosa" appears only as an NPC named Doña Rosa (Lavanderia) — **not** Rosa's store errand. **No Marcus, no Renee, no $500 start, no payphone, no gate opening in the file.**

**Repo:** public `jgaos2026-gif/Welcome-to-the-trenches`. Demo branch `feature/little-village-demo-v02` holds Demo 1.0 + 8 docs + the infographic (uploaded Dec 3 in 3 commits; branch 8 ahead of main). UE5 branch `ue5-chicago-2015-first-person` is separate and untouched by the demo upload.

**Design locked (Dec 3):** the 10 adopted Epic moves (`trench-city-design-decisions-2026-12-03.md`): 15–20 minute session, jobs/money as the signature, HUD audited against Hodent's seven heuristics, Mission 001 through the five-step onboarding, world in chunks, core loop protected, ranks visible. BCT/SB688 is the integrity layer: every money transition a verified ledger entry, ranks from verified evidence, saves verified on load. AVA is game intelligence — judgment, not trust; AVA never writes the Ledger, moves money, or overrides the spine.

**GDD:** 39 pages (`trench-city-full-game-design/trench-city-full-game-design.pdf`). It is a **design document, not a claim the full game exists**. Note the trap: Demo 0.2 (the 1998 prototype on the feature branch) has Marcus $35 / Renee $48, the payphone, and Rosa's delivery — but the Dec 3 lock supersedes those numbers and that year. The shippable follows the **Dec 3 locks** ($500 each, summer 2015), not the GDD's Demo 0.2 figures.

---

## 3. Gap list

### 3.1 Locked decisions NOT yet in the playable build

| Locked decision | Status in Demo 1.0 | Gap |
|---|---|---|
| $500 start, Marcus AND Renee, each | $140, one unnamed player | Start cash, character select, and two separate finances are all unbuilt |
| Marcus + Renee as two characters (separate money, skills, reputations; switching is a system) | No Marcus/Renee in the file (verified: 0 matches) | Character system + switching + background living for the idle character |
| Opening: gate first, then payphone at the station → Rosa's work | Mission is "Check in with Don Mateo at Panaderia Luz"; no gate, no payphone | Opening sequence unbuilt |
| Mission 001 five-step onboarding (move, look, camera, talk, job, inspect vehicle, repair, get paid, spend, save — teach by doing, never punish while teaching) | No onboarding sequence; no Mission 001 | Onboarding unbuilt |
| Job/pay/store loop end-to-end through the spine | Mission + five shops exist as static content; no job pay or purchase has been run through the spine as a complete session | Loop unbuilt as a session: job → pay (verified ledger entry) → spend (verified ledger entry) → save (verified bundle) |
| First-person default | **DONE** — Demo 1.0 default is 1st person (merge notes) | None |
| Five shops with a real economy (stock/cash/health/demand) | Shops are static price lists (item + price + repGain); no stock, no cash, no economy | Economy minimum unbuilt (see §4a) |
| Session target 15–20 min, one complete loop | No timed first-session playthrough exists | No playtest evidence at all |

### 3.2 Missing device evidence (the Droid gate has never run)

No Droid readings exist for **any** build — not Demo 0.6/0.7, not 0.8, not 1.0. Owed from John, on the Droid:

- Lowest FPS, typical FPS, stutters, heat, crashes/freezes — in 2D and in VR, while walking and while driving.
- Frame budget under driving + NPC_MOVE + CLOCK_TICK receipt load (spine growth over a long session — the audit drawer receipt count is the tell).
- VR gyro + recenter check (R key / Recenter button), gamepad check (any slot).
- Save persistence check: Demo 1.0 saves to localStorage (`trenches_demo_1_0_save_v1`). If the file is opened via `file://` on Android, verify the bundle actually persists across a close and reopen — if it does not, the delivery route (hosted page or app wrapper) becomes part of the shippable work. This is a **verify-on-device** item, not a known defect.

### 3.3 Decisions pending (John's call, not build work)

- **Engine first brick — UNSELECTED.** Widget unanswered since Dec 3. Recommended: Brick 1 (Engine Core). The 8-brick plan (`bct-sovereign-game-engine-plan-2026-12-03.md`) is written; the selection is not made.
- **UE5 go-ahead — UNANSWERED.** The overnight run found both review blockers already gone in HEAD `05d608d`, one real fix left (`.uproject` `EngineAssociation` → `"5.8"`), and scene-builder files ready (`ue5-scene-builder/AStreetBuilder.h/.cpp`). But the clone tripped a safety check and was left untouched. Nothing gets applied until John answers: apply the fixes + builder files, or leave the clone as-is. **No compile verification is possible on this VM** — the first real compile happens in the UE5.8 editor on John's machine.
- **Demo 0.8.3 baseline — UNANSWERED.** The 0.8.3 HTML source was asked for Dec 3 and never received. Demo 1.0 is the baseline for Demo 1.1 by default; if 0.8.3 exists and differs, the baseline changes.
- **The gun — UNDECIDED.** The found-cash-beside-the-gun idea is dropped; the gun itself is a separate, undecided choice. It is not in the shippable scope until John decides it.

### 3.4 Store checklist (Google Play)

| Item | Whose step | Status |
|---|---|---|
| Google Play developer account ($25 one-time) | **John's** — his account, his payment | Not done |
| Production signing key (release keystore; on-disk AABs are DEBUG-signed today) | **John's** — he creates and holds the keystore; it is never shared | Not done |
| AAB production build, release-signed, API 36 target, 64-bit | Build work | Not done — needs the shippable build first |
| `assetlinks.json` | Build work | Not done |
| Privacy policy | **John's review** — draft exists (`~/workspace/your_files/jga-privacy-policy-draft.md`); needs his approval before publishing | Draft only |
| Screenshots + feature graphic | Build work — captured from the real build on the Droid | Not done |
| Data Safety form | Build work — filled from what the build actually collects (the demo collects nothing; the form must say so honestly) | Not done |
| Content rating questionnaire | Build work | Not done — adults-only content; expect a Mature rating; stores may restrict |
| Store listing copy + app icon | Build work | Not done |
| Contact email | **John's** — `jgaos2026@gmail.com` (already his) | Done |

Microsoft Store is separate and not built. This plan is Google Play only.

---

## 4. Ordered build sequence — one piece at a time, each with its own proof

### (a) Demo 1.1 — locked-content build (FIRST)

**What:** the locked decisions from §3.1, in the Demo 1.0 file, nothing else. $500 each, Marcus + Renee with separate finances and switching, gate → payphone → Rosa opening, Mission 001 five-step onboarding, and the job/pay/store loop end-to-end through the spine. Economy minimum for the loop: shop stock and cash that actually change when the player buys, job pay as a verified ledger entry. The 0.9.2 living-world systems beyond that minimum (rumors, NPC memory, AVA read-only) are the **next** milestone, not a blocker for this one.

**Proof:** node boot suite extended (existing 8 tests + new tests for two-character finances, the opening sequence, and the loop's ledger entries) — exit 0; plus a timed first-session playthrough on the Droid (15–20 min) and the one-sentence playtester description. No feature is "done" until its proof exists.

**Blocks:** nothing. This is the first piece and it starts now.

### (b) Droid performance gate (SECOND — measured on Demo 1.1)

**What:** the readings in §3.2, taken on the Demo 1.1 build, with Android Studio profilers (system/CPU/memory) as the measurement tool.

**Proof:** lowest/typical FPS, stutters, heat, crashes — recorded numbers, against the 30 FPS min / 60 FPS stretch gate.

**Dependency (honest):** the gate must be **measured before optimisation work is scoped**. No optimisation is planned, estimated, or started until the readings exist — optimising against unmeasured performance is guessing. A baseline reading on Demo 1.0 can be taken any time before (a) lands, but the gate that counts is the one on Demo 1.1.

### (c) Engine Brick 1 — Engine Core (THIRD, or in parallel once selected)

**What:** Sovereign Game Core v1.0 (Airlock → VERIFY → VALIDATE → CERTIFY → COMMIT) + atomic staged Phoenix restore + the JSON transition contract + Python oracle cross-check. Reuses the Demo 1.0 core (8/8), the canonical Python spine (sha256 `edf4abbd…`), the v1.1 pipeline spec, the sovereign scope doc.

**Proof:** the 8 existing tests + new tests for atomic staged restore (a failed restore leaves quarantined state + ledger intact) + the transition contract round-tripping through the oracle. FNV-1a stays, honestly labeled prototype-only.

**Dependency (honest):** needs John's first-brick selection first. Brick 1 does **not** block the shippable — Demo 1.1 ships on its own governed core. Brick 1 is the foundation for everything after the shippable (Living World, Tiered Memory, Predictive Thinking, UE5 Bridge). It can be built in parallel with (a)/(b) once selected; it must be proven before Brick 2 clips in.

### (d) UE5 scene go-ahead (FOURTH — separate track, does not block the shippable)

**What:** John's answer to the safety-check question, then Fix A (`.uproject` → `"5.8"`), copy the street-builder files into `Unreal/Source/TrenchesCity/World/` + the two-line `GameMode::BeginPlay` hook, install UE 5.8 + VS2022, generate project files, build the editor target, open, Play, run the vertical slice's 7-step manual test.

**Proof:** engine version, compiler output, frame rate, crashes, and test hardware — recorded from a real UE5 run. Do not call it PLAYABLE/PROVEN until that test is recorded.

**Dependency (honest):** this is the **later full game**, not the first shippable. It runs on a separate track and never gates (a), (b), (c), or (e). The UE5 scene is greybox only (no textures, materials, signage text, fog, or SkyAtmosphere; no `.umap`).

### (e) Store listing prep (LAST)

**What:** everything in §3.4, in order: production AAB from the proven Demo 1.1 build → screenshots + feature graphic from the real build on the Droid → privacy policy approved → Data Safety + content rating + listing copy + icon → `assetlinks.json` → submission.

**Proof:** the listing is complete and submittable; the AAB is release-signed and installs on the Droid from the store track.

**Dependency (honest):** listing assets must reflect the **real shippable build** — screenshots from Demo 1.1, Data Safety from what Demo 1.1 actually collects. Nothing in (e) is faked ahead of (a) and (b). John's account steps (developer account, signing key, privacy policy approval) are the long pole here — they take his action, not build time.

---

## 5. Explicitly NOT in the shippable scope

- **Multiplayer (engine Brick 8).** Peer-to-peer, friend-only, invite code — a later brick. It depends on Brick 1 + real WebCrypto signing and cannot ship on FNV-1a. Its order is also unselected.
- **Production security.** FNV-1a + client-side sealing stay labeled prototype-only. WebCrypto/audited FOSS signing is a later upgrade, pulled forward only by multiplayer.
- **Godot — CLOSED.** Decided Dec 3, reaffirmed the same night. The engine is the self-built Sovereign core; UE5 is the destination. No Godot build, no Godot port.
- **The full UE5 game.** UE5 is the later full game (greybox scene, then the real map, then the full GDD). The Play shippable is the Sovereign prototype.
- **The $500k sale framing.** The portfolio sale (Becker, Ashford, ExitBid, SimpleClosure, ESDecode) is a separate track with its own honest value. Nothing in the shippable plan is written for a buyer, and no valuation appears in the game or its listing.
- **The gun.** Undecided (see §3.3). Not in the build until John decides it.
- **Battle pass, seasons-as-removal, all-ages tone, store-first thinking.** Rejected Dec 3. No live service, no monetization shaping the game.

---

## 6. Open decisions for John (in order)

1. **Demo 1.1 go-ahead** — build the locked-content piece (§4a) now.
2. **Engine first brick** — Brick 1 (recommended) or another brick.
3. **UE5 go-ahead** — apply the fixes + builder files, or leave the clone as-is.
4. **Demo 0.8.3** — send the source, or confirm Demo 1.0 is the baseline.
5. **Store account steps** — developer account ($25) and signing key, when he is ready; privacy policy draft approval.

---

## 7. Sources

- `trenches_demo_1_0.html` — read + grepped Dec 4 (1,803 lines; $140 start; 0 matches for Marcus/Renee; Doña Rosa NPC only; Don Mateo mission; 5 shops; 0 TODO/FIXME/placeholder).
- `trench-city-demo-10-merge-notes-2026-12-03.md` — Demo 1.0 verification (8/8 node, exit 0), content unchanged, Droid test as the rendering verification.
- `trench-city-design-decisions-2026-12-03.md` — the 10 adopted moves, $500 lock, opening, onboarding, BCT as integrity layer, rejections.
- `bct-sovereign-game-engine-plan-2026-12-03.md` — 8 bricks, gates, first-brick recommendation, multiplayer as Brick 8.
- `ue5-scene-start-report-2026-12-03.md` — blockers gone in HEAD `05d608d`, Fix A, builder files, safety flag + morning question, no compile verification possible on this VM.
- `trench-city-full-game-design/trench-city-full-game-design.pdf` — structure skimmed (39 pp; §§1–5 read): pillars, five chapters, two lives, ten paths, MapQuest Chicago. Design document, not a claim the full game exists.
- `trench-city-demo-06-acceptance-test-2026-12-03.md` — 30 FPS min / 60 FPS stretch gate (via prior record).
- Prior record (MEMORY.md): Droid = Galaxy A17 5G, primary test device; Play checklist items (developer account $25, DEBUG-signed AABs, privacy policy draft at `~/workspace/your_files/jga-privacy-policy-draft.md`, contact `jgaos2026@gmail.com`); live sale threads separate from this plan.
