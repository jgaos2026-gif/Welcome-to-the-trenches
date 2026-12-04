# Demo 0.2 — Little Village playable slice

## What this build is

A standalone, browser-playable 2D vertical slice. Open `demo-v02.html` from the repository in a modern desktop or mobile browser. It requires no packages or build step. On Android, open the file from a hosted HTTPS page or a local development server; some browsers restrict local-file storage.

This is not a Unity build, Android APK, stereoscopic VR build, or geographically accurate Chicago reconstruction.

## Controls

- Desktop: WASD or arrow keys to move, E to interact, Tab to switch protagonists.
- Touch: lower-left virtual stick, INTERACT, and SWITCH buttons.
- Close a conversation with Escape.

## Implemented loop

1. Start on West 26th Street.
2. Walk to the payphone and accept Rosa's lead.
3. Find Rosa at the taqueria and accept the delivery.
4. Carry the groceries to Mr. Johnson.
5. Return to Rosa and collect $20.
6. Continue exploring, buy food, or train at the gym.

Marcus and Renee have separate cash, energy, reputation, skills, experience, relationship values, and saved positions. Switching characters does not merge their personal balances.

Interactions that change character state append a bounded local consequence record with a logical tick, actor, event type, and description. The record is a prototype journal, not a tamper-resistant evidence ledger or SB688 certification.

## Architecture in this slice

- **Presentation:** Canvas renderer, HUD, dialogue, keyboard and touch controls.
- **Input:** normalized movement intent and explicit interaction/switch commands.
- **Simulation:** bounded movement, stamina, mission progression, purchases, training, and social effects.
- **Domain state:** separate Marcus/Renee records and explicit relationship/skill fields.
- **Persistence:** version-keyed browser local storage snapshot.
- **Consequence journal:** append-on-change local records, capped at 100 entries.

The current HTML file is intentionally self-contained so the demo can be opened without installing a toolchain. The next engineering step is to extract the domain rules into engine-independent C# and add deterministic tests before connecting Unity.

## Known limitations

- NPCs are authored interaction points; they do not yet run autonomous daily schedules or persistent off-screen cognition.
- Buildings are collision boundaries; interiors are not enterable.
- Cars are decorative. Driving, fuel, ownership, trunk inventory, traffic, and vehicle physics are not implemented.
- The world is a compact greybox, not a detailed or geographically verified Chicago map.
- Save data is device/browser-local and can be cleared or edited by the user.
- The consequence journal is not cryptographically protected, externally anchored, or independently certified.
- No Android device, Bluetooth controller, headset, 3DoF head-look, or VR comfort test is claimed by this commit.

## Manual acceptance checklist

- [ ] Open `demo-v02.html` on desktop and Android browser.
- [ ] Move in four directions and verify building collision.
- [ ] Complete payphone → Rosa → Mr. Johnson → Rosa.
- [ ] Confirm the active character receives the $20 reward.
- [ ] Switch protagonists and verify independent cash, energy, reputation, skills, and position.
- [ ] Buy a taco and verify cash decreases by $5 and energy increases by 12, capped at 100.
- [ ] Train and verify $8 cost, energy reduction, and work-skill increase.
- [ ] Reload and verify mission and character state restore.
- [ ] Clear browser storage and verify the game starts cleanly.
- [ ] Run a 15-minute Android session and record crashes, input issues, frame time, memory, heat, and battery.

A checklist item is not passed until someone performs it and records the device/browser, build commit, result, and any logs.
