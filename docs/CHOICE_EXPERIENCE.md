# Choice Experience Engine

## Purpose

Every consequential player choice contributes to the character's development. The system tracks practiced skills and independent behavioral tendencies rather than collapsing a person into a single good/evil or morality score.

## Initial skill tracks

Combat, Fitness, Driving, Work, Negotiation, Survival, Caretaking, Craftsmanship, and Street Knowledge.

## Independent character tendencies

Courage, Caution, Empathy, Discipline, and Impulsivity are separate bounded values. They are not mutually exclusive and do not determine a moral alignment.

## Event contract

A choice produces a `ChoiceExperienceEvent` with a stable event ID, character ID, logical simulation tick, choice ID, skill, XP award, and bounded trait deltas. The authoritative consequence gate must accept the gameplay consequence before the game calls `CharacterExperience.ApplyCommitted`.

- Rejected or merely proposed choices award nothing.
- Replaying an accepted event ID does not award experience twice.
- An event for another character is rejected.
- Skill level is derived as level 1 plus one level per 100 XP.
- The event history is append-only through this API; durable persistence and cryptographic integrity are future work.

## Design boundary

The initial engine is a domain prototype. It does not yet connect to a Unity scene, save file, SB688/SB689 production gate, NPC relationship model, or UI. Choice-to-XP tuning must be authored per action and tested for exploits such as repetitive farming.
