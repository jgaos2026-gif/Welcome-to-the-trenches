# Welcome to the Trenches: Chicago Barrios — v1.3 credits

Game design, code and direction: John Arenz, JGA Enterprises / Jay's Graphic Arts.
Engine: Godot Engine 4.3 (MIT licence), godotengine.org.

## Third-party assets (all CC0 1.0 Public Domain — no attribution required, credited with thanks)

| Asset | Author | Licence | Source | Used for |
|---|---|---|---|---|
| Ultimate Modular Men pack | Quaternius | CC0 | https://quaternius.com | Rigged, animated male characters (player, NPCs) |
| Ultimate Modular Women pack | Quaternius | CC0 | https://quaternius.com | Rigged, animated female characters |
| Car Kit | Kenney | CC0 | https://kenney.nl/assets/car-kit | Traffic and player cars (sedan, taxi, SUV, van, truck, police, sports) |
| red_brick | Poly Haven | CC0 | https://polyhaven.com/a/red_brick | 26th St storefront walls |
| yellow_brick | Poly Haven | CC0 | https://polyhaven.com/a/yellow_brick | 26th St storefront walls |
| white_stucco | Poly Haven | CC0 | https://polyhaven.com/a/white_stucco | 26th St storefront walls |
| yellow_plaster | Poly Haven | CC0 | https://polyhaven.com/a/yellow_plaster | 26th St storefront walls |
| blue_plaster_wall | Poly Haven | CC0 | https://polyhaven.com/a/blue_plaster_wall | 26th St storefront walls |
| painted_metal_shutter | Poly Haven | CC0 | https://polyhaven.com/a/painted_metal_shutter | Roll-down shop shutters |
| clean_asphalt | Poly Haven | CC0 | https://polyhaven.com/a/clean_asphalt | Road surface |
| asphalt_01 (normal map) | Poly Haven | CC0 | https://polyhaven.com/a/asphalt_01 | v1.3: road normal map (all districts) |
| concrete_pavement (normal map) | Poly Haven | CC0 | https://polyhaven.com/a/concrete_pavement | v1.3: sidewalk normal map |
| brick_wall_001 (normal map) | Poly Haven | CC0 | https://polyhaven.com/a/brick_wall_001 | v1.3: storefront brick in the other districts |
| brick_wall_02 (normal map) | Poly Haven | CC0 | https://polyhaven.com/a/brick_wall_02 | v1.3: brick walls |
| painted_brick (normal map) | Poly Haven | CC0 | https://polyhaven.com/a/painted_brick | v1.3: painted brick walls |
| concrete_wall_001 (normal map) | Poly Haven | CC0 | https://polyhaven.com/a/concrete_wall_001 | v1.3: concrete walls |
| beige_wall_001 (normal map) | Poly Haven | CC0 | https://polyhaven.com/a/beige_wall_001 | v1.3: plaster/stucco walls |

Licence text: https://creativecommons.org/publicdomain/zero/1.0/
Licence files shipped in the project: models/characters/LICENSE-quaternius.txt, models/cars/LICENSE-kenney-car-kit.txt.

## Code credits
- `scripts/timeline.gd` is a GDScript port of John Arenz's `time_travel.py` prototype (hash-chained timeline, loop consistency check, quarantine, branches). A game mechanic only; it proves nothing about physics.
- Braid Ledger, Street Word, Outfit Heat and district standing are game mechanics inspired by John's BCT / Stitch / AVA design work, not claims about real technology.

## Map data
v1.3.1: © OpenStreetMap contributors, ODbL 1.0 — see "v1.3.1 additions" below (west blocks street grid). Pilsen (east) is not traced yet.

## v1.3.1 additions
- **Map data © OpenStreetMap contributors**, available under the Open Database License (ODbL 1.0), https://www.openstreetmap.org/copyright. The west-of-Little-Village street grid (S Lawndale, S Millard, S Central Park, S Drake, S Saint Louis Ave × W Cermak Rd, W 23rd–28th St) is derived from OSM way geometry fetched 2026-12-08 from the OSM API (bbox -87.735,41.835 → -87.645,41.855). The game compresses distances (x ×0.317, z ×0.22); street order and relative spacing follow OSM. The derived street table is in `scripts/city_expansion.gd` and `scripts/street_graph.gd` (a Produced Work; the extracted database is available on request under ODbL). The in-game full map also shows this credit.
- 2k diffuse textures (asphalt_01, concrete_pavement, brick_wall_001, painted_brick) — Poly Haven, CC0 (https://polyhaven.com). Used on High/Ultra only.
