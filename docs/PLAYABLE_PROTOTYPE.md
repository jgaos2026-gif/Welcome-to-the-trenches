# Playable Little Village Prototype

## Status

This is the first browser-playable, top-down neighborhood slice for *Welcome to the Trenches: Chicago 1998*. It is an early gameplay prototype, not the finished game and not a Unity, Android APK, or VR build.

## Run it

Open the repository's `index.html` in a modern desktop or mobile browser. No build tools, packages, account, or network connection are required after the file is available.

- Desktop: WASD or arrow keys to move, E to interact, Tab to switch protagonists.
- Touch: use the lower-left virtual stick, then INTERACT or SWITCH CHARACTER.
- Progress is stored in browser local storage on that device.

## Implemented in this slice

- A stylized, top-down Little Village / West 26th Street neighborhood map.
- Marcus and Renee as independently tracked protagonists with separate cash, reputation, energy, experience, and saved positions.
- Character switching.
- Collision against building footprints.
- Five interaction points: Rosa, Mr. Johnson, Tony, Nia, and the payphone.
- A four-step introductory neighborhood errand with dialogue choices, cash reward, and reputation/experience changes.
- HUD, touch controls, keyboard controls, evening tint, and local autosave.

## Explicit limitations

- The neighborhood is an original stylized prototype map, not a geographically accurate reconstruction of Chicago.
- NPCs are authored interaction points, not autonomous agents with schedules or persistent social simulation.
- The vehicle art is decorative; driving, vehicle ownership, traffic, and physics are not implemented.
- The current game is 2D. No stereoscopic rendering, head tracking, XR provider, Bluetooth controller mapping, or headset comfort testing is included.
- Save data is local browser storage, not a durable, portable, tamper-resistant save system.
- No multiplayer, voice acting, final art, licensed music, or production audio is included.
- This prototype has not yet been device-tested on the owner's Android phone.

## Next acceptance gate

1. Open the game on the target Android phone and confirm the canvas fills the screen.
2. Complete the payphone -> Rosa -> Mr. Johnson -> Rosa sequence using touch only.
3. Switch between Marcus and Renee and verify their money and positions remain independent.
4. Reload the page and verify the mission and player state restore.
5. Run a 15-minute session and record crashes, input issues, frame rate, memory, heat, and battery impact.

Do not call this a VR build or a completed game until a real Android/XR build passes its own acceptance tests.
