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
| Chamber | A round chamber of about 14 m at the deepest point of **medium and hard rifts**, its element the rift's, four to six rock pillars as cover against the fists. **It does not come back**: its heap stays for good (natural caves are unique). The chamber itself is built by the cave session. *Replaced* (concept workshop 2026-10-17, built with the boss rooms 2026-10-25): it calms for 3 game days and returns ([boss-rooms.md](../../plan/boss-rooms.md)) |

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

| Impact and trail (2026-10-15) | After the play test ("der Impact Punkt ... viel zu generisch und billig ... Flammen sind teilweise transparent"): **all four impact parts and the trail as shader-drawn fire** replacing the rendered clips (a tightening smouldering mark, a falling teardrop, dome, column and sparks, a slag puddle of drifting crust on melt that cools heat by heat; the trail a closed wall of tongues); **transparency "Mittel"** (rim 35 %, 60 %, 85 %, heart opaque), **the body's rims too**; the ring's lights **shared** (one in three stretches) |

Gates: model ("Passt so"), clips ("Passt so"), effects and its two attacks ("Passt so"); the play test of 2026-10-15: impact, trail, transparency, fight and sounds ("Passt so").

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

## Game package: decisions and order (user, 2026-10-10)

| Topic | Decision |
|---|---|
| Order | **The cave's finds first.** The game package (actors, minds, swap shader, spawns) waits until the cave session has built ore veins, finds and light; it is not built against a stand-in interface and gets no provisional spawn. **Built 2026-10-10** (below): the game package is free to start |
| Hohlspinne's colours | The eight `mark` variants of character.json `variants` as shown on the variant sheet (the element's tint, matt, 55 % toward white) |
| Glimmfalter's glow | As shown on the variant sheet: the existing creature glow shader tints the glow band by the rift's element |
| Rock splinters | The `stone` ramp is **computed from the ground's dust colour at the spot** (the source of the footfall dust, `Footfalls.ground_colours`), as the exact light series of that top tone; no table per biome |

What the creatures need from the cave, **built on 2026-10-10** (cave session, user decisions of that
day; plan/world.md §3.2 row "Caves: finds, light, walls and mobs"). The cave's world is
`app.world_root` (`GeneratedWorld`, `cave!=null`); everything below is deterministic from the world
seed, the rift's id and the tier, and never rolled again.

| Need | What exists and how it is called |
|---|---|
| Ore veins | `CaveFinds` (`world.finds`): a find `{key, kind: "ore", ore, x, z, cell, level, room, storey, units, light, normal, seed}`; ores `CaveFinds.COPPER / IRON / SILVER / DUSK_ORE`, the same ids in `MaterialRegistry` (appended, ingredients). A vein is a dissolvable prop of its chunk (`WorldPropField`, key = `find.key`) and yields `units` (4 to 16) of its ore; mined, it is gone for good (the cave's removed set). **Event**: `GeneratedWorld.find_mined(find, actor)`. Still standing: `world.finds_left()`. One vein by key: `world.finds.by_key(key)` |
| The finds as a list | `world.finds.finds` (all, in build order) and `world.finds_left()` (without the mined ones); kinds `CaveFinds.ORE / CRYSTAL / FUNGUS / PLANT`; `world.finds.in_chunk(chunk)` for one chunk. Crystals, fungi and plants do not dissolve (what they yield is open) |
| Light islands | `world.builds.light_islands()` → `[{centre: Vector2, radius, source}]`: built lights (4 m), crystals (4 m), fungi and plants (3 m), Dämmererz veins (2 m) and the way back's gate (4 m, source `CaveFinds.GATE`). `world.builds.light_at(point)` → the island a point stands in (or `{}`), `world.builds.near_light(point)` → bool (the query `mob.avoid` already uses). The player's own glow and a blow's flash (`WorldImpacts.landed`) are no islands |
| Wall spots | `world.finds.walls` → `[{x, z (on the wall's face), normal: Vector2 (into the cave), cell (the floor cell before it), level, room, storey}]`, every wall of a hall or side chamber without a find. Live walls, also dug or built ones: `world.ground.wall_toward(from: Vector3, direction: Vector3, reach)` → `{point, normal: Vector3, distance}` or `{}`; a cell's own walls: `world.cave.wall_sides(x, y)` |
| Where a thread may hang | `world.finds.threads` → `[{x, z, cell, level, room, storey}]`: open floor with floor on all eight sides, two per hall and one per side chamber |
| The rift's element | `world.cave.element` (and `world.cave.id`, the rift's id); every find carries it as `find.element` |
| Mobs in a cave | A `MobDirector` of its own per cave (`app.mobs`, node `CaveMobs`), freed on leaving. Its plan: `mobs.cave_plan` = `CaveSpawns.plan(seed, finds)` → `[{spawn_id, kind, x, z, room, storey, rng, count, find, ore, wall, thread}]`; ids `<kind>@<rift id>:<index>`, so they never meet an overworld id in `defeated_until`. A defeated spawn: `mobs.record_defeat(spawn_id)` (gone for the visit, `mobs.visit_defeated`, and back after a game day at the earliest, `CaveSpawns.RESPAWN_MINUTES`). The Kiesel-Molch spawns from the plan (`FragmentSpawner.on_cave_resident`); the plan also holds the sites of Erzknacker, Hohlspinne and Glimmfalter, spawned by the same spawner since the game package (below) |

Counts per cave (user 2026-10-10; easy / medium / hard; `CaveSpawns.COUNTS`), nothing in the arrival
hall (room 0):

| Creature | Count | Site in the plan |
|---|---|---|
| Kiesel-Molch | 1-2 / 2-3 / 3-4 | near the middle of a hall or side chamber, one per room |
| Erzknacker | 0-1 / 1-2 / 2-4 | 1.2 m before an ore vein: `find` is the vein's key, `ore` its variant |
| Hohlspinne | 0 / 2-3 / 4-6 | in turn a wall spot (`wall`) and a thread spot (`thread`), only outside every light island |
| Glimmfalter | 1 / 1-2 / 2-3 swarms | at a find (`find`), `count` = 5 to 8 moths |

What the game package added for its actors (built 2026-10-10): `FragmentSpawner` spawns the three kinds
from `mobs.cave_plan` beside the Kiesel-Molch (they have no biome, so the overworld never plans them),
hooks the Erzknacker on `find_mined` and on `MobDirector.noise`, the Hohlspinne on `WorldImpacts.landed`
(the flash of the player's blows) and leads the swarm over `world.finds_left()` of its storey.

Finds per cave (user 2026-10-10, "mittel"): ore veins 2-3 / 4-6 / 8-12; copper everywhere, iron from
the second storey on, silver rare and in the lower half, Dämmererz (1-2 veins) only on a hard cave's
last storey. A light island in about every second hall and every third side chamber, descents dark.
All finds are placeholders with a sign (`CaveFindLook`) until their props come through the pipeline.

Test values (user 2026-10-10: **taken as proposed**, to be tuned after the play test; for comparison:
Glutkäfer 104 health and bite 18, Kiesel-Molch 156 and ram 26, the player's slash 22). They are the
named constants of `erzknacker.gd`, `hohlspinne.gd`, `glimmfalter.gd`, `glimmfalter_swarm.gd`,
`rock_splinter.gd` and `web_lump.gd`:

| Creature | Values |
|---|---|
| Erzknacker | health 180; strike 20, reach 0.5 m; ram 28 with a hard push of 12 m/s from 3 to 9 m, cooldown 5 s; slam 14 within 2.2 m with 0.6 s stagger and 5 splinters of 6 each landing 2.5 to 4 m away, cooldown 7 s; shell: 35 % after a hit, at most every 6 s, 1.6 s at a quarter of the damage; threatens when its vein is mined within 6 m; calm after 6 s beyond 10 m |
| Hohlspinne | health 90; bite 16 in the rift's element, reach 0.5 m, cooldown 1.6 s; wall leap 22 from 5 m, descent from 3.5 m; web lump 5 and 60 % slower for 3 s (user 2026-10-11) from 3 to 8 m, cooldown 6 s; sight 9 m, leash 16 m; keeps out of every light island and 5 m off a player who stands in one; an attack's flash within 5 m makes it flinch (its clip, 0.9 s) and scuttle away for 1.6 s, at most every 3 s (built so because it has no backward gait: it turns in quick steps and runs) |
| Glimmfalter | health 8 each (one slash); a swarm of 5 to 8; scatters when the player is faster than 3 m/s within 4 m or strikes; gathers after 6 s; rests 8 to 15 s at a find; 1 glow dust per moth |

Drops (user 2026-10-10): the **glow dust is an ingredient of its own** (`glow_dust`, one per moth; picked
over the rift's element ingredient and over a buildable matter); the **Hohlspinne leaves 2 to 5 fibre
and, with the mobs' 8 %, the new ingredient spider silk** (`spider_silk`; picked over fibre alone and
over the rift's element ingredient). The Erzknacker leaves 2 to 5 of the ore on its back. Both new
ingredients have placeholder icons (`tools/cave_ui_icons.py`) and no recipe yet.

## The game package as built (2026-10-10, not seen in the game)

| Part | How |
|---|---|
| Key ramps | `KeyRamp` (`game/scripts/presentation/key_ramp.gd`) and the creature shader `dr_creature_crack_glow` (`swap_from`, `swap_to`, `swap_count`, `swap_glow`): pixels in a key ramp's exact colours show the variant's colour of the same step. The ramps and variants are copied from each character.json by `tools/blender_pixel/key_ramps_export.py` into `game/data/creatures/key_ramps.json` (the full suite checks the copy; the tool refuses a key tone another palette colour could be taken for). An unknown variant swaps nothing |
| Erzknacker | `erzknacker.gd` on `FragmentMob` / `FragmentStride`: calm it turns to its vein and feeds (sparks from the particle engine at `markers_m.jaws` on `spark_ms`), rests with `idle_scent` / `idle_whet`, strolls within 2.5 m and comes back. Mining within 6 m of its vein, its vein mined or the player's blow: `threaten`, then the fight: strike standing, the ram (`ram_windup`, the planned `charge`, and on the player the loop's own exit `charge_hit_*` through `GaitWalker.exit_by`, else `charge_stop_*`; a ram stopped by something solid crashes), the slam (stagger round it, five splinters flung), the shell (`shell_in` / `shell_hold` / `shell_out`). Its element is earth (the amber eyes glow in that tint; the session's choice). Dämmererz shines through `swap_glow` |
| Rock splinters | `RockSplinter` (`MobProjectile`, three forms): thrown in an arc, the `stone` ramp computed round the ground's dust colour as its lit face (`KeyRamp.around`, tone 7 of 9), its dust in the ground's colours |
| Hohlspinne | `hohlspinne.gd`: lurking above it is hidden 5 m up with only its contact shadow and out of every blow; the player within 3.5 m in the dark brings it down (`descend`, `land`; the thread is a texel-wide silk-pale line from `markers_m.spinnerets` upward, gone 100 ms into the landing). On a wall it faces along the wall's normal and plays `wall_lurk`; the player within 5 m and not in the light: `wall_leap`, carried during `air_ms` to 0.5 m before the player. The hunt: scuttle, bite standing, the lump from 3 to 8 m (`WebLump`, status effect `webbed`: 60 % slower for 3 s, with a HUD icon and strands on the figure). It leaves a light island it stands in, keeps off a player who stands in one and never bites there; the player's own glow is no island. Having lost the player (beyond its 16 m leash, or 3 s on another level) it creeps home and rests with `idle_clean` / `idle_feel`: it has no clip to climb back up, so it lurks only once |
| Glimmfalter | `glimmfalter.gd` (one moth, `FragmentFlight`) and `GlimmfalterSwarm` (the swarm's mind, plain data stepped once per physics frame): rest (8 to 15 s, every moth sits), wander to the next find of its storey (the nearest not yet visited, 1 m before it on the open floor) at 0.5 m/s so every moth keeps up at its 0.7 (the smallest at 0.6), scatter (3.0 m/s for 2 s, then milling) and gather after 6 s. A moth flies 0.7 m high, so a blow reaches it; struck it falls, its swarm scatters, and it leaves glow dust (particles in the rift's tint, one `glow_dust`). Each moth has its own spawn id (`<swarm id>/<n>`): a fallen one stays away like any defeated creature |
| Checked | headless `game/tests/test_cave_creatures.gd` (117 checks: paces against both gait tables at sizes 1.0 and 1.25, only planned clips, the minds above with every shell phase, the sparks' moments, the thread, a blow on the thread, the way home, a player on another level, the web's slow, the swarm incl. a light blow, a freed moth and a swarm without a route, the key ramps) and in `test_cave_travel.gd` (111 checks) the spawner's wiring in a real cave: the planned creatures at their sites in the rift's element with every moth's own id, an Erzknacker and a Hohlspinne put at a vein, the mined vein angering the beetle, splinters in the ground's colour, the lump with its web, the flash of the player's blow, a defeat's ore in the matter memory. Reviewed twice: by the reviewer agent (fixed: freed moths after a chunk's eviction, a blow on the thread left the spider hanging, a stale hit exit after a ram, no calming for a player on another level, unchecked export keys, the spider's unset glow band, the swarm's pace for small moths) and, for the regression tests, by Codex through its CLI (fixed: the spider hunted a player on another level for good, a swarm without a route faulted after a scare; added: the wiring checks above). Not seen in the game: everything (no Godot window); the swap's colours on screen, the thread's look (unshaded), the wall facing against a real wall, all values. The full suite was not run on this state (a Godot window was open; the user's wish of 2026-10-10 not to rerun it for every part) |

## Spawn sites (user 2026-10-16, built the same day)

Asked in two rounds as the A4.8 item "creature spawn sites"; plan/world.md §3.2 row "Caves: creature spawn
sites" has the technical side.

| Topic | Decision |
|---|---|
| Chamber | The **deepest hall** of a medium and a hard cave becomes the warden's chamber; the rock is not changed (existing caves keep loading as they are), so it is as large as its hall (10 to 16 m) |
| Elements without a warden | The chamber stands **empty with its pillars**; the warden comes when its element is built (today earth and flame), with no change to the cave |
| Pillars | Four to six **placeholders**, at least 2 m apart (gaps filled when a ring carries fewer than four), look passed by the user on a capture (2026-10-18, `capture_cave_chamber.gd`); **protected** like ruins: no edit under them, they never dissolve |
| Boss rooms | User 2026-10-18: the chambers become **larger, decorated rooms fitted to their warden**, not mini rooms: 22–26 m through a boss footprint in never-entered caves, a kit per warden, anteroom and seal, a higher cave cut in the room; a package of its own after the cave waters and the global build rework (user 2026-10-18). Research: [boss-rooms-research.md](boss-rooms-research.md). Built 2026-10-24..26 (cave layout version 2; a version 1 cave keeps its deepest hall and pillars): decisions, design and packages in [boss-rooms.md](../../plan/boss-rooms.md), the technical side in plan/world.md §3.2 row "Caves: boss rooms" |
| The chamber's peace | **Only the warden** spawns there; Glimmfalter may fly through on their way |
| Drops | The **Wirbelkern** is matter now: eight ingredients `whirl_core_<element>`, placeholder icons, use open; the ore by tier: **medium silver, hard Dämmererz** |
| Arrival hall | A **shelter**: hunters break off at its edge, wild creatures do not wander in (a swarm skips its finds) |
| Light | A Hohlspinne's site in a **built light stays empty** while the light stands |
| Erzknacker | Its vein mined, it comes back at the **nearest standing vein of its storey** no other one lives at; none left, it stays away |
| Slimes | **Slimes of the rift's element** in caves: 0-1 / 1 / 1-2 groups of one to three by tier, in halls and side chambers; level as at the rift outside plus 0 / 1 / 2; **always there** (no time of day, no night rest) |
| Tunnels | **No spawn sites in tunnels**; pathing into tunnels comes with the creature brain (A7) |
| Further kinds | None (the four cave kinds and the slimes) |

A warden at zero health **calms** (boss rooms, 2026-10-25): its heap lies cold for 3 game days, saved with its
chamber key `warden@<rift id>` and the game minute of its return in the world's list of defeated spawns
(`DuskrootWorld.mark_defeated`), and it is back on the next visit after that. A warden slain under the old rule
(its key in the chamber chunk's removed set, where it stays untouched) reads as calmed from the first load.

## Open points of the cave creatures

The play test of all three (values, the looks named under "Checked"), recipes for glow dust and spider
silk, the user's own icons for both. The spawn numbers per difficulty tier are decided (table above).

Sounds (user 2026-10-10): the sounds of all cave mobs and of the elementals are
generated together **at the end of the cave work**, not package by package;
until then each package only lists what it needs in
`Documentation/audio/sfx-backlog.md`.
