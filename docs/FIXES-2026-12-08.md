# Trenches P1–P3 micro-patch — FIXES (2026-12-08)

John ordered: fix the three playtest bugs AND add the pics + fixes to
the repo. This file records the fixes. **Nothing has been pushed or
uploaded.** The upload goes through the main agent's browser afterwards.

## 0. Backup (taken before any edit)

- **Path:** `~/workspace/goals/welcome-to-the-trenches-vr/files/trenches-godot-backup-2026-12-08-v111-pre-p123-fix.tar.gz`
- **Size:** 9,365,577 bytes
- **SHA-256:** `68c13bb8eb2ff2e7967f2c9517daabc114608f7a7e18bafcc73447dc3c2bdca4`
- **Excluded:** `.godot/` only (import cache; re-created by `--import`).
- **Verified:** diffing the fixed tree against the extracted backup
  shows ONLY `scripts/hud.gd`, `scripts/npc.gd`, `scripts/world.gd`
  changed, plus the new probe pair (`tests/test_p123_probe.gd` +
  `.tscn`). Nothing else differs. (Coordinator re-verified the
  backup hash and the diff independently.)

## P1 — NOT FIXED in this codebase (no fix was possible here)

**Status: open.** No code change was made for P1, and none could be.

Evidence, all checked directly (fix worker + coordinator re-check):

- `grep -rn "CARRYING"` / `"d9b879"` / `"RichTextLabel"` over the whole
  `trenches-godot/` tree (scripts + `main.tscn`): **zero hits**. There
  is no BBCode anywhere in this project. The inventory in
  `scripts/hud.gd` `open_inventory()` has only plain-`Label` headers
  (`"— Weapons —"` / `"— Items —"` via `_ptext()`).
- The shipped v1.1.1 APK was extracted and grepped: **no `CARRYING`
  string in it either**.
- The photographed mobile build is a **different build**, not this
  source: playtest shots 1–3 show MAP/BAG buttons and a MARCUS $15 /
  REP / FEAR / ENERGY HUD. This codebase has no MAP or BAG button
  (`grep -c "MAP\|BAG" scripts/hud.gd` = 0) and shows Marcus $500 /
  Renee $500. The desktop shots (4, 5, 7) DO match this codebase.
- The evidence file itself is wrong on disk: the file named
  `1000004541_47_35c6.jpg` (86,822 B, sha256 `5ce797ca…`) is a
  **GitHub screenshot of the Titan-game-engine- repo page** (01:51
  CST), not the inventory screenshot. The inventory image from John's
  01:59 batch has **no file on disk** — its filename collided with the
  earlier Titan screenshot. The inventory shot exists only in the chat
  display and in the playtest note's description.
- Also checked: the HTML demo and the desktop streaming binaries —
  no `d9b879` / `CARRYING` header there either.

**What was done instead:** the new probe (`tests/test_p123_probe.gd`)
opens the inventory headlessly after New game and asserts no
inventory label contains `[` — it passes, pinning that this codebase
stays BBCode-free.

**What P1 needs:** the source of the build that produced playtest
shots 1–3 (the mobile build with MAP/BAG buttons). That source is not
in this workspace. John needs to say which build that is, or send its
source, before P1 can be fixed.

## P2 — Floating-label overlap (FIXED)

Root cause: NPC name labels sat at y=2.25 while street signs sit at
y=2.6 (only 0.35 m apart, labels ~0.5 m tall), and Don Mateo spawns
at (-20, 0, 7.5) directly under the W 26th St sign. Also found: the
street-name labels at z=±7.2 sat 0.2 m **behind** the shopfront face
plane (z=±7.0), so the building swallowed their outer characters
("W 26…").

### `scripts/npc.gd`, `setup()` (lines ~174–183)

Before:
```gdscript
_label.position = Vector3(0, 2.25, 0)
```
After:
```gdscript
# Name label. P2: names sit on their own layer above the street-sign
# band (y 2.6) so a name never draws over a sign; the +0.6 stagger
# on odd-hash ids keeps two neighbouring NPCs' names apart too.
var label_y := 3.3 + (0.6 if abs(hash(npc_id)) % 2 == 1 else 0.0)
_label.position = Vector3(0, label_y, 0)
```
Names now at y 3.3 / 3.9; business signs are at y ≥ 6.1, so no new
collision there.

### `scripts/world.gd` — street signs + poles pulled 1.4 m toward the road

- Line 238/242: pole `Vector3(-20, 1.2, -7.2)` → `(-20, 1.2, -5.8)`;
  `"S Kedzie Ave"` `(-20, 2.6, -7.2)` → `(-20, 2.6, -5.8)`.
- Lines 290–293: both `"W 26th St"` signs and poles, z `7.2` → `5.8`
  (x=-20 and x=40).

## P3 — Desktop action menu clipped (FIXED)

Root cause, measured live (not assumed): the old
`position = Vector2(-140, -340)` assumed a 140 px-wide, 340 px-tall
column, but the real column is **235 px wide** (the radio label's text
forces it) and **854 px tall** (live buttons are 56 px tall, not 44 —
the theme's intrinsic height beats `_btn()`'s `(120, 44)` minimum).
So it overflowed the right edge *and* the bottom. Anchoring alone
cannot fix it at desktop size: the desktop canvas is 1280×720 (base
viewport, stretch `canvas_items`/`expand`), so the column must be
≤ 704 px tall. The fix pins the column *and* shrinks it to fit.

### `scripts/hud.gd`, `_build_buttons()` (lines ~270–342)

Before: `col.position = Vector2(-140, -340)`, separation 6, default
16 px button text.

After:
- No hard-coded position; separation `6` → `2`.
- 12 px font override on all 11 action buttons, Drift, the radio
  label, and both radio buttons — measured: 12 px buttons are 44 px
  tall, label 36 px tall.
- End of function: measure the column with Drift temporarily visible
  (hidden children are skipped by `get_combined_minimum_size()`, so
  measuring hidden would under-size it by one button), then pin with
  8 px margins:
```gdscript
drift_button.visible = true
var col_size := col.get_combined_minimum_size()
drift_button.visible = false
col.offset_left = -col_size.x - 8.0
col.offset_right = -8.0
col.offset_top = -col_size.y - 8.0
col.offset_bottom = -8.0
```
Resulting column is 176 × 680 px — fits 720p with room to spare, and
the offsets are content-derived so the same fix covers mobile (no
hard-coded width/height). No menu redesign; button labels and order
unchanged.

## Verification (all run live in Godot 4.3, this VM)

Fix worker's runs, then **independently re-run by the coordinator**
(same commands, same results):

| Check | Command | Result |
|---|---|---|
| Headless import | `Godot_v4.3 --headless --path . --import` | exit 0, 0 script errors |
| Logic suite | `Godot_v4.3 --headless --path . res://tests/test_scene.tscn` | **143 passed, 0 failed, exit 0**; 1,537 `Parameter "m" is null` lines — identical to the v1.1.1 baseline count |
| Menu probe | `Godot_v4.3 --headless --path . res://tests/test_menu_first_frame.tscn` | **16 passed, 0 failed, exit 0** |
| Main scene (menu only) | `Godot_v4.3 --headless --path . res://main.tscn --quit-after 5` | exit 0, 0 script errors (worker run) |
| New P2/P3 probe (kept) | `Godot_v4.3 --headless --path . res://tests/test_p123_probe.tscn` | **13 passed, 0 failed, exit 0** — column rect (1096, 592, 176×680) inside viewport with 8 px margins; content 680 ≤ 704 (720p budget); 32 NPC labels at y 3.3/3.9; street signs at y 2.6, z ±5.8/−5.5; name/sign gap 0.7 m; inventory contains no `[` text |

The probe's 4 `SCRIPT ERROR` lines are exactly the three known
pre-existing glitches (`main.gd` `local_mode`, `n.get("is_enemy", …)`,
`active_char()["health"]`) — **untouched, verified still present
verbatim** at main.gd:121, :473, :1915. No new script errors from
these changes. No version strings changed; no APK renamed.

## APK (built, signed, NOT uploaded, no share link created)

- **Path:** `~/workspace/goals/welcome-to-the-trenches-vr/files/trenches-godot-v111-p123.apk`
- **Size:** 61,186,014 bytes
- **SHA-256:** `14b0d3f1acbe624e83c4286ee129bc369c7ff3500504bbe7cd64a6969b7bac67`
  (coordinator re-verified the hash)
- **Badging (coordinator re-verified):** package `com.jga.trenches`,
  versionCode 3, versionName **1.1.1** (unchanged — no version bump),
  min SDK 21, target SDK 34, label "Welcome to the Trenches".
- **Signing:** `apksigner verify` exit 0 (worker: v1/v2/v3 true,
  1 signer; manual sign with `JAVA_HOME=/home/hatch/Android/jdk-17`,
  debug keystore, password android — same as v1.1.1).
- Existing APKs verified untouched afterwards:
  `trenches-godot.apk` still `7642e9e9…`,
  `trenches-godot-v111.apk` still `e234c69f…`.
- **Recommended next version: v1.1.2** (recommendation only; nothing
  renamed or re-versioned). The APK decision (whether John gets a
  link) comes after the repo step.

## Changed files (repo paths — what goes into the upload)

- `scripts/hud.gd` (P3)
- `scripts/npc.gd` (P2)
- `scripts/world.gd` (P2)
- `tests/test_p123_probe.gd` (NEW — kept, following the v1.1.1
  precedent of keeping the menu probe)
- `tests/test_p123_probe.tscn` (NEW)

## What could not be verified / unresolved

- **P1:** not fixable in this tree (see above). Needs the source of
  the mobile build that produced shots 1–3.
- **On-device rendering of P2/P3:** headless Godot cannot render
  pixels, so the probe checks geometry (label heights/positions,
  column rect vs viewport), not a screenshot. P2/P3 still need John's
  eyeball on the phone/desktop — same gate as before.
- **The three known glitches** (local_mode, health key, is_enemy):
  untouched by design, still present, still awaiting John's separate
  micro-fix decision.
- One incidental note: a Godot run from the extracted backup copy (no
  `.godot/`) fails with `GameData not declared` parse errors until an
  `--import` rebuilds the class cache — expected, not a defect; the
  backup itself is intact.
