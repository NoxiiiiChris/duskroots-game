# New creatures: twelve wild creatures from the Schleich research

Research and first decisions of 2026-10-16. Starting point: the user saw the
toy line *Schleich Eldrador Creatures* (elemental beasts in ice, lava, stone,
jungle and shadow worlds, among them the Frost Mammoth) and asked for
creatures Duskroot could use, reinterpreted for the game and drawn as a
mockup together with Codex, without infringing anyone's rights. Nothing here
is built; values marked *proposal* are open and asked in the build session.

## Decisions (user, 2026-10-16)

| Topic | Decision |
|---|---|
| Roster | **All twelve** creatures below are pursued (Firnhauer, Fächerluchs, Felsunke, Furchenassel, Ruinenkrebs, Schlickschnapper, Knollenkeiler, Regenstelzer, Schlackwühler, Glasstachler, Dämmermaki, Rankenschlund) |
| Next step | **Briefs** for the selection (this file); no model yet |
| Catchable | **All except stationary ones**: the Rankenschlund is rooted and stays an enemy; the other eleven are catchable with the A7 loop mechanic |
| Caught hostile creatures | **Normal companions**: they follow the player and fight for them with their own attacks (as planned for the Fadenfuchs against slimes) |
| Firnhauer as companion | **Only the calf is catchable**; it grows up (like the Fadenfuchs juveniles) and is **planned as a mount** later. Others may become mounts as well (the user: "andere eventuell auch noch"); the mount system is new and its own package |
| Firnhauer look | **Closer to the Schleich variant**: frost elements on the body, less shaggy fur. Two tusk variants were drawn (ice-sheathed ivory vs. tusks entirely of ice); see the next row |
| Firnhauer tusks | **Variant B**: tusks entirely of clear glacier ice (sheet C; both pairs, see the anatomy row), with the frost crystal clusters on the spine; the user chose it knowing it is the variant closest to the source figure. The **calf follows variant B** (ice tusk stubs, the same crystals starting on its back) |
| Schlickschnapper look | **Less like a tree trunk**: it must read as a crocodile first; bark-brown scutes with moss are only a subtle camouflage |

## Decisions on the open points (user, 2026-10-16, second question rounds)

| Topic | Decision |
|---|---|
| When | **After the alpha release**: only this brief exists until then; a post-alpha entry on the roadmap points here |
| Technique | **Meshy raw model, then the Blender pixel pipeline** (user 2026-10-20, replacing "self-modelled, no Meshy" of 2026-10-16): image to 3D from a single-figure Codex view of the stylized mockups, mesh first and the picked variant textured, through `tools/meshy/` (skill `duskroot-meshy`); the Duskroot look, the rig and every gate come from the pipeline as before. The **Firnhauer is the pilot**; the other creatures and the flying mounts follow after the user's review of it |
| Style | **Stylized, not realistic, and never chibi**: bold readable silhouettes, the signature feature exaggerated as a clear shape, the element built into the body as a material, adult proportions (no oversized heads or baby eyes). The first mockups (sheets A to D) were too realistic; sheets E to G are the stylized round |
| Terrain changes | **Only temporary**: what a creature does to the ground (Schlackwühler tunnels, Furchenassel grooves, Knollenkeiler rooting, Firnhauer snow paths, frozen puddles) heals by itself after a while and is never saved; world data and the player's builds stay untouched |
| Element | **Fixed per kind with rare deviants**: about **2 %** of the individuals carry another element and its colours (a collector's lure) |
| Sun and moon | **Normal frequency, only at their time**: the Glasstachler at noon, the Dämmermaki at dusk; both keep their element |
| Dämmermaki theft | **Only from the ground**: dropped matter and drops not yet picked up; caught or defeated it gives everything back. Its loot belongs to the creature's saved state |
| Mounts | **Firnhauer (grown calf), Altkeiler, Schlickschnapper (swims through swamp and lakes), Schlackwühler (travels through the earth) and flying mounts**. The mount system is its own post-alpha package |
| Knollenkeiler as mount | **The Altkeiler**: wild Knollenkeiler stay 0.8 m; a rare old giant of about 1.3 m at the shoulder is the only one of its kind that can be ridden |
| Schlackwühler ride | **Underground journey**: the player picks a target in reach, the worm dives and surfaces there; the terrain stays unchanged |
| Flying mounts | **All five of sheet E**, one per base element: Moossegler (nature), Nebelwal (water), Schwelkäfer (flame), Splitterkolibri (frost), Schwebschild (earth). Pterosaurs, eagles, griffins, dragons and phoenixes are out (the user: no dinos, no basic eagle; sheet D's Klippensegler, Wolkenkranich and Glutbussard were rejected as too realistic) |
| Firnhauer anatomy | **Four legs, two eyes and a second, smaller pair of ice tusks** below the main pair (the user's idea, 2026-10-16; a six-legged, four-eyed version was drawn on sheet I and dropped). The calf carries both pairs as stubs. Sheet J is the look reference for both (the user: "Passt") |
| Look references | **Sheets E, F and G** are the look references (the user accepted them), except the Ruinenkrebs: the user disliked sheet F's crab ("hat auch nur eine Klaue"); four new variants with two claws each were drawn on sheet H and the user picked **variant A**: a compact teal crab with glowing aqua water veins along its legs, two equal broad claws, its house a broken stone archway with a carved spiral rune and a little waterfall trickling out of it. The Rankenschlund keeps sheet B. The Altkeiler of sheet E fits ("Passt") |
| Values | **Hostile creatures harder, passive ones weak**: enemies at the fragment mobs' "härter" level (+30 % health and damage over the balanced proposal), passive and neutral animals clearly weaker |
| Drops | **Scarce plus an own material**: like the fragment mobs (2–5 matter, rarely an element ingredient), and each creature its own material (Firnwolle, desert glass, glowing seeds, slag and so on) |
| Spawns | **Like the fragment mobs**: a share of the chunks of their biome, single or in groups per kind, respawn with a cooldown like the slime |
| Juvenile growth | **Experience, time and feeding together**; the exact rules are defined with the creature part (catching, companions) |
| Clip lists | **A complete list per creature** with frame counts from its motion phases, proposed in its build session and reviewed by the user |
| Dämmerkodex texts | **Claude drafts them with Codex**, the user reviews (German and English) |
| Furchenassel at the base | **Loosens beds** and makes the soil more fertile (no lasting terrain change) |
| Regenstelzer | **Weather herald**: as a base resident it shows when rain comes and brings water matter in the rain |
| Ruinenkrebs house | **Only from the world**: ruin pieces, large shells, loose stones; never anything the player built |

## Distance from the source (binding for every model of this file)

Only the generic animal archetype with an element is taken over (an ice
mammoth, a lava worm are common genre motifs). Names, concrete designs,
colour schemes and the toy line's signature features are never copied.

- Every creature has its own silhouette, palette and name, and its row below
  names the toy-typical feature it leaves out.
- Codex received only text about our own creatures and our own sprites as a
  style reference (Glutkäfer, Erzknacker, Eisschnepfe, Hohlspinne), never a
  picture of a toy.
- The real models are self-built through the Blender pixel pipeline.
- Duskroot is never presented as "inspired by Schleich".
- The Firnhauer's ice-crystal tusk variant (B) is the one closest to the
  source figure, whose signature feature is a pair of translucent ice-crystal
  tusks; this was pointed out to the user before the mockup. The frost
  crystal clusters on its spine (both variants on sheet C) are also typical
  of the toy line's ice world; together with variant B the figure comes close
  to the source.

## Gaps the roster fills

Water had no creature besides the puddle slime form, sun and moon only slime
forms; desert, swamp, beach, lakes, grove and the magic biome had no animal
of their own; passive creatures for base residents and later production were
missing.

## The twelve creatures

Sizes, elements and biomes are proposals; behaviour and roles follow the
user's picks above. "Origin" says whose idea it was (Claude, Codex or mixed).

| Creature | Archetype | Element · biome | Size (proposal) | Aggression | Origin |
|---|---|---|---|---|---|
| **Firnhauer** | mammoth | frost · snow mountains | 2.6 m shoulder; calf 1.1 m | neutral (herd of 3–5, defends calves) | mixed |
| **Fächerluchs** | lynx | frost · snowy forest edge | 0.6 m shoulder | hostile at dusk, shy by day | mixed |
| **Felsunke** | toad | earth · swamp edge, foothills | 0.8 m long | neutral | mixed |
| **Furchenassel** | woodlouse | earth · scree, cave mouths, spoil | 0.55 m long | passive | Codex |
| **Ruinenkrebs** | hermit crab | water · beach, lake shore | 0.9 m with house | passive | mixed |
| **Schlickschnapper** | crocodile | water · swamp | 2.4 m long | hostile | mixed |
| **Knollenkeiler** | boar | nature · grove, forest | 0.8 m shoulder | neutral (charges when hit) | mixed |
| **Regenstelzer** | wader (no toy archetype) | water · puddles in rain, any biome | 0.5 m tall | passive | Codex |
| **Schlackwühler** | worm | flame · ash fields | about 4 m long | hostile above its tunnel | Claude |
| **Glasstachler** | scorpion | sun (rare) · desert | 0.9 m long | hostile at noon, sluggish at night | Claude |
| **Dämmermaki** | lemur | moon (rare) · forest, magic biome | 0.5 m + tail | neutral thief, only at dusk | mixed |
| **Rankenschlund** | plant monster | nature · magic biome, forest | 1.4 m tall | hostile, rooted (not catchable) | Claude |

### Firnhauer

A huge grazer of the snow mountains in herds with calves. Per the user, less
shaggy than a woolly mammoth and visibly frosty: plates of snow crust and
frost crystals grown out of the fur on spine, shoulders and head; tusks
entirely of clear glacier ice (variant B, the user's pick), a long main pair and a
second, smaller pair below it. Its trunk ends in a broad folding scoop (Codex's idea)
that shovels paths through deep snow; nobody trudges on such a path. Its
breath freezes puddles and stream edges to ice. Caught (calf only, grows up):
Firnwolle against the world cold, clears snow from paths and beds, later a
mount. Leaves out: the toy's look as a whole; its own signatures are the
snow scoop, the herd with calves and the frost breath, and the model keeps
its own silhouette, palette and proportions.

### Fächerluchs

A lean snow lynx with oversized forepaws. Its cheek whiskers and ear tufts
unfold into two frosted fans (Codex's idea); threatened, it opens them and
vanishes in a cloud of rime. Shy by day, hunts at dusk. It tests freshly dug
edges with a paw before it steps on them. As a companion it shows crumbling
edges and dangerous drops. Leaves out: an ice-crystal crest on the back.

### Felsunke

A broad, squat toad that crouches among real boulders and looks like one
(moss, a small fern, stone-coloured skin, no shell) until it opens its eyes.
It presses a pleated throat pad onto the ground and listens for cavities
(Codex's idea); it wakes when the player digs beside it; its tongue pulls
things in. As a companion it shows hollows and hidden caves below the
ground. Leaves out: a stone armour shell, glowing green eyes.

### Furchenassel

A low woodlouse-like crawler on many short legs that follows grooves in
loose soil with two ribbon antennae and leaves a firm, pressed track; it likes
the player's fresh spoil. As a base resident it keeps chosen earth paths
firm. Leaves out: exaggerated stone plates.

### Ruinenkrebs

A stylized hermit crab (sheet H, variant A: teal, glowing water veins, two
equal claws) that carries a piece of an old ruin as its house (a column
capital, a big shell stone, a loose rock; every individual another). When
the house breaks it searches for a new one. As a base resident it gathers
what washes up in shallow water (Codex's idea). Leaves out: a spiked shell,
pincers as weapons.

### Schlickschnapper

A swamp crocodile that lies in murky ponds with only eyes and snout above
the water. Per the user it reads as a crocodile first (head, jaws, teeth,
scutes, claws, tail); dark bark-brown scutes with moss, a little fungus and
reed shoots are only a camouflage. When diverted water leaves its pond dry,
it moves out (Codex's idea). As a companion it fights and fetches things out
of water. Leaves out: armour plates, strapped-on armour.

### Knollenkeiler

A stocky boar whose tusks are living root tips and whose split upper lip
lifts tubers intact (Codex's idea). It roots up the ground, digs up tubers
and keeps caches; it charges when hit. As a companion or resident it
harvests root crops and finds seeds. Leaves out: a tree on its back, armour.

### Regenstelzer

A small long-legged wader that appears only in rain and walks from puddle to
puddle, holding its broad leaf crest like an umbrella; when the puddles dry
it hides under large leaves. A collector's creature for the Dämmerkodex.

### Schlackwühler

A burrowing worm of the ash fields, a chain of cooling slag rings with ember
light in the joints and a round toothed mouth. It surfaces through ash and
lava and is hostile to whoever stands above its tunnel. The idea that it
digs real tunnels into the hollow layer and leaves collapses touches the
world data rules and is open (see below). As a companion its field ability
would dig a stretch of tunnel ahead. Leaves out: spikes on back and head.

### Glasstachler

A desert scorpion whose tail ends not in a sting but in a lens of desert
glass that bundles sunlight into a burning beam: dangerous at noon, sluggish
and easy to catch at night. As a companion it lights fires and melts sand
to glass. Leaves out: lava colours, detachable pincers, a venom sting.

### Dämmermaki

A small climbing creature with huge reflective eyes that appears only at
dusk (the creature that carries the game's name), steals shiny matter from
dropped things and chests and keeps it in its belly pouch (Codex's idea);
caught, it gives the loot back. Its tail rings glow silver at night. A rare
companion that finds shiny finds. Leaves out: the black body with purple
spines and red eyes of the toy's shadow look (Duskroot has no shadow
element).

### Rankenschlund

A rooted carnivorous plant that looks like a flowering bush until its maw
opens. Real bushes wobble when walked through (props rule); this one does
not, and that is how it is recognised. Its seed pods give real light (glow
rule). Not catchable (stationary); its glowing seeds could become a light
source for the base. Leaves out: a dragon or monster body, a thorn armour.

## Mounts

Riding is its own post-alpha package. Ground and water mounts: the grown
Firnhauer, the Altkeiler, the Schlickschnapper (swims) and the Schlackwühler
(underground journey to a picked target). Flying mounts, one per base
element, all drawn on sheet E and all picked:

| Mount | Element · home | Size (proposal) | Look |
|---|---|---|---|
| **Moossegler** | nature · forest, grove | about 4 m across | a plump moss-furred seed pod with four broad leaf wings in an X like maple seeds, root tendrils below, drifting spores; glides in spirals |
| **Nebelwal** | water · lakes, coasts | about 6 m long | a small sky whale in deep teal with pale glowing spots, fins that dissolve into mist, a broad back to sit on, a light rain falling from its belly |
| **Schwelkäfer** | flame · ash fields | about 2.5 m long | a giant beetle with obsidian wing cases spread, amber membrane wings, an abdomen glowing like an ember lantern through cracks |
| **Splitterkolibri** | frost · snow mountains | about 2.8 m long | a giant hovering hummingbird of overlapping ice shards and frost feathers, an ice beak, a trail of snowflakes; hovers in place |
| **Schwebschild** | earth · stone mountains | about 3.5 m long | a slow levitating tortoise whose shell is a small floating island of rock, earth, grass and a pebble path (the seat); pebbles float around it |
| **Altkeiler** (ground) | nature · grove, forest | 1.3 m shoulder | the rare old giant of the Knollenkeiler: front-heavy, a mane of curled fern fronds, branching root tusks with small glowing seed lights, a thick moss carpet with mushrooms on its back as the seat |

## Mockups

Concept sheets by Codex's image tool, kept outside the repository in
`~/Downloads/Inspo/creatures/new_creatures_2026-10-16/` (raw material, not
art for the game): sheet A (Firnhauer, Fächerluchs, Felsunke, Schlackwühler,
Ruinenkrebs, Knollenkeiler), sheet B (Schlickschnapper, Dämmermaki,
Glasstachler, Rankenschlund, Furchenassel, Regenstelzer), sheet C (Firnhauer
variants A and B, calf, reworked Schlickschnapper), sheet D (Klippensegler,
Wolkenkranich, Glutbussard, Altkeiler; rejected as too realistic), sheet E
(the five flying mounts and the stylized Altkeiler), sheets F and G (the
twelve creatures stylized; the look references), sheet H (four Ruinenkrebs
variants, A picked), sheet I (six-legged, four-eyed Firnhauer, dropped) and
sheet J (the Firnhauer with two tusk pairs and its calf). Sheets A to D are too realistic and are history only. On every
sheet the human silhouettes are not to scale (Codex ignored the instruction)
and the view is closer to a side view than the game's iso camera.

## Further creature categories (ideas, not picked)

Prop mimics (Codex: *Lehmknopf*, a clay lump on four feet given away by wet
prints), burrowers (Codex: *Faltenwurm*, breathing holes to follow), weather
creatures, time-of-day creatures, decomposers (Codex: *Modermaul*, leaves
humus), small folk (Codex: *Krümeltrupp*), sound creatures (Codex:
*Hallhuhn*, its call changes when a rift joins two chambers), metamorphs
(Codex: *Faltenlarve*), lake life (fish, eels, jellyfish), lodgers (an
Eisschnepfe nesting in the Firnhauer's fur), rift creatures, herd animals
for production.

## Open points (asked, not decided)

- Defined with the creature part (catching and companions): the exact growth
  rules of juveniles (experience, time, feeding), field abilities and base
  roles in numbers.
- Defined in each creature's build session: values within the rule above,
  the complete clip list, spawn shares and group sizes, the own material and
  its use, the Dämmerkodex texts (Claude with Codex, reviewed by the user).
- Designed with the mount system (its own post-alpha package): controls,
  speeds, how flight meets streaming, co-op, what a mount does in a fight.
