# Game Design: Welcome to the Trenches

## Premise

A persistent, neighborhood-scale life simulator set in a stylized Chicago in Summer 2015. The player begins at the Little Village Arch and builds a life through work, relationships, business, public service, or street-level storylines. Choices alter the player's circumstances and the social world over time.

The game should feel inhabited rather than populated by disposable quest markers. NPCs have names, households, work, routines, loyalties, and memories. Their simulation is lightweight when distant and richer when the player is interacting with them.

## Player creation

- Select a male or female protagonist.
- Customize face, skin tone, hair, clothing, voice presentation, and background.
- Background choices provide narrative context and starting relationships, not permanent career locks.
- All core career paths remain available regardless of gender.
- Body composition changes gradually through nutrition, activity, training, fatigue, and recovery.

## Life systems

### Body and health simulation

Track muscle development, body-fat trend, stamina, fatigue, nutrition, hydration, and sleep debt. Effects should be bounded, gradual, and understandable. Do not make health penalties so severe that they become inaccessible or frustrating in VR. Body morphs are visual outputs of validated simulation state, not the source of truth.

### Money and property

Separate pocket cash, bank balance, debt, business funds, and shared household funds. Financial transactions are explicit events. Do not let UI values become authoritative balances.

### Inventory and storage

Inventory is capacity-limited. Items have stable IDs, weight, condition, category, and current container. Containers include person, vehicle trunk, home storage, and business storage. A vehicle impound changes access to its trunk; it does not silently delete contents.

### Vehicles

Track owner, model, fuel, engine condition, body condition, maintenance state, location, and trunk container. Theft, damage, impound, repair, and recovery are explicit state transitions. Vehicle identification and witness evidence are separate from the vehicle's internal ID.

### Heat and witnesses

Keep observed descriptions, witness confidence, collected evidence, and investigation status distinct. An NPC memory is not automatically admissible or verified evidence. Regional heat is a gameplay abstraction and should not imply real-world law-enforcement accuracy.

## Careers and branching life

Initial career families:
- CPD pathway.
- CFD pathway.
- Construction and skilled trades.
- Neighborhood business ownership.
- Street crew and illicit-economy storylines.

Career tracks create different schedules, responsibilities, access, and moral conflicts. They should intersect. Example: a firefighter may be called to a building connected to a rival; a business owner may face protection pressure; a police character may encounter a childhood friend on the opposite side of an investigation.

## Relationships and household

Dating, friendship, rivalry, marriage, and family use persistent relationship records. A spouse is an independent character with their own career, location, schedule, finances, relationships, and body state. Household accounts are shared only where explicitly designated.

Character switching must stage the incoming character's current world state before switching control. The inactive character advances through bounded offline simulation; it must not run full physics or unrestricted AI in the background.

## Reputation and Fear

Player Reputation and Fear are independent gauges. They are not opposites and must not be collapsed into one morality score.

NPC-specific relationship dimensions include Trust, Grudge, Loyalty, and Suspicion. A shopkeeper can trust the player personally while fearing the player's associates. A police officer can respect professionalism while suspecting criminal involvement.

Choices produce context-specific outcomes. Reputation and Fear changes are proposed by the interaction resolver and committed only after the consequence gate accepts the event.

## First vertical slice

- One Little Village street segment and the Arch starting point.
- One player character.
- Three authored NPCs using the common AVA-Lite model.
- One taqueria interaction and one gym interaction.
- One drivable vehicle with fuel, damage, and trunk inventory.
- One introductory interaction for a public-service or business career.
- D-pad conversation controls, seated locomotion, head-look, recenter, and comfort settings.
- Save/reload and deterministic replay tests.
