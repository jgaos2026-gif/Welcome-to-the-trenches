# First-Person Input and Future VR

## Current game direction

The active project is a first-person Unreal Engine 5 game. The current C++ greybox supports keyboard/mouse and basic gamepad input. VR is a future platform target, not part of the current verified build.

## Current input mapping

| Input | Action |
|---|---|
| WASD | Move |
| Mouse X/Y | Look |
| Space | Jump |
| E | Interact with a landmark in view |
| Gamepad left stick | Move |
| Gamepad right stick | Look |
| Gamepad bottom face button | Jump |
| Gamepad right face button | Interact |

These mappings are the current source configuration. They still require a real UE5 editor test.

## First-person camera

The player camera is attached to the character capsule and uses controller rotation. Future camera work must address adjustable field of view, camera shake limits, motion comfort and accessibility. Do not introduce forced camera motion for ordinary locomotion.

## Future VR requirements

VR requires a separate implementation and test gate:

- Supported headset and XR runtime selection.
- Motion-controller mapping and interaction affordances.
- Stable frame-time targets on named hardware.
- Snap and smooth turning options.
- Comfort vignette and configurable movement acceleration.
- Recenter and seated-height calibration where appropriate.
- Subtitle sizing, remappable controls and one-handed accessibility.
- Testing for motion discomfort and safe session length.

Do not call the current project a VR build. Do not promise positional tracking, headset compatibility or comfort until the exact hardware and XR integration are tested.
