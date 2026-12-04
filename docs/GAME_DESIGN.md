# Game Design: Welcome to the Trenches: Chicago Barrios

## Identity and setting

- **Title:** Welcome to the Trenches: Chicago Barrios
- **Setting:** Chicago, Summer 2015
- **Genre:** First-person open-world life simulation / action RPG
- **Engine direction:** Unreal Engine 5
- **First district:** Little Village, with the 26th Street corridor as its anchor

This is the new full-game version. The older Chicago 1998 top-down browser prototype is archived and is not the foundation for this project.

## Core promise

The player lives in the city. Eat, sleep, work, train, buy gas, build relationships, own things, make mistakes and face consequences. The world should remember meaningful choices.

The design ambition is premium open-world immersion, using GTA VI as a quality aspiration rather than claiming equal production scale or current visual parity.

## Pillars

1. **A world that remembers:** consequential actions persist in the city and in NPC relationships.
2. **Two lives, one world:** Marcus and Renee are distinct protagonists with separate money, skills, reputation, fear, heat, relationships and histories.
3. **Become who you earn:** identity and opportunities emerge from sustained play, not a permanent class selection.
4. **Grounded place and time:** locations, businesses, prices, wages, vehicles, phones, CTA and story dates must fit Chicago in 2015.
5. **Simulation before spectacle:** nearby actors receive richer presentation; distant lives advance through bounded simulation.
6. **First-person embodiment:** movement, interaction, driving, combat and interiors are experienced from the character's perspective.

## Player and life systems

- Character creation, clothing, body condition, nutrition, exercise, fatigue and sleep.
- Money, work, businesses, property, debt, bounded inventory and vehicle storage.
- Vehicle ownership, fuel, condition, maintenance and impound/recovery.
- Relationships, family, dating, household state, reputation and fear.
- NPC identities, schedules, relationships, witness memories and neighborhood gossip.
- Career paths, neighborhood businesses and branching street-life storylines.
- Arrest, booking, bond, court, playable time in Cook County Jail and release consequences.
- A persistent world calendar and event ledger.

## Crime, witnesses and consequences

Witness quality and recognition are distinct from an incident report. A vague observation must not be treated as a certain identification. Heat is a per-character gameplay abstraction that changes through witnessed events and decays through time and lawful routine.

The game must not present its systems as accurate real-world law-enforcement simulation. Fictional crime and custody gameplay should remain game mechanics, not real-world operational instruction.

## Movement and interaction

- First-person walking, jogging, sprinting, crouching, jumping and contextual interactions.
- Enterable spaces and seamless vehicle entry/exit as production goals.
- A consistent interaction trace and contextual action layer.
- Body condition, stamina, carrying capacity and injuries influence play.
- Controller, keyboard/mouse and touch input are separate adapters.

## First playable district

Little Village / 26th Street is the first vertical slice. It should grow from a blockout into a believable street with authored buildings, storefronts, sidewalks, lighting, traffic, pedestrians, sound and interiors.

The first UE5 C++ greybox is only a technical starting point. It does not yet implement the full systems above.
