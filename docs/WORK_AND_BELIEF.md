# Work, and what a resident believes

Status: shipped on main, GDScript only. 2026-12-08.

## The gap this closes

Before this, a belief changed what a resident **said** and not what they would
**hand over**. Tony opened with "you need work, you come see me" whether the block
called the player decent or dangerous. The ledger was ornamental at the only place
on the map where a belief could cost or pay money.

Now the money follows the belief.

## The shape of the decision

`scripts/work_gate.gd` returns one of four codes from the ledger:

| Code | When | Rate |
| --- | --- | --- |
| `NO_LEDGER` | a scene built without beliefs | full |
| `CLEAR` | he holds nothing against the player | full |
| `WARY_HEARSAY` | a rumour about the player is at or above the speaking floor | half |
| `REFUSED_WITNESSED_HARM` | he watched the player come on strong, and no decency of theirs came after it | none |
| `CLEARED_BY_LATER_DECENCY` | he watched the harm, and decency he saw came strictly later | full |

Two rules are the point of the file:

1. **A rumour changes the terms; only a sighting takes the work away.** Hearsay is
   what the block says. A business decision is not a vote.
2. **A refusal always names the act that reopens it, and that act is a choice in
   the same dialogue box.** Tony holds the only paid work on this map. If a no from
   him closed that door with no stated way back, a player who was once rough with
   him would be walled out of the economy with nothing to read that says why. So
   the three social choices (be respectful, keep it casual, come on strong) are
   never removed. Only the shift button goes. Closing the transaction must never
   close the conversation. The exit is the one the game already implements: be
   decent where he can see you, which writes a witnessed `player_acted_decent`
   owned by him.

Ordering is strict. Decency that came before the harm does not buy the harm back,
and a tie fails closed: at one tick there is no order to appeal to, so the harm
stands. `witness_tick()` on the ledger reports the newest live **direct
observation** only, so a rumour about kindness can never clear a sighting of harm.

`src/Trenches.Core` has no dialogue adapter and no belief-to-decision consumer, so
there is no C# mirror of the gate. Writing one would be code the suite calls and
the game never reaches. Recorded here rather than faked.

## What taking a shift does

`_take_shift` re-reads the offer instead of trusting the button that was drawn a
frame earlier. The pay goes through the same `TrenchesBCTGate` transition and
integrity record as the mission reward and the keepsake bonus, and it writes
`WORK_SHIFT_PAID`. A denied call writes `WORK_SHIFT_REFUSED` and no payment. A
shift costs four in-game hours (two real minutes at this clock) and 18 energy.
Working is not evidence of anything about the player, so it writes no belief.

## Calibration debt

Named, not solved:

- `FULL_RATE = 12.0`, `WARY_RATE = 6.0` are guesses. A clear shift is about a third
  of the first-day reward; a wary shift is half of that.
- `WARY_CONFIDENCE_FLOOR = 0.35` is inherited from `GREETING_CONFIDENCE_FLOOR`; the
  same guess is now deciding money, which makes the guess more expensive.
- `SHIFT_MINUTES = 240` bound the money faucet instead of a per-day flag, which
  would need stored state that can go stale. Nothing has measured whether eight
  real minutes per shift reads as work or as a cooldown.
- `SHIFT_ENERGY = 18.0` moves a number nothing reads. Energy has no rule yet, so
  this is a visible cost, not a real one.

## Proof

`tests/run_tests.gd`: 177 checks, 0 failures (was 154). Six mutations, each one
restoring the file afterwards:

| Mutation | Result |
| --- | --- |
| ordering ignored, any decency clears the harm | 3 red |
| wary shift pays the full rate | 1 red |
| refusal never fires (hearsay read as a sighting) | 9 red |
| the dialogue always offers the shift | 1 red |
| the pay does not re-read the offer | 1 red |
| `witness_tick` counts hearsay as a witness | 1 red |

The fifth mutation survived the first version of the test. The balance check could
never fail, because a refused shift carries a rate of zero and zero changes no
balance. The proof moved to the record: a denied call must be written down as a
refusal and never as a payment, and that version goes red when the guard is cut.
A green check that cannot go red is decoration, including when I wrote it.
