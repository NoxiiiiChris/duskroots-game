# Alpha plan — Quality-of-life features

Decisions and specifications of §15 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §15.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 15. Quality-of-life features (user decisions 2026-09-28)

Proposed from a code inventory plus genre research (Terraria block swap and
ruler, Enshrouded/Valheim crafting from nearby chests, Core Keeper map
markers, accessibility practice) and chosen by the user. Fitted to the
no-inventory design (§5): nothing here brings back items, slots or stacks.
That premise is superseded by [inventory.md](inventory.md) (A4.81, user 2026-10-31).
Details are asked when an item is built (§13.15).

| Feature | What | Phase |
|---|---|---|
| Undo / redo | Ctrl+Z / Ctrl+Y for the player's own last strokes and piece placements (material and energy come back); an undo is an **intent** through the authorities, refused when someone else built over the area since | A4.5 (co-op safe over the network in A5) |
| Pipette | Middle click on a column, plate or piece picks its material, piece or template and height | A4.5 |
| Material swap | Re-material existing columns/plates in place without dissolving and rebuilding; the old material is refunded 1:1 | A4.5 |
| Dimensions, grid, range | Live width × depth × steps at the lasso; toggleable 0.5 m grid near the cursor; a subtle range ring when aiming out of reach (today only a silent `range` refusal) | A4.5 |
| Chests feed building | Chests on the player's own plot (trusted) count as a source for building and fusion | A4.5 |
| Quick-store | "Store all except a minimum" in the chest panel; store into nearby chests | A4.5 |
| Real pause | Single player: the world (clock, mobs, echo decay) stops while the menu is open; in co-op it keeps running | A4.5 |
| Sleep skips the night | Already decided in §7.2 (bed, co-op: all players) | A4.5 (co-op rule verified in A5) |
| Map + markers | Explored area, core, echo, own pins, co-op players (details §15.3) | A5.5 |
| Compass | Edge arrows to the own core and the own matter echo (it decays after a day), plus waypoint, co-op players, last bed (§15.3) | A5.5 |
| Discovery book | Found materials, recipes, shapes and lore cards with hints towards the undiscovered; **combined with the bestiary** (user). Named **Dämmerkodex** (EN "Dusk Codex", user 2026-09-29): an animated book as its own menu with contents and coloured chapter tabs; decisions, review state and the A7 integration in §15.2 | A7 |
| Bug-report key | Screenshot + log + save + short text for the closed Playtest | A9 |
| Accessibility | UI scale (done 2026-10-16: a size per HUD segment, ability-icons.md) and text size as settings; elements readable without colour (symbols/patterns, colour-blind mode); toggle instead of hold (radial, fusion); screen shake/flash off; controller rebinding; separate volume sliders (with the A8 buses) | A9 (volume sliders with A8) |

Declined: photo mode. Not chosen for now: blueprints (copy/paste building),
co-op ping, recall to the core.

### 15.1 A4.5 QOL details (user, 2026-09-28, §13.15)

| Item | Decision |
|---|---|
| Undo / redo | **20 steps per player, for the session** (not saved); one tool action (a stroke with its terrain, plate and cut parts, a placement, a removal) is one step; refused without partial changes when **someone changed or built over the area since**, or the material or energy to reverse it is missing (message); a step that took a **rift remnant or shape splinter stays** (the find was taken). Keys: **Ctrl+Z / Ctrl+Y** by key label (macOS also Cmd), pad **LB held + d-pad left/right**; pad LB alone rotates a piece **on release**, only when no LB chord was pressed |
| Pipette | **Middle click**, pad **LB held + Y** (Y alone stays sit). A piece: piece + rotation. A plate: material, its thickness as the stroke height, soft/hard. A terrain column: material of its top step, soft/hard, height = **built height above the natural ground** (unbuilt or dug columns keep the height); plates and columns switch to the Shape stroke with the current template |
| Material swap | Own template **"swap"** in the radial (Shape mode): the lasso turns the **top N steps** (tool height) of the columns and plates under it into the chosen material; the old steps come back 1:1 (natural ground counted like dissolving), **no energy**; as far as the material goes. **Superseded for Bauen** by the build rework (user 2026-10-18, build-rework.md §6 row 7): the swap goes with the templates and the lasso (its package 6); breaking and placing again replaces a material. Removed 2026-10-25/26 (packages 6a and 4b: the template, the structure and terrain ops `swap` and their matter) |
| Dimensions, grid, range | Live width × depth and height next to the crystal while drawing; **N** (pad **Back held 0.5 s**; a short Back stays the fusion panel) toggles fine 0.5 m grid lines in a **7 × 7** square around the cursor; out of reach a **thin stepped 10 m ring** around the player and a **grey crystal** |
| Focus crystal | No longer on the pointer (the pointer may be hidden later): it floats **centred over the selected 0.5 m cell** (mouse and pad) |
| Chests feed building | **All chests on the plot the player stands on** (own or trusted; not villages) feed building and fusion; the **matter memory pays first, then the chests nearest first**; cost displays count both; storing into a chest takes from the memory only |
| Quick-store | Two sockets on the chest lid: **keep 20** of every material in the memory and store the rest into this chest, or into the chests **within 12 m on the same plot**, a material into a chest that already holds it first |
| Real pause | Single player: **only the pause menu** (Esc / Start) stops the world (clock, mobs, echo decay, streaming); chest, core and fusion panels keep it running; with a network peer (co-op) nothing pauses |

### 15.2 Dämmerkodex (discovery book + bestiary, user 2026-09-29)

The A7 discovery book, combined with the bestiary and renamed by the user.
Built as a Blender pixel-pipeline artefact on `feature/dusk-codex` for
review; **not integrated**. Pipeline, files and checks:
[docs/pipeline/README.md](../../docs/pipeline/README.md) "Dämmerkodex";
references `art/references/inspo/codex/`.

| Topic | Decision |
|---|---|
| Name | **Dämmerkodex** (EN "Dusk Codex"); "Bestiarium" alone no longer fits |
| Presentation | an animated 3D book rendered to pixel frames, orthographic from the South at **70°**, open ~380×256 native px at **2×**, as **its own full menu** with everything else hidden |
| Look | rift artefact in the Duskroot style: navy leather, bronze caps and clasp, a rift crystal in a bronze medallion, **glowing energy-charged rift cracks** ending in crystal shards, tooled roots, stitched seam, breathing runes; parchment pages with gilt edges; navy outline, C+ tones |
| Clips | open, close, turn forward / back (**sanft**, 7 × 100 ms), fast flip both ways (also sanft), idle (lively: cracks and runes breathe, energy pixels rise, ribbon sways, a page corner lifts) |
| Chapters | contents page and **coloured tabs** on both page blocks, each on the side its chapter lies on, in this order: Chronik, Wesen, Gefährten, Materialien & Fusionen, Bauformen, Elemente, **Rissgeflecht** (the energy tree with the spells' pages; was "Zauber" until 2026-10-02, plan/progression.md §6.1), Orte & Spuren, Uralte & Lore, **Avatare last**; the closed book shows all tabs |
| Tabs in motion | a tab whose chapter a turn or flip crosses **travels with the page**, the front half's tabs travel with the cover while the book opens or closes, all **in perspective** |
| Pages | cards filling the pages, detailed like a **Pokédex**: a spread per being (profile: number, name, portrait, the eight elements, hearts, level, stats, kind; details: variants, home, size, nature, element rule, lore, sightings / catches); important entries such as the **Ancients take several pages of longer text** (profile, folk belief, traces, the sealed avatar bond) |
| Script | everything readable in an own 5×7 pixel font; **runes only for the undiscovered** (names, unfound lines) as a gimmick, with a hint |
| Elements | an element-matrix page after the user's circle reference, **subtly animated**; relations and colours read from `ElementMatrix` / `Entity` |
| Scaling | **data-driven, no hardcoding**: an entry is one JSON file (`entries/<chapter>/<id>.json`), the Ancients come from `AncientRegistry` and `ui.json`, the player's findings live apart (the save); contents, page numbers, chapter starts and tabs follow by themselves |
| Localization (user 2026-09-29) | **the whole book in German and English**, and it must localize **automatically for every kind of entry** (scalability): every reader-facing text is `{"de", "en"}` or a `ui.json` key, the book's own labels live in `strings.json`, and the build **fails** when any entry of any layout lacks a language (`codex_data._localized`). One build per language (`DUSK_CODEX_LANG`) |
| Concealed Ancients (user 2026-09-29) | an undiscovered Ancient's card shows **only runes and question marks**, no placeholder portrait; the one readable line is a fragment the player already knows (e.g. "Fragment: Moosling") |

**Integration in A7** (ask the open points at phase start):

1. Runtime export of the frames with their maps (UV, tabs, glow) into
   `game/assets/runtime/ui/dusk_codex/v1/` with provenance hashes; a dated
   backup and the integration gates of CLAUDE.md apply.
2. A menu scene: the book at 2× native scale, everything else hidden; the
   game draws each page at runtime (pixel font, the entry's layout) into a
   page texture and maps it through the frames' UV maps with the C+ tone
   table, as the review player does; carried tabs from the clips' tab paths.
3. The entry data moves to game data (the same JSON), findings into the
   per-player save (personal in co-op, serialisable, host-validated like the
   A3 lore cards); hooks: A3 lore cards and shape / material discovery, A7
   seen / caught / defeated, Ancient lines and traces, the element circle.
   **Localization is automatic for every kind of entry** (user 2026-09-29):
   the runtime page renderer resolves every text through the game's language
   setting, new entry kinds and layouts get their texts in all languages by
   the same rule, and the export/import check rejects an entry that lacks a
   language, so the book scales without per-entry localization work.
4. Input: open / close, turn, fast flip, chapter jump by tab, with mouse and
   controller.

Open for A7 (§13.18): the key that opens the book; whether it pauses single
player (co-op never pauses); page sounds (A8); how strong the hints are
(§13.15).

English creature names (user 2026-09-30): Slime, Moosling, Threadfox
(Fadenfuchs), Frost Snipe (Eisschnepfe), Ember Beetle (Glutkäfer), Pebble Newt
(Kiesel-Molch). The invented teaser placeholders "Eisklang" and "Sandecho" are
removed (the Eisschnepfe is the real frost being).

### 15.3 A5.5 map + compass decisions (user, 2026-09-28)

Four question rounds with mockups from the live generator
(`artifacts/a55-mockups/`: map looks `map_A/B/C_7340125.png`, orientation
`map_A_iso_7340125.png`, compass `compass_K1..K4.png`, overlay
`overlay_T2/T3.png`; scripts `sample_world.gd`, `render_*.py` alongside).
Build plan: `Documentation/progress/alpha-a55.md` on the planning branch
`feature/a5.5-map-compass` (not merged). Ported here on 2026-09-30 from that
branch's §15.1 during the plan restructure; this section supersedes the
branch's edits of the former single-file plan.

| Topic | Decision |
|---|---|
| Look | **A terrain pixel map**: the pack's biome colours, stepped relief (dark wall line on the lower side, light rim on the upper), shores, trees/bushes/large rocks as pixel dots; 1 map pixel = 1 m |
| Orientation | **Like the iso camera**: up on the map = up on the screen (world −x −z); baked directly in the rotated pixel grid (no rotated texture, no jaggies) |
| Presentation | **Half-transparent over the running world, variant T3**: the world is darkened ≈ 70 %, the map is opaque, a teal rim marks the edge of the explored area |
| HUD | **Hidden** while the map is open (only the map, its markers and key hints) |
| Pause | **The world keeps running**, also in single player (the map is not a pause screen); the **player stands still** while it is open (controls off, as with the panels) |
| Opening | **M** (kept free by the mode wheel, whose matter list is on G; user 2026-10-09); pad **Back tap** opens the map, **Back hold** opens the fusion altar (A3 binding changes to tap/hold) |
| Navigation | **Three fixed pixel zoom steps** (wheel / LB RB), pan by dragging / stick, one key centres on the player (Space / Y) |
| Exploration | **40 m radius** around the player, revealed permanently while walking, soft stepped pixel edge; available **from the start** (no unlock) |
| Co-op exploration | **Personal** (like level and matter); a **map table** merges maps |
| Map table | A **furnishing piece** (the mode wheel's layer Einrichten, own plot only, C+ look through the Blender pipeline); **E merges both ways**: the player's explored area goes onto the table and the table's onto the player's map (shared pins do not need the table, see Pins) |
| Map content | Terrain, water, vegetation; **own and seen buildings and plots** (built columns in their material colour, pieces, plot boundaries); **rift remnants and Ancient traces once seen**; **terrain edits as last seen** (a place updates when the player is there again); **foreign cores (and later villages) once discovered**; co-op players live |
| Pins | **8 symbols** (star, house, cave, question mark, crystal, tree, danger, heart) + an optional **short name** (pad: Steam on-screen keyboard); **private or shared per pin** (chosen when placing; a shared pin appears **live** for every player); **100 pins per player** (start value); one pin can be the **waypoint** |
| Compass | **K1 edge arrows**: arrow + icon + distance at the screen edge while a target is off screen, hidden when it is on screen. Targets: **own core, own echo (with its time left), waypoint pin, co-op players (name + distance), last bed** |
| Not chosen | Map style B (cartographer) and C (rift artefact); north-up; compass band, ring or round compass; chunk-wise reveal; whole map visible |

Open (found on 2026-09-30, asked at the A5.5 start): the pad Back button.
A4.5 (§15.1) gives a short press to the fusion panel and a 0.5 s hold to the
grid toggle; this section gives tap to the map and hold to the fusion altar.
