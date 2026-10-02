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
  Water moves/scoops water and softens ground (§13).

### 4.1 A2 decisions (user, 2026-09-25)

| Topic | Decision |
|---|---|
| Modes (§13.4) | All five exist as a framework (Shape, Dissolve, Fight, Element, Bind); **Shape, Dissolve and Fight work in A2**, Element (A6) and Bind (A7) dock in later |
| Names | DE **Formen / Auflösen** (EN Shape / Dissolve); Kampf / Fight |
| Tool look | **Floating focus**: a small glowing crystal/core hovers beside the player's hand and draws an energy beam to the target; no change to the character sprite |
| Fight | **Replaces the punch** (the punch animation is dead): an energy slash with effects in a **2D pixel-art look** — built as real geometry with a pixel-quantised shader (keeps the rift-energy "3D + shader" rule) 2026-09-30: the body strikes with a two-hit combo (strike_right/strike_left); the slash and hit leave the hand in the contact frame. |
| Drawing | **Line** (hold and drag: paint along the path), **Area** (drag a rectangle/ellipse, applied on release), **Body** (area plus height: mouse wheel / shoulder buttons pick 0.25 m steps before release) |
| Controller | Right stick moves a reticle within tool reach around the player; without input it rests in front |
| Costs in A2 | Shaping is free until the matter memory (A3) hooks into the cost check; Dissolve and Fight cost rift energy: a full pool ≈ 150 dissolved column steps or ≈ 40 hits, full regeneration in ≈ 60 s; empty = the tool stops |
| Focus form | **Crystal** (octahedron with three orbiting chips), **a little larger** than the spike (`artifacts/a2-mockups/focus_sheet.png`) |
| Energy colour | Base teal; **follows the player's element** (core and edges) |
| Fight slash look | Reference: `Documentation/domains/rift-energy/tool-designs/references/slash_reference_2026-09-25.jpg` (pixel-art crescent slashes: crimson, ice-blue, jagged lightning, fire with flame spikes). **Every element gets its own small slash variant** matching its attribute |
| UI (§13.1) | **Hybrid (mockup C)**: compact mode strip always visible at the bottom (1–5 / LB RB); brush options (form, size, soft/hard) in a small radial at the cursor while RMB / RT is held. Mockups: `artifacts/a2-mockups/` |
| Revision (user, 2026-09-25/26) | Supersedes Drawing/brush above. **Lasso on the 0.5 m column grid**: hold the use button and draw; a closed loop fills its inside. The result is always **flat**: target level = ground height where the stroke started **+ N steps** (N 1–16, `[` `]` / wheel while drawing / d-pad up-down). **Shape only fills up, Dissolve only cuts down**; built once on release (holding never stacks layers). **Radial = templates**: Free, Stairs (Treppe), Ramp (Rampe), Level (Planieren, both directions), Wall (Mauer), Pillar (Säule); selectable materials (A3) and buildings (A4) later. The crystal hangs **exactly at the mouse cursor** (on the camera ray). Slash: **5 hard frames** (constant interpolation), reach **2.4 m**, **80 slashes** per pool. **Sprint and sprint jump are free**; the stamina bar stays for later actions. Soft/hard stays on H. Columns under a solid prop are **skipped** instead of refusing the whole stroke (2026-09-26) |
| Build latency (user, 2026-09-26) | Must feel **instant, also for large areas**: per-cell rebuilds run in parallel on the worker pool, fully covered cells are emitted as exact flat surfaces without sampling, neighbourhood/edit windows are cached per mesher. Measured in the app: 70–95 ms from release to visible terrain, also for a 7 × 7 m fill |
