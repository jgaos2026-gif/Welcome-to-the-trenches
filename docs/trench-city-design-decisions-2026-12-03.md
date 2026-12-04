# Trench City — Design decisions (decided by Rumi on John's delegation)

Decided Dec 3, 2026. John's words: "Do what u think is best for the desired out come" and "Use bct." Source of the moves: trench-city-epic-game-design-2026-12-03.md (Epic's design guidance, researched Dec 3). This file records the decisions; the research file holds the evidence.

## The desired outcome (as understood)

A playable, believable, real-as-possible-for-free 3D phone game (Godot now, UE5 flagship later): one complete loop in a first session, jobs and money as the signature, adults-only in subject and easy in systems, local-first, single-player, $0, built by us. The decisions below serve that outcome.

## The 10 decisions — all adopted

1. **Session target: 15–20 minutes.** A first session delivers one complete loop: gate → look around → meet NPC → job → pay → corner store. Every proposed system gets asked: does it fit inside that session, or does it demand a longer commitment? Systems that demand long sessions get cut or deferred.
2. **Signature mechanic: the jobs/money loop.** Work → pay → reputation → better work → business. The consequence system (action → witness → reputation → police) supports it; it does not compete with it. This matches John's own lock: jobs/money is the differentiator from GTA.
3. **HUD and controls audited against Hodent's seven heuristics** (signs & feedback, clarity, form follows function, consistency, minimum workload, error prevention/recovery, flexibility/accessibility) — before the Godot port. The job prompt shows price AND payout together; the action button is always in the same place and always does the contextually obvious thing; controls are remappable; every error state has a visible recovery. Challenge lives in the job and the street, never in the menu.
4. **Mission 001 run through Hodent's five-step onboarding method.** List everything Mission 001 must teach (move, look, switch camera, talk to an NPC, accept a job, inspect a vehicle, repair, get paid, spend at the store, save), prioritize (movement early and shallow with dynamic tips only if the player has not already done it; the job loop deep, because it is the pillar; the payphone and Rosa's errand carry the meaning), teach by doing with context AND meaning, and never punish while teaching.
5. **"Grindy" complaints treated as perception problems first.** When a playtester says a job takes too long or pays too little, check the signs first: is the payout visible before the job, is progress visible during it, is there a sound or visual reward on completion? Re-balance the numbers only after the signs are verified. A mechanic players ignore as a default can work as an earned unlock (e.g., a faster repair technique unlocked by reputation, with fanfare).
6. **The world built in chunks; distant streets kept cheap.** Godot: stream the block, proxy distant streets, separate static from dynamic lighting, profile on the Droid. UE5 flagship (later): small cells for the dense street grid, loading range at least 2x cell size, HLOD, Data Layers, baked light for static streets and dynamic light only where the player interacts. Never load the whole neighborhood at once.
7. **UE5 flagship structured the Lyra way when its turn comes; Godot keeps one input layer.** Composition over inheritance, data-driven config, feature plugins — the clip-brick rule maps naturally onto Game Feature Plugins (features depend on core, never the reverse). In Godot the transferable rule is already locked: one shared input-action layer for touch and PS controller, rendering-specific code kept separate from design contracts.
8. **Cheap, time-boxed variants for freshness — not map overhauls.** A delivery rush hour, a night-shift job, a street event with different NPC schedules — existing streets and NPCs, no new geometry, no new core mechanic per variant. One variant per milestone at most, and only after the base loop is proven (0.8).
9. **The core loop protected.** Written down in one sentence and defended across milestones: "Walk 26th Street, find work, do the job, get paid, decide what the money is for." New bricks, streets, jobs, and consequences must serve that loop, not replace it. Anything that does not serve it goes in the backlog.
10. **Progression visible and signposted.** Ranks (New Face → Reputation → Ranks → Respect → Legacy) are visible progress, not hidden gates: the player sees where they are, what the next rank needs, and what it unlocks. Same for money goals (rent, a jacket, a business). The $500 start is a beginning with visible next steps, not a number on a screen.

## BCT — the integrity layer underneath

John: "Use bct." BCT (Braided Computational Topology; SB688 spine + evidence ledger) is the integrity layer under the design, not a feature on top of it:

- **Money (Move 2):** every money transition — job pay, purchase, rent — is a verified ledger entry: hashed, chained, evidenced. A payment is a braid-ordered checkpoint, not a mutable number.
- **Progression (Move 10):** ranks are computed from verified evidence in the ledger, not from a counter anyone can edit. The player can see their rank and next rank because the ledger makes it auditable.
- **Saves (Moves 1, 4, 9):** a save is verified on load. A corrupted or tampered save is caught and quarantined — it never silently becomes trusted. The session ends with a verified save, not just a written file.
- **HUD (Move 3):** money and rank shown on the HUD read the verified state, never a separate counter that can drift from the ledger.
- **Playtesting (Move 5):** the ledger gives the data — every transition is logged, so playtest notes can separate "the numbers felt wrong" from "I couldn't tell what was happening."
- **World chunks (Move 6):** each chunk's state is verified independently, the way the BCT Computer's strands are verified independently.
- **Bricks (Move 7):** the seven brick rules already include crypto verification of artifacts — that is BCT. Adding a brick never silently changes an existing one, and a variant (Move 8) is a data/config change that must not alter the ledger's rules.
- **Onboarding (Move 4):** each taught action is itself a ledger checkpoint — the player's learning is evidenced, not assumed.

AVA's role stays as locked: game intelligence (judgment, not trust). AVA may never write the Ledger, verify its own proposals, move money, set Heat/charges, open a cell, or override SB688/689/690/712.

## What stays rejected (from the research file)

Battle pass / V-Bucks monetization; seasons as removal of content; all-ages tone (Trenches is adults-only in subject — the lesson transfers as system clarity, not tone); store-first thinking (finish local first, store later). No live service, no monetization shaping the game.

## What is deferred

- Move 7's UE5 half and Move 6's UE5 half: the UE5 flagship's turn, not the Godot build.
- Move 8's variants: only after the base loop is proven at 0.8.
- Move 3's audit: a concrete job to do before the Godot port (audit the demo UI now, apply to Godot).

## Proof rule (unchanged)

No feature is "done" until its proof exists — same rule as the 0.7 checklist. Session target proof: a timed first-session playthrough on the Droid, recorded. Signature proof: a playtester describes the game in one sentence after one session ("I worked, got paid, and now I can get better work"). Onboarding proof: a new player finishes Mission 001 without a fail state that costs progress. Progression proof: a player can state their current rank, the next rank, and what it takes — without opening a menu.
