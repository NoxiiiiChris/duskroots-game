# Alpha plan — Ability icons

Plan for the attack and skill icons of the mode wheel (rift-tool.md §4.2) and,
later, the nodes of the Rissgeflecht (progression.md §6.1). Started 2026-10-10
on the user's references (seven Pinterest sheets, kept outside the repository
in `~/Downloads/Inspo/ability_icons/`). Worked out with Codex (`codex exec`,
read-only, the six references attached). Every decision here was given by the
user; open details are asked, not decided.

## 1. Decisions (user, 2026-10-10)

| Topic | Decision |
|---|---|
| Existing symbols | The combat symbols v1 and the wheel's other icons are rejected ("alle Mist"). They are never a style reference; the level is set by the user's references alone. This supersedes "v1 approved" of rift-tool.md §4.2 |
| Shape | **Medallion**: every entry of the band is a round disc that travels the arc upright. Chosen on a mockup at the wheel's real measures over ring segments (the motif is cut at the narrow inner edge) and over segments with a lens at the pointer (the shape jumps on landing) |
| Build-up | **A painted picture with its ground**: a dark ground with a halo in the element colour, one bold motif on it. No free-standing motif on a ground the game draws |
| Colour | **The player's element**: fight icons and spells without an element of their own take the colour of the player's element; element-bound spells keep their element's colour. Each icon is therefore reduced to fixed tone steps and recoloured |
| Production | **Generated, then pixel rework**: Codex's image is brought onto a true pixel grid, reduced to the fixed palette and repaired by hand; the user approves every sheet before it enters the game as a new version. For ability icons this replaces "generated sheets are concepts only, the shipped icon is rebuilt by hand as a tone map" |
| Size | **A disc of 48 px** (24 HUD units), chosen on mockups at 48 and 40 px |
| Scope | **Attacks and spells first.** The element symbols stay for now; the wheel's other icons stay in the revamp of A8.5 |
| Symbols (after round 1) | The first anchor sheets were rejected: the user could not tell what the motifs were, and they were not real pixel art. Every icon is **a symbol that names itself** (as in the references: fist, sword, shield, eye, snowflake) and **real low-resolution pixel art like the references**: a true grid, flat colours, no glow. The normal attack is a **punch that sends out a ring**: its icon is a fist with an impact ring |
| Anchor sheet (2026-10-11) | Round 2 is approved: sheet `2026-10-11_codex_S0_r2_g24_c1`, brought onto the grid, is the **style target for every further icon**, and its nine symbols fit. The art grid is **48 pixels**, one per screen pixel (a 24 grid would mean drawing every icon by hand). The attack is named **Rissschlag** (EN Rift strike); "Rissschnitt" was a name from the wheel's build |
| Spell sheets (2026-10-11) | The sheets of the remaining fourteen spells are approved: **all symbols fit**. Abdruck is the **stamp** (the cube with its outlined copy is dropped). With the anchor's nine, the symbols of all five fight icons and eighteen spells stand |
| Element ramps (2026-10-11) | The **nine ramps are approved** on the proof sheet (`tools/ability_icons/ramps.json`). Steel and stone **stay in the element's colour**, as on the approved sheets; the neutral slots stay free. **Lichtkeim follows the player's colour**, although its sheet picture was green |
| Masters v1 (2026-10-11) | The **23 repaired masters are approved** (`tools/ability_icons/masters/v1`). Materiesog keeps its upper cube cut by the disc |
| Normal maps (2026-10-11) | **None for the wheel's icons.** A trial (a relief derived from the masters, a light walking around the disc) was barely visible at the real size inside the palette and left the flat colours when added smoothly. They may be looked at again for the Rissgeflecht |
| States (2026-10-11) | Approved on a mockup, see §2. The four focus forms to come show **dimmed with the padlock**; the cooldown veil runs **for the Rissschlag too** (0.35 s). The **padlock icon is to be redrawn soon** (user); path and style are asked before it is built |

## 2. Consequences of the shape

The disc is the same in every position of the dial, so the art is never
rotated or resampled and nothing is cut differently while it turns. The
picture is painted as a full square; the disc is a mask.

- **One master per subject**, used by the open wheel, the collapsed wheel and
  the Rissgeflecht nodes. The six keystones that are also spells share one
  picture.
- **The mask is baked at export** (the disc never changes), so the HUD keeps
  drawing a plain texture and needs no shader or textured polygon.
- **States are drawn by the game over the unchanged picture**, never as art
  variants (`AbilityDisc`; mockup approved by the user 2026-10-11): a
  neighbour fades with its distance; the chosen disc has a gold ring and the
  wedge (collapsed, the rest disc's rim is the ring); a locked one is dimmed
  with the padlock at the lower right; an unknown one is a dark rune disc
  with a bronze ring and an unlit diamond; a cooldown is a dark veil on the
  outer ring only, leaving clockwise in eighths on the world's beat; not
  enough energy dims the picture and rings it in the HUD's warning colour. An
  overlay never covers the centre of the motif. The wheel wires what the game
  knows today: the lock of the forms to come, the Rissschlag's cooldown and
  its energy cost. The rune disc is wired with the spells (A6).

## 3. Format

| Value | Size | Why |
|---|---|---|
| Master canvas | a full-bleed square, 48 x 48 screen pixels at HUD scale 2 | The disc's size on the band |
| Art grid | 48 x 48, one art pixel per screen pixel | The image tool draws finer than a 24 grid whatever it is told, and reducing its sheet to 24 turns the symbols to mud; 48 keeps them |
| Disc | 48 screen pixels across (24 HUD units) | The band is 26 units wide; entries stand 28 units apart on the arc, which leaves 4 units between discs |
| Symbol | fills the central circle, about 80 percent of the picture's width | The corners are lost to the disc; nothing that carries the meaning stands there |

Codex proposed a disc of 40 pixels (the size of the rejected symbols); the user
chose 48, the size the band holds.

## 4. Picture grammar (from the references)

- **A symbol first.** One big, simple symbol from the vocabulary everyone
  knows, as the references use it; its silhouette alone names it at the
  wheel's size. No scene, no landscape, no particles. No icon is another one
  mirrored, turned or recoloured.
- **Real pixel art:** a true grid, flat colour clusters, at most eight
  colours a picture, no anti-aliasing, gradient or glow; light is a brighter
  flat colour. Dither only sparingly in the ground.
- **Ground:** the darkest tone of the icon's hue with at most one ring or
  burst of the next tone behind the symbol. No frame, rim, bevel or lettering
  in the art; a frame or ring is the game's.
- **Symbol:** a dark outline, inside it three to four tones up to a pale
  highlight from the upper left.
- **Tones:** the symbol in a hue-shifted ramp of five steps, the ground in
  two, plus a neutral ramp of three steps for what is not energy (steel,
  stone, bone, bark). Twelve fixed tone slots with the outline and the glint.

## 5. Colour and palette

Every master is an indexed picture in the twelve tone slots. The export
paints the element slots with the ramp of an element: for a fight icon and a
spell without an element once per element (nine: rift, nature, earth, water,
flame, frost, sun, moon, star), for an element-bound spell once in its own.
The ramps are built new against the references (hue-shifted, highlights warm,
shadows cool) and reviewed as a proof sheet: the five fight icons in all nine
elements. Pale elements are checked for the silhouette against the ground.

As built (approved 2026-10-11, `tools/ability_icons/ramps.json`): the slots in
order are ground 0 to 1, symbol 0 to 4, neutral 0 to 2, outline, glint. The
element's tones form one ladder from dark to light (ground, symbol, glint);
the ring or burst behind a symbol uses the ground's second tone and the
symbol's two darkest. The rift ramp is measured from the approved teal
pictures; flame, frost, water and nature keep the tones of their approved
spell pictures with the missing steps added; earth, sun, moon and star are
new. `proof_sheet.py` measures the lightness step from the lit symbol to the
ground and outline beside it and fails for an element that falls below nine
tenths of the rift ramp's; no element does.

For the generation every icon without an element is painted in the rift teal,
so the reduction to tone slots is a matter of brightness inside one hue;
element-bound spells are painted in their element's colours.

## 6. Subjects

The symbols come from the references' vocabulary (review board
`~/Downloads/Inspo/ability_icons/symbol_board_v1.png`: every subject beside
the reference symbols it follows) and are approved on their generated sheets
(user 2026-10-11). The raw sheets and their copies on the grid lie beside the
board: `2026-10-11_codex_S0_r2_g24_c1` (the anchor), `..._S1_r1_g48_c1`,
`..._S2_r1_g48_c1` (Abdruck is its sixth picture), each with `_snap48`.

Fight (layer Fokusform), all in the player's element:

| Entry | Symbol |
|---|---|
| Rissschlag (strike), a punch that sends out a ring | a fist with an impact ring |
| Klinge (blade) | a sword with a slash trail |
| Wucht (force) | a hammer with an impact star |
| Faden (thread) | a whip cord in an S-curve with a loop |
| Splitter (shard) | three crystal shards in flight |

Spells (layer Zauber), with form and colour:

| Spell | Form | Colour | Symbol |
|---|---|---|---|
| Bruchwelle (break_wave) | Stoß | player | cracked ground inside a ring |
| Rissentladung (discharge) | Stoß | player | a lightning bolt |
| Erdstoß (earth_thrust) | Stoß | earth | rock spikes bursting from the ground |
| Glutatem (ember_breath) | Stoß | flame | a blown flame |
| Eishauch (frost_breath) | Aura | frost | a snowflake |
| Gleiten (glide) | Aura | player | a feather |
| Materiesog (matter_pull) | Aura | player | a vortex carrying cubes |
| Rissschild (rift_shield) | Aura | player | a shield |
| Rissblick (rift_sight) | Aura | player | an eye |
| Umformen (reshape) | Zeichnung | player | a cube circled by two arrows |
| Rissbrücke (rift_bridge) | Zeichnung | player | an arched bridge (no model in the references) |
| Wurzelgriff (root_grip) | Zeichnung | nature | roots closing like fingers |
| Schöpfen (scoop) | Zeichnung | water | a wave with a drop |
| Lockruf (lure) | Ruf | player | a horn with sound arcs |
| Seelenruf (soul_call) | Ruf | player | a ghost light |
| Heimruf (home_call) | Siegel | player | a house inside a spiral |
| Abdruck (imprint) | Siegel | player | a stamp pressing its pattern on a block (no model in the references) |
| Lichtkeim (light_seed) | Siegel | player | a sprouting seed under a star |

Rissgeflecht nodes (36 in six branches, six of them the keystone spells
above): their motifs are set when the tree is built (A6), on the same format.
A node's stages are shown by the game around the disc, not in the picture.

## 7. Production path

Sources and tools live in `tools/ability_icons/`; the briefing for Codex is
`tools/ability_icons/prompts/ability_icons_v1.md`.

1. **Anchor sheet** (3 x 3): the five fight icons and four spells of different
   forms and colours (Glutatem, Rissschild, Rissbrücke, Lichtkeim). It fixes
   the style; nothing else is generated before the user approves it at the
   wheel's size.
2. **Batches** of at most nine icons, each with the approved anchor sheet
   attached as the style target: the remaining fourteen spells, the tree
   nodes with A6.
3. **Sheet layout:** equal square full-bleed pictures on wide gutters of one
   flat key colour; cropped by the measured grid. Attached every time: the
   references, the layout template and the wheel mockup.
4. **Rework per icon:** `snap.py` measures the sheet's grid, reduces every
   picture to a few flat colours without dither and gives each cell of the
   art grid the colour most of its area has. The art grid splits a picture
   evenly; on request (`--mesh ppa`, user 2026-10-15) it follows the pixel
   borders proper-pixel-art finds, fitted to the art size by merging the
   narrowest and splitting the widest cells. `tone_slots.py` gives each of
   those colours the slot of the nearest tone of its family's ramp and writes
   an indexed master per icon (`masters/v0`, listed in `icons.json`).
   `repair.py` writes the next master version: it clears single stray pixels,
   sorts the outline anew and applies the hand's edits written down per icon
   (`repairs/<version>.json`). A version the user approved carries the file
   `APPROVED` and is never written again. A sheet with an uneven grid, soft
   edges, lettering, repeated or mirrored motifs, a tinted gutter or a symbol
   nobody can name is generated again, not repaired. A picture's corners are
   lost to the disc: what the disc cuts off a symbol is redrawn inside it (v1:
   the sword's point, the main crystal's point, the drop of Schöpfen).
5. **Review:** each sheet at original size and enlarged with hard pixels, on
   the disc, in the wheel mockup (resting, turning, collapsed) and in all nine
   elements where it is recoloured (`proof_sheet.py`, with `--own` for every
   icon in its own colour and a plain sheet for `wheel_mockup.py`).
6. **Export** only into a new version folder: `export.py` writes
   `game/assets/runtime/ui/ability_icons/v1/` (one atlas, a column per icon
   and a row per colour, the disc baked into the alpha; an index with the
   hashes of the atlas and of every source; `--check` runs in the suite) and
   a dated backup outside `game/`. The class `AbilityIcons` replaces
   `CombatSymbols`; the combat symbols and their tool left in the same
   package after a usage check (2026-10-11; backups in
   `~/Desktop/Duskroot_Archive/`: `2026-10-11_ability_icons_v1.zip` sha256
   `a86018c2…`, `2026-10-11_combat_symbols_v1.zip` sha256 `3dbbd70a…`).

The integration gates of `.claude/rules/art-and-creatures.md` hold: no sheet
enters the game on a passing check alone. The path as a checklist for a new
icon is the skill `.claude/skills/duskroot-icons`.

## 8. The whole wheel and the menus (user 2026-10-11)

- **Every icon of the wheel is a disc** (masters v2, then v3): the modes, the
  layers, Formen and Auflösen, templates, building pieces and furniture in
  the player's colour; the 32 materials in their own natural colours
  (`"colour": "own"`, bound to the atlas' first row). A material is its 48 px
  disc wherever it shows: wheel, cost row, matter list, chest, fusion, core.
  The atlas lies in bands of 32 columns; the padlock is the small grey one of
  the overlay mockup, in a cell of its own.
- **Element discs** (v3): an element stands beside materials as the approved
  element symbol, doubled, on a disc of its own ramp (`element_discs.py`,
  sheet E1). The free symbols stay everywhere else.
- **The wheel is a chain of medallions** (mockup A, flat; a normal-map-lit
  variant was shown and not taken): every entry in a bronze socket, the
  chosen one in a notched gold one, the mode's disc in the hub frame with the
  mode gems on its rim, the layers as half discs in small sockets
  (`WheelChain`, parts `ui/mode_wheel/v1` from `dial_parts.py`). Nothing
  lies under the chains: the sockets are joined by small bronze links and
  the world shows between them (the translucent blue band was rejected as
  out of place; only the height gauge of a drawn stroke keeps a dark band).
  Open, the hub is 1.5 and the chosen entry 1.25 times the chain's size; at
  rest both shrink to it and the chosen entry rests close to the hub.
- **Chest:** a new casket drawn for the discs, stacked from lid, one
  repeating row and front (`ui/chest/v1`, `chest_parts.py`); a chest shows
  its own number of rows (two today, upgrades are a later package).
- **Menus:** a hovered disc glows; a hovered target shows the name of its
  matter as plain outlined text, without a plate.
- **Wheel sounds:** tick, mode, layer and refuse, wood and leather.
- Codex draws through its CLI and gives second opinions read-only; it never
  writes code or decides.

## 9. Open (asked, not decided)

- Done 2026-10-12: the Rissgeflecht's node symbols. Of 36 nodes and 6 seams,
  14 use discs that existed (six keystone spells, four focus forms, four
  seam spells); the other 28 were drawn on sheets N1 to N6, approved by the
  user picture by picture on the snapped disc and again as masters, and are
  in masters v4 and runtime atlas v4 (131 icons and the padlock; ids
  `node_<branch>_<node>`, `seam_shard_burst`, `seam_in_step`; the 103 icons
  of v3 byte-identical). Readability came before fitting the world (a
  stopwatch was drawn, then replaced by a rope loop with a bolt).
- Decided 2026-10-12 (progression.md §6.2): the Rissgeflecht shows a node's
  stages as small diamonds on the socket's rim; locked and unknown are
  `AbilityDisc`'s states; seams, keystones and sealed sockets get frames of
  their own.
- Done 2026-10-24 (build rework package 7, build-rework.md §2.13): the four
  ore blocks `mat_copper_block`, `mat_iron_block`, `mat_silver_block` and
  `mat_dusk_stone` in their own colours, drawn on sheets M6 and M7 (M6's
  copper lost its patina and its iron most rivets on the 48 grid, so both
  were drawn again), picked and approved by the user as discs at the real
  size; masters v6 and runtime atlas v6 (136 icons and the padlock; the 132
  of v5, which added Graben's `work_dig` on 2026-10-15, byte-identical).
  `generate.py` passes the Codex model (`-m gpt-6.1-sol`). The v5 runtime
  folder went on the user's yes; every version's backup lies in
  `~/Desktop/Duskroot_Archive/` (`2026-10-24_ability_icons_v6.zip`).
- Done 2026-10-26 (build rework package 6d, build-rework.md §2.2): the
  band's block shapes `shape_half`, `shape_stair` and `shape_slope` in the
  player's colour replace the stand-ins (`bld_plate`, `tpl_stairs`,
  `tpl_ramp`). Sheet W7 (picks 1, 3 and 5) was rejected on its proof as below
  the other icons' quality; W8, its second round with the build discs'
  surface detail (carved stone, cracks, chipped corners, a glint), gave a
  stone slab, a stone step and a stone wedge (pictures 1, 3 and 5), approved
  by the user as discs in all nine ramps beside the door and the stairs.
  Masters v7 and runtime atlas v7 (139 icons and the padlock; the 136 of v6
  byte-identical); the v6 runtime folder is removed, its backup and v7's
  (`2026-10-26_ability_icons_v7.zip`) lie in the archive.
- Done 2026-10-27 (fish F6, creatures.md §8.1c): the fish's nine materials in
  their own colours, eight individually painted element scales (user
  2026-10-27: not one motif recoloured) and the fish bones. Sheets M8 (six
  scales, all approved), M9 (moon and star scale, rejected: they read as the
  moon and a crystal; fish bones in four takes, take 3 approved) and M10
  (the moon and star scale again as scales, takes 1 and 4 approved). Masters
  v8 and runtime atlas v8 (148 icons and the padlock; the 139 of v7
  byte-identical); the v7 runtime folder is removed, its backup and v8's
  (`2026-10-27_ability_icons_v8.zip`) lie in the archive.
- The sounds and the figure's feedback of the new effects; effects on
  creatures and their place on the creature bars; other players' bars; a
  boss bar for the Ancients; the wheel's backing. The user leaves the
  missing UI elements for another time (2026-10-11).

Done (2026-10-11): §10 and §11 were played by the user from `main` and
accepted ("Passt alles"). After the play test the vitals panel and the
plaque stood 1.5 times larger (the wheel keeps its size) and the portrait
shows head and shoulders (72 texels across) instead of the face alone.
Since the UI polish (user 2026-10-14/15) they grow with the screen in whole
pixels instead (`DuskrootUiScale.vitals_scale`: 2 screen pixels per HUD unit
for every 540 rows, 4 at 1080p, 6 on a 1664-row Retina window, stepping down
to fit the width; 2 below 1080 rows), the vials' liquid is variant B with the
symbol etched into the glass (`dr_ui_vial`, `kind`), and the HUD's words
come from the text table (day, compass, level LV / ST, decimals per
language; the name line shows a placeholder until A5 gives every character
its own name).

HUD sizes (user 2026-10-16): every segment has its own size in the graphics
settings' group HUD, 50 to 150 % in 25 % steps (`HudScaleSettingsAdapter`,
settings `graphics/hud_vitals`, `hud_clock`, `hud_wheel`, `hud_bars`,
`hud_tool`, `hud_panels`; the world's interact prompt and damage numbers
have none). `DuskrootUiScale.segment_scale` takes half steps of the
screen's step (one per 540 rows), so a 75 % or 125 % step makes some art
pixels a pixel wider than others (the user's choice over coarser whole
steps). The tool layer (wheel, creature and boss bars, rift tool notes,
chest, core and fusion panels) now cancels the engine's stretch like the
vitals panel and draws in physical pixels: 2 per HUD unit at 1080p at 100 %
(before: the 1440x900 canvas stretched, 2.4 at 1080p). The wheel and the
panels never go below 2 per unit (`AbilityDisc.LEAST_PIXEL`: a disc texel a
screen pixel), so at 1080p their 50 and 75 % look like 100 %.

Decided 2026-10-11: the HUD's text stays the screen font drawn crisp, as on
the wheel; the unused parts of the old HUD art (`art/2d/ui/hq_v3`) are
removed with a backup.

Played by the user 2026-10-11: wheel sizes, chest, fusion, core, matter list
and cost row at 48 px all fit.

## 10. Player HUD and status effects (user 2026-10-11)

Chosen on four layout mockups (rails, rings, vials, split) and three further
rounds; sheets and mockups in `~/Downloads/Inspo/hud_mockups/`.

- **Layout "vials":** a portrait medallion (the wheel's hub frame at one
  texel per HUD unit) with the face of the current figure, playing its idle
  and flinching when health drops; chained to three wheel sockets, each a
  vial of liquid: health (heart), rift energy (bolt), stamina (wing), the
  amount as text under it. Level and experience under the portrait. The
  liquid is a shader (`dr_ui_vial`): a stepped surface that rocks and ripples,
  stirred when the amount changes or the body moves, flashing when low.
- **Fourth vial, the ult meter (planned; user 2026-10-18 and 2026-10-20,
  open):** a fourth socket on the chain after stamina shows the ult meter
  (`SpellAuthority.meter`, `UltMeter.share`): its liquid fills with the damage
  dealt and is full when the ult can be cast (the developer switch shows it
  full). Its symbol comes from the equipped ult's data, a fitting one for
  every ult, built to scale for the ults to come. Asked when it is built:
  each ult's symbol (a new one through the icon pipeline and the user's art
  gate), the liquid's colour, the full state (a glow or pulse, a sound), the
  socket's place in the panel. The meter is on `feature/spells-ults`; the
  spec is `Documentation/plan/ults.md` §7.
- **Status effects** stand under the vials as free icons (thick dark
  outline, drop shadow, about 22 texels, two screen pixels per texel); the
  share of time gone darkens an icon from its top; a stack above one shows
  its number. An effect without an icon of its own shows the rune stone.
- **Plaque** in the top right corner: day and time, heading, coordinates
  (three numbers), with a clock, a compass and a pin symbol. It steps to the
  top left when the player moves the vitals to the top right.
- **Art:** `game/assets/runtime/ui/hud/v2` (status atlas of 24 icons, the
  three vial symbols, the plaque and its symbols), cut by
  `tools/ability_icons/hud_parts.py` from three Codex sheets on magenta at
  each sheet's own pixel pitch (magenta is the only key: cyan is an icon
  colour), with hand repairs as data. Game side: `DuskrootHud`,
  `HudVitalsArt`, `HudClockPlaque`, `HudParts`; drawn in HUD units scaled by
  the HUD factor like the wheel, without the old low-resolution viewport.
- **Bars** (user 2026-10-14/15): the experience bar under the level is
  Codex art, `game/assets/runtime/ui/bars/v1` (variant A: bronze frame with
  diamond caps). The loading screen's bar of the same sheet set is retired
  (user 2026-10-24): the loading screen shows its progress as the rift ring
  round the planet (`MedallionOrbit`, `dr_ui_load_ring`); its `load_*` parts
  left the folder on 2026-10-25 (backup
  `~/Desktop/Duskroot_Archive/2026-10-25_hud_bars_v1_before_load_parts_removal.zip`). Sheets L1 and X1 by `tools/ability_icons/panel_sheet.py` from
  `prompts/hud_bars_v1.md`, cut by `bar_parts.py` at each sheet's own pitch
  with magenta as the only key (backup
  `~/Desktop/Duskroot_Archive/2026-10-15_hud_bars_v1.zip`). The fills are a
  liquid like the vials' (`dr_ui_bar_liquid`: the front rocks row by row,
  swirls, rising bubbles, sparkles on the loading bar, on the 8-steps beat on
  the GPU; the experience bar's silver takes the element's colour and is
  stirred by experience gained and by moving). Game side: `BarParts`,
  `HudVitalsArt.xp_fill_rect`, `DuskrootHud.xp_fill`; the loading screen
  loads every bar part, so the HUD reads none in play.
- **Effects and rules** (`StatusEffects`, save schema 9):

  | Effect | Does | Source | Repeat |
  |---|---|---|---|
  | burn | flame damage over time | lava, slag, Glutkäfer | stacks to 3 |
  | poisoned | nature damage over time | nature slime, the Hohlspinne's bite | stacks to 3 |
  | chilled | slower | frost mobs | refreshes |
  | wet | nothing by itself | wading, swimming; 20 s after | refreshes |
  | webbed | 60 % slower for 3 s | the Hohlspinne's web lump (roots later) | refreshes |
  | frozen | no movement for 1 s | cold on a wet and chilled body | refreshes |
  | slag, stagger, fire_ward | as before | as before | refreshes |

  Only a single hit adds a stack; a lasting source (lava, a puddle, water)
  refreshes. Pairs: wet and burn end each other; cold on a wet body bites
  1.5 times as hard and long; cold on a wet and chilled body freezes and
  dries it; fire ends the chill and burns half as long.
- **v2** (user 2026-10-11): blinded (a blindfold) and exhausted (a tired,
  sweating face) are drawn again on a sheet of their own (`--retakes`); every
  other icon is unchanged.
- **Reserve icons** without rules: bleed, blind, weak, vulnerable, exhausted,
  rested, fed, strength, haste, ward, regeneration, frost_ward, poison_ward,
  rift_charged, and the rune stone for an unknown effect.
- Mobs carrying effects is prepared (the rules are per actor) and built
  later.

## 11. Creature bars, prompts and the world's cold (user 2026-10-11)

- **Creature bars** (`MobBars`, chosen on mockup M3): over a creature that
  has the player as its aim (`fights_player()` on `FragmentMob`, `SlimeBrain`,
  `ElementalActor`) or took a blow, while it stands within 12 m: five
  segments in its element's colour, the pale rest of the last blow, the
  element's symbol, the level and the name (`CREATURE_*` in `ui.json`); it
  fades 4 s after the fight. The frame is drawn in code on the HUD's pixel
  grid with its corners taken off; the fill is liquid, its front rocking in
  steps and wider after a blow. A large enemy has its bar at the top of the
  screen (today the earth elemental, which lives on its test stage only; the
  Ancients have no health yet). Status effects of creatures and the bars of
  other players come later on the same bar. English creature names follow
  `qol.md` and the Dämmerkodex (Threadfox, Frost Snipe; user 2026-09-30,
  confirmed 2026-10-15). Since the UI polish (user 2026-10-14): a creature shows no
  bar before the first blow that is not steady (or while its health is below
  its maximum); then the bar stands while it fights or was hit within 4 s
  and fades 4 s after the fight; bosses keep the top bar; the Glimmfalter
  get no bar (damage numbers stay). Moosling and Fadenfuchs take damage and
  show their bar, but never die: at 0 health they are exhausted (they flee
  slower and take no more damage) and recover 5 s after the last hit at
  1 health per second (`EnduringVitals`, shared by every enduring
  creature); a tamed companion takes no damage from the player.
- **Interact prompts** (`InteractPrompt`): over a Moosling to tame, a door,
  core or chest, a rift gate and an Ancient's trace stands the icon of the
  input bound to `interact`, the one the settings show, for the device used
  last, with nothing written beside it. Since the UI polish (user
  2026-10-14) it is about 1.4 times larger on whole screen pixels per texel,
  bobs one texel on the 100 ms beat, is pressed (one texel down, darker)
  every 1.6 s and pops in when it appears.
- **Cold:** water of the snow climate chills at once; its open air chills
  an actor who stayed in it for 20 s while it snows (the day's rain) or is
  night. Shelter: a home, a tunnel's roof, a lamp or a cave's light within
  its radius (every placed lamp counts, there is no burning state); a
  flame-element actor stays warm. Only a cold blow freezes a wet and chilled
  body. Test values: 25 % slower, lingering 4 s.
