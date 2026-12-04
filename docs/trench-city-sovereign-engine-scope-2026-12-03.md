# Trench City — Sovereign Engine scope (vetting + scoping, not a build)

Written Dec 3, 2026. Status: vetting and scoping only. No code was run, no game file was saved, nothing was pushed. Godot was closed Dec 3, 21:54 ("Forget godot we build ourselves soverghn") — the self-built Sovereign engine on the BCT/SB688 spine is the path. The HTML demo is the presentation layer.

Sources vetted here: the Sovereign Game Engine paste (trench-city-sovereign-game-engine-2026-12-03.md) and the read-only review of it (trench-city-sovereign-engine-review-2026-12-03.md). The review's "your game is moving to Godot's GDScript" premise is STALE and its "add it after the port plays" is moot; everything else in the review is carried forward below.

---

## 1. The canonical sb688_bct_mobius_unified module — determined

### 1A. There is one content under many names

All four numbered variants in `~/workspace/user/files/` are **byte-identical**:

| File | mtime | sha256 |
|---|---|---|
| `sb688_bct_mobius_unified_5_b4ns.py` | Nov 16 07:03 | `edf4abbdc5ebc26b668b743f7633e844732481fb0ceb2df3a3d0e3a7681c11f7` |
| `sb688_bct_mobius_unified_3_32cd.py` | Nov 19 01:51 | same |
| `sb688_bct_mobius_unified_71_l2uw.py` | Nov 24 00:29 | same |
| `sb688_bct_mobius_unified_8_u727.py` | Nov 24 14:55 | same |

1,666 lines, 65,483 bytes, MD5 `07fd68d426cb38c6d5be1365d0406c17`. The numeric suffixes are upload stamps, not versions — no variant is newer in content. `py_compile` passes (syntax only; nothing executed).

The same bytes also appear as `sb688_bct_mobius_prod.py` in five places: `~/workspace/bct/quantum-silence-mesh-spine/` (Nov 16 07:07), `~/workspace/talent-agent-plus-round3/spine/` (Nov 16 11:15), `~/workspace/jays-graphic-arts-store-round3/spine/` (Nov 16 11:15), `~/workspace/bct-all/spine/` (Nov 17 05:32), `~/workspace/bct-all/spine/quantum-silence-mesh/` (Nov 17 05:29).

**Canonical determination:** the content is `sha256:edf4abbdc5…`; the working file path is `~/workspace/bct/quantum-silence-mesh-spine/sb688_bct_mobius_prod.py` — that is the import name consumers expect. Use that path; stop proliferating numbered copies. The latest upload (`_8_u727.py`, Nov 24 14:55) is the freshest copy of the same bytes, not a newer version.

### 1B. Lineage caveat — canonical by elimination, not by confirmation

`~/workspace/bct/quantum-silence-mesh-spine/NOTES.md:51,63` records that the prod-named copy is the "canonical candidate by elimination" (the QSM spine and its test import `sb688_bct_mobius_prod`, so placing the file under that name is the minimal change) — BUT that the spine and its test were written against a different (newer or divergent) inner module, and the true prod module is "still not in hand." That caveat is about the QSM spine's import expectations, not about this module's content. It means: the unified content is the closest available core, not a confirmed drop-in for every consumer. Do not paper over API differences by editing either side unilaterally — that is John's call.

### 1C. The sibling module is different — do not confuse them

`sb688_bct_full_*.py` (516 lines, sha256 `c7832b3e…`, all three copies identical) is a **different, simpler spine**: 4 env keys, `set(key, value)` with no origin/section/artifact parameters, no `MobiusGate` at all (grep count 0), no `require_mobius_egress`. All test files in the workspace (`test_sb688_bct_full-1_6_dxvg.py`, `test_sb688_bct_full_7_3a28.py`, `test_sb688_bct_full-1_4_ootk.py`) import `sb688_bct_full` — **no test file anywhere imports the unified module**. The module the paste depends on has zero test coverage in the workspace. That is why the four open tests (§4) come before any wiring.

---

## 2. Verification of the pasted sovereign_game.py against the canonical module

Reference copy used: `sb688_bct_mobius_unified_8_u727.py` (identical bytes to all others). Checked by reading the module, not by running anything.

### 2A. Imports — all five exist

| Imported name | In module | Location |
|---|---|---|
| `AdmissionRejectedError` | YES | line 70, subclass of `IntegrityError` |
| `IntegrityError` | YES | line 66 |
| `MobiusGate` | YES | line 197 |
| `SB688BCT` | YES | line 573 |
| `initialize_anchor` | YES | line 1587, module-level |

### 2B. Methods and attributes used — all exist, signatures match

| Paste usage | Module | Verdict |
|---|---|---|
| `MobiusGate(egress_signing_key, admin_recert_key, granted_sources, capabilities)` | `__init__` takes exactly those four (plus optional `max_clock_skew_ns`, `max_seen_nonces`) | MATCH |
| `MobiusGate.sign_ingress(source_id, source_key, target_action, claims, data)` | `@staticmethod`, same five required params (plus optional `nonce`, `timestamp_ns`), returns `IngressPayload` | MATCH |
| `gate.process_loop(ingress)` unpacked as `ok, status, artifact, incident` | returns `Tuple[bool, str, Optional[PurifiedEgressArtifact], Optional[Dict]]` | MATCH |
| `artifact.purified_data.get("dx", 0)` | `PurifiedEgressArtifact.purified_data: Dict[str, Any]` | MATCH |
| `SB688BCT(db_path, external_checkpoint_path, mobius_gate, require_mobius_egress=True)` | `__init__` takes all four (plus defaults) | MATCH |
| `spine.set(key, value, origin="system_bootstrap", section="S2")` | `set(key, value, *, origin="operator", taint_labels=(), section=None, mobius_artifact=None)` | MATCH — and the bootstrap path works: `verify_proposal` line 759 exempts `origin == "system_bootstrap"` from the Möbius-artifact requirement |
| `spine.set(key, value, section="S1", mobius_artifact=artifact)` | same signature | MATCH |
| `spine.get("S2.player")` | `get(key, default=None)` | MATCH |
| `spine.create_section_capsule("S2", tier="WARM")`, then `capsule['manifest']['capsule_id']` | `(section, tier="WARM") -> dict`; manifest contains `capsule_id` (plus `section`, `tier`, `sequence`, `section_sequence`, `parent_event_hash`, `item_count`, `merkle_root`, `nonce`, `ciphertext_sha256`, `created_ns`) | MATCH |
| `spine.isolate_section("S2", reason)` | `(section, reason) -> list[str]`; cascades to dependent sections | MATCH |
| `spine.authorize_section_setback(capsule, reason)` | `(capsule: dict, reason: str) -> dict` | MATCH |
| `spine.restore_section_from_capsule(capsule, setback_auth)` | `(capsule: dict, setback_auth: dict \| None = None) -> int` | MATCH |
| `gate.manual_recertify(admin_key)` | `(admin_key: bytes) -> bool` | MATCH |
| `initialize_anchor(db_path, anchor_path)` | `(db_path: str, external_checkpoint_path: str)`; `atomic_write` creates parent dirs, so the `external_anchor/` path works on first run; raises if the DB already exists and is non-empty | MATCH |
| `spine.sequence`, `spine.last_hash`, `spine.isolated_sections`, `spine.close()` | all exist (`sequence = 0`, `last_hash = "0"*64`, `isolated_sections = {}`, `close()` at line 1582) | MATCH |
| Six env keys (`SB688_MASTER_KEY`, `SB688_WITNESS_KEY`, `BCT_ENCRYPTION_KEY`, `BCT_EXTERNAL_CHECKPOINT_KEY`, `BCT_GATE_KEY`, `MOBIUS_ADMIN_RECERT_KEY`); paste generates all six if missing; egress key derived as `sha256(gate_key + b"-MOBIUS-EGRESS")` | module loads exactly those six, requires all six distinct, and derives its default egress key the identical way | MATCH |
| Sections `"S1"`, `"S2"` | `VALID_SECTIONS = {S1..S7}` | MATCH |

**Result: zero API mismatches.** Every imported name and every used method exists with a matching signature. The paste is API-compatible with the canonical module. Its problems are behavioral and design-level, not signature-level (§3).

### 2C. Code-level answers to the review's open questions (evidence, not output)

These come from reading the module. The four tests (§4) are still owed — no execution was done — so the items stay formally OPEN, but the code points one way:

- **Artifact reuse (review point 5):** `verify_egress_artifact` recomputes the MAC over the artifact fields and compares — there is **no used-artifact registry, no expiry, no nonce on the artifact**. The gate's nonce tracking applies to *ingress* payloads only. The `mobius_receipt` is recorded in proposals but never checked for reuse. **Code indication: approvals are reusable** — one artifact can authorize an unbounded number of commits. The reuse test is still owed to confirm it by output.
- **Cheat test (point 1):** the airlock *would* catch the cheat payload — `_deep_inversion_check` rejects `"overwrite"` (in `DESTRUCTIVE_KEYS`) and `auth_level: root` — and it runs before the step check. But the test still proves nothing: the step check (`|dx|+|dy| != 1`) would reject the same payload with the same exception type. Non-discriminating either way.
- **Non-atomic claim (point 4):** confirmed at API level — there is **no multi-key atomic transaction API** in the module; `admit_certified` is per-proposal. Two `set()` calls are two sequences, two certifications.
- **Restore scope (point 2):** confirmed — `restore_section_from_capsule` restores only the capsule's section and pops only that section from `isolated_sections`. There is **no authorized un-isolate / re-open API** for cascade victims.

---

## 3. The review's findings, folded in

All seven findings are accepted. Each is marked confirmed-by-code or open-until-output.

1. **Cheat test can't fail — CONFIRMED (design flaw in the demo).** Payload `dx=0, dy=0` is doubly invalid; the airlock and the step check both reject it with the same exception. The printed "BLOCKED & QUARANTINED" appears either way. OPEN until the legal-move-with-root test runs (§4, test 1).
2. **Restore can strand the relic — CONFIRMED.** Capsule rolls back only S2 (player: relic and 500 gold removed); S1 (world) still says claimed, so it can't be claimed again. Sharper edge found in vetting: `isolate_section("S2")` cascades to S1 *and S3* (S1 and S3 both depend on S2 per `SECTION_DEPENDENCIES`), so after the restore S1 and S3 stay isolated.
3. **Bypasses its own governance — CONFIRMED, and load-bearing.** `isolated_sections.pop("S1", None)` edits internal state with no authorization. Without it, the demo's final `render_board()` would raise `AdmissionRejectedError` (S1 read blocked while isolated). It is also incomplete: S3 stays isolated silently — nothing in the demo ever reads S3, so nobody notices.
4. **Relic claim isn't atomic — CONFIRMED.** World and player committed in two separate calls; a failure between them loses the relic with no reward. No grouping API exists in the module. OPEN until the second-commit-fails test runs (§4, test 3).
5. **One approval used twice — CODE INDICATION: REUSABLE.** `verify_egress_artifact` is MAC-only; no single-use enforcement. OPEN until the reuse test runs (§4, test 4).
6. **Game rules sit outside the pipeline — CONFIRMED.** Wall/bounds checks run in `submit_turn`; `spine.set` is never given them. Bootstrap `set` accepts the origin string `"system_bootstrap"` with no approval — the exemption at line 759 is by string alone.
7. **Claims go untested — CONFIRMED.** The demo never tries a wall, a replayed move, or a rolled-back save, and never actually corrupts data. No test file in the workspace imports the unified module at all (§1C).

**The bigger limit (accepted):** offline, the keys and the rules run on the player's own device. Someone who controls the process can reach both. This detects altered or rolled-back saves (depending on where keys and the anchor live) but **cannot make the game cheat-proof**. The honest guarantee is detection, not prevention. The external anchor is only as independent as its storage — on a single offline device there is no truly independent anchor.

**Verdict (accepted): don't wire it in as written; protect saves and money transactions only.** The review's Godot premise ("add it after the port plays") is stale and moot — Godot is closed; the Sovereign self-build is the path. The verdict itself stands unchanged.

---

## 4. The four open tests (owed before any wiring)

Run against the canonical module (§1A), with the paste's demo as the harness — read-only until these pass. Points 1, 4, 5 stay open until their output is seen.

1. **Legal move with `auth_level: root` — must be refused by the airlock.** Send `game_move` with a legal step (`dx=1, dy=0`) plus `auth_level: root`. Expected: rejected at `process_loop` (inversion check), never reaching the step check. This is the only test that isolates the airlock.
2. **Claim, restore, then claim again.** Claim the relic, capsule S2, corrupt/isolate S2, restore, then claim again. Expected under the current code: second claim fails (S1 still says claimed) — documents finding 2. A fixed engine must make this succeed or explicitly define the stranded-relic rule.
3. **Make the second commit of a claim fail.** Force the S2 `set()` to fail after the S1 `set()` succeeds (e.g., isolate S2 between the two calls). Expected under the current code: inconsistent state (world claimed, player unrewarded) — documents finding 4. A fixed engine must commit both sides atomically or roll both back.
4. **Reuse one artifact twice.** Pass the same `PurifiedEgressArtifact` to two `set()` calls. Expected from the code: both succeed (MAC-only verify). Confirms or refutes the reuse indication in §2C.

---

## 5. Scope: what the Sovereign engine is for Trenches

### 5A. What the spine governs — and what it does not

**Governed (committed transitions, verified before they become trusted):**
- **Money** — job pay, purchases, rent, fines. A gold delta must match a job/loot table; a payment is one verified ledger entry, not a mutable number.
- **Ranks** — computed from verified evidence in the ledger, not from a counter. The player sees current rank, next rank, and what it takes because the ledger makes it auditable.
- **Mission completion** — accepting, completing, and paying out a mission are checkpoint transitions in the ledger (braid-ordered, like the eight crossings in the Field Engine packet).
- **Saves** — a save is verified on load. A corrupted or tampered save is caught and quarantined, never silently trusted. Restore goes through an authorized capsule path, never a dict pop.

**NOT governed (stays in the presentation layer, at the 30 FPS budget):**
- Movement, collision, physics, rendering, NPC ticks, input handling. No per-tick certification, no encryption or database write per frame — the cost is unmeasured and a phone has a frame budget to meet. The spine sees only *committed transitions* (job paid, item bought, rank earned, save written), never raw ticks.

This is the design already locked in `trench-city-design-decisions-2026-12-03.md` (BCT as the integrity layer). The paste's per-turn airlock-plus-3-cert pipeline is the right *shape* for transitions and the wrong *placement* for ticks.

### 5B. Runtime and presentation

- **Presentation: the HTML demo.** It already exists (Space `welcome-to-the-trenches-demo-0-2`; Demo 0.6 + photo-real builds). It is the game the player sees and touches. Its current save is `localStorage`, which breaks on `file://` Android and needs a hosted page — the save governor replaces that.
- **Spine: the canonical Python module** (§1A). It stays Python. There is no GDScript, no engine, no port. The module is the reference implementation and the test oracle.
- **Bridge: a JSON transition contract.** The governed transitions are defined as data, not as engine code: `MONEY_PAY`, `MONEY_SPEND`, `RANK_EARN`, `MISSION_COMPLETE`, `SAVE_WRITE`, `SAVE_LOAD` — each with its invariants (gold delta matches a job/loot table; rank advances only on verified evidence; save load verifies chain + anchor). The contract is the shared design language between the Python spine and whatever runs on the device.
- **On the Droid:** Python does not run on the phone, so the shipped governor is a JS implementation of the same contract inside the demo/app, verified against the Python oracle. The Python spine is the spec and the proof; the JS governor is the ship shape. Do not claim the JS governor is the spine — it is a mirror, verified against the oracle by test.

### 5C. Keys and the offline limit

- Six env keys in the module. For the game they must be generated **once per install** and stored in app-private storage — never regenerated per launch (regeneration would invalidate the ledger and anchor), never logged, never shipped in the code.
- The paste's `_bootstrap_keys` (generate-if-missing) is acceptable for a demo harness only. A shipped game needs a real key lifecycle: generate once, store securely, back up the anchor separately.
- Offline limit restated: detection, not prevention. A player who controls the device can eventually reach keys and rules. The spine makes tampering *evident* (altered save fails closed, rolled-back save fails the anchor check); it does not make it *impossible*.

---

## 6. What to build first (ordered)

1. **Pin the canonical core.** One working copy at `~/workspace/bct/quantum-silence-mesh-spine/sb688_bct_mobius_prod.py` (content `sha256:edf4abbd…`). Stop proliferating numbered copies. Record the hash in the build notes.
2. **Run the four tests (§4)** against the canonical module. They close points 1, 4, 5 and document findings 2 and 3 by output. Nothing gets wired until they pass or the fixes land.
3. **Write the transition contract (JSON).** The six governed transitions and their invariants. This is the design contract the demo and the spine both implement.
4. **Build the save governor first** (smallest surface, highest value): save/load through the spine with capsule + anchor; tampered save fails closed into quarantine; restore through an authorized path. This replaces the demo's `localStorage` save.
5. **Build the money governor next:** job pay and purchases as atomic multi-key transitions — one transition covering both sides of a payment, or a two-phase commit with rollback. This is the fix for finding 4, done by design.
6. **Then ranks and mission completion** on the same pattern.
7. **Then the JS governor** in the demo implementing the contract, verified against the Python oracle.
8. **Explicitly NOT in this build:** per-tick certification; movement/physics through the spine; the paste's demo saved as a game file; running the paste as written.

## 7. Fix-before-wiring list (from the findings)

- **Atomic claims:** one transition per multi-side change (world + player together), or two-phase commit with rollback. No two-call claims.
- **Authorized re-open:** a real procedure for clearing isolation on cascade victims (restore each affected section from its own capsule with setback auth, or a verified health re-check that clears isolation). No dict pops on internal state.
- **Artifact single-use (or an explicit reuse policy):** either the spine records used artifact receipts and refuses replays, or the design states in writing that artifacts are reusable within a turn and bounds what one artifact may authorize. Silent reuse is not an option.
- **Rules inside the pipeline:** game invariants (walls, bounds, gold-delta tables) as spine-side validators attached to the transition, not only as checks in the caller. The spine must refuse an illegal transition even if the caller forgets to check.
- **Bootstrap approval:** `system_bootstrap` origin must require an operator approval record, not just a string. The line-759 exemption is a hole as written.
- **Real tests:** wall, replay, rollback, and genuine corruption tests — not just the happy path. The four tests in §4 are the minimum.
