# Cave creatures and elementals: Hohlspinne, Glimmfalter, Erzknacker

Source: the user's picks of 2026-10-09 for phase A4.8 caves
([plan/world.md §3.2](../../plan/world.md), row "Caves: rift entrances") and
the question rounds of the build session (branch `feature/a48-cave-creatures`,
2026-10-09) on concept blockouts (`artifacts/cave-creatures/sheet1..5`, built
by throwaway scripts). Inspiration: `~/Downloads/Inspo/` "Dunkle Hohlspinne mit
Mondsymbol.png", "Symmetrischer Dämmerwurzel-Falter-Sprite.png" and the user's
elementals image (four floating golems: earth, sand, fire, ice).

The cave space, the rift gate and the spawn sites belong to the cave session
(branch `feature/a48-caves`); the creatures are reviewed on the prop stage.

## Decisions for all of them (user, 2026-10-09)

| Topic | Decision |
|---|---|
| Models | **Self-modelled in Blender**, no Meshy GLB; **no triangle limit, but efficient; quality at the highest level** |
| Pipeline | Blender pixel pipeline in the look of the existing mobs, eight directions, planned gaits at the 100 ms beat, motion data exported, `ActorContact`, `Footfalls`, `WorldImpacts`, Dämmerkodex entries in German and English |
| Pivot | One pivot in every direction for all three cave creatures |
| Order | The cave creatures first; the elementals follow in their own sessions with their own question round |
| Kiesel-Molch | The existing mob only gets cave spawns (no new model) |
| Mini bosses | Later, not in this package |

## Hohlspinne

| Topic | Decision |
|---|---|
| Look | Blockout A: a dark spider with a **matt** pale crescent on the abdomen and pale eyes, nothing glows |
| Size | Medium: leg span about 1.05 m, body knee-high |
| Element | **The rift's element** (mark and damage follow the cave's element; one figure, several colour variants) |
| Lurking | A thread from above **and** walls: unseen above the picture with only a faint shadow on the ground, it lets itself down on a thread and lands; it also sits visibly on rock walls and leaps from there |
| Light | A lurking hunter in the dark: it attacks where it is dark, backs away from light islands (crystals, fungi, lamps) and for a moment from the flash of the player's attacks; the player's own glow does not hold it off |
| Clips | Full list plus a ranged attack: creep (slow, 8 poses) and scuttle (fast, 4 poses) as planned gaits with quick step turns in a fight, lurk on a wall, descend on the thread and land, leap from the wall, bite, flinch from light, two idle variants (cleaning its legs, feeling), **web throw** (a lump of thread that slows the player for 2 s; its own small Blender object like the ice shard), idle, hurt 3, death 8 |

## Glimmfalter

| Topic | Decision |
|---|---|
| Look | A dark moth with glowing wing patches, antenna tips and eyes |
| Glow colour | **The rift's element** (like the cave's crystals) |
| Size | Medium: wingspan about 0.4 m; a swarm |
| Behaviour | The swarm wanders slowly **from find to find** (crystals, fungi, ore veins) and rests a while at each; approached fast or struck it scatters and gathers again later |
| Locomotion rule | Read as for the Eisschnepfe: each moth is a figure of its own, the body flies on smoothly, the wing poses change at the 100 ms beat |
| Clips | Flutter (6), glide or sink (3), sit with a slow wing beat (4), take off, land, scatter (fast), and since single moths are **vulnerable**: hurt, death; a struck moth falls and drops a little glow dust |

## Erzknacker

| Topic | Decision |
|---|---|
| Look | An armoured beetle with crusher mandibles that carries the **ore of its vein** as crystals on its back: four variants (copper, iron, silver, Dämmererz; Dämmererz glows) |
| Size | Medium: about 1.1 m long, knee-high |
| Hostility | Neutral while the player only passes. Mining its vein (Dissolve) or striking it: it threatens briefly (mandibles clack), then attacks; leaving the vein alone and walking away calms it |
| Drops | 2 to 5 units of the ore on its back, beside the vein's own 4 to 16 |
| Clips | Full list plus an area attack: walk (tripod, 6 poses) and a charge run for the ram (4 poses) as planned gaits, feed on the vein (6, sparks), threaten (4), mandible strike (7), ram with a run-up, pull the head in (shell) when hit, two idle variants (scenting, whetting the mandibles), **ground slam** (stomps and throws rock splinters around it: a self-modelled effect, dust in the ground's colour), idle, hurt 3, death 8 |

## Elementals (own sessions, after the cave creatures)

| Topic | Decision |
|---|---|
| Idea | Floating elementals in the Duskroot style after the user's image, **two per element**: a hard melee fighter and a mage |
| Elements | **All eight**: nature, earth, water, flame, frost, sun, moon, star; the image's sand figure becomes the sun elemental |
| Size | Medium: about 1.45 m, the mage as tall but slender |
| Open (asked in their session) | where they live, behaviour and values, clip lists, how the locomotion rule reads for a floating body, element-specific attacks and effects |

## Model gate (user, 2026-10-09, on the pixel renders of the self-modelled sources)

| Creature | Decision |
|---|---|
| Erzknacker | Model approved ("Passt so"), with one change: **the ore needs more structure, texture and detail**. Reworked and approved in the second round: faceted crystals with a light, a middle and a dark side, growth bands, glints, a druse of small crystals, a socket of broken rock, and ore in the armour's joints round each cluster. The four ore variants come from one render: the ore wears a key ramp that the game recolours per vein |
| Hohlspinne | Model approved. **Only the crescent** marks it (two pairs of spots on its back, offered so that the element shows from behind, were not chosen). The crescent and the eyes wear a key ramp recoloured by the rift's element, matt |
| Glimmfalter | First model **rejected: rebuild completely** ("das sieht aus, als hätte es ein Dreijähriger gemalt": flat wings with oval patches, about 52 x 28 px). Second model approved ("Passt so"): wings and antennae **drawn pixel by pixel** at the game's texel size (a glowing crescent on the fore wing, a glowing ring on the hind wing, glowing dots in the scallops of the edges) on a modelled body; it **hovers reared up**, so its wings face the viewer, and **sits with its wings folded to a roof, opening them slowly to half** (the slow wing beat) |

Measured on the models: Erzknacker 1.1 m long, 0.91 m wide, 0.38 m high at the back (0.6 m with the
crystals); Hohlspinne 1.15 m over the leg tips, 0.56 m high (the size of the blockout picked as
"mittel", whose label said 1.05 m).

## Paces and steps (user, 2026-10-09)

For comparison: the player walks 1.9 and runs 3.9 m/s; the Glutkäfer walks 0.3, the Kiesel-Molch rams at 2.0 m/s.

| Creature | Decision |
|---|---|
| Erzknacker | Walk **0.4 m/s** (tripod, 6 poses), charge run **2.0 m/s** (4 poses): just faster than the player's walk, running escapes it. Its step is heard **by distance**: a heavy tread every 0.4 m |
| Hohlspinne | Creep **0.6 m/s** (8 poses), scuttle **2.6 m/s** (4 poses): faster than the player's walk, slower than the run. **No step sound of its own** (a lurking hunter; the ground under it is heard softly) |
| Glimmfalter | The swarm wanders at **0.7 m/s** and scatters at **3.0 m/s** |

Told and not objected: on the spot the beetle and the spider turn in steps, in a fight in quick steps
(as the Glutkäfer, no hop); the spider walks in alternating fours.

## Rig and animation gates (user, 2026-10-09, on pictures and the review pages)

| Topic | Decision |
|---|---|
| Rigs | Erzknacker and Hohlspinne rigs approved on their stress poses ("Passt so"); the Glimmfalter flies and sits on the postures of its model gate |
| Hohlspinne on a wall | It lurks **head down** |
| Hohlspinne's thread | **The game draws it** (a line from the spinnerets upward); the export carries where the spinnerets are in every pose of the descent, the landing and the web throw |
| Clips | All clips of the three creatures approved ("Passt so"): Erzknacker 40, Hohlspinne 37, Glimmfalter 8 |
| Sparks as the Erzknacker feeds | **The game's particle engine**, at the mandible tips (the export carries that spot and the moments) |
| Web lump | Form and size approved: a wound ball of thread with a trailing strand of silk, 13 cm. Colour: **always silk pale**, not the rift's element |
| Rock splinters | Three forms approved (a long shard, a chunk, a sliver; 12 to 18 cm). Colour: **the ground's** (the game recolours them like its dust) |

How the clip lists were read while building (shown with the clips, approved with them): the ram
is the telegraph `ram_windup`, the planned charge and its own end `charge_hit` (the charge's stop
with the blow laid over it, so no foot slides); pulling the head in is three clips (in, held, out);
the spider's leap is two poses on the wall, three in the air while the game carries it, two on the
ground; it dies on its back; the moth sits standing on its legs so that its folded wings rest on
the ground.

## Open points of the cave creatures (asked before the matching step)

Values (health, damage), the element variants' colours on the spider and the
moths, the glow dust (a matter or an ingredient), spawn numbers per difficulty
tier (with the cave session), the grounds' tones for the rock splinters, sounds
(the phase's audio check). All of them belong to the game package.
