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
  variants: chosen (ring and wedge), neighbour (fade), locked (dim and
  padlock), unknown (rune disc), cooldown (a sweep in steps on the world's
  beat), not enough energy (dim and a ring in the warning colour). An overlay
  never covers the centre of the motif.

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
   art grid the colour most of its area has; then the tone slots, and
   silhouette, outline and stray pixels repaired by hand. A sheet with an
   uneven grid, soft edges, lettering, repeated or mirrored motifs, a tinted
   gutter or a symbol nobody can name is generated again, not repaired.
5. **Review:** each sheet at original size and enlarged with hard pixels, on
   the disc, in the wheel mockup (resting, turning, collapsed) and in all nine
   elements where it is recoloured.
6. **Export** only into a new version folder
   (`game/assets/runtime/ui/ability_icons/v1/`, index with hashes, a check in
   the suite), with a dated backup outside `game/`. A class `AbilityIcons`
   replaces `CombatSymbols`; the combat symbols and their tool leave in the
   same package after a usage check.

The integration gates of `.claude/rules/art-and-creatures.md` hold: no sheet
enters the game on a passing check alone.

## 8. Open (asked, not decided)

- Whether the element symbols are redone by the same path, and whether the
  revamp of A8.5 uses it for the wheel's other icons (after the anchor sheet).
- The symbol of every Rissgeflecht node, on its sheet (A6).
- The colour ramps of the nine elements, on the proof sheet of §5.
- How the Rissgeflecht shows a node's stages and its locked and rune states
  around the disc (with the tree, A6).
