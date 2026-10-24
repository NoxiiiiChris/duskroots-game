# Handover: package 6s, sprite sheets for creature frames (pilot: the Slime)

Written 2026-10-13 by the session that built the pilot, for a fresh session.
Branch `feature/perf-streaming`, worktree `.claude/worktrees/perf-streaming`.
Labels: VERIFIED (read or measured by this session, with where), LIKELY
(reasoned, not measured), UNVERIFIED (not checked).

## 0. Update 2026-10-16: the A/B differences found and fixed

Session `5b64321e` (branch `feature/sheets-6s`). Measured in three window runs
on the user's word (readings `~/godot-build/readings/2026-10-15-sheets/`:
`probes_run1.report.txt`, `probes_run2.report.txt`, `gate.log`,
`gate.report.txt`):

- Cause (VERIFIED, one-variable probes, since removed: `tests/sheet_probe.gd`
  in `34e1cbe63`): a cropped AtlasTexture draws a quad of its region only.
  (1) Its shadow twin rasterises differently into the shadow map: with the
  twins casting nothing the differing pixels fell from 2,272 to 116 by day,
  so about 95 %, all 1-2 colour steps. (2) Below one screen pixel a texel its
  float UVs land on the other side of a texel boundary: unlit raw texels
  differ in 28-96 pixels a shot, the texel id off by exactly one in one axis
  (240 of 272, 160 of 164), none at one pixel a texel. The halo pass is a
  minor amplifier, the glow wave nothing.
- Fix (`22a89d1d6`): a sheet's frame is a `SheetFrame` of the frame's canvas,
  and body, halo and shadow twin read it through one integer texel reader
  (`dr_frame_texel.gdshaderinc`, `SpriteAnimationSystem.read_frame`,
  `SpriteSunShadow.read_frames`); `frame_grid`, `frame_px` and
  `frame_origin` are gone; `CreatureSheets.READERS` keeps every other kind on
  its single frames.
- Art gate (VERIFIED, window 2026-10-16): sheets, frames and sheets again
  identical in all six shots. Against the frames of the run before the fix
  only what moves with the shaders' clock differs (the magma and core glow
  waves, the player's glow): each run stops `TIME` at another moment
  (LIKELY, by where the pixels lie).
- Cost: a Slime from sheets draws its whole canvas again, as a frame of its
  own does (LIKELY no change against the frames; not measured); the twin has
  a shader of its own; the pages and their memory are unchanged.
- `CreatureSheets.enabled` is still `false`: switching it on is the user's
  word (asked 2026-10-16: it stays off).
- Shared for every kind (user 2026-10-16, "first the shared building
  block"): `FrameReader` (`game/scripts/presentation/frame_reader.gd`) hands
  a sprite's materials the frame it shows on the sprite's own signals (frame,
  animation, frames changed), so a kind that plays its clips needs no hook;
  it refuses a material whose shader does not read through
  `dr_frame_texel`. `SpriteSunShadow` reads through its own FrameReader
  (`read_frames`) and guards every creature it shadows: a sprite showing a
  `SheetFrame` gets a reading twin, a body that can read but was not handed
  the frame is healed (warning), one that cannot is an error, once. The
  Slime uses both. Test: `game/tests/test_frame_reader.gd`.
- Next (user 2026-10-16): one look part and one frame format for every
  kind, `Documentation/plan/creature-architecture.md` section 6 (the look
  part of the creature architecture; Ancients and Elementals repacked into
  the sheet format; each kind's sheets on only on the user's word for it;
  projectiles in, the player out).

## 1. Where it stands (2026-10-13)

- The sheets are built and committed, and **switched off**:
  `CreatureSheets.enabled` is `false`
  (`game/scripts/entities/mobs/creature_sheets.gd:25`). VERIFIED 2026-10-13.
- Nothing about the picture is proved in a window. No memory, load time or
  frame time was ever read with the sheets on. VERIFIED (no such run exists).
- Commits of this session: `638933710` (packer, pages, loader, shader, test),
  `37a6a0ca3` (pipeline notes), `110f9f00e` (two tools, plan, log),
  `73e092195` (the tools' uids). The performance session built on top of
  them (116 commits to `f5e6d36fe`); of the pilot's files it changed only
  `creature_frame_loader.gd`, `fragment_mob.gd`,
  `test_creature_frame_loader.gd` and two lines of
  `measure_creature_draws.gd`. VERIFIED (`git diff --stat 73e092195 f5e6d36fe`).

## 2. The user's decisions (binding)

- 2026-10-11: sprite sheet pilot with the Slime; no visual loss, no VRAM
  compression; readings shown before any other kind follows.
- 2026-10-11: the sheets live **inside the `v4*` folders** beside the frames
  (`sheets.json`, `sheets/page_N.png`); no new version folder.
- 2026-10-11: the art gate for a repack of approved pixels is the **automatic
  evidence**: the pixel-equality test, the packer's check, hashes, a dated
  backup outside `game/`, and A/B captures in a window (sheets against single
  frames). With that the sheets are active on the unmerged branch; where they
  are missing the game reads the single frames.
- 2026-10-11: window readings in one block, and only on the user's word. The
  user stopped a block twice; ask every time.
- 2026-10-13: **first measure the Slime**; other kinds only after its
  readings and on the user's word. The work continues in a fresh session
  started by a chip from the performance session; this session builds
  nothing more and runs nothing more.
- 2026-10-13 (relayed by the performance session, not said to this session
  directly): no estimates, only read or measured values with the labels
  above; a fix must hold for every existing and future mob, Ancient and
  Elemental; a solution path is cross-checked with Codex before it is built.
- Later steps of their own, each on the user's word: indexed textures (a
  palette in the shader), kinds unloaded when none is near.

## 3. What is built

| Part | File | What it does |
|---|---|---|
| Packer | `tools/blender_pixel/creature_sheets.py` | Reads an export's frames, writes `sheets.json` and `sheets/page_N.png` beside them. `--forms`, `--variant`, `--check`, `--pin-import`, `--out` (trial folder). `SHEET_READERS = {"slime"}` refuses other kinds |
| Table reader | `game/scripts/entities/mobs/creature_sheets.gd` | `enabled`, `table(root, library_data)` (refuses another schema or another export: character, version, variant, frame size), `page_paths`, `pages`, `cells` |
| Frames from sheets | `game/scripts/presentation/sprite_animation_system.gd` | `cropped_frame` (AtlasTexture, region + a margin that restores the canvas), `frame_grid` (page size and the frame's origin on it), `build_sheet_sequences`, `sheet_validation_errors` |
| Library | `game/scripts/entities/mobs/fragment_mob.gd` `build_library` | Sheets where a fitting table exists, else single frames (with a warning when a table does not fit) |
| Loader | `game/scripts/entities/mobs/creature_frame_loader.gd` `frame_paths` | Names the pages in place of the frames |
| Shader | `game/art/shaders/character/dr_creature_palette_ramp.gdshader` | `frame_px` is the sampled texture's size, new `frame_origin`; the glow waves run by `floor(UV * frame_px) - frame_origin` |
| Slime display | `game/scripts/gameplay/slime_motion.gd` `render_pose`, `slime_form.gd` `show_frame` | Hand the shaders the shown frame's grid, only when the frame changes (`_shown_frame`, reset in `_dress`) |
| Ancients | `game/scripts/entities/ancients/ancient_look.gd` `_add_strip` | Uses the shared `cropped_frame` (same region and margin as before) |
| Exporter | `tools/blender_pixel/creature_export.py` `_write_export` | A re-export removes `sheets.json` (the pages go with the stale PNGs anyway) |
| Test | `game/tests/test_creature_sheets.gd` (in `tools/check.py`) | See section 5 |
| Tools | `game/tests/capture_sheet_compare.gd`, `game/tests/measure_creature_draws.gd`, `measure_streaming.gd -- --no-sheets` | See section 6 |
| Docs | `docs/pipeline/README.md` "Runtime sheets of cropped frames"; plan section 6 under 6s; log section "Package 6s" | |

Design in one paragraph: a cell is the figure's opaque box grown by
`MARGIN` = 4 transparent texels and cut to the frame; cells with the same
pixels are stored once; shelves, tallest first, in pages of at most 2048 px.
The game shows a cell as an AtlasTexture whose margin restores the 96x96
canvas, as `AncientLook` already did for the Ancients' strips, so size,
pivot and offset are the uncropped frame's. Margin 4 is the halo shader's
largest `halo_radius` (`hint_range(1.0, 4.0, 1.0)`): with it on every cell
no halo is clipped and none reads the next cell, so no gap is packed.

## 4. Facts

VERIFIED, offline with Pillow on 2026-10-11 (the frames have not changed
since: `test_creature_sheets.gd` still passes on 2026-10-13):

- All 10,560 Slime frames are 96x96 RGBA PNGs with an alpha of 0 or 255; no
  figure touches its frame's edge.
- The figure's opaque box (plain form): 44 / 56 / 88 px wide, 34 / 45 / 58
  high (least, median, most); summed 21 to 33 % of the frames' texels, 29 to
  42 % with the margin.
- Distinct cropped cells per form: 999 to 1,042 of 1,320.
- Pages: `v4` 2048x1817, `v4_sprout` 2046x2017, `v4_magma` 2048x1773,
  `v4_puddle` 2048x2011, `v4_spikes` 2048x2036 and 2044x536, `v4_stone`
  2046x2048, `v4_core` 2048x1817, `v4_crystal` 2044x1770: 9 pages, 30 to 43 %
  of the frames' texels. As RGBA8 that is 389 MB of single frames against
  130 MB of pages (computed from the sizes, not read from the GPU).
- On disk: 2.8 MB of page PNGs beside 10.6 MB of frame PNGs.
- The packer's own check passes for all eight folders.

VERIFIED, headless:

- A loaded frame is a `CompressedTexture2D`, `Image.FORMAT_RGBA8`, 36,864
  bytes, no mipmaps (4.5.2, 2026-10-11).
- The frames' import has `process/fix_alpha_border=true`: it rewrites the
  colour under alpha 0. Compare premultiplied, never raw RGBA.
- The 9 pages have 9 distinct UIDs, `compress/mode=0`, no mipmaps,
  `detect_3d/compress_to=0` (the test asserts all three).

Computed offline with the packer's own cells and shelves, 2026-10-11, **not
measured in the game** and taken before the branch's later commits; treat as
UNVERIFIED for today's assets: all 24,824 creature frames, 2,613 MB of RGBA8
as single frames, 710 MB in 56 pages. By kind (MB before -> after):
Eisschnepfe 666 -> 104 (320 px frames), Hohlspinne 430 -> 124, Erzknacker
418 -> 94, Kiesel-Molch 205 -> 63, Glutkäfer 188 -> 81, Fadenfuchs 120 ->
54, its juvenile 120 -> 29, Moosling 70 -> 35, each Slime folder 46 -> 14
to 20. The script was a scratch file and is gone; it called
`creature_sheets._cells` and `_pack` on every
`game/assets/runtime/creatures/*/*/library.json`.

Measured by the performance session, not by this one (its message of
2026-10-13): texture memory grows within one 180 s walk from 1,899 to 2,869
MB and from 1,903 to 2,870 MB, video memory from 2,019 to 2,999 MB.

## 5. Tests

VERIFIED on 2026-10-13, head `f5e6d36fe`, the patched Godot 4.6 in `.tools`:

- `test_creature_sheets.gd`: 106 checks, 0 failures.
- `test_creature_frame_loader.gd`: 58 checks, 0 failures.

VERIFIED on 2026-10-11 under 4.5.2, not rerun since: `test_slime_gaits.gd`
171 checks (sheets on, and off), `test_slime_habitat.gd` 31 checks (sheets
on only; it takes over ten minutes).

What `test_creature_sheets.gd` proves: for the plain Slime and each form
with its own export, the library built from the sheets has the same
animations, loops, speeds, frame counts and durations as the one from the
frames; every frame read from its page and laid on the canvas equals the
single frame (premultiplied) on a canvas of the same size; the pages'
import; the margin against the halo's reach and every form's halo radius; a
table of another export is refused; the loader names the pages; a Slime of
every element hands its shaders the shown frame's grid with and without the
sheets. It sets `CreatureSheets.enabled` itself and restores the default.
Proved to fail: with one cell's x, or its place in the frame, moved by one
in a table it reported the frame by name (2026-10-11).

What no headless run proves: the sprite's quad and UVs, the halo, the glow's
waves, the shadow twin, texture uploads. That is the A/B capture's job.

## 6. Tools for the window, and what they have shown

- `game/tests/capture_sheet_compare.gd`: the Slime of every element in six
  clips and facings on the prop stage, three passes in one process (sheets,
  single frames, sheets again) with `Engine.time_scale = 0` held throughout,
  by day and by night, in two layouts ("mixed" sizes at the fitting scale
  and the game's zoom; "texel" at one screen pixel a sprite texel). Writes
  `artifacts/sheet-compare/`, prints per shot the differing pixels, the
  noise between the two sheet passes, and the sheets' own (both sheet passes
  agree, the frames differ). **Never run in this form**; only parse-checked
  under 4.5.2. UNVERIFIED under 4.6.
- One run of its earlier form (2026-10-11, 4.5.2, clocks not held between
  passes, 0.69 screen pixels a texel): halo, glow band, core and shadows
  show in both; 2,732 of 1,024,000 pixels differ by day (31,490 by night),
  while two sheet passes differ by 2,155 (37,129); the sheets' own 360 to
  1,202 pixels, 20 to 40 of them above a step of 40, single pixels and rows
  at texel boundaries. VERIFIED as numbers; as evidence it proves nothing.
  LIKELY cause of the strong ones: a screen pixel centre exactly on a texel
  boundary resolves to the other texel with the smaller quad.
- `game/tests/measure_creature_draws.gd`: the player stands; per frame the
  frame time, render phase, draw calls and texture memory, and what a
  creature shows for the first time. Flags `--no-sheets`, `--predraw`,
  `--no-lights`, `--no-halo`, `--seconds=N`. Smoke-run headless once in its
  scratch form; never run in a window. It was written for package 5b's draw
  spike; the performance session reports that the walk no longer compiles a
  shader after the reveal, so check with it whether this tool is still
  needed before running it.
- `measure_streaming.gd -- --no-sheets` turns the sheets off; without the
  flag it turns them **on** (it sets `enabled` explicitly). It prints the
  texture memory at the reveal and at the end and each library's load time.
- The performance session's `measure_play.gd` and
  `tools/perf/play/run_play.sh` are the current reading tools. UNVERIFIED:
  how they set `CreatureSheets.enabled`; they need a switch for the A/B.

## 7. Open, in the order this session would take it

1. Ask the user for a window (display awake, nobody at the Mac, AC power, no
   other Godot). Take both sides of every comparison with the same engine.
2. `capture_sheet_compare.gd`. Expected with the clocks held: the two sheet
   passes identical, then judge what the frames differ by. If texel-boundary
   pixels remain in the "texel" layout, look at them before switching on.
3. With a clean picture: `CreatureSheets.enabled = true` in a commit of its
   own, with the evidence named in the message.
4. One walk with the sheets on against off: texture and video memory at the
   reveal and at the end, the Slime libraries' load times. Report both
   numbers to the user with what the sheets change in the picture.
5. Only then, on the user's word, the other kinds (section 8).

## 8. What another kind needs

- (2026-10-16) Every shader that shows its frame must read it through
  `dr_frame_texel.gdshaderinc` (`dr_frame_read`), and its display code must
  hand the frames through a `FrameReader` (`attach(sprite)`, `add(material)`
  for body and every pass) and `sun_shadow.read_frames()`, instead of
  setting `frame_texture` itself. Places that set it today:
  `FragmentMob._process` (crack glow and halo), `WorldSpriteLight.sync`
  (Fadenfuchs, Moosling), `GelLump._show_frame`, `ElementalPiece`, the cave
  creatures. UNVERIFIED which further shaders read texels; read each before
  packing. Then add the kind to `CreatureSheets.READERS` and the packer's
  `SHEET_READERS` (the test holds them equal).
- **Trap:** `Moosling.build_library` and `Fadenfuchs.build_sprite_set` build
  their frames themselves and ignore `CreatureSheets`, while the loader's
  `frame_paths` follows the sheets. A `sheets.json` in their folders would
  make the loader load pages the builder never uses. (Named by the
  performance session; the builders were not sheet-aware when this session
  read them on 2026-10-11.)
- A new file that builds sprite frames belongs in the list `BUILDERS` of
  `test_creature_frame_loader.gd` (the performance session's guard).
- Add the kind to `SHEET_READERS`, pack, import, `--pin-import`, `--check`,
  extend `test_creature_sheets.gd` to its folders, A/B capture, then the
  user's word. A dated backup outside `game/` before the pack.
- The packer refuses a figure that touches its frame's edge and an alpha
  other than 0 or 255. UNVERIFIED for the other kinds' frames beyond the
  offline run of 2026-10-11, which packed all of them without a refusal.
- Frame sizes above 96 px need several pages a folder (the offline run gave
  up to 9 for the Hohlspinne).

## 9. Traps

- `creature_export.py` deletes every PNG under an export that it did not
  write: a re-export removes the pages and now the table. Pack again.
- The isolation guard of a worktree session refuses `VAR=path; cmd "$VAR"`,
  chained compound commands, `git -C` and long heredocs with commands. One
  plain command a call; edit scripts written with the Write tool.
- The scratch scripts of this session (`run_window.sh`, `godot_test.sh`, the
  A/B analysis in Pillow) are gone with its scratchpad. A test runs as
  `env "<repo>/.tools/Godot.app/Contents/MacOS/Godot" --path game --headless
  --script res://tests/<test>.gd` from the worktree.
- Window readings only while the display is awake (the engine session's
  finding: asleep, macOS runs the main thread on efficiency cores).
- Two sessions share this worktree: commit by named paths only, and look at
  the processes before an import.
- When the user sets an order ("after X"), a peer session's "go" is not the
  user's; ask the user.
- Since `ec1fb4a44` (performance plan section 8, rule 10, relayed by the
  performance session on 2026-10-14) every creature spawn goes through
  `ActorContact.enter(parent, body, at)`: placed first, then added.
  `capture_sheet_compare.gd` adds its slimes with `stage.add_child` and
  places them afterwards. UNVERIFIED whether the rule covers stage tools;
  read section 8 before running it.
- `fragment_mob.gd` is over 600 lines; its library functions are the part to
  move out when other kinds join. UNVERIFIED how long it is today.

## 10. Backup and Codex

- Backup before the pack: `~/Desktop/Duskroot_Archive/2026-10-11_slime_v4_runtime_before_sheets.zip`,
  sha256 `8bc1dd6806bcea8b5af7534e791a22ffe5703067e93e113df38892e107178f17`,
  23,305 files. VERIFIED 2026-10-11 (`unzip -t`, `shasum`).
- Codex, design read (2026-10-11): came to the same design on its own. It
  asked for a gap between cells; the margin of both neighbours is that gap
  and the packer checks it.
- Codex, diff review (2026-10-11), two findings, both fixed: a table valid
  in form but of another export was taken (now refused by identity; that the
  pixels are the frames' stays the packer's and the test's proof, not a
  run-time check); the sheets were active before any window evidence (now
  off).
