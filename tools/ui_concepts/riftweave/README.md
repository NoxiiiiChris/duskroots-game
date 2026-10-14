# Riftweave screen: look mockups (review tools)

The tools behind the look rework of the Rissgeflecht (user 2026-10-12,
`Documentation/plan/progression.md` §6.2). They compose screen mockups at the
game's base size (1440 x 900) from the approved parts (ability icon atlas v3,
the mode wheel's bronze sockets), from pictures Codex drew, and from code
stand-ins. Nothing here ships and nothing writes into `game/`; every picture
goes to `~/Downloads/Inspo/skill_tree/`, outside the repository.

They were written round by round in one session and build on each other
(`tree_mockups_r5` imports r4, r3, r2 and `tree_mockups`). They are kept as
the record of how the review pictures were made, not as a pipeline; the game
screen gets its own export tools when it is built.

| File | What it does |
|---|---|
| `tree_mockups.py` | Round 1: four directions (chain wheel, root disc, rift stone, hanging roots) and the node state sheet; the shared helpers (icons, sockets, states, the sample player) |
| `tree_mockups_r2.py` | Round 2: B, C and D on beds drawn by Codex, stage diamonds, branch view |
| `tree_mockups_r3.py` | Round 3: direction D as one scrolling page with a growth animation |
| `tree_mockups_r4.py` | Round 4: the world on top, the figure at its own size, the cut parts of sheet T1 |
| `tree_mockups_r5.py` | Round 5: the drawn root system (node places read from the drawing, veins lit per root), the stepped darkening into the soil |
| `tree_mockups_r6.py` | Round 6: the detail screen after scrolling (the tree as a strip with the chosen strand; the panel's front and back from the cut parts of sheet P3, texts from the tree's data) |
| `detail_mockups_r12.py` | Round 12: the detail area worked out (a keystone's front and back, a node with stages, a rune node, the panel turning, the strip with the world at its left), from the evened P3 frames of `tools/riftweave/parts_cut.py`. Usage in its docstring; the world stand-in is `Claude outputs/shadow-compare/noon_zoom21__1_split.png` in the main checkout |
| `panel_face_r13.py` | Round 13: the detail panel's face less smooth (slate, pulsing veins in the gutters, spores, light disc, let-in fields, the strand's relief), each alone and together on round 12's keystone front; without a slate picture it cuts a stand-in from the bed's deep stone |
| `detail_parts_cut.py`, `tree_parts_cut_lib.py` | Review cut of the detail panel's parts sheet P3 (prompt `prompts/detail_parts_P3.md`) |
| `codex_image.py` | Runs `codex exec` with a prompt file and attachments for one picture |
| `concept_images.py`, `bed_images.py`, `tree_parts_sheet.py` | The prompts of the concept pictures, the beds and parts sheet T1 |
| `root_guide.py` | The guide Codex draws the root system over (sockets and connections) |
| `roots_cut.py` | The root drawing on the texel grid in six flat tones; finds its sockets and veins |
| `tree_parts_cut.py` | Review cut of parts sheet T1 with `tools/ability_icons/parts_export.py` |
| `prompts/` | The prompts of the root system and of the detail panel drafts |

Run, from the repository root (round 5; the directories are scratch folders):

```
python3 tools/ui_concepts/riftweave/tree_parts_cut.py . <sheet T1> <parts dir>
python3 tools/ui_concepts/riftweave/root_guide.py . <unused> <guide.png>
python3 tools/ui_concepts/riftweave/roots_cut.py <root drawing> <roots dir>
python3 tools/ui_concepts/riftweave/tree_mockups_r5.py . <out dir> <parts dir> <world capture> <roots dir> <fields dir>
```

Known limits, stated to the user with the pictures: 30 of the 36 node discs
are borrowed stand-ins; Codex draws about 250 art pixels per picture at most,
so large panels are built from parts; its root drawing was painted soft and is
reduced to the grid here; where two roots meet at a keystone their veins merge
in the drawing.
