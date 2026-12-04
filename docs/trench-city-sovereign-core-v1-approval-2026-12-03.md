# Trench City — Sovereign Game Core v1.0 approval (filed verbatim)

Filed verbatim from John's paste, Dec 3, 2026. Source: pasted by John ("Worked for 29s" — appears ChatGPT-generated); John's own word at the top is "Approved." This is John's approval: the Sovereign Game Core is now the architectural foundation for Welcome to the Trenches: Chicago Barrios. Rumi's note: this re-affirms UE5 as the full-game destination and the Android-first prototype as the first playable target (Godot stays closed). The five engineering rules are locked by John. The SB689 correction is a durable status fact.

---

Approved. Sovereign Game Core is now the architectural foundation for Welcome to the Trenches: Chicago Barrios.

We're keeping the name, the 2015 Little Village setting, the UE5 full-game target, and the Android-first playable development path.

One governing principle:

> The game can be chaotic. Its trusted state cannot be.

We're not building a dungeon with Chicago painted on it. We're building an open-world game with a governed simulation underneath.

### Sovereign Game Core v1.0: build specification

Core architecture

Authorized

PLAYER / NPC / WORLD INPUT

Untrusted simulation requests

MÖBIUS AIRLOCK

Admission, authentication, replay protection

VERIFY

Integrity

VALIDATE

Rules

CERTIFY

Evidence

SB688 / BCT SPINE

Authoritative game state and evidence ledger

PHOENIX RECOVERY

Quarantine · Restore · Reverify · Re-enter

This follows your BCT technical orientation: distinct strands, controlled crossings, independent checking, evidence preservation and verified recovery.

### The game systems we are building

| System             | Responsibility                         |
| ------------------ | -------------------------------------- |
| World Engine       | Chicago streets, buildings, interiors  |
| Character Engine   | Player, NPCs, relationships            |
| Mission Engine     | Stories, objectives, branching choices |
| Combat Engine      | Weapons, damage, health, AI            |
| Economy Engine     | Cash, inventory, businesses            |
| Persistence Engine | Saves, checkpoints, progression        |
| Sovereign Core     | Trust, integrity, admission, recovery  |
| Android Client     | Touch, controller, mobile performance  |

### First development milestones

* Sovereign Core: Replace the dungeon-specific rules with reusable game-state transitions.

* World simulation: Add player movement, NPC state, collisions and interactions.

* Mission framework: Make missions governed state transitions.

* Persistence: Certified saves, inventory and progression.

* Recovery: Phoenix checkpoint restoration with evidence.

* Integration: Connect the playable Android demo and the eventual UE5 world.

### Five engineering rules I am locking in

* No randomly regenerated production keys.

* No game subsystem writes directly around the spine.

* No unverified save becomes authoritative.

* No recovery without checkpoint verification and post-restore verification.

* No claiming features are proven until tests demonstrate them.

These are consistent with the BCT testing doctrine, particularly its emphasis on zero silent trust escapes and adversarial testing.

One important correction: The uploaded SB689 architecture document describes some persistence and monitoring capabilities as future enhancements, not established production behavior. We will not quietly promote those descriptions into proven capabilities.

### Our immediate target

Next milestone: playable 26th Street

A living neighborhood, not another grid:

* First-person and third-person camera modes.

* Photo-realistic hybrid visuals.

* Walkable streets and storefronts.

* Persistent NPCs.

* Interactive interiors.

* Mission and dialogue systems.

* Mobile touch and PlayStation controller support.

The Android-first prototype remains the first playable target. UE5 remains the full-game destination.

The next actual operation is to integrate the Sovereign Core into the existing game prototype without destroying the working baseline. Then we test each subsystem independently before connecting them.

We're building the game first, but we're building its foundation so it can grow without its own systems turning against it.
