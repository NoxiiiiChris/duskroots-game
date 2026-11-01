# Alpha plan — Progression

Decisions and specifications of §6 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §6.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 6. Progression

- Level 1–100 and XP stay (Entity contract). **XP sources: discovery, combat,
  exploring** — not building.
- **Energy tree = verb branches + element core** (mix): branches such as
  Shape, Dissolve, Resonance/Discover, Defend/Fight, Body/Movement,
  Bind/Catch; an element core in the middle amplifies all branches. Sun,
  Moon, Star stay late evolutions (existing recipe contract), extremely rare
  and bound to lore (§14).
- Personal in co-op (existing decision).
- **Avatars** (temporary resonance forms bound to the Ancients, user briefing
  2026-09-29) multiply the energy tree instead of competing with it; one
  resonance node per force unlocks a form: §17.
- **Movement unlocks** (user 2026-10-01) sit in the Body/Movement branch: the
  **ledge pull-up** in several tiers (low edges first, higher ones later;
  every pull-up costs rift energy) and a **glide** for very high edges that
  prevents fall damage (§3.2, rows "Cliff drops and fall damage" and
  "Movement package"). Their mechanics are built before A5 and stay locked
  until these nodes exist. The glide is a **soft sinking**: it brakes the
  fall, covers little distance and steers a little, and it **drains rift
  energy while it lasts** (empty energy means a normal fall with damage);
  Astravae's avatar passive (§17) stays the real floating with height and
  distance. Open (A6): the tiers' heights and costs, the glide's sink speed,
  steering and drain.
- **The rift wings' flight is no tree node** (user 2026-10-29): a story quest
  unlocks it, with the fast travel ([flight.md](flight.md)); the pull-up and
  the glide stay in the Body/Movement branch.

### 6.1 Energy tree design (user 2026-10-01, design session; built in A6)

The tree lives in the Dämmerkodex (§15.2). Decided on questions with options;
mockups first, look and details still open (below).

| Topic | Decision |
|---|---|
| Structure | **Root wheel**: the element core in the middle, the six verb branches grow outward as rift / root strands (one sector each), rings are tiers, the eight (sealed) resonance nodes of the Ancients (§17.3) sit on the outer ring. Updates add rings or nodes per sector |
| In the book | **An overview spread** (the whole wheel: core, branches, progress) **plus one spread per branch** with large icon nodes, reached by turning pages |
| Root growth | points let glowing rifts grow outward from the core; a node can only be taken where a root reaches it, so every player's tree looks grown differently |
| Element imprint | every node has a base effect plus an addition by the element in the core; raising the core strengthens all imprints |
| Seam nodes | fusion nodes on the border between two neighbouring branches that need points in both |
| Turning ring | a ring round the core that the player turns to point its amplification at branches of their choice |
| Look (user 2026-10-01, on mockups) | overview: **the rift** (the wheel as a dark rift torn across the spread, the core on the spine, the Ancients' seals on the rift's rim, branch names in ink round it); branch spreads: **navy cards** like the beings (left the tiers, right the selected node); node icons: **painted pixel icons** (not plain glyphs), drawn once as tone maps and coloured by the core's element and the node's state |
| Deliverables | static mockups first (done, superseded), then a **clickable prototype**: `tools/blender_pixel/ui/energy_tree/prototype.py` builds `build/energy_tree/review.html` (launch config `energy-tree-review`, port 8771): spend and take back points, roots grow, the ring turns, pages turn with the book's own clips, element and language switch. Pipeline notes: [docs/pipeline/README.md](../../docs/pipeline/README.md) "Energy tree" |

| Name and place (user 2026-10-02) | the tree is the **Rissgeflecht** (EN "Riftweave"); it takes the place of the chapter "Zauber" in the Dämmerkodex (same tab), and the spells get their own pages inside this chapter |
| Turning ring (user 2026-10-02) | **rigidly coupled**: the lenses sit fixed on the ring, which only turns as a whole; higher core ranks unlock further lenses |
| Depth and growth (user 2026-10-02) | the tree must have **proper depth, read clearly and build up progressively**; the player grows with it, in knowledge too. All four ways: **step-by-step reveal** (a node no root reaches yet stays in rune script with a hint), a **knowledge line per node** (an explaining or lore sentence that stays in the book), **rings open by deeds** (not by points alone) and **named stages instead of uniform ranks** (each stage its own text and value) |
| Spells (user 2026-10-02) | magic spells live **in the book**, each with its own pages. Sources, **a mix**: basic spells from keystone and seam nodes, rare ones from world finds and the Ancients, the element abilities of the rift tool's Element mode; the element imprint applies to all of them. **Levelling: by use plus an ingredient per level** (use fills the bar, the step up needs an ingredient or a find). **Combining**: with the element in the core, with materials, with other spells, with companions, **and combos on top** |
| Spell categories (user 2026-10-02) | cut **by the form of casting**: burst (instant), drawing (drawn with the tool), aura (round the player), call (onto beings), seal (placed at a spot). Working names DE: Stoß, Zeichnung, Aura, Ruf, Siegel |
| Fight categories (user 2026-10-02) | **a clean mix of all three ideas**: roles of an attack (melee, ranged, area, control, defence), fight styles and forms of the floating focus; the concrete cut is proposed to the user first |
| What categories do (user 2026-10-02) | all four: **order in the book** (sections, colours, marks, filter), **slots per category**, **mastery** (using and levelling spells of a category raises its own mastery level with small bonuses and new knowledge lines) and **rules for combining** (what fuses, which materials and companions fit which socket, which combos exist) |
| Spell slots (user 2026-10-02) | **four, growing**: two at the start, up to four through the core rank; changed in the book at any time |
| Points (user 2026-10-02) | the tree **forces choices**: fewer points than stages (first value: a point every second player level plus points from special deeds, about two thirds of the tree at level 100); stages can be taken back at the own rift core for rift essence |
| Fight system (user 2026-10-02, on the proposal) | **focus form = fight style**: in fight mode the floating focus takes one of four forms, each a style with a main role: **Klinge** (blade, melee, from the start), **Wucht** (force, area), **Faden** (thread, control), **Splitter** (shard, ranged); defence is no form but the spell Rissschild, usable in every form. Every fight spell carries a role, beings have weaknesses against roles. **All four forms come into the Alpha** (new clips and effects per form) |
| Combos (user 2026-10-02) | **both kinds**: spell sequences (a spell shortly after another spell or an action gets an addition) and attack chains (strikes in a set order or rhythm end in a finisher a spell can be built into) |
| Proposal (user 2026-10-02) | the node and spell proposal (36 nodes with named stages in six branches, six seams, 18 spells in five casting forms, deeds per ring, core ranks, mastery, levelling ingredients; review page `artifacts/energy-tree/vorschlag.html`) **goes into the prototype** as its data and is corrected there. Its values are start values, not balance decisions |
| Spell look reference (user 2026-10-02) | a pixel-art sheet of spell projectiles the user supplied in chat: a round core with the element's motif and a trail of pixel clumps behind it (flame, frost with flakes, leaves, embers in rock, a wind spiral, bubbles, rock chunks, a dark orb, a crescent blade slash). Reference for the burst and shard spells and for the later effects in the game; the file lies in the user's inspiration folder, `art/references/inspo/vfx/d6340b5f38f9d0e857a9152c9ebaeac8.jpg` (third-party image: reference only, never shipped) |
| Branch order (user 2026-10-02, on the prototype) | **as built**: Shape, Dissolve, Fight, Body, Bind, Resonance round the wheel; the six seams follow from these neighbours |
| Turning the ring (user 2026-10-02) | **in the book, outside a fight**, free of cost |
| Point sources (user 2026-10-02) | **levels + deeds + finds**: a point every second player level, a point for every deed that opens a ring, and a point per trace of an Ancient and per spell shard found (about 70 of the 90 stages, depending on the world) |
| Casting (user 2026-10-02) | the equipped spells are cast from a **radial menu in the fight mode** of the rift tool |
| Room to grow (user 2026-10-02) | never rigid or closed: rings, nodes per sector, branches and spell pages stay pure data, no rule may assume a fixed count |

The prototype carries the proposal's nodes, stages, spells and icons; their
values are start values, none is a balance decision. Its rules as built, to
confirm or change: a node opens when any parent is taken and its ring's deed
is done, a seam when both parents are taken and ring II is open in both
branches; every stage costs one point; a stage can be taken back while every
other taken node keeps its roots; the core's rank follows the stages set
(12 / 30 / 55 / 80) and gives lenses (0, 1, 2, 2, 3) and spell slots
(2, 2, 3, 4, 4); the ring turns as a whole in branch steps; a spell is known
through its node, as the core element's own spell (it takes no slot) or as
a find; use fills its bar (25 / 75 / 150 / 300), a level-up empties it (the
ingredient is named, not yet charged); at most one equipped spell per
casting form; when a refund lowers the core's rank, the last equipped
spells leave their slots; a spell keeps its level when its node is taken
back and set again; mastery of a form is a level per three spell levels.

### 6.2 The Riftweave screen (user 2026-10-12, look rework)

The look of §6.1 (a wheel in the book, tone-map tiles) predates the disc
icons, the mode wheel and the HUD of 2026-10-11. The user reworked it on five
rounds of mockups at the real size (tools and how they were made:
`tools/ui_concepts/riftweave/`; pictures in the user's inspiration folder,
outside the repository). Everything was open, the structure too. Where this
section and §6.1 differ, this section wins; the mechanics, the content and
the growth rules of §6.1 stay.

| Topic | Decision |
|---|---|
| Place | **Its own game screen in the HUD's family look, entered through the Dämmerkodex.** No longer a book spread; the Dämmerkodex keeps the chapter as the way in |
| Shape | **Hanging roots, no wheel** (chosen over a chain wheel, a root disc and a rift stone): the player's figure stands on the ground, the element core sits under its feet, six strands hang down side by side through layers of soil, and **the layers are the rings**. The Ancients' eight sealed sockets rest in the deep below ring III |
| World and figure | The figure stands **at its own size** and the background above the ground is **the real, live game world**. The world passes into the soil by a **stepped darkening** below the figure's feet (no broken edge, no straight cut). The same page shape is meant to serve an equipment menu later |
| Scrolling | The page **scrolls down** to a detail area that uses the full width; the first screen shows the focused node in one line |
| Turning ring | A **small real ring round the core** carries the lenses and turns as a whole (the rule of §6.1 stays) |
| Seams | Five seams sit between neighbouring strands; **the sixth (Resonance and Shape) stands at both screen edges** |
| Nodes | The 48 px disc in a bronze socket (`AbilityDisc` states: locked, unknown as the rune disc). **Stages are small diamonds on the socket's rim**, filled in the player's element. Seam, keystone and sealed sockets have frames of their own (parts sheet T1, fits as a base) |
| Roots | **One root system drawn by Codex as a layer**; the game fills every root's vein by a mask, and **a root grows with an animation** when its node is taken. New nodes later need a redraw of the layer (accepted) |
| Life | The bed is **alive and animated** (stepped; what glows gets real light) |
| Pixel art | **Everything is pixel art**: beds and roots at one texel per HUD unit, discs and sockets at one texel per screen pixel, nothing smoothed. **Text stays the crisp screen font**, as in the HUD |
| Scrolling, as refined | Scrolling down, **the tree shrinks to a strip** that keeps the chosen strand in view, **with the figure in the world at its left**; the detail area stands under it. The panel's front and back (round 6) **fit as a direction** |
| Node symbols | Of 36 nodes and 6 seams, 14 use discs that exist (six keystone spells, four focus forms, four seam spells). The other 28 get new symbols as proposed on the comparison sheet (one big thing that names itself; **readability comes before fitting the world**), drawn on sheets N1 to N6 (`tools/ability_icons/prompts/ability_icons_v1.md`) and judged per picture on the snapped disc. **All 28 are approved and in atlas v4** (ability-icons.md §9) |
| Detail area | Three fields as drafted (the node's medallion with name and button; the stages as plaques with diamond sockets; a rune tablet), **with more depth**. It always shows name, stages and the button, and also: the **element imprint as a seal** (the core's element symbol with the branch's imprint line), the **deed of the ring** (a clasp, closed or open), the **spell card** of a keystone or seam (disc, casting form, level, ingredient) and **knowledge with origin** (hint and knowledge line, the parent nodes as linked discs). The panel **can flip to a second side** for what matters less. Built from parts like the chest, because Codex draws about 250 art pixels per picture |
| Rune nodes | A node no root reaches yet can be chosen: the detail area shows its **hint and the way there** (which node must be taken first); name and stages stay in rune script |
| Gamepad | The focus **jumps from node to node** in the stick's direction, the **shoulder buttons change the strand**, one button jumps to the core; no free cursor |
| Sounds | **Roots and earth** (user 2026-10-15): seven events `sfx_ui_weave_open/close/take/refund/grow/turn/scroll`, approved on the listening page and imported 2026-10-16 (rows in `Documentation/audio/sfx-master-plan.md` §4.7); the focus jump, the strand change and a refusal reuse `sfx_ui_hover`, `sfx_ui_tab` and `sfx_ui_wheel_refuse`; no loop while the screen is open |
| Performance (hand-over of the performance session, 2026-10-13) | The screen comes in through the performance mechanisms: `Documentation/plan/performance.md` §8 binds its build. What touches it: **canvas shaders are not drawn ahead**, so the screen's first opening is read on the renderer with the build that prints every compile, and a visible first frame is fixed in the shared warm-up, never by a second warm-up inside the screen (raise it); **a SubViewport that shows the figure or anything 3D** draws under the world's conditions (the window's 3D scale, sun alone or sun plus an unshadowed OmniLight3D) and its materials are looks in `GeneratedLooks.LOOKS`; **no file is read on the main thread at the first opening** (atlas and screen art are loaded ahead); **a full-screen layer** with a costly fragment shader, a read of the screen texture or a blur is read on the renderer before it counts as done (the graphics chip was busy at a median 86 to 88 % at 60 FPS); **nothing of the screen draws or processes while it is closed**. No Godot is started, not headless either, while the performance session takes readings: ask it first |
| Root layer and bed for the game (user 2026-10-13) | Drawing **R2** is the root layer: a keystone's two roots reach its socket **separately from two sides** (a node opens when any parent is taken, so only the taken parent's root fills), the trunk at the core stays **shared** (one vein that forks; a shared piece is lit as far as any of its roots). The vein is **one texel wide with a texel of glowing wood beside it**. Bed **D2** is drawn to the root layer's rows: a line between two layers runs midway between two rows of sockets. Tools, the mask's format and the approved pictures' names: `tools/riftweave/README.md` |
| Motion and light (user 2026-10-13, on the animation sample) | All stepped at the world's 100 ms beat: a **pulse** along grown veins, single **stones breathing** between two tones, **crystals twinkling** in the deep, **spores**, a **beetle** and a **worm**, the eight seals' **glimmer**, and **only the side rootlets sway** (the main roots stand still); the amount of the sample fits. Light is **drawn**: stepped discs laid additively round the core, the taken nodes and a glimmering seal; no 2D lights. Pulse, glow and sway live in the one vein shader; everything else is small sprites from one texture switched by script |
| The deep (user 2026-10-13) | The eight sealed sockets lie below the first screen. Scrolling down has **a stop of its own at the deep** (ring III and the seals in view, the world gone) before the tree shrinks to its strip |
| Parts (user 2026-10-13) | Seam socket and core ring **stay as on sheet T1** (a diamond, a split ring and a larger ring with lens seats were drawn and not taken; the lenses sit outside on the ring). The soil sprites of sheet L1 are approved, the beetle with a lighter back; the seals' glimmer frames are derived from the sealed socket by the cut tool. The versioned export into `game/` comes **after the detail area is settled**, as one v1 |
| Detail area (user 2026-10-14, round 12) | **Content is ordered, not padded.** A keystone or seam (one stage, always a spell) shows on its front the stage **inside the spell card** (with the card's crest), the spell's **levels 2 to 5** and the ingredient of the next level; its back holds knowledge (hint and lore), the parents it grows from, socket material, fusion, companion and sequence. A node with stages shows its stages and a **"Wurzelweg" row** (parents › node › children) on the front. A **rune node** has one side and no button: its name, stages and lore stand in the codex's **pixel runes** (`pixelfont.RUNES`, two screen pixels per rune texel), readable are only the **hint** and **the way there** (the parent to take first, the ring's deed while it is closed). The panel **turns like a card about its upright axis**, in steps of the world's beat, its content squashed with it; the face changes at the edge. The **strip**: the live world with the figure at the left, the core under its feet, the world darkening in steps into the bed's soil where the strand runs as a root, lit as far as the last grown node. The frames of sheet P3 are **evened by the cut tool** (one gold stud on every corner, the card's crest a part of its own, compact nine-slice sources; `tools/riftweave/README.md`). Mockup tool `tools/ui_concepts/riftweave/detail_mockups_r12.py` |
| Panel face (user 2026-10-14, round 13) | The plain blue face looked too smooth; **all four tricks stay**: a **drawn slate face** (generated by the user in ChatGPT from the prompt `tools/ui_concepts/riftweave/prompts/panel_face_S1.md`, approved picture `2026-10-14_chatgpt_tree_panel_face_S1_r1.png` in the inspiration folder, snapped to 240 x 160 texels in 7 tones, tiles without a seam; a texture, no cost of its own), which also fills the **faces of the card and the plaques**, as much lighter as their plain faces were (the rune tablet keeps its face), **rift veins** down the column gutters that pulse at the beat (a mask in the root layer's format drawn by the **same vein shader**, no second shader), a dozen **spores** of sheet L1 drifting up (sprites switched by script, no particles: `PixelParticles` is a 3D MultiMesh for the world and would need a SubViewport or a new warm-up kind), and, all static, a **stepped additive light disc** in the element's colour behind the medallion, the three columns as **fields let into the stone** and the strand's glyph **pressed in as a relief**. All of it lies between frame and text. Mockup tool `tools/ui_concepts/riftweave/panel_face_r13.py`. **Seen on the renderer and approved** (user 2026-10-16, captures `2026-10-16_tree_6e3_*`): a resting vein takes the element's edge tone with **half its saturation and about three quarters of its value** (for nature as light as round 13's olive, a little greyer; the same rule for every element); the light behind the medallion keeps the element's colour |
| Export v1 (user 2026-10-15) | Written as **one** `game/assets/runtime/ui/riftweave/v1` by `tools/riftweave/export.py` (rebuilt from the approved pictures, index with hashes, backup `~/Desktop/Duskroot_Archive/2026-10-15_riftweave_v1.zip`; imported with the screen's package 6c): six textures (roots, roots mask, bed, slate, panel vein mask, parts atlas) and their JSON (roots, bed lines, panel veins, atlas rects with the frames' corners and crest, life places). The deep's **crystals twinkle** (the sample of 2026-10-13 had none through a bug; the user kept them). **Everything but the text is pixel art**: nearest filtering, no mipmaps, lossless, integer scales, positions on the texel grid; the spell levels' gems at **2x** like everywhere; the panel's turn steps through **whole-texel widths** |
| Opening, world and data (user 2026-10-15, package 5) | **Way in until A7**: an own key, **K** (rebindable), and on the gamepad **Back held 1.2 s** (a short Back stays the fusion panel on release, 0.5 s stays the grid, which switches back when the screen opens); with A7 the Dämmerkodex chapter leads there too. **The world runs on** behind the screen, in single player as in multiplayer; the figure stands still (`PlayerStillness.RIFTWEAVE`) and **can be hit**, and a hit **does not close** the screen. **The HUD and the tool layer hide** while it is open (as on the mockups); the screen has a canvas layer of its own between the tool's and the HUD's. Every camera move, the framing and the scroll between the stops, comes in **three steps at the world's beat**. **Framing by the world camera**: it gets a stepped offset until the figure stands above the core (first screen) or at the strip's left; no SubViewport, nothing drawn twice. **Fixed zoom**: opening steps the camera to the mockups' zoom, closing steps it back. **No save yet**: the save schema stays 9 until the A6 balancing; until then the screen shows the prototype's sample state (`tree.json` "progress"), spending and taking back hold until the world closes. **Tree data**: the JSON under `tools/blender_pixel/ui/energy_tree/` stays the one source; a tool checks it and copies it to `game/data/riftweave/`, the game loads and validates it ahead (at the world's start, not in play) |
| Screen build (user 2026-10-15, package 6) | Built on `feature/riftweave-screen` in `game/scripts/presentation/riftweave/` (rules in `gameplay/riftweave/`), within `plan/performance.md` §8: closed, the screen draws, processes and reads nothing; open, it moves only at the world's 100 ms beat; every picture is made with the app's UI. **Input**: the focus jumps from node to node in the pushed direction (a 60° cone, no free cursor), a held stick acts once until let go; LB/RB or **Q/E** change the strand, L3 the core; **A, Enter or a left click** set a stage, **X, Backspace or a right click** take one back; the right stick, the wheel and Page Up/Down move one stop at a time (first screen, the deep, the detail page); **Y, Space or a click** on its line turn the panel. A first stage makes the node's roots **grow in six beats**. The first screen names the focused node in one line: name · stage · what can be done. **Detail page**: the strip shows the focused strand (a seam's first), its vein in the tree's colour, lit **to the last grown node** and growing there texel by texel; left and right walk the strand, up goes back to the deep; **seams are reached through the tree** only; the page swaps in at once while the camera steps, the hidden page rests. **Panel**: as round 12, and a node's back carries the knowledge across both columns and its parents; a **sealed** node reads as a node with the padlock, "Ring verschlossen" for the button and its deed "noch offen"; a **seam** like a keystone with both strands' imprints and ring II deeds (the two seams without a spell take the node's layout); stage plaques 104 px so two lines fit. Inputs show as the menus' **icons of the device used last** (`HintLine`, `InputIcons`), at two canvas units per icon pixel. The **accent** of texts and lit gems is the element's light and middle tone mixed half and half (the mockups' green for nature), on the tree too. **Face**: as round 13; the veins are drawn by the root shader with a pulse gap per vein, in the element's edge tone muted as in the row "Panel face". **Sounds** in `RiftweaveScreen._sound` (row "Sounds"). **First opening read on the renderer** (6f, the performance contact, 2026-10-16, on 8abbf0bd5, both openings of a driven cycle): no compile and no first bind, no creature library on the main thread, 60 FPS with no frame over 33 ms; the first detail page took one 22 ms frame rastering 356 glyphs of the screen font, so (user) `RiftweaveTexts.warm` rasters the glyphs of every tree text in every size the screen draws (`SIZES`, with and without the outline, both weights) once at the app's start; read again on 2287c7ee6: the first detail page 14.9 ms (scripts 4.3 ms; only the font's cache pages are still uploaded there), the first turn 18.6 ms, no frame over 33.3 ms: **6f done** |
| Old icons | The 50 tone-map icons of the prototype are compared before they go: the old motif beside a newly devised symbol per node, and the old tile beside the new disc |

Superseded in §6.1 by this section and by the mode wheel (rift-tool.md §4.2):
the root wheel, the overview and branch spreads, the look row, and casting
from a fight-mode radial (equipped spells are entries of the layer Zauber in
the wheel's mode Magie).

Open (ask the user): the save's
schema with the A6 balancing (the player record has exactly five keys and
stores no points or nodes: ask before any change); the merge into main.

Open from §6.1 (ask the user): what a lens's "amplified" does in numbers, the respec
price, the deed per ring and the values of every stage, whether building
spells such as the Rift Bridge are cast in a fight too, and the
confirmation of each node and spell on the prototype (A6). Decided in
[combat.md](combat.md) (user 2026-10-17): the attack chains per focus form
(in rhythm, a finisher socket per form), how forms and spells share the
fight (keys 1 to 4 cast the equipped spells in Kampf, right click holds the
Rissschild) and the fists as a fifth entry beside the four forms. Note for A6: "stairs, ramp, wall, pillar"
are **discovered** shapes (§5.1), not tree unlocks; the tree's Shape branch
carries reach, lasso size, new templates, plate span and layered strokes
instead. **Conflict with the build rework** (user 2026-10-25, rift-tool.md
§4.3): the lasso and the templates are gone, the block shapes are in the
band from the start and are no longer discovered by drawing. The Shape
branch (no node acts in code yet) is reinterpreted with A6; candidates such
as row length or overhang are proposed to the user then, not decided here.

### 6.3 Concept workshop decisions (user 2026-10-17)

Decided in question rounds of the concept workshop and checked by Codex
(`gpt-6.1-sol`) before they were written down. Values are start values for
the A6 balancing; the prototype's nodes, deeds and imprints stay start values
to be confirmed on the prototype (§6.1).

| Topic | Decision |
|---|---|
| What a level gives | Besides a tree point every second level (kept), **each level raises health and rift energy a little** (start value +1 % per level), and levels unlock steps such as the plot's core stages. The user picked this over "points and unlocks only" |
| Exploring XP | **New places**: the first entry of a biome, special places (summits, cave chambers, lakes, rift sites, traces of the Ancients) and newly revealed map area in small steps. **Only the player's own steps count**: area taken over from a map table (qol.md §15.3) gives no XP; walking it later still does, once |
| Combat XP | **By the creature's level**: creatures far below the player's own level give hardly any XP; the first encounter with a kind gives extra discovery XP (the Dämmerkodex). In co-op every participant gets the full amount ([combat.md](combat.md) §1.5) with the correction for their own level |
| Second element | Chosen by the user over a fixed element: **from a late rank of the element core** (start value 55 stages set) **and a found trace of that element's Ancient**, the player picks a second base element. **Both imprints always apply**; the focus forms' attacks, the spells and the element ability use the **active element**, which a key switches with a short cooldown (the key is asked at build time); the fists stay without an element (combat.md). If a refund drops the rank below the threshold, the second element **rests** until the rank is back, as spell slots do today. Sun, moon and star stay the rare evolutions bound to lore (after the alpha release) |
| Element abilities | **One per element, as in the prototype**: Wurzelgriff (nature), Erdstoß (earth), Schöpfen (water), Glutatem (flame), Eishauch (frost); they grow through the spell levels 2 to 5, and more come later through finds and the Ancients. This answers the examples "to confirm" of rift-tool.md §4 |
| Terrain rule | **Builds stay, nature heals**: what an element ability builds stays like a stroke (protection, trust, undo); what it does to nature heals after a while and is never saved (wetness, burnt cover, melted ice) |
| Wurzelgriff | The **root walkway** over a gap is a build of wood: it stays like a piece and costs wood and fibre (start value 1 wood per 0.5 m); dissolving returns everything. The vines that hold creatures heal at once. The Rissbrücke (20 s, energy only) stays the fleeting counterpart |
| Erdstoß | A **raised wall** stays like shaped terrain and costs earth matter 1:1, as shaping does. **Compacting** turns soft ground hard for good (the hard style of building, H), for energy only, as a stroke with undo. Spells v1 builds only its combat part |
| Glutatem | **Hardens built clay into brick** in place, 1:1, for rift energy: no clay comes back and no brick is needed. A new way to brick, the flame's own; the fusion keeps 2 clay + earth → 1 and stone + wood → 1. Burnt cover grows back |
| Schöpfen | **Only temporary**: it douses, softens ground and pushes water briefly along a line; then the water model holds again. Lasting water routing stays with digging (world.md: digging diverts streams, pits fill, no damming) |
| Eishauch | Frozen water **melts** after a while (the terrain rule) |

Binding for the build:

- XP is granted on the host. Found places, the area that counted for
  exploring XP (kept apart from the map's reveal), the second element and
  the active element are per-player state in the player's save; the schema
  change is asked when it is built (§6.2: the record has exactly five keys).
- The level's growth derives the maximum health and rift energy from the
  level; it adds no saved value.
- Healing effects are transient host state, replicated while they last and
  never saved (like the new creatures' temporary terrain changes,
  `domains/entities/new-creatures-brief.md`).
- Lasting element builds go through the existing authorities with costs,
  protection, trust and undo: Erdstoß's wall and compacting through the
  terrain authority's stroke path, Glutatem's brick as an in-place material
  change of built columns and plates, Wurzelgriff's walkway as a structure
  piece.

Open (asked in their package): the values (growth per level, XP amounts and
curves, cooldowns, healing times, costs), the key that switches the active
element, which deeds and traces count, and how the second element shows on
the figure.
