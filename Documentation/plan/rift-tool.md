# Alpha plan — The rift tool

Decisions and specifications of §4 of the former single-file alpha
plan (split on 2026-09-30; section numbers kept, so references such as
"alpha-plan §4.x" still resolve here). Order, status and open questions:
the [roadmap](../alpha-plan.md). Every decision here was given by the user;
open details are asked, not decided.

## 4. The rift tool

- **One tool with modes** (proposal: Shape/build, Dissolve/dig, Fight,
  Element, Bind/catch); the energy tree unlocks new modes, forms and sizes.
- **Look: real 3D geometry + shader** (user reconfirmed 2026-09-24; this
  resolves the contradiction between `rift-energy/decisions.md` and the
  sprite-only milestone text in favour of the 3D exception for tools/magic;
  the world stays 2D pixel art). Each tool form needs its record in
  `domains/rift-energy/tool-designs/` first (existing design duty).
- **Drawing.** Lines, areas and bodies are drawn in the world with brushes of
  different sizes and shapes; soft/hard per brush.
- **Brush/shape/material selection UI:** radial menu vs hotbar — **mockups
  first** (open, §13).
- **Element changes the tool noticeably**: each element gets its own
  abilities and bounded persistent terrain reactions (the element matrix's
  allowlist). Elements follow palette v2 (§14): nature, earth, water, flame,
  frost (sun, moon, star as extremely rare evolutions). Proposed examples to
  confirm: Frost freezes water into walkable ice, Nature grows roots/bridges,
  Flame clears vegetation/hardens materials, Earth raises/compacts ground,
  Water moves/scoops water and softens ground (§13). **Confirmed 2026-10-17** as the five element spells of the prototype, with "builds stay, nature heals" ([progression.md §6.3](progression.md)).

### 4.1 A2 decisions (user, 2026-09-25)

| Topic | Decision |
|---|---|
| Modes (§13.4) | All five exist as a framework (Shape, Dissolve, Fight, Element, Bind); **Shape, Dissolve and Fight work in A2**, Element (A6) and Bind (A7) dock in later. Regrouped 2026-10-04 by the mode wheel (§4.2) |
| Names | DE **Formen / Auflösen** (EN Shape / Dissolve); Kampf / Fight |
| Tool look | **Floating focus**: a small glowing crystal/core hovers beside the player's hand and draws an energy beam to the target; no change to the character sprite |
| Fight | **Replaces the punch** (the punch animation is dead): an energy slash with effects in a **2D pixel-art look** — built as real geometry with a pixel-quantised shader (keeps the rift-energy "3D + shader" rule) 2026-09-30: the body strikes with a two-hit combo (strike_right/strike_left); the slash and hit leave the hand in the contact frame. **Superseded 2026-10-17** ([combat.md](combat.md), user): today's attack is split into the **fists** (Rissschlag, real melee with punch effects) and the **rift blade** (the form Klinge); the punch comes back |
| Drawing | **Line** (hold and drag: paint along the path), **Area** (drag a rectangle/ellipse, applied on release), **Body** (area plus height: mouse wheel / shoulder buttons pick 0.25 m steps before release) |
| Controller | Right stick moves a reticle within tool reach around the player; without input it rests in front. In fights it aims strikes and spells, and without input a soft aim assist turns it toward the nearest creature in the facing direction ([combat.md](combat.md), user 2026-10-17) |
| Costs in A2 | Shaping is free until the matter memory (A3) hooks into the cost check; Dissolve and Fight cost rift energy: a full pool ≈ 600 dissolved column steps (`MaterialRegistry.DISSOLVE_STEPS_PER_POOL`) or ≈ 40 hits, full regeneration in ≈ 60 s; empty = the tool stops |
| Focus form | **Crystal** (octahedron with three orbiting chips), **a little larger** than the spike (`artifacts/a2-mockups/focus_sheet.png`) |
| Energy colour | Base teal; **follows the player's element** (core and edges) |
| Fight slash look | Reference: `Documentation/domains/rift-energy/tool-designs/references/slash_reference_2026-09-25.jpg` (pixel-art crescent slashes: crimson, ice-blue, jagged lightning, fire with flame spikes). **Every element gets its own small slash variant** matching its attribute |
| UI (§13.1) | **Hybrid (mockup C)**: compact mode strip always visible at the bottom (1–5 / LB RB); brush options (form, size, soft/hard) in a small radial at the cursor while RMB / RT is held. Mockups: `artifacts/a2-mockups/`. **Superseded 2026-10-04 by the mode wheel (§4.2)** |
| Revision (user, 2026-09-25/26) | Supersedes Drawing/brush above. **Lasso on the 0.5 m column grid**: hold the use button and draw; a closed loop fills its inside. The result is always **flat**: target level = ground height where the stroke started **+ N steps** (N 1–16, `[` `]` / wheel while drawing / d-pad up-down). **Shape only fills up, Dissolve only cuts down**; built once on release (holding never stacks layers). **Radial = templates**: Free, Stairs (Treppe), Ramp (Rampe), Level (Planieren, both directions), Wall (Mauer), Pillar (Säule); selectable materials (A3) and buildings (A4) later. The crystal hangs **exactly at the mouse cursor** (on the camera ray). Slash: **5 hard frames** (constant interpolation), reach **2.4 m**, **80 slashes** per pool. **Sprint and sprint jump are free**; the stamina bar stays for later actions. Soft/hard stays on H. Columns under a solid prop are **skipped** instead of refusing the whole stroke (2026-09-26) |
| Build latency (user, 2026-09-26) | Must feel **instant, also for large areas**: per-cell rebuilds run in parallel on the worker pool, fully covered cells are emitted as exact flat surfaces without sampling, neighbourhood/edit windows are cached per mesher. Measured in the app: 70–95 ms from release to visible terrain, also for a 7 × 7 m fill |

### 4.2 Mode wheel (user, 2026-10-04)

The radial had grown overloaded: up to 37 entries in three rings at once
(7 templates, up to 20 materials, 10 builds), a furnishing ring of its own
and the mode strip. One wheel in the lower right corner replaces all of
them and gives fight and magic a place to choose the attack and the spell.
Decided on a clickable HTML concept (`tools/ui_concepts/hud_wheel/`, served
from the repo root by any static file server). Built in phase A4.8.

| Topic | Decision |
|---|---|
| Replaces | The mode strip (§4.1 UI), the template and material rings (resources §5.1), the ring "Bauten" (base and housing §7.1), the furnishing ring on G / L3 (§7.2) and the permanent matter list. The template "swap" (QOL §15.1) becomes an entry of the layer Vorlage |
| Modes | **Bauen** (Shape and Dissolve merged), **Kampf**, **Magie**, **Binden** (locked until A7). Supersedes the five-mode strip of §4.1; Element is the layer of that name in Magie |
| Structure | **Layers inside a mode**. Bauen: Werk (Formen / Auflösen), Vorlage, Material, Bauten, Einrichten. Kampf: focus form (Klinge, Wucht, Faden, Splitter; since 2026-10-17 the fists stand beside them as a fifth entry, [combat.md](combat.md)). Magie: Zauber, Element. A structure with one mode per list (nine modes) was tried and dropped |
| Shape or Dissolve | Picked on the layer **Werk**, not by a key of its own |
| Form | **Quarter dial** in the corner: the hub shows the mode with one gem per mode, the band shows the entries of the active layer, the selected entry stays at a fixed pointer with its name beside it. A whole small wheel was tried and dropped |
| At rest | After 2.5 s the wheel **collapses** to the hub and the selected entry (80 % opacity, like the vitals block) and opens again on input |
| Input | The **mouse wheel turns the entries**; a key switches the mode and a second one the layer. The camera zoom moves to **Ctrl / Cmd + wheel** (`=` and `-` stay); while a stroke is drawn the wheel still sets the height. Keys and gamepad: see the rows of 2026-10-09 below |
| Matter list | **In the wheel**: the stock stands at the material entry, gain and loss flash briefly, the full list shows on a held key |
| Orientation | After a switch the names of all modes or layers show for about a second, then only icons. Dots along the band mark the position in long lists |
| Status and cost | Beside the wheel: what the use button does now and **cost / stock** (warning colour when short); it does not repeat the entry's label |
| Layers without effect | The layer switch **skips** them (Einrichten off the own plot; Material, Bauten and Einrichten while dissolving); their icons stay dimmed in place |
| Fight mode | Right click stays free; decided with the fight system. **Decided 2026-10-17** ([combat.md](combat.md), user): in Kampf right click **holds the Rissschild** in every form (raising it is the parry), the keys **1 to 4** cast the four equipped spells, and **Alt** (pad **B**) is the dodge step |
| Keys (user 2026-10-09) | **Tab** switches to the next mode, **right click** to the next layer, **forward only** (Shift is the sprint and never turns the direction); the **mouse wheel** turns the entries; **G held** shows the full matter list (M stays the map, QOL §15); the number keys 1 to 5 are free (since 2026-10-17 the keys 1 to 4 cast spells in Kampf, [combat.md](combat.md)); a started stroke is still dropped by right click, Esc or pad B |
| Gamepad (user 2026-10-09) | **LT** mode, **d-pad up / down** layer, **d-pad left / right** entries, **L3 held** the matter list; the stroke height moves to **LB held + d-pad up / down** (LB + d-pad left / right stays undo / redo) |
| Before A6 (user 2026-10-09) | **Kampf** shows today's attack (Rissschnitt) as its only entry; the four focus forms stand beside it dimmed with the padlock (user 2026-10-11) and cannot be turned to (a turn names the form and "A6"). **Magie** is shown locked like Binden; its hub carries the player's element symbol The combat package before A6 splits that attack into the fists and the rift blade ([combat.md](combat.md), user 2026-10-17) |
| Rissgeflecht (user 2026-10-09) | **No second radial**: equipped spells are entries of the layer Zauber in Magie; the energy-tree plan changes accordingly |
| Symbols (user 2026-10-09) | Elements use `ElementSymbols`. The attack and the focus forms are **ability icons**: 48 px discs in the player's element colour with their states drawn by the game (`AbilityIcons`, `AbilityDisc`, `tools/ability_icons/`, v1 approved 2026-10-11; plan `ability-icons.md`). They replace the combat symbols of 2026-10-09, which the user rejected and which are removed. The gem pendants `element_*` and the gem triangle `mode_element*` are deleted. Key hints use `InputIcons` |
| Spell icons | Direction from the user's references: a round core with a highlight and a trail of pixel clumps, one tonal ramp per element. The concept's icons are drawn in code and are no art. **Superseded 2026-10-10** by the row below |
| Ability icons (user 2026-10-10) | The combat symbols v1 and the wheel's other icons are **rejected**. Attacks and spells get new icons, later also the Rissgeflecht nodes: every entry of the band is a **round medallion** that travels the arc upright (chosen over ring segments and over segments with a lens), a **painted picture with a dark ground and halo**, in the **player's element colour** unless the spell has an element of its own, **generated by Codex and reworked onto the pixel grid and the palette**, each sheet approved by the user. Every icon is a symbol that names itself, in real pixel art; the attack is a punch with a ring and is named **Rissschlag** (EN Rift strike, user 2026-10-11; "Rissschnitt" in the rows above was a name from the wheel's build). Plan: [ability-icons.md](ability-icons.md) |
| Graben (user 2026-10-10) | The layer Werk gets a third work beside Formen and Auflösen: **Graben** (Dig), the tunnel mode (world.md §3.2, row Tunnels). One gesture decides: a straight drag is a **corridor** from the aimed wall or ground toward the cursor (any direction), a closed loop is a **chamber** at standing height. Vorlage, Material, Bauten and Einrichten are skipped meanwhile. The size keys (`[` `]`, LB + d-pad up / down) set the corridor's width before the drag (1.0 / 1.5 / 2.0 m); while it is dragged the mouse wheel sets the slope in five steps. Preview: the floor's track with a gold rim and a frame of standing height every metre; the crystal sits on the wall, turned to it. The work's symbol needs the user's review. The tool is bound by `performance.md` section 8 (the preview in the two existing ghost materials, no new shader, look or light, a rebuild through the world's jobs, bodies entering by `ActorContact.enter`) and accepted only with the apply frame read on the renderer. Built 2026-10-15 (tunnel package 3; see the next row) |
| Graben as built (2026-10-15, tunnel package 3) | **Wheel**: the work `dig` (`ModeWheel.DIG`, third entry of Werk; Vorlage, Material, Bauten and Einrichten skipped while chosen), symbol `work_dig` (atlas v5; user 2026-10-15: take 1 of sheet W6, the rock face with a square tunnel mouth). **Aim** (`RiftToolDig`, `RiftToolAim`): the ray also meets cliff and cave walls (layer CLIFFS) while digging and aims into hollows: a wall face starts on the floor in front of it under the hit (ground, a cave's or a tunnel's floor), a floor on itself, a tunnel's ceiling on the floor under it; open ground is a way down. Structures are no target. **Stroke**: a straight drag is a corridor from the aimed column toward the cursor (any direction; an even width leans half a column aside), its floor following the slope per 0.5 m along it; a closed loop is a chamber on the start's floor (its cells whatever the idle layers hold). Width keys before the drag, the mouse wheel (and the size keys) for the slope while dragging; both kept for the next stroke and across spaces (user 2026-10-15). A stroke started on open ground starts with the steepest slope down (user 2026-10-15). One hollow intent (`TerrainHollowOps`), one undo step; the props on the stroke's cells go with it and only those over a break-through are dissolved. A floor in the air is refused as `no_ground`. **Cost** (user 2026-10-15): the real removed volume on the surface (2.5 m a column), at most 2 m a column in a cave for Graben and every Dissolve (`TerrainEditAuthority.yield_cap`). **Preview C** (user 2026-10-15: fits): the floor's track (light blue) with a gold rim and a frame of standing height every metre (a chamber: posts on its rim every metre and its ceiling's outline), drawn through the ground in the existing ghost material; without a stroke the cross-section a click digs. **Crystal** (user 2026-10-15: fits): on the aimed wall face, its tip turned into the face; the existing cursor light follows it. **HUD**: the status line shows width and slope, the wheel's label the slope while dragging (no height gauge). Shape and Dissolve leave out columns whose stroke level lies inside a tunnel (the level lock) for every template, swap and the props they take. The pipette moved to `RiftToolPick` (no pick while digging). Tests `test_tunnel_dig.gd`; review `capture_tunnels.gd --stage=cave_dig` (and `dig`) through the tool itself with a held review pointer (`RiftToolAim.held_at`). The apply frame was read on the renderer and accepted by the user (2026-10-16; world.md §3.2 row "Tunnels, package 3 as built"); the lasso fill it made faster (`RiftToolStroke.loop_fill`) serves Shape and Dissolve too. Known: every work aims through what the depth view hides (a wall right behind the figure in a low hall cannot be aimed at); no building inside a tunnel; mobs do not path into tunnels; undo and redo do not re-check water |

Built 2026-10-09 (branch `feature/a48-mode-wheel`): `ModeWheel` holds the
selection and its rules (serialisable, no world), `RiftToolWheel` feeds it
from the tool and reads the input, `ModeWheelHud` draws the dial; the tool's
`current_mode()` still answers "shape", "dissolve" or "fight". The camera
zoom on Ctrl / Cmd + wheel has actions of its own (`zoom_wheel_in`,
`zoom_wheel_out`), because the settings rewrite the rebindable `zoom_in` and
`zoom_out`; a plain wheel never zooms, also with bindings saved before the
wheel. Open: the wheel's own sounds (sound backlog) and the controls page of
A4.95, which makes the wheel's actions rebindable.

### 4.3 Build rework (user, 2026-10-17)

Decided on the clickable concepts `tools/ui_concepts/build_rework/`
(`index.html`: blocks and the band; `house.html`: the house kit with the real
modules of `game/art/3d`; served from the repo root by any static file server)
after the user's wish that building feels as intuitive as in Minecraft, Core
Keeper, Terraria, Rust and Garry's Mod, with little text. For the mode Bauen it
supersedes the layers and the right-click layer switch of §4.2, the templates
and the lasso of §4.1, the row "building as a whole is reworked the way Graben
works" of 2026-10-09 and the first concept's grammar of the same morning. Fight,
magic and binding keep §4.2. Built in A4.8 part 8 (build-rework.md §3:
packages 1 to 5c and 7 in `main` since 2026-10-24; the input, the band and
the previews, package 6, and the break's terrain op, 4b, built 2026-10-25/26
and in `main` since 2026-10-26, `d5f6b2560`, row "As built" below); the house
kit is the phase A4.85 (base and housing §7.3).

| Topic | Decision |
|---|---|
| Principle | **Mix**: terrain and free building in blocks (Minecraft, Core Keeper), houses from snapping kit pieces (Rust; §7.3) |
| Mouse | **Left places, right breaks** |
| Selection | **One band** in the wheel like a hotbar: blocks, block shapes, house pieces, furniture and tools (hammer, roof brush, Graben); the mouse wheel turns it; no layers in Bauen |
| Block | A **0.5 m cube** (one column, two steps), set on the face aimed at: on a top it stands on it, on a side face beside it at that height |
| Dragging | Holding and dragging **paints a row** at the height the stroke started (every cell passed); a right drag breaks a row the same way |
| Templates | Become **block shapes**: half block, stair step, slope (step and slope rise away from the figure); levelling and the lasso go |
| Breaking | **Everywhere like Minecraft**: single blocks out of any face, niches and holes at any height, in tunnels and caves too; Graben stays the quick tool for corridors and chambers (§4.2) |
| Support | As today: checked when placed (at most 6 m overhang), nothing collapses later |
| Under rock | Gable and hip roofs are refused under every rock roof (caves and tunnels); flat roofs and plates stay allowed |
| Water | Never dams: in a tunnel the water flows on through built things |
| Cave memory | Caves remember built things and finds (blocks, kit pieces, ore veins, crystals, fungi) in the same cold grey as the ground; surface tunnels get a memory later |
| Ores | Each ore gives a block for free building and upgrade tiers of the house kit (§7.3) |
| Technical direction (orchestrator, with Codex's review, 2026-10-17) | Placed blocks are **structure records** (plates two steps thick), never terrain columns: removing one keeps the ground and any tunnel below. Breaking natural ground lowers a column's top or opens a hollow span of 0.5 m (a niche) in the tunnel layer. `StructureAuthority.runs` subtracts hollows before it adds plates; water, cover, props, tunnels and undo learn the blocks. The press face, its normal and height are captured once and shared by preview and intent. The roof refusal moves from the wheel into the authority. `rift_tool.gd` (591 lines) is split before it grows. The technical design before the build, checked by Codex: [build-rework.md](build-rework.md) (draft 2026-10-18) |
| Details (user, 2026-10-18, on the technical design) | Door, window, stairs, ladder, fence and chest **stay in the band until the kit** of A4.85 replaces them; the plate and the gable and hip roofs leave with part 8. The **Q lock, H and Shift's whole group go**; `[ ]` serve Graben only. **Pad: LT breaks** in Bauen and holds the Rissschild in Kampf; the mode switch moves to **d-pad up**, the layer switch to **d-pad down**, in every mode. **Support as today**: the 6 m count runs through one stroke, a block clicked beside another always holds. Breaking a placed block **costs rift energy** as a plate step does and returns the material whole. **Ore blocks 2 -> 1**: copper, iron and silver block from two ore each, the Dämmerstein from Dämmererz and crystal stone. The **material swap goes** with the templates. Details: [build-rework.md §6](build-rework.md) |
| Shapes and stairs (user, 2026-10-25) | The block shapes (half block, stair step, slope) are **in the band from the start**; discovering a shape by drawing it and its XP go with the lasso, and a shape remnant find gives a **matter cache** instead (the learned shapes stay in the save, unread). **Stairs and a ladder with nothing to reach are refused** ("no landing"), with no rise as a fallback. The five review captures that drove the lasso (A2, A3, A4, A4.5, stylemix) are deleted. The Rissgeflecht's Shape branch is reinterpreted with A6 ([progression.md §6.2](progression.md)) |
| As built (2026-10-25/26, package 6 and 4b; build-rework.md §2 BUILT) | **Band**: `BuildCatalogue` entries `block:<material>`, `shape:half/stair/slope` (the last block's material), `piece:<kind>`, `furn:<kind>` (dimmed off the own plot), `tool:dig`; their discs from the icon atlas, the shapes' own discs from sheet W8 (icons v7, user 2026-10-26). **Aim**: `FaceAnchor` reads the aimed face once for preview, cost and intent; a wall met from behind is read from the ray's side. **Left click** places on the aimed face, a drag paints a row at the start band. **Right click** (pad LT) breaks the aimed face (a piece, a plate's band, the ground's band as a niche, a lowered top or a hollow's floor or ceiling, water scooped), a drag breaks a row; one undo step and one water solve per gesture. **Pad**: mode on d-pad up, layer on d-pad down, LB + d-pad up and down for Graben only. **Middle button** picks the aimed face into the band. **Previews**: ghosts drawn by world ghost shaders that follow the cave view, a home's cut, the depth and tunnel views and the Riss-Sog; shapes show in the ghost. **HUD**: no layers, no height gauge; cost and stock while placing |
| Build feel (package 8, user 2026-10-27; look and play test approved 2026-10-29; build-rework.md §2.5 BUILT) | **Aim** by the face's normal: natural cliff walls take blocks and break like blocks. **Projection**: the aimed face's square on its own plane (teal, amber, red only for refusals), on a wall exactly as on a block; the ghost's gold rim shows through rock; the crystal stands upright before the face. **Right click held** breaks on and on (every cell the aim moves onto, one each 0.18 s, one undo step); only the first cell confirms with the cue. The **right drag's row is gone**. **Under water** a right click breaks the bed and **Shift + right click** (pad LB + LT) scoops; open ponds are water. A refusal's reason speaks on the click until its glyphs exist (icons v9) |
| Later (routed from A4.8 by the user 2026-10-29) | Hollows dug in built material show the natural ground's look; every work of the rift tool aims through what the depth view hides, so a wall right behind the figure in a low hall cannot be aimed at |
