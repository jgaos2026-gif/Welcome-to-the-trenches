# Seated VR and Bluetooth Input

## Device model

The design target is an inexpensive phone viewer with stereoscopic lenses and phone gyroscope head tracking. Treat this as 3DoF orientation tracking unless the exact headset and sensor stack prove otherwise. Do not promise positional tracking.

The player remains seated. Controller input rotates the character body; the phone gyroscope independently controls head-look. The camera rig must not force the player to physically rotate their chair or twist their neck to look behind.

## Input mapping

| Input | Default action |
|---|---|
| Left stick | Walk / steer; context-dependent |
| Right stick horizontal | Character body yaw |
| Right stick vertical | Optional pitch / contextual secondary control |
| Right-stick press or configured combo | Quick 180-degree body turn |
| D-pad Left | Respectful / helpful conversation intent |
| D-pad Right | Aggressive / forceful conversation intent |
| D-pad Up | Contextual credential / offer action; pager overlay when not conversing |
| D-pad Down | Exit conversation / holster or cancel context |
| Face buttons | Interact, jump/vault, action/reload, enter/exit vehicle |
| L2 / R2 | Brake/reverse and accelerate, when driving |
| Recenter combo | Recenter head-look reference |

The exact face-button and trigger mapping is configurable. Do not bind the same held input to two actions without an explicit context state and edge-trigger handling.

## Conversation UX

On interact, pause or slightly slow noncritical simulation, but do not freeze safety-critical timers or all world simulation. Show two concise, high-contrast options within the headset's comfortable central safe area. D-pad selection must have clear focus feedback. D-pad Down exits without forcing a choice. D-pad Up performs a contextual action only when the interaction advertises one.

Avoid phone-screen interaction during normal play. All essential play, recentering, comfort settings, and conversation selection must be accessible through the controller.

## Comfort

Provide:
- Smooth and snap-turn options.
- Configurable snap angle (initial options: 30 and 45 degrees).
- Optional vignette during rapid turns or high-speed movement.
- Recenter control reachable without removing the headset.
- Adjustable movement speed and acceleration.
- Seated-height calibration.
- Independent head-look and body-heading controls.

Do not claim comfort or motion-sickness safety without user testing.

## XR integration boundary

Keep XR provider APIs behind an adapter. The project has not yet selected a Unity version, Google Cardboard package version, or exact phone. Do not add a deprecated input API or hard-pin an XR package before those choices are confirmed.
