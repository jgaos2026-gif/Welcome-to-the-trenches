# Trench City Expansion: 20 Ideas and 20 Easter Eggs

**Canonical setting:** Chicago, Summer 2015. Little Village and the West 26th Street corridor are the opening district.

This document is an expansion backlog, not a claim that every system is already implemented. The first twenty ideas are proposed gameplay systems. The second twenty are the named hidden keepsakes now represented by the native Easter egg manager. A collectible is considered implemented in source when it can be found, recorded once, rewarded, and restored after loading; physical-device acceptance is still required.

## 20 gameplay expansion ideas

1. **Living 2015 neighborhood clock:** morning, school release, rush hour, evening storefronts, late-night quiet, weather and seasonal light. A persistent 24-hour clock and dynamic day/night lighting are now implemented; NPC schedules and deterministic catch-up remain future work.
2. **Full Little Village block interiors:** enter the taqueria, corner store, laundromat, gym, garage, community center and selected homes. Each interior has a purpose and a short interaction loop.
3. **Repeatable honest work:** delivery shifts, kitchen prep, shop stock, cleanup, moving help and mechanic apprentice jobs with time, skill, payout and failure rules.
4. **Business ownership:** buy into a small storefront, manage stock, rent, repairs, staff schedules and customer reputation. Business money stays separate from pocket cash.
5. **Vehicle life:** multiple period-appropriate cars, ownership papers, fuel, repairs, tires, trunk storage, breakdowns, impound and recovery.
6. **Traffic and transit:** lightweight cars, buses and pedestrians follow lanes and schedules; transit stops create fast travel with fares and timetable tradeoffs.
7. **Witness and heat system:** observations have confidence, distance, visibility and source provenance. Heat is a game mechanic, never a claim about real police behavior.
8. **Six-level consequence pressure:** a readable six-step heat meter that changes NPC caution, patrol presence and mission availability without turning every encounter into combat.
9. **Branching story missions:** choices can change who trusts the player, which businesses help, which leads appear and how later missions resolve.
10. **Marcus and Renee independent lives:** separate schedules, money, relationships, positions and mission access; switching stages the incoming character's state safely.
11. **Friendship, rivalry and family:** NPCs remember promises, insults, favors and missed events. Trust, loyalty, grudge and suspicion remain separate values.
12. **Career ladders:** construction/trades, neighborhood business, fire service, public safety and street-story routes, each with entry requirements and multi-mission progression.
13. **Training and body condition:** gym routines, stamina, fatigue, hydration, nutrition and sleep affect performance gradually and accessibly.
14. **Wardrobe and identity:** period-correct clothing, haircuts and accessories with context-sensitive reactions, not pay-to-win stat boosts.
15. **Home and safe storage:** rent, utilities, furniture, personal storage and household upgrades; inventory has stable item IDs and capacity.
16. **Neighborhood events:** block party, mural day, school fundraiser, summer basketball, street cleanup and local music night. Events are scheduled and have consequences.
17. **Radio and local media:** original fictional radio stations, traffic/weather bulletins, call-in segments and news reacting to authored world events. Use original music and scripts.
18. **Collectible memory archive:** discovered photographs, recipes, notes and keepsakes build a scrapbook with dates, locations and short stories.
19. **Accessibility and comfort:** scalable HUD, left-handed controls, sensitivity sliders, subtitle size, color-safe indicators, pause-anytime and low-motion camera options.
20. **Production polish pass:** authored character rigs, facial animation, cinematic mission intros, original soundscape, optimized materials, district streaming and measured Android performance tiers.

## 20 Little Village Easter eggs

The native game currently defines these twenty discoverable keepsakes. Each is intended to be a small neighborhood memory, not a real-person cameo or an unlicensed franchise reference.

| # | Easter egg | Hint / location |
|---:|---|---|
| 1 | The 26th Street Mixtape | Cassette beside the payphone |
| 2 | The Arch Penny | Lucky penny by the Village Arch |
| 3 | Rosa's Recipe Card | Near the taqueria awning |
| 4 | Old Block Photograph | Near Mr. Johnson's bench |
| 5 | Tony's Lucky Spark Plug | Outside the garage |
| 6 | Nia's Chalk Sketch | Near the community wall |
| 7 | Blue Line Transfer | Caught by a north-side curb |
| 8 | Corner Store Token | Outside the corner store |
| 9 | Golden Gym Wristband | By the gym entrance |
| 10 | St. Agnes Bell Charm | Near the church steps |
| 11 | Summer Marble | Under the west-side tree |
| 12 | Folded Bus Schedule | North sidewalk |
| 13 | Mystery House Key | Beside the south curb |
| 14 | Photo Negative | Near the laundromat |
| 15 | Paper Crane | By the community building |
| 16 | Pocket-Sized Sedan | Near the parked car |
| 17 | Six Lines of Summer | Near a streetlight |
| 18 | Arcade Token | East end of the block |
| 19 | Summer 2015 Polaroid | Near the south trees |
| 20 | Golden Thread | Near the middle of West 26th Street |

#**Visual status:** The current native implementation uses a shared glowing collectible marker with a near-field title label. Item-specific meshes, pickup animations, sound cues, and scrapbook artwork remain production-polish work.

## Collection rules

- A keep­sake can be collected once per save.
- Each discovery records a stable ID and the active protagonist.
- Each discovery grants $5 in-game; collecting all twenty grants a one-time $100 completion bonus.
- Discovery IDs persist in the save snapshot.
- Repeated interaction cannot duplicate a reward.
- The keepsake set is an optional exploration activity and does not block the main story.

## Additional Easter egg concepts for later districts

These are future ideas, not part of the current twenty-item implementation: a hidden rooftop view of the skyline; a mural that changes after community missions; a payphone voicemail unlocked by completing every career intro; a basketball court hot streak challenge; a rare radio broadcast after midnight; a photo booth strip showing the protagonists together; a neighborhood recipe book; a lost dog side quest; a secret basement jazz session; and a final scrapbook page that assembles the player's own discovered memories.

## Implementation order

1. Stabilize and test the current twenty-item collection and save migration.
2. Add the 2015 world clock and day/night presentation.
3. Add one fully usable interior and one repeatable job loop.
4. Add shop transactions and item storage.
5. Add traffic, witness observations and branching missions.
6. Expand the district only after each slice passes Android performance and save/reload acceptance.
