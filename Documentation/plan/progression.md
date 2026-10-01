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
| First deliverable | static mockups (`tools/blender_pixel/ui/energy_tree/mockups.py`, output `build/energy_tree/mockups/`): the overview as card / rift across the spread / ink, a branch spread as card / parchment; node names and texts there are example content |

Open (ask the user): the look (overview and branch pages), the tree's name
and chapter (a new tab or an existing one; ten tabs fit today), the branch
order round the wheel, icon style (glyphs or painted pixel icons), how the
turning ring's lenses work in detail, point sources and respec, and every
real node (A6).
