# Demo 1.0 Merge Notes — Welcome to the Trenches: Chicago Barrios
Date: 2026-12-03 (built ~22:26–23:00 CST, after John's "Fix it to what we want")
Author: Rumi (subagent merge task)

## What was merged

- **Baseline:** `trenches_demo_0_8.html` (915 lines, Demo 0.8, verified 5/5 in node).
  Sections 1–2 (Sovereign Game Core + 5-test boot suite) kept verbatim except the
  additions listed below. Sections 3–4 kept verbatim except ZONES gained `w`/`h`
  and the additions listed below. Section 5 is new.
- **Fragment:** `trench-city-demo-10-3d-vr-fragment-2026-12-03.md` (Three.js r128 3D
  world, drivable 2015 coupe, VR stereo + barrel distortion, start modal, Car/VR
  HUD buttons, gamepad save on button 9). Every `<!-- ... existing code ... -->`
  gap was filled with real code. No gap, TODO, or placeholder remains
  (verified: 0 matches for TODO/FIXME/placeholder/"existing code").

## What was filled (the 9 gaps)

1. **Vehicle state, governed.** `core.state.vehicle = {x: 8.5, y: 5.5, a: 0, speed: 0}`
   and `player.inCar: false`. New PLAYER-grant propose types `VEHICLE_ENTER`,
   `VEHICLE_EXIT`, `VEHICLE_MOVE` with validate + applyMutation cases.
   - MOVE: finite x/y/a, |speed| ≤ 8, step ≤ 2.5 (same bound as MOVE), requires inCar.
   - ENTER: zone STREET, not already inCar, within 3.2 of the vehicle.
   - EXIT: zone STREET, requires inCar.
   - ENTER also snaps the player onto the car seat (`s.player.x/y = s.vehicle.x/y`)
     so the following player-follow MOVE can never exceed the 2.5 step bound
     (entry range is 3.2). EXIT places the player beside the car via a MOVE,
     computed from the player's committed position, clamped y 2.3–8.6,
     collision-checked.
   - All fragment direct mutations (`veh.x/y/a/speed`, `s.player.inCar`) were
     routed through `propose()`. VEHICLE_MOVE commits are batched every 0.20s
     like movement; ENTER/EXIT are discrete (one receipt each).
2. **`collidesZoneRect(zone, x, y, halfExtent)`** — rectangle-vs-map collision
   using the 0.8 `isSolid` logic (four corners + center against the active zone
   map). **`resolveCandidateStep(zone, x, y, dx, dy)`** — full step, then X-only,
   then Y-only (slide along walls); returns `{x, y, remX, remY}`.
   `ENTITY_HALF_EXTENT = 0.22`.
3. **Pending accumulators:** `pendingTurn`, `pendingDx`, `pendingDy`,
   `turnCommitTimer`, `moveCommitTimer`, `vehicleCommitTimer`,
   `pendingVehX/Y/A/Speed`. `clampPrecision(v)` rounds to 4 decimals and zeroes
   |v| < 0.0001. TURN commits every 0.15s or when turning stops; MOVE commits
   every 0.20s. This fixes the 0.8 watch item (a TURN receipt per look event).
4. **`saveToStorage` / `verifySaveBundle` / `applySaveBundle` / `loadFromStorage`.**
   Certified bundle = latest checkpoint `{seq, spineHead, state, cpHash, cpSeal}`
   + bundle version 1 + `savedAt` + the full spine. Key
   `trenches_demo_1_0_save_v1`. `verifySaveBundle` is pure (no localStorage, no
   DOM): recomputes the checkpoint hash from state + spineHead, checks the seal
   with `core.sign()`, and when a spine is present verifies the full receipt
   chain to `spineHead`. Boot verifies first — applies only if valid, otherwise
   discards the bundle and starts at genesis. Load restores state AND continues
   the spine consistently (checkpoint restored, then appending continues; no
   receipts fabricated). `saveToStorage` certifies a fresh checkpoint before
   writing. Load runs after the boot suite and replaces the boot state with the
   verified bundle (boot receipts are test artifacts, not gameplay).
5. **`toggleVRMode()`** toggles `vrMode` + `body.vr-active` + HUD label.
   **Gyro head tracking:** `deviceorientation` listener; device yaw is a look
   offset relative to a recenter baseline. R key + Recenter HUD button resets
   the baseline to the current device yaw. If no `deviceorientation` events
   arrive within 2 seconds of enabling VR, gyro is marked unavailable and the
   game falls back to drag-look; it never throws when sensors are absent.
6. **`toggleCamera()`** — 1st/3rd person toggle, 0.8 behavior; **default stays
   1st person**.
7. **`closeAllDrawers()`** — hides the dialogue box and the audit drawer.
8. **ZONES gained `w`/`h`:** STREET 32×11; each interior 9×9.
9. **Three.js inlined.** Downloaded r128 min from cdnjs (603,445 bytes, verified
   to contain no `</script>`), inlined into the HTML. **Zero `<script src>` tags
   remain** — the file is fully self-contained and offline-capable. The only
   "cdnjs" string left in the file is the source comment above the inlined code.

## Design decisions made during the merge

- **DOM `#toast` instead of canvas toast.** The fragment's `cv.getContext('2d')`
  after WebGL init returns null and would throw. Toasts are DOM in all modes.
- **DOM touch divs** (`#touch-stick`, `#touch-e`) instead of canvas-drawn
  stick/E circles, for the same reason.
- **Separate `#c-vr` canvas for the VR warp composite** (shown only in VR mode,
  `#c` hidden), because the WebGL canvas cannot also give a 2D context.
- **Start modal in plain CSS.** The fragment used Tailwind classes but no
  Tailwind is loaded.
- **Gamepad any-slot** (first connected pad, not just slot 0). Buttons: 0/2
  interact, 1 close drawers, 3 camera, 8 VR, 9 save.
- **Look-drag accumulates `pendingTurn`** (no per-event propose); pointer
  handlers attached to BOTH canvases with `pos(e)` using `e.currentTarget`.
- **Driving physics on the pending vehicle** (steer 2.1, target speed f×7.2,
  collision via `collidesZoneRect` with 0.35 half-extent, bounce speed × −0.3);
  the player tracks the predicted car position while driving.
- **Raycast fallback kept whole** as `drawRaycast(ctx, w, h, eyeOffset, view)` —
  the 0.8 renderer parameterized for any 2D context / width / height / eye
  offset. It is the fallback whenever THREE/WebGL is unavailable, in 2D and in
  VR stereo. It was NOT replaced by a flat fill.
- **3D camera:** 1st person at eye height 1.45; 3rd person / driving pulls back
  (3.2 / 4.4) with a higher eye. Dusk-to-night lighting follows `worldTimeMin`.

## New boot-suite tests (section 2, node-runnable)

6. **Save/load round-trip** — build a checkpoint, make a save bundle,
   `verifySaveBundle` passes, restore from it, state matches the checkpoint
   exactly; then tamper the bundle's state cash and confirm `verifySaveBundle`
   rejects it.
7. **Vehicle transitions through propose** — VEHICLE_ENTER (within range)
   allowed and sets inCar; VEHICLE_MOVE commits the car position; VEHICLE_EXIT
   allowed and clears inCar; a VEHICLE_MOVE with an out-of-bounds step is
   rejected (plus a too-far ENTER rejection and an over-speed rejection).
8. **Quarantine null safety** — on a FRESH core with no checkpoints,
   `phoenixRecover()` returns `{ok: false}` cleanly with no exception (reason
   `NO_CERTIFIED_CHECKPOINT`); `propose()` while quarantined (non-PHOENIX type)
   is rejected with `SYSTEM_QUARANTINED`, not thrown.

No existing test was weakened or removed; the boot suite's existing expectations
stay (cash 140 in the recovery test).

## Verification (run, exact results)

1. `node --check` on the extracted inlined Three.js block: **OK**
   (`THREE_SYNTAX_OK`).
2. `node --check` on the extracted game script: **OK** (`GAME_SYNTAX_OK`).
3. Sections 1–2 run in node — **all 8 tests PASS, exit 0**:
   ```
   PASS: Genesis checkpoint #1 certified
   PASS: Airlock blocked replay & unknown field
   PASS: Validate blocked overdraft & mission regression
   PASS: Pre-restore check rejected tampered checkpoint
   PASS: Phoenix Quarantine -> Restore -> PHOENIX_RESTORE receipt -> Post-restore verify
   PASS: Save/load round-trip certified (bundle verified, exact restore, tamper rejected)
   PASS: Vehicle enter/move/exit governed by propose (range, step & speed bounds enforced)
   PASS: Quarantine null safety (empty-core recovery fails cleanly, quarantined propose rejected)
   SUITE DONE: 8 tests
   ```
4. HTML element check — each present exactly once: `start-modal`,
   `btn-start-2d`, `btn-start-vr`, canvas `#c`, canvas `#c-vr`, `btn-car`,
   `btn-vr`, `btn-recenter`, `btn-cam`, `btn-save`, `btn-phoenix`, `btn-spine`,
   `dialogue-box`, `audit-drawer`, `audit-status`, `audit-log`, `#toast`,
   `#touch-stick`, `#touch-e`, `drive-txt`.
5. **Final file: 1,803 lines, 681,626 bytes.** Three.js **inlined** (not CDN).

## What was NOT done / not verified

- **The 3D/VR rendering itself cannot be verified in node.** The Three.js world,
  driving view, stereo warp, and gyro head tracking have no node verification —
  **the Droid on-device test is their verification.** (Same status as Demo 0.6's
  device test: run it on the phone, report lowest/typical FPS, stutters, heat,
  crashes/freezes.)
- **Content unchanged (out of scope, per task):** still the parallel-prototype
  content — $140 start, one unnamed player, Don Mateo check-in mission, six
  NPCs, five shops. No Marcus/Renee, no $500 start, no Rosa's errand. The locked
  $500/Marcus/Renee/Rosa content is still an open integration job for the real
  demo.
- **Demo 0.9.2 living-world systems NOT built here:** rumors/hearsay, shop
  economy, AVA read-only interface, NPC memory. This merge is rendering +
  driving + VR + governed vehicle state + certified saves only — a jump past the
  locked 0.9.2 milestone on the rendering axis, not the simulation axis.
- **No push, deploy, or install.** Nothing left the workspace.
- **Core hash (fnv1a64), provisioned key string, and existing grants unchanged**
  — extended only (PLAYER grant gained VEHICLE_ENTER/EXIT/MOVE).

## Watch items for the Droid test

- Spine growth during look drags is now bounded by the 0.15s TURN commits, but
  driving + NPC_MOVE + CLOCK_TICK still append receipts continuously; watch the
  receipt count in the audit drawer over a long session.
- VR stereo + barrel distortion is the fragment's `drawWarpedEye` (36 strips,
  k = 0.14); IPD is fixed at 0.08 with no settings UI yet (0.9.2 spec calls for
  configurable IPD + barrel compensation).
- The `saveToStorage` key is new (`trenches_demo_1_0_save_v1`); no 0.8 saves
  exist to migrate, and none were expected.
- The raycast fallback runs when `THREE` is undefined or WebGL init throws;
  `initThreeWorld` catches init failures and sets `threeReady = false`.
