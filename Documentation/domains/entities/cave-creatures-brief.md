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

Decided by the user on 2026-10-09, in two rounds: the first with the cave creatures, the second on the
pixel renders of the earth pilot (branch `feature/elementals`; how they are built is in
[docs/pipeline/README.md](../../../docs/pipeline/README.md), "Elementals").

| Topic | Decision |
|---|---|
| Idea | Floating elementals in the Duskroot style after the user's image (a heavy torso with a face, no legs, no arms, hands and fragments that float free). **One per element for now**: the hard melee fighter. The mage is dropped for the time being (its earth draft is kept outside the repository) |
| Elements | **All eight**: nature, earth, water, flame, frost, sun, moon, star; the image's sand figure becomes the sun elemental. **Each has its own shapes** on the shared rig (never one model in eight colours) |
| Whirl | Each stands with its lower body in a **"tornado" of its element**, and the whirl is animated. For earth the user picked the **close funnel of dust bands** over an open whirl of debris |
| Body | The torso is **one mass** as in the image (picked over a variant whose stones all float apart) |
| Moving parts | **Every body part moves on its own**: the figure puts itself together from the ground, falls apart and attacks. **The hands move free of the body in every direction, also seeking the player** |
| Role | A **mini boss** that guards its chamber. It **rests as a heap** of its element and puts itself together when the player comes near; it fights until the player leaves the chamber, then goes back and falls into a heap again (the disposition was left to the session on the basis "mini boss") |
| Where | **Caves only** |
| Size | **1.90 m** to its highest point while it hovers (the 1.45 m of the first round was meant for an ordinary mob) |
| Locomotion | It **glides evenly**, its poses change at the 100 ms beat and the whirl leans into the way; start and stop clips, turns in 45 degree steps (the reading of the locomotion rule for a floating body, as for the Eisschnepfe's flight) |
| Attacks | All four shared ones: **blow** (the free fist shoots out), **ground slam** (both fists, a shock wave), **whirl rush** (it rams through in a line), **splinter throw** (ranged). Plus **two of its element** each, see below |
| Phases | **Two**: below half health it rears up, the whirl turns faster and widens, the element's attacks come more often (a clip of its own for the change) |
| Open | Dämmerkodex entries (texts), what the Wirbelkern is used for (Rissgeflecht, fusion), the Wirbelkern and the ores as matter (with the cave finds) |

The two attacks of each element (user 2026-10-09, as proposed):

| Element | First | Second |
|---|---|---|
| Earth | a row of rock columns breaks out of the ground toward the player | stone shell: it pulls its stones tight (hardly vulnerable for a moment) and bursts them outward as a ring |
| Flame | ember rain: lobbed embers land on marked spots and leave slag puddles | fire trail: its whirl draws a burning trail while it circles (built 2026-10-10: a ring round the player) |
| Frost | frost breath: a cone that slows | a fan of icicles shoots out of the ground |
| Water | a flood wave rolls forward and throws back | pull: its waterspout draws the player in, then bursts |
| Nature | thorn roots break out under the player and hold for a moment | a spore cloud that stays as a poison field |
| Sun | a lance of light sweeps across the chamber | sandstorm: its whirl widens into a broad funnel that drags and scours |
| Moon | crescents fly out in an arc and come back | phase leap: it falls apart and puts itself together behind the player |
| Star | shooting stars fall on marked spots | nova: its circling splinters burst outward as a ring |

Decided by the user on 2026-10-10 (third round, on the look comparison and a diagram of the fist):

| Topic | Decision |
|---|---|
| Body look | **C+ like the props** (picked over the creature standard on pixel renders of both) |
| Clip list | As proposed, one pose per 100 ms: rest heap 1, assemble 21, fall apart 16, idle 12, glide (start 4, loop 12, stop 5), turns by 45 degrees 3 + 3, hit 4, death 18, blow 11 (wind-up and throw 7, the hand's return 4), ground slam 14, whirl rush (start 5, loop 6, stop 6), splinter throw 12, rock columns 14, stone shell 18 (pull 5, hold 6, burst 7), the change to phase two 16. **Every attack, the hit and the locomotion exist a second time for phase two** (the wider, faster whirl), so the whirl never jumps back during a fight |
| The blow's fist | **Phase one: it steers in flight** (up to 60 degrees/s, 4.5 m in 0.5 s; a sprint aside is enough). **Phase two: it hunts** for 1.5 s at 4.5 m/s (the player runs at 3.9 m/s: run, or let it hit a pillar) |
| The fist's return | It strikes, **sticks in the ground for 0.8 s** (the player can hit it there and the elemental has one hand), then flies back to its place **in a bow within 0.5 s** |
| Values (earth) | **640 health**, phase two from 320. Blow 28, ground slam 34, whirl rush 30, splinter 16 per hit, rock columns 26, the shell's ring 30. It glides at **1.6 m/s**, in phase two at **2.3 m/s**; the rush runs at 6 m/s over 7 m |
| Names (Dämmerkodex) | The **Wächter names**, with matching English names: Geröllwächter / Rubble Warden (earth), **Flammenwächter / Flame Warden** (flame; renamed by the user on 2026-10-10 from Schlackenwächter / Slag Warden, when its body became pure fire), Firnwächter / Firn Warden (frost), Flutwächter / Flood Warden (water), Dornwächter / Thorn Warden (nature), Sandwächter / Sand Warden (sun), Sichelwächter / Crescent Warden (moon), Splitterwächter / Shard Warden (star) |
| Drops | Always a **Wirbelkern** of its element (a new rare ingredient: its glowing core stays in the heap), **10-14 matter** of its element (earth: stone) and **4-8 ore by the rift's tier** (iron, silver, Dämmererz) |
| Chamber | A round chamber of about 14 m at the deepest point of **medium and hard rifts**, its element the rift's, four to six rock pillars as cover against the fists. **It does not come back**: its heap stays for good (natural caves are unique). The chamber itself is built by the cave session |

**Gates of the earth pilot (user, 2026-10-10, on pixel renders in eight directions and GIFs of the clips):** the
model in look C+ ("Passt so"), the clips of life and locomotion (waking, falling apart, glide, turns, phase
change, hit, death; "Passt so") and the attacks with their effects (the blow with the free fist, ground slam,
splinter throw, whirl rush, rock columns, stone shell; "Passt so") are approved. **The game side for earth is built on its test stage** (2026-10-10); the other seven elements follow.

Decided by the user on 2026-10-10 (fourth round, for the game side; how it is built is in the pipeline
README, "The game side"):

| Topic | Decision |
|---|---|
| Attack choice | **By distance**: near (up to 2.5 m) the ground slam or the blow, in the middle (up to 6 m) the blow or the whirl rush, far the splinter throw or the rush; never the same attack twice in a row; 1.6 s between two attacks, 1.0 s in phase two |
| Element attacks | **Phase one every fourth attack, phase two every second** (near the shell, otherwise the columns) |
| Rock columns | "Gerade und folgend zufällig verteilt auf die Phasen": a row runs straight at where the player stood or follows the player, picked at random in both phases. Built with five columns (seven in phase two), 1.4 m apart, 0.15 s between two, a following row bends at most 25 degrees per column |
| Splinters | Three at **9 m/s in a fan of 12 degrees**, 12 m far; pillars stop them |
| The stuck fist | A hit on it counts **1.5 times** on the elemental's health and it flinches |
| Stone shell | **80 % less damage** while it pulls its stones tight and holds them |
| Whirl rush | Throws the player at **10 m/s**; it ends at a pillar |
| Floating | It **floats and keeps to its level**: water, snow and swamp do not slow it, a step or drop of 0.4 m or more is a wall (it cannot be lured out of its chamber) |
| Retreat | As a heap it is **whole again**: full health, the first phase |
| Where first | **A test stage first**; the chamber comes with the cave session |
| Sounds | **Grinding stone and rubble, a deep growl as its voice, a bright resinous ring for the amber**; all 19 events generated after a dry run |

### Flame: the Flammenwächter / Flame Warden (user, 2026-10-10, on pixel renders, an HTML preview and the stage)

| Topic | Decision |
|---|---|
| Body | **Made of real flames throughout, nothing on it is solid.** Three bodies of slag plates (plates over a glowing mass, a molten body, a furnace chest) were all rejected ("Keins von denen. Der Körper soll komplett aus echten Flammen bestehen."); the first flame body was "zu klobig", the slim one (narrow waist, smaller shoulders and hands, longer tongues) approved |
| Face | **Two slanted white-hot eyes, no mouth** (picked over eyes with a maw and over a dark face of cooler fire with glowing eyes) |
| Growths, whirl | Flames on shoulders and back; the whirl is the **funnel of fire** (picked over a funnel of smoke and over fire below smoke) |
| Name | **Flammenwächter / Flame Warden** |
| At rest | An **ember bed**: low flames and embers round its core, **its eyes shut**; waking, the flames shoot up and put the body together |
| Roar | **No ring of light**: the ring the earth elemental and Gaiathyr roar is theirs ("soll nicht jeder bekommen"). Its phase change and death are bursts of flame and sparks |
| Flicker | Every flame stretches up to 16 % and leans up to 6 degrees, new with every 100 ms pose ("So lassen"); in the game a shader lets the fire rise through its heat colours on top |
| Shared ranged attack | **Fireballs** (three, the splinters' fan and speed) |
| Ember rain (far) | Five marked spots, seven in phase two: **one where the player stands, the others scattered within 3 m**; a mark shows 0.8 s, then the ember bursts (24) and leaves a **slag puddle for 6 s** that burns and slows by the Glutkäfer's rule (6.5 a second) |
| Fire trail (near) | It **circles the player once at about 3 m** and closes a ring of burning ground that **burns 5 s; walking through costs 18 once and sets alight** |
| Values | **As earth** (640 health, blow 28, slam 34, rush 30, fireball 16), and **every blow of its own sets the player alight** (3 s, 4 a second: the lava's afterburn). Nothing guards it |
| Drops | Wirbelkern, **ember stone and basalt mixed** (10-14 together), ore by tier |
| Sounds | **A howling firestorm** (high, windy, tearing); 19 events |

Gates: model ("Passt so"), clips ("Passt so"), effects and its two attacks ("Passt so").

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
