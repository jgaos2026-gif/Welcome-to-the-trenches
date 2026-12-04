# WORLD_SPEC — UE5 Migration Contract (Adopted)

**Status: ADOPTED Dec 4 2026, 01:58 CST, by John's selection (all three).**
Date of this document: 2026-12-04. This is the adopted UE5 migration contract for Welcome to the Trenches: Chicago Barrios. It is a schema and naming contract, not a claim that any UE5 asset exists — no UE5 asset, material, or blueprint has been built. UE5 work follows this schema when its turn comes.

## 1. Source — what was read, what was not verified

**Source file:** the Space demo export `~/workspace/your_files/welcome-to-the-trenches-demo-0-2/welcome-to-the-trenches-demo-0-2.html` (5,802,491 bytes, 409 lines, complete file — ends with proper closing tags, verified Dec 4).

**What was read:** lines 109–132 of that file — the `biz` array, the `ASSET ARCHITECTURE — UE5 MIGRATION REGISTRY` comment block, the `WORLD_SPEC` literal, the asset/material/blueprint derivation line, and the `LANDMARKS` array. Every value in §2–§4 below is quoted from those lines or computed by running those exact lines in node (see §5).

**What was NOT verified:**
- The Demo 0.6 runtime behavior (rendering, photo-swap sprites, NPCs, phone/AVA) — this document covers the registry only, not the demo's behavior.
- Any UE5-side implementation. There is no UE5 asset, material, or blueprint yet; the UE5 branch (`ue5-chicago-2015-first-person`) holds C++ only and has never compiled on this machine.
- The `BSPR` photo-sprite list (`apt, laund, taq, auto, center, store, gym, church`) is present in the export but is a Demo 0.7 rendering detail, not part of this contract, and is not reproduced here as contract.

## 2. The registry — quoted verbatim from the source

The comment block (export lines 123–127):

```
/* ===== ASSET ARCHITECTURE — UE5 MIGRATION REGISTRY (Demo 0.6) =====
World units: 1 unit = 1 meter. Origin (0,0) = NW corner of the 26th St grid; +X east, +Y south (UE5 plan view: X east, Y south, Z up).
Street dimensions: roadway 250 units curb-to-curb incl. parking lanes, sidewalks 18, building depth 220-320.
Naming: SM_ static mesh · M_ material · BP_ interactable blueprint. Every visual below is data-driven from these
registries so the same definitions port to UE5 actors without redesign — identity stays, implementation changes. */
```

The registry literal (export line 128, verbatim):

```js
const WORLD_SPEC={street:'W 26th St',crossStreets:['S Kedzie Ave','S Sacramento Blvd'],roadway:250,sidewalk:18,engineTarget:'UE5',naming:'SM_/M_/BP_',palette:{brick:'#8a5a3b',concrete:'#8d877b',asphalt:'#23262e',neonGold:'#e8c476',ctaPink:'#e27ea6'}};
```

Field meanings (from the comment block + the literal):
- `street`: `'W 26th St'` — the street the game is set on.
- `crossStreets`: `['S Kedzie Ave','S Sacramento Blvd']` — the bounding cross streets.
- `roadway`: `250` — curb-to-curb width in units (1 unit = 1 meter), including parking lanes.
- `sidewalk`: `18` — sidewalk width in units.
- Building depth: `220–320` units (from the comment block; not a field in the literal).
- `engineTarget`: `'UE5'` — the destination engine for the real geometry.
- `naming`: `'SM_/M_/BP_'` — the prefix convention (§3).
- `palette`: the five canonical colors — brick `#8a5a3b`, concrete `#8d877b`, asphalt `#23262e`, neonGold `#e8c476`, ctaPink `#e27ea6`.

Coordinate system (from the comment block): 1 unit = 1 meter. Origin (0,0) = NW corner of the 26th St grid. +X east, +Y south. UE5 plan view: X east, Y south, Z up.

## 3. Naming convention

| Prefix | Meaning | Rule |
|---|---|---|
| `SM_` | Static mesh | Every building and landmark is a static mesh asset. |
| `M_` | Material | Every mesh carries a material from the material set. |
| `BP_` | Interactable blueprint | Every building that the player can interact with has a blueprint. |

Derivation rule (export line 129, verbatim):

```js
biz.forEach((B,i)=>{B.asset='SM_Building_'+(i+1)+'_'+B.name.replace(/[^A-Za-z]/g,'');B.material=B.type==='church'?'M_Brick_Stone':B.type==='auto'?'M_Metal_Panel':'M_Brick_Storefront';B.blueprint='BP_'+B.name.replace(/[^A-Za-z]/g,'')});
```

That is: asset = `SM_Building_<1-based index>_<NAME with all non-letters stripped>`; material = `M_Brick_Stone` for type `church`, `M_Metal_Panel` for type `auto`, `M_Brick_Storefront` for everything else; blueprint = `BP_<NAME with all non-letters stripped>`.

## 4. Asset categories — the eight businesses

The `biz` array (export lines 113–121) with derived names. The derivation was verified by running the export's own lines 113–130 in node (exit 0, Dec 4) — the table below is the program's output, not a hand computation.

| # | Name | Subtitle (as in source) | Type | Asset | Material | Blueprint |
|---|---|---|---|---|---|---|
| 1 | APARTMENTS | Pilsen Court · Est. 1962 | apt | SM_Building_1_APARTMENTS | M_Brick_Storefront | BP_APARTMENTS |
| 2 | LAUNDROMAT | Lavanderia · Wash & Fold | shop | SM_Building_2_LAUNDROMAT | M_Brick_Storefront | BP_LAUNDROMAT |
| 3 | TAQUERIA | Rosa's · Tacos · Open Late | shop | SM_Building_3_TAQUERIA | M_Brick_Storefront | BP_TAQUERIA |
| 4 | AUTO SHOP | Tony's Auto · Brakes · Tires · Oil | auto | SM_Building_4_AUTOSHOP | M_Metal_Panel | BP_AUTOSHOP |
| 5 | COMMUNITY CENTER | Centro Youth · After School | shop | SM_Building_5_COMMUNITYCENTER | M_Brick_Storefront | BP_COMMUNITYCENTER |
| 6 | CORNER STORE | La Tiendita · Groceries · Lottery | shop | SM_Building_6_CORNERSTORE | M_Brick_Storefront | BP_CORNERSTORE |
| 7 | GYM | Ellis Boxing Club · Est. 1988 | shop | SM_Building_7_GYM | M_Brick_Storefront | BP_GYM |
| 8 | CHURCH | St. Agnes Parish · Mass Sun 9 AM | church | SM_Building_8_CHURCH | M_Brick_Stone | BP_CHURCH |

Notes:
- All eight names are invented; no real business trade dress is used. This matches rule 10 of the graphics upgrade instructions.
- Sign and awning colors are per-business data in the source (`sign`, `awn` fields) and are rendering data, not contract — they are not reproduced here.
- Building heights in the source (`bHeights`, export line 122: `[172,150,144,160,178,140,154,200]`) are rendering data for the demo's vector renderer, not contract values, and are not adopted as UE5 heights.

## 5. Landmarks

The `LANDMARKS` array (export line 130, verbatim):

```js
const LANDMARKS=[{asset:'SM_LittleVillageArch',x:250,spans:[404,666]},{asset:'SM_CTA_PinkLine_Elevated',x:1250,trackHeight:92},{asset:'SM_StreetSign_Kedzie',x:806,y:404}];
```

| Asset | Position data (as in source) |
|---|---|
| SM_LittleVillageArch | x: 250, spans: [404, 666] |
| SM_CTA_PinkLine_Elevated | x: 1250, trackHeight: 92 |
| SM_StreetSign_Kedzie | x: 806, y: 404 |

Positions are in the §2 coordinate system (1 unit = 1 meter, origin NW corner). No landmark has a material or blueprint in the source; landmarks are static meshes only until UE5 work says otherwise.

## 6. The mapping rule

**The demo proves the look; UE5 holds the real geometry.** Identity stays, implementation changes.

- The same definitions (street, cross streets, dimensions, palette, business identities, landmark identities, naming) port to UE5 actors without redesign. A `SM_Building_3_TAQUERIA` in the demo and a `SM_Building_3_TAQUERIA` in UE5 are the same place — one is a vector/photo facade, the other is real geometry.
- The demo never blocks UE5 work and UE5 work never changes the demo. The Play shippable (Sovereign prototype lineage) and the UE5 full game are separate tracks; this contract is the bridge between them, not a merge.
- Additions follow the same rule: a new building gets a `biz` entry (name, subtitle, type) and its asset/material/blueprint derive from §3. A new landmark gets a `LANDMARKS` entry with an `SM_` asset name. Nothing is added to UE5 that has no entry here first.

## 7. What adoption does and does not mean

**Adoption means:** UE5 scene work (the street builder, the greybox, and everything after it) uses this registry — these names, these dimensions, this palette, this coordinate system — and any deviation is a decision John makes explicitly, recorded here.

**Adoption does NOT mean:**
- That any UE5 asset exists (none does).
- That the Demo 0.6 rendering (vector facades, photo sprites) is the UE5 look — it is the look-proof only.
- That the Demo 1.0/1.1 Sovereign prototype changes — the prototype keeps its own 32×11 street grid and zone system; the WORLD_SPEC dimensions (250 roadway, 18 sidewalk) are the UE5 full-map scale, not the prototype's corridor scale. The two scales are not conflated.
- That the gun, combat, dating, multiplayer, or iOS are in scope — none of them are; the gun remains undecided and is not in this contract.

## 8. Verification performed

- Read export lines 109–132 directly (Dec 4).
- Ran the export's own lines 113–130 in node and printed the derived asset/material/blueprint table and the WORLD_SPEC + LANDMARKS JSON (exit 0, Dec 4). The §4 table and §5 landmark data are that program's output.
- Confirmed the source file is complete (ends with proper closing tags) — the "truncated Demo 0.6" claim from the vetting paste was a paste artifact, not a property of this file.

## 9. Sources

- `~/workspace/your_files/welcome-to-the-trenches-demo-0-2/welcome-to-the-trenches-demo-0-2.html`, lines 109–132 (biz array, ASSET ARCHITECTURE comment, WORLD_SPEC literal, derivation line, LANDMARKS).
- `trench-city-shippable-plan-2026-12-04.md` (§2 baseline, §4d UE5 track).
- `trench-city-four-item-vetting-paste-2026-12-04.md` + `trench-city-vetting-corrections-paste-2026-12-04.md` (WORLD_SPEC adoption as John's decision; truncation correction).
- `trench-city-graphics-upgrade-instructions-2026-12-03.md` (rule 10: invented names, no real trade dress; camera-hybrid lock).
