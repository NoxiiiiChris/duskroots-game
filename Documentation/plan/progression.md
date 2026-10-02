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

Open (ask the user): what a lens's "amplified" does in numbers, the respec
price, the deed per ring and the values of every stage, the fight-mode
radial in detail (how the four focus forms and the four spell slots share
it, and whether building spells such as the Rift Bridge are cast from it
too), the attack chains per focus form, and the confirmation of each node
and spell on the prototype (A6). Note for A6: "stairs, ramp, wall, pillar"
are **discovered** shapes (§5.1), not tree unlocks; the tree's Shape branch
carries reach, lasso size, new templates, plate span and layered strokes
instead.
