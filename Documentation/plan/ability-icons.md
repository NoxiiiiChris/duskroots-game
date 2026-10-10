# Alpha plan — Ability icons

Plan for the attack and skill icons of the mode wheel (rift-tool.md §4.2) and,
later, the nodes of the Rissgeflecht (progression.md §6.1). Started 2026-10-10
on the user's references (six Pinterest sheets, kept outside the repository in
`~/Downloads/Inspo/ability_icons/`). Worked out with Codex (`codex exec`,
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
| Master canvas | 48 x 48 texels, full bleed | One texel per screen pixel at HUD scale 2, the wheel's rule for detail icons |
| Disc | 48 texels across (24 HUD units) | The band is 26 units wide; entries stand 28 units apart on the arc, which leaves 4 units between discs |
| Motif | inside a circle of 40 texels, the strokes that carry the meaning inside 36 | Rays, trails and the halo may run to the edge; cutting their tips must not change the meaning |
| Strokes | at least 2 texels wide where they carry the meaning | Readable at HUD scale 1, where the picture is halved |

Codex proposed 40 texels (the size of the rejected symbols); the user chose 48,
the size the band holds. The safe circles are start values, judged on the
anchor sheet in the wheel.

## 4. Picture grammar (from the references)

- **Ground:** two dark tones of the icon's hue, a sparse halo of pixel dither
  behind the motif, darker towards the rim. No frame, rim, bevel or lettering
  in the art; a frame or ring is the game's.
- **Motif:** one silhouette that reads at a glance, built from clear pixel
  clusters; a deep coloured outline (never pure black), one crisp highlight
  cluster from the upper left.
- **Tones:** the motif in a hue-shifted ramp of five steps, the ground in two,
  plus a neutral ramp of three steps for what is not energy (steel, stone,
  bone, bark). Twelve fixed tone slots with the outline and the glint.
- **Told apart by motion first, subject second.** Casting forms: Stoß an
  outward rupture, Zeichnung a drawn directional stroke, Aura an enclosing
  field, Ruf a rising or converging signal, Siegel a closed deliberate mark.
  Focus forms: Klinge a narrow cut, Wucht a broad impact, Faden a taut curved
  strand, Splitter angular fragments flying apart; the Rissschnitt stays a
  diagonal rift cut. No icon is another one mirrored, turned or recoloured.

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

Fight (layer Fokusform), all in the player's element: Rissschnitt (strike),
Klinge (blade), Wucht (force), Faden (thread), Splitter (shard).

Spells (layer Zauber), with form and colour; the motifs are proposals for the
prompt and are judged on the sheets:

| Spell | Form | Colour | Motif proposal |
|---|---|---|---|
| Bruchwelle (break_wave) | Stoß | player | a ring of ground breaking outward into blocks |
| Rissentladung (discharge) | Stoß | player | a held charge released as a forked bolt |
| Erdstoß (earth_thrust) | Stoß | earth | a wedge of ground thrust up, clods flying |
| Glutatem (ember_breath) | Stoß | flame | a cone of embers fanning out |
| Eishauch (frost_breath) | Aura | frost | a breath curling into ice crystals around a centre |
| Gleiten (glide) | Aura | player | a falling leaf shape held on a cushion of air |
| Materiesog (matter_pull) | Aura | player | cubes of matter spiralling inward |
| Rissschild (rift_shield) | Aura | player | a curved pane of rift light, a blow glancing off |
| Rissblick (rift_sight) | Aura | player | an eye opening inside a pulse ring |
| Umformen (reshape) | Zeichnung | player | a lasso loop carrying a block along its line |
| Rissbrücke (rift_bridge) | Zeichnung | player | a drawn band of light spanning a gap |
| Wurzelgriff (root_grip) | Zeichnung | nature | roots growing along a line, gripping |
| Schöpfen (scoop) | Zeichnung | water | a ribbon of water lifted along a stroke |
| Lockruf (lure) | Ruf | player | sound rings rising from a small horn shape |
| Seelenruf (soul_call) | Ruf | player | a wisp leaving the hand and pointing ahead |
| Heimruf (home_call) | Siegel | player | the rift core inside a closed ring, a path leading in |
| Abdruck (imprint) | Siegel | player | a stamped block pattern, one copy lifting off |
| Lichtkeim (light_seed) | Siegel | player | a seed in the ground with a steady light above |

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
4. **Rework per icon:** find the generated pixel pitch, sample down to 48 x 48
   with hard pixels, reduce to the tone slots without dither, then repair
   silhouette, outline and stray pixels by hand. A sheet with an uneven grid,
   soft edges, lettering, repeated or mirrored motifs or a tinted gutter is
   generated again, not repaired.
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
- The motif of every spell and node, on its sheet.
- How the Rissgeflecht shows a node's stages and its locked and rune states
  around the disc (with the tree, A6).
