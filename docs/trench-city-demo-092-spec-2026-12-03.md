# Trench City — Demo 0.9.2 build specification (filed verbatim)

Filed verbatim from John's paste, Dec 3, 2026. Source: pasted by John (appears agent-generated, with reference images). Rumi's note: Demo 0.9.2 is LOCKED as the next milestone. The spec's integrity disclosure matches Rumi's own vetting (FNV-1a + client-side sealing are local prototype checks, not cryptographic signatures). OPEN NEED: the spec asks for "the latest Demo 0.8.3 HTML source" — Rumi has only Demo 0.8 (trenches_demo_0_8.html, verified 5/5); no 0.8.3 has ever reached Rumi. Awaiting John's file or confirmation that 0.8 is the baseline.

---

Demo 0.9.2 is the right next milestone. This moves Welcome to the Trenches from a walkable neighborhood demo toward a small, persistent living-world simulation.

I'm locking the design around one rule: the world can be unpredictable, but its state cannot be unaccountable.

### Demo 0.9.2 build specification

### 1\. World and gameplay

![Little Village Chicago: Things to Eat, Drink, & Do](https://images.openai.com/static-rsc-4/bBFpg4sKIRIKXFP4550kWqzA8GDt-9hTQyIMx4BeC1menIxQ3aRHVdAIGflctE__IUI3Zzm0Zq3Mfw3QXMfrpTc-fH1U_8z9g0FfKm2Z5TvU4CTa1ofAXFiSc-wZNJWSBf3c4XsJCigsxJ3WVCQtbyQvPmLmHFmwfh8AiloI_RJwUX0Tmh5lhYFITb0tqUl-?purpose=fullsize)

![PLATFORM: The Death and Life of Public Space in Great American Cities](https://images.openai.com/static-rsc-4/GL4nF77pYUQGCdjzcIgXdKwFXwYS61bYA3fetRCNXi-J7NQ-U_aBcMioLHC4R7QRr8oKZtJR2P6Jt1qW8P_sSjBj7uMfYdPcZGKaijkmttZWvDbUa-y5KR67feb7Cud4xf7-9RudZjW6TEjSN1Kh7-TD1kde2RxcJThsvTUeiDbw9DVMbKuKJaSVGDgvC_Vk?purpose=fullsize)

![South Lawndale / Little Village, Chicago, IL Homes for Sale & Real Estate | Redfin](https://images.openai.com/static-rsc-4/9uIoKVRT1n4cmbUPWzXcxPg2edhrw82MzH6BL3qdVEnuCp-21prQKV_JrcA_5O1IWk5H7OfU7XPa651yGX7Xzls1BEwVKbZIv8k3lFLItg3OVlVy4n6eKn0T6GdL_UgTtTyyZXH0423Q3iHw5FpbtefAtv7K2OAZF1IBtTnMZIIncy3qLjCv4vMV_y3JMhbH?purpose=fullsize)

* 26th Street corridor, connected gangways, five storefronts and five interiors.

* Each shop has its own layout, resident, operating hours, inventory and economy.

* NPCs have trust, relationships, witnessed memories and hearsay.

* Rumors travel through actual NPC ties, retaining their source and confidence.

* Emergent leads appear only when their required world conditions are met.

### 2\. System architecture

```text

PLAYER / NPC / SHOP / WORLD EVENTS
              |
              v
          OBSERVED
              |
              v
           VERIFY
              |
              v
          VALIDATE
              |
              v
          CERTIFY
              |
              v
           COMMIT
              |
       +------+------+
       |             |
       v             v
  WORLD STATE    SPINE RECEIPT
       |             |
       +------+------+
              |
       AVA READ-ONLY
       LIVE STATE QUERIES
```

Important boundaries:

* No NPC memory, economy change, rumor, mission result or player action bypasses SovereignGameCore.

* AVA reads committed state and verified receipts. It cannot invent events or silently mutate the world.

* Hearsay must never become witnessed fact merely through repetition.

* Shop pricing and demand must have hard minimums and maximums.

* Saves must be certified snapshots, not arbitrary copies of mutable runtime objects.

### 3\. Mobile, VR and controller

![Galaxy A15 5G - Performance caiu nos jogos? // Roda Liso](https://images.openai.com/static-rsc-4/A89_EkEIVuki4r6S9qd4cdnWXJCHWF74Vp7YAAXJl16STf979F2h73lf2wcZRc4kvU3aD4ia8hco5axv8j5-UYfstG4nIJsyns3hf_EjkuzhRu1GiKx_SMPGr-H_68HMovSEzfAIWO2RCxSvuIqjMevVQCU97gLnypgoLqPm2dumNCkNSrEyyT_JonpUMsj3?purpose=fullsize)

2D mobile mode

Dual-zone touch, keyboard, camera toggle and HUD drawers.

![Google Cardboard Review: Better Than Nothing | Tom's Guide](https://images.openai.com/static-rsc-4/46YLmL3TrOFpDORyXOChy4pMcUr0XxqpD1fzmycC_aGEEXWT9wGsTYNHOA-dAlC_1f1jp5BaylWOCfMGBSSyxPccrM0haDpn3LUBZiPaklXoFowwkd7ZagB8fQEKPxRMEQ6Rv1W1ZH7hbViaMYCtPCuUK0XC_TkAGAN6rfKALA571KvOvgOaqwVfsI5M3wso?purpose=fullsize)

Phone VR mode

Side-by-side stereo, configurable IPD and barrel compensation.

The VR mode needs one distinction: stereo rendering is not head tracking. A convincing $5 headset experience also needs phone orientation input, preferably gyro-based, with recentering and a fallback when sensors are unavailable.

Controller mappings will use the requested buttons, but must be tested against actual Android gamepad mappings. Button numbers are not universal across every Bluetooth remote.

### 4\. Integrity and recovery acceptance gates

| Test                       | Required result                                |
| -------------------------- | ---------------------------------------------- |
| Genesis certification      | Valid checkpoint accepted                      |
| Strict payload schemas     | Missing, malformed and unknown fields rejected |
| Economy bounds             | Invalid prices, stock and cash rejected        |
| Quarantine null safety     | No uncaught exception                          |
| Corrupted recovery receipt | Rejected without state mutation                |
| Phoenix recovery           | Atomic restore or no restore                   |
| Save/load                  | Certified state and spine consistency          |
| NPC memory                 | Witnessed and hearsay remain distinct          |
| Rumor propagation          | Source provenance retained                     |
| VR                         | Both eyes render, recenter works               |
| Controller                 | All requested mappings verified                |

Prototype integrity disclosure: FNV-1a and client-side sealing remain local prototype checks. They are not cryptographic signatures, trusted multiplayer authority or production security.

### Build order

* Core integrity: strict schemas, spine consistency, atomic recovery and boot tests.

* Living-world state: NPC relationships, memory provenance, shop economy and leads.

* AVA read-only interface: grounded answers from committed world state.

* Mobile controls: touch, keyboard and Bluetooth gamepad.

* VR rendering: stereo, distortion, orientation and recentering.

* Save/load: certified world bundles and recovery tests.

* Droid testing: actual browser execution, performance logs and physical controller/headset checks.

### One thing I need to make the actual code changes

I need the latest Demo 0.8.3 HTML source, not just the design description. The source is not attached to this message, and I won't pretend I have patched or tested code I cannot inspect.

Upload the latest HTML file. I'll use it as the baseline for 0.9.2, preserve the existing corridor and interiors, and build the new systems without quietly replacing working features.
