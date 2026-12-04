# Demo 1.1 Merge Notes — Welcome to the Trenches: Chicago Barrios
Date: 2026-12-04 (built after the shippable plan, `trench-city-shippable-plan-2026-12-04.md` §4a)
Author: Rumi (subagent build task; coordinator verifies)

## What was built

- **Baseline:** `trenches_demo_1_0.html` (1,803 lines, 681,626 bytes, boot suite 8/8 PASS by node, exit 0).
- **Deliverable:** `trenches_demo_1_1.html` (**2,239 lines, 710,034 bytes**), copied from 1.0 with `cp` and edited only in the copy. `trenches_demo_1_0.html` is untouched (md5 `04323e4c552225ce7cd038366c11541d`, unchanged after the build).
- **Scope:** exactly the five locked items from the task — two playable characters with separate finances, the locked opening, Mission 001 five-step onboarding, the job/pay/store loop through the spine, and the shop economy minimum. Nothing else was added.

## What changed (file + line refs, all in `trenches_demo_1_1.html`)

### 1. Marcus + Renee, separate finances, governed switching
- Core state (lines 172–187): `state.activeCharacter: 'marcus'`; `state.characters.marcus` / `.renee`, each `{ name, cash: 500, rep: 10, heat: 0, x, y, a, inCar, inventory, mission, onboarding }`; `state.player` mirrors the active character (cash **500**, not 140); `state.shops` holds the economy (see §5). Mission id is now `M01_TRENCHES_OPENING`, stage 0, label "Pass through the gate onto 26th St".
- Mirror helpers (lines 477–520): `saveMirrorToRecord()` / `loadRecordToMirror()` copy cash/rep/heat/position/angle/inCar/inventory/mission/onboarding between the live `state.player` / `state.mission` / `state.onboarding` mirror and the active character's record. `propose()` calls `saveMirrorToRecord()` after every mutation except `CHARACTER_SWITCH` (line 522), whose `applyMutation` case (lines 404–410) saves the outgoing record and loads the incoming one. **No money changes hands on a switch.**
- `CHARACTER_SWITCH` validate (lines 278–282): rejects unknown names, switching to the already-active character, and switching while driving (`SWITCH_WHILE_DRIVING`). No money change in apply.
- UI: `Switch: Marcus [C]` button (line 79, wired line 2184), `switchCharacter()` (lines 1330–1341, also `KeyC`, line 1367). Switching resets the pending move/turn accumulators via `syncPendingFromState()` so the new character's position is exact.
- HUD (lines 72–74, synced lines 1597–1601): new `marcus-cash`, `renee-cash`, `active-char-txt` elements; existing `cash-txt` still shows the **active** character's cash. The switch button label follows the active character.

### 2. Locked opening: gate → payphone → Rosa's work, enforced in order
- New governed types `OPENING_GATE` / `OPENING_PAYPHONE` / `OPENING_ROSA_JOB` (PLAYER grant, line 166; validate lines 283–295; apply lines 412–425). Each requires the exact preceding mission stage and returns `OPENING_OUT_OF_ORDER` otherwise. `MISSION_ADVANCE` gained a no-skip rule (lines 261–263, `MISSION_STAGE_SKIP`): a stage may advance by at most one.
- Mission stages: 0 gate → 1 payphone → 2 Rosa's work → 3 get paid → 4 spend → 5 save → 6 complete.
- Triggers in `interact()` (lines 1493–1507): stage 0 + west end (`view.x < 2.0`) proposes the gate; stage 1 + near the payphone at the station end (`(28.5, 8.0)`, within 2.2) proposes the payphone. Rosa's work and pay are dialogue choices with Rosa (lines 1228–1241), offered only at stages 2 and 3.
- **The 1.0 opening is gone:** the Don Mateo check-in mission (`M01_CORNER_CHECKIN`, "Visit DJ Rey", "+$65" completion) was removed from `openDialogue`. Don Mateo remains as an NPC; checking in with any NPC now only builds trust/rep. Verified: 0 matches for `M01_CORNER_CHECKIN`, `Check in with Don Mateo`, `Visit DJ Rey`, `Block Intro Complete` in 1.1 (the only `$140` match is the comment documenting the updated test, §"Updated test" below).

### 3. Mission 001 five-step onboarding (teach by doing, never punish while teaching)
- Tracked in `state.onboarding` (lines 173–187): `{ move, look, talk, job, paid, spent, saved }`, per character (mirrored like mission stage).
- Step 1 Move: any `MOVE` commit sets `move` (apply, line 341). Step 2 Look: `TURN` sets `look` only if `move` is already set — looking early still turns the player, it just does not credit the step (no rejection, no punishment). Step 3 Talk: `DIALOGUE_CHOICE` sets `talk` only if `look` is set. Step 4: `OPENING_ROSA_JOB` sets `job`. Step 5: `MONEY_PAY` for `ROSA_001` sets `paid`; any `MONEY_SPEND` sets `spent`; `CHECKPOINT_SAVE` sets `saved` and completes the mission (stage 6, `completed: true`) only when it is the save the mission is waiting for (stage 5 with pay + spend done) — so the boot-suite genesis checkpoint does not credit the step.
- Visible hint: `onboardingHint()` (lines 1567–1585) drives the new `onboarding-txt` HUD line (line 74), showing the current step and what to do next, including the gate/payphone/Rosa sequence for step 4 and paid/spent/saved sub-status for step 5. Refusals are explained in plain words by `reasonText()` (lines 1184–1200), never a bare reason code.

### 4. Job/pay/store loop end-to-end through the spine
- `MONEY_PAY` (validate lines 265–268; apply lines 376–389): `amount` must be finite and > 0; Rosa's pay (`jobId: 'ROSA_001'`, $40) is rejected before stage 3 (`ROSA_PAY_TOO_EARLY`). A Rosa pay at stage 3 advances the mission to stage 4 (and to 5 if the player already spent). Every pay is a ledger receipt.
- `MONEY_SPEND` (validate lines 269–277; apply lines 390–403): shop must exist; item and price must match the shop's catalog exactly (`PRICE_MISMATCH` otherwise); stock and affordability are checked before any mutation. A spend at stage 4 advances the mission to stage 5.
- Invalid money transitions are rejected by `propose()` and never applied (test 14 checks 8 of them; cash is unchanged after all 8 rejections).
- `ECONOMY_TX` is unchanged and still governed; shop purchases no longer use it — they go through `MONEY_SPEND`.

### 5. Shop economy minimum
- `state.shops` (lines 181–187): SHOP_1 Concha & Cafe $6, stock 12, cash $120; SHOP_2 Al Pastor Combo $9, stock 10, cash $150; SHOP_3 Work Boots $45, stock 4, cash $300; SHOP_4 26th St Mixtape $12, stock 8, cash $200; SHOP_5 Clean Drop $15, stock 6, cash $180. (Prices match the 1.0 `SHOPS` catalog; stock/cash are new.)
- A purchase decrements stock by 1 and increments shop cash by the price; a purchase is refused (`OUT_OF_STOCK` / `INSUFFICIENT_FUNDS`) with a toast explaining why. The buy button shows remaining stock: "Buy … — N left" (line 1244). Shop state lives in `core.state`, so checkpoints and certified save bundles capture it exactly.

### 6. Saves
- New key **`trenches_demo_1_1_save_v1`** (line 1611). The 1.0 key is never used or read. Bundle format, `makeSaveBundle` / `verifySaveBundle` / `applySaveBundle`, and verify-before-apply (bundle verified before it is applied; tamper rejected; boot verifies-then-applies-or-discards) are unchanged.
- Title (line 6), audit drawer (line 101), and startup toast now say Demo 1.1.

## What stayed verbatim
- **Three.js block byte-identical.** Lines 108–117 in 1.1 (shifted +3 lines by the HUD additions above it) match 1.0 lines 105–114 exactly: same md5 `dec336e6c2912372f401c4559ddf2395` for the minified line and `8df264438fa51bc0379f22a723c45e22` for the 10-line wrapper range. Never edited.
- Raycast fallback, vehicle/driving/VR/gyro, certified saves, all existing HUD elements, six NPCs, five shops (same items/prices), first-person default, gamepad, photo loader, Three.js world, and the 1.0 boot tests 1–8 (except the test-5 assertion update below) are unchanged.
- Zero `<script src>` tags; file is fully self-contained and offline-capable. 0 matches for TODO/FIXME/placeholder.

## Verification (run, exact results)

1. `node --check` on the extracted inlined Three.js block: **OK** (`THREE_SYNTAX_OK`).
2. `node --check` on the extracted game script (lines 119–2236): **OK** (`GAME_SYNTAX_OK`).
3. Boot suite run in node (sections 1–2 extracted, lines 119–1033): **all 15 tests PASS, exit 0**:
   ```
   PASS: Genesis checkpoint #1 certified
   PASS: Airlock blocked replay & unknown field
   PASS: Validate blocked overdraft & mission regression
   PASS: Pre-restore check rejected tampered checkpoint
   PASS: Phoenix Quarantine -> Restore -> PHOENIX_RESTORE receipt -> Post-restore verify
   PASS: Save/load round-trip certified (bundle verified, exact restore, tamper rejected)
   PASS: Vehicle enter/move/exit governed by propose (range, step & speed bounds enforced)
   PASS: Quarantine null safety (empty-core recovery fails cleanly, quarantined propose rejected)
   PASS: Marcus and Renee each start at $500 (active mirror: Marcus, $500)
   PASS: Separate finances (Marcus $540 after +$40, Renee $525 after +$25, neither touched the other)
   PASS: Switching preserves state exactly (cash, position, mission stage, inventory for both characters)
   PASS: Opening order enforced (gate -> payphone -> Rosa, no skipping, no repeats)
   PASS: Mission 001 five steps complete in order by doing (move, look, talk, Rosa job, pay + spend + save), no fail state
   PASS: MONEY_PAY/MONEY_SPEND through propose() with verified ledger entries; 8 invalid transitions rejected
   PASS: Shop economy (stock 4 -> 0, shop cash $300 -> $480, out-of-stock and unaffordable purchases refused)
   SUITE DONE: 15 tests
   ```
   **Total: 15 tests, exit code 0.** No test failed; nothing was marked passing that did not pass.
4. HTML element check — each present exactly once: `start-modal`, `btn-start-2d`, `btn-start-vr`, canvas `#c`, canvas `#c-vr`, `btn-cam`, `btn-car`, `btn-switch`, `btn-vr`, `btn-recenter`, `btn-save`, `btn-phoenix`, `btn-spine`, `dialogue-box`, `audit-drawer`, `audit-status`, `audit-log`, `#toast`, `#touch-stick`, `#touch-e`, `drive-txt`, `cash-txt`, `mission-txt`, and the new `marcus-cash`, `renee-cash`, `active-char-txt`, `onboarding-txt`.
5. No `</script>` inside the extracted game script; no stale 1.0 functional references (`$140`, `M01_CORNER_CHECKIN`, Don Mateo opener, 1.0 save key) — the single `$140` match is the comment documenting the updated test below.
6. **Final file: 2,239 lines, 710,034 bytes.** `trenches_demo_1_0.html` untouched.

## Updated test (required note)

- **Old assertion (1.0, test 5, "Phoenix Quarantine -> Restore -> Post-restore verify"):** after `phoenixRecover(0)` restored the genesis checkpoint, the test asserted `core.state.player.cash !== 140` fails the test — i.e. genesis cash was **$140**, the single unnamed player's start cash.
- **What replaced it (1.1, test 5, line 756):** the same restore now asserts `core.state.player.cash !== 500` fails the test — genesis cash is **$500**.
- **Why:** the locked content changed the model itself — two playable characters (Marcus and Renee) each start at $500, and `state.player` mirrors the active character. $140 no longer exists anywhere in the game state; asserting it would fail a correct restore. The test's meaning is unchanged (a Phoenix restore returns the exact genesis state); only the genesis value it checks was updated to the new locked start cash. This is documented in the section-2 header comment (line ~629) as well.

## What was NOT verified
- **3D/VR rendering needs the Droid on-device test.** The Three.js world, driving view, stereo warp, gyro head tracking, the gate/payphone interact points, the character-switch button, and the new HUD lines have no node verification — the Droid test is their verification (lowest/typical FPS, stutters, heat, crashes/freezes, gyro + recenter, save persistence across close/reopen under the new key).
- **The timed first-session playthrough is John's hands, not mine.** No 15–20 minute playthrough exists; the one-sentence playtester description is still owed.
- **No push, deploy, or install.** Nothing left the workspace; no repo was touched; nobody was contacted.

## Watch items for the Droid test
- The gate trigger is the west end (`x < 2.0` on STREET at stage 0) and the payphone is at the east end (`(28.5, 8.0)`, within 2.2, at stage 1) — both are interact points with no dedicated 3D prop yet; the HUD hint and toasts carry them. If they feel invisible on device, a small prop mesh is the follow-up, not a logic change.
- Switching while driving is refused with an explanation; switching otherwise is instant and preserves each character exactly, including mission stage and onboarding progress (each character plays the opening separately).
- Spine growth is unchanged in kind (one receipt per governed transition); the new money/opening/switch receipts add to the same receipt-count watch from 1.0.
