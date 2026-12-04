# Welcome to the Trenches: Chicago Barrios

**JGA Enterprises | Chicago, Summer 2015 | Unreal Engine 5 | First-person open world**

This repository contains the new full-game direction and a separate Unreal Engine 5 C++ project. The old Chicago 1998 browser prototype is historical work, not the foundation of this version.

## The game

A first-person open-world life simulation set in Chicago in Summer 2015. The player lives in the city rather than navigating a top-down map: walk the neighborhood, meet people, work, drive, build relationships, make choices and live with the consequences.

The ambition is premium open-world immersion, with GTA VI as a quality aspiration. That is not a claim of equivalent scale, content, or visual fidelity.

## Current UE5 project

Open **[`Unreal/TrenchesCity.uproject`](Unreal/TrenchesCity.uproject)** in an installed Unreal Engine 5 editor. The project includes a C++ first-person character, camera, movement/look/jump controls, interaction trace, and a runtime-generated Little Village street greybox.

Setup and controls: [Unreal project README](Unreal/README.md)  
Implementation and acceptance status: [UE5 First-Person Vertical Slice](docs/UE5_FIRST_PERSON_VERTICAL_SLICE.md)

## Setting and first district

- Chicago, Summer 2015.
- Little Village and the 26th Street corridor.
- First-person perspective for the game.
- Marcus and Renee are distinct protagonists in the broader design.
- World consequences, character condition, relationships, money, work, vehicles and neighborhood memory are planned simulation systems.

## BCT / Ledger direction

The game design uses the JGA BCT and Stitch Brick concepts as an integrity and persistence architecture direction. The intended event lifecycle is:

`OBSERVED → VERIFY → VALIDATE → CERTIFY → COMMIT`

This describes the target contract, not a claim that production SB688/SB689 integration is complete. Durable committed state must remain authoritative; caches are expendable.

## Repository status

| Component | Status |
|---|---|
| UE5 project descriptor and C++ source | Added to branch |
| First-person controller and interaction source | Added, not yet engine-compiled |
| Runtime street/building greybox source | Added, not yet engine-compiled |
| Editor launch and interaction test | Pending UE5 validation |
| Final Chicago art, traffic, autonomous NPCs, missions, persistence | Not implemented |
| Android and VR packaging | Not implemented |

The old root-level 2D browser experiment is preserved on the original `main` branch. The current UE5 branch is `ue5-chicago-2015-first-person`.

## Engineering rules

- Do not call a design target an implemented feature.
- Do not claim the UE5 project builds until it compiles in a real installed UE5 toolchain.
- Do not claim the blockout is geographically accurate.
- Keep the simulation state independent from rendering where practical.
- Record test engine version, hardware, compiler output and acceptance results before promoting status.
