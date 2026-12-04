# UE5 First-Person Vertical Slice

## Canonical direction

- Title: **Welcome to the Trenches: Chicago Barrios**
- Setting: **Chicago, Summer 2015**
- Engine: **Unreal Engine 5**
- Camera: **first-person**
- First district: **Little Village, centered on the 26th Street corridor**
- Quality ambition: premium open-world presentation, using GTA VI as an aspiration benchmark rather than a claim of parity.

The old Chicago 1998 browser prototype is not the foundation of this game. It remains historical work and must not be silently merged into the UE5 project.

## Current implementation in this branch

- UE5 project descriptor and C++ game/editor targets.
- First-person character, camera, movement, look, jump and interaction input.
- GameMode that generates a simple runtime street/building greybox.
- Four interactable landmarks with trace-based interaction feedback.
- Keyboard/mouse and basic gamepad mappings.

## Run

Open `Unreal/TrenchesCity.uproject` in an installed UE5 editor, let the C++ module compile, then press Play. See [Unreal README](../Unreal/README.md).

## Acceptance status

| Claim | Status | Evidence |
|---|---|---|
| UE5 project structure exists in Git | IMPLEMENTED IN REPO | Project descriptor, targets, module and source files |
| First-person controller source exists | IMPLEMENTED IN REPO | `TrenchesPlayerCharacter.*` |
| Runtime blockout source exists | IMPLEMENTED IN REPO | `TrenchesCityGameMode.*` |
| UE5 compilation succeeds | UNVERIFIED | Must build in the installed UE5 toolchain |
| Playable in editor | UNVERIFIED | Must launch and pass the manual test |
| GTA VI-level visuals | NOT IMPLEMENTED | Greybox only |
| Chicago-accurate map | NOT IMPLEMENTED | Approximate blockout, not surveyed geography |
| Android / VR build | NOT IMPLEMENTED | No platform packaging or XR integration |

## First manual acceptance test

1. Open the project in UE5 and compile.
2. Press Play and confirm the player spawns on the street.
3. Walk forward, backward and sideways without falling through the ground.
4. Look around with the mouse and controller.
5. Press E while facing each landmark and confirm interaction feedback.
6. Confirm the player cannot walk through building collision.
7. Record engine version, compiler output, frame rate, crashes and test hardware.

Do not promote the build to PLAYABLE/PROVEN until this test is recorded from a real UE5 run.
