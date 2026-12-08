# Trenches repo upload — manifest (2026-12-08)

Staged for upload to **jgaos2026-gif / Welcome-to-the-trenches** (public).
Prepared by the coordinator; NOTHING has been pushed. The upload itself
goes through the main agent's browser afterwards.

## Pics — `pics/` (9 files; a 10th was removed — see correction above)

| # | File | What it shows | Bug evidenced |
|---|---|---|---|
| 1 | ~~1000004541_47_35c6.jpg~~ — **REMOVED from this package (see correction below)** | The file on disk under this name is a GitHub screenshot of the Titan-game-engine- repo page (01:51 CST), NOT the inventory shot. The inventory screenshot from John's 01:59 batch has **no file on disk** — its filename collided with the earlier Titan screenshot. The inventory shot exists only in the chat display and in the playtest note's description. | **P1 — NOT FIXED in this codebase** (see FIXES.md). The staged copy was removed from `pics/` because it is a Titan-repo screenshot, not Trenches material. |

**Correction (Dec 8, coordinator):** the package holds **9 pics, not 10**.
The tenth file (`1000004541_47_35c6.jpg`, the Titan repo screenshot)
was staged by mistake under the playtest batch's first filename and
has been removed. The inventory screenshot (P1 evidence) has no file
on disk; do not upload a Titan screenshot to the Trenches repo.
Shots 1–3 (mobile) are a **different build** from this v1.1.1 source
(MAP/BAG buttons, MARCUS $15 / REP / FEAR / ENERGY HUD — none of
that exists in `hud.gd`); shots 4, 5, 7 (desktop) match this codebase.
| 2 | 1000004378_49_mob7.jpg (48,342 B) | Mobile, LITTLE VILLAGE map open (Taqueria Rosa, Tony's Auto, Little Village Arch, Mr. Johnson, Golden Gym). DAY 1 09:47. | None — map works. |
| 3 | 1000004377_50_mhll.jpg (55,941 B) | Mobile, "WELCOME TO THE TRENCHES" intro card, West 26th Street. DAY 1 09:38. | None — intro works. |
| 4 | 1000004338_51_vve1.jpg (215,373 B) | Desktop, Ch1 The Payphone, 2015-06-01 08:44. Mission "Pass through the gate." Right-side menu cut off at screen edge. | **P3** — action menu clipped past the right edge. |
| 5 | 1000004336_52_su6j.jpg (360,462 B) | Desktop, street view, 08:29. NPCs on sidewalk. "Kedzie Ave" sign text over "Boss kings" label. | **P2** — floating-label overlap. |
| 6 | 1000004269_53_g36l.jpg (346,756 B) | "CHICAGO BARRIOS" marketing poster (art, not gameplay). | None — art. |
| 7 | 1000004220_54_2a9k.jpg (233,995 B) | Desktop, dusk street, 08:00. "Shopper" label over "Don Man". Pause menu open. | **P2** — floating-label overlap. |
| 8 | 1000003791_55_6xkw.jpg (164,073 B) | Mobile, Demo 0.5 first-person. MARCUS $35. "Rosa texted you — open PHONE (C)." | None — phone objective fires. |
| 9 | 1000003798_56_3qg1.png (329,628 B) | "BCT SOVEREIGN GAME ENGINE" infographic (Gemini Notebook). SB688 spine, Hot/Warm/Cold memory, ABC × XYZ, "60 FPS". | None — art. **DUPLICATE: byte-identical (md5 6123880160777d250c86b0fc11612bdc) to `bct-sovereign-game-engine-infographic-2026-12-03.png` already in the goal files and already uploaded to the demo branch Dec 3.** Included because John re-sent it in this batch; do not upload twice — if it is already in the repo, skip it. The "60 FPS" is a claim, not a measured result. |
| 10 | 1000003702_57_6a03.jpg (238,552 B) | "WELCOME TO THE TRENCHES CHICAGO BARRIOS" poster, Universal Braid, "By JOHN ARENZ, JGA ENTERTAINMENT". | None — art. **DUPLICATE: byte-identical (md5 dd66b77c3702aad12a291cfee1822567) to `1000003702_3_llc3.jpg`, the v1.0 start poster already in `~/workspace/user/files/`.** Included because John re-sent it; check whether it is already in the repo before uploading. |

Playtest record for this batch:
`~/workspace/goals/welcome-to-the-trenches-vr/files/playtest-2026-12-08-john-phone-desktop.md`

## Fixes — P1, P2, P3 (micro-patch)

The fixed source files are listed in `FIXES.md` once the fix worker
reports (pending at the time this manifest was written). The fixes
themselves are in the live project
`~/workspace/goals/welcome-to-the-trenches-vr/files/trenches-godot/`.
Backup (pre-fix) is taken by the fix worker; its path is recorded in
`FIXES.md`.

Recommended next version: **v1.1.2** (recommendation only — no version
strings were changed, no APK renamed).

## Connection doc

`docs/TITAN_CONNECTION.md` — the separate-but-connected link between
this repo and the TITAN engine repo. Links + a version pin only. No
engine code copied here, no game code copied there.

## Branch recommendation

**Recommended: `main`.** The v1.1.1 Godot source does NOT live on any
branch yet — the workspace project is not a git repo and neither build
report records a push of the Godot source. The demo branch
(`feature/little-village-demo-v02`) holds the Dec 3 HTML demos + docs +
infographic only. The Godot project is the real, shippable game, so it
belongs on the canonical branch. The pics + connection doc + fixed
source go together as the first Godot-source commit on `main`.

**Caveat (must be checked before uploading):** the current contents of
`main` were NOT verified from here (no browser access in this job).
The uploader must confirm what is on `main` first — if `main` holds
older demo material that this commit would clobber, use the demo
branch instead and say so. Do not overwrite anything blind.

## Commit message draft

```
Playtest fixes (v1.1.2): label overlap, desktop menu clip

- P2: NPC name labels and street/sign labels no longer draw on top
  of each other (names on their own layer; signs pulled in front of
  the shopfront face).
- P3: desktop right-side action menu fits inside the viewport
  (content-measured pinning, 8 px margins).
- P1 (inventory BBCode) NOT fixed here: the bug is in a different
  mobile build whose source is not in this repo — see FIXES.md.

Playtest evidence: pics/ (John's Dec 8 phone + desktop screenshots).
Connection: docs/TITAN_CONNECTION.md links this game to the TITAN
engine repo (separate but connected; Trenches is Clip Brick 1).
```

## Upload checklist (for the browser step)

1. Confirm what is on `main` (see caveat above).
2. Upload the fixed source files (list in `FIXES.md`) + `pics/` (skip
   #9 if already in repo; check #10 against repo first) +
   `docs/TITAN_CONNECTION.md` + this manifest (or a trimmed copy).
3. Do NOT upload the APK from this job unless John asks — the APK
   decision comes after the repo step.
4. Report back the commit URL + branch used.
