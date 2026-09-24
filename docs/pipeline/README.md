# Duskroot Blender pixel-sprite pipeline

Canonical specification (unchanged, source of truth):
[DUSKROOT_BLENDER_PIXEL_PIPELINE.md](DUSKROOT_BLENDER_PIXEL_PIPELINE.md).
This file holds the implementation state, the decisions taken and deviations
from the brief. It does not replace the brief.

## State (session recovery)

| Item | Value |
|---|---|
| Phase | 1: Rifthollow vertical slice. Phase 2 (other mobs, props) not started |
| Branch / worktree | `feature/blender-pixel-pipeline` in `../Farming-BlenderPipeline` (isolated from `main`) |
| Last milestone | Idle and Walk 8-direction sheets built headless; automated QA passes |
| Master file | `art/blender/characters/rifthollow/rifthollow_master.blend` (rebuilt by `tools/blender_pixel/characters/rifthollow/build_master.py`) |
| Render profile | `tools/blender_pixel/profiles/duskroot_pixel.json` |
| Build command | `python3 tools/blender_pixel/build.py rifthollow static idle walk` → `build/sprites/rifthollow/` (git-ignored), including `preview.html` |
| User gates passed (2026-09-24) | 8 directions (overrides the 4-direction project rule for this pipeline); 128×128 logical ×2; camera elevation 25°; model shape approved after iterative corrections |
| Next step | User visual review of idle/walk (`build/sprites/rifthollow/preview.html`, `docs/pipeline/qa/`). Then a fixed character palette in `character.json`, Godot import notes and an isolated preview scene, and brief section 80 doc cleanup (coordinated with the main session) |

### Known visual issues
- Gloss: the camera-space contour lines are subtler than the reference's vinyl highlights (few `gloss` pixels). Tune `GLOSS_CONTOUR` / `HIGHLIGHT_DIR` in `build_master.py` if more shine is wanted.
- E/W: the torso is intentionally shallow (user choice: first-attempt body, depth ×1.2 only), so side views read slim.
- Eyes are drawn as planar-projected texels. On diagonals the far eye shrinks to about 1 px, and E/W show no eye (the reference cheats a profile eye).
- Chest/shoulder junction has a slight shelf from the skin-modifier branch (accepted at the model gate).

### Known technical issues
- `palette`: no fixed character palette yet. Each animation derives median-cut colours from its own frames (currently the same 7 band colours, because the material emits exact band colours).
- The Blender MCP sandbox forbids `read_factory_settings`; `build_master.reset_scene()` clears datablocks instead.
- A save fails with "Unable to change object mode while transforming" if a transform is active in the Blender UI. Retry after the UI is idle.

### Parallel-integration concerns
- Nothing under `game/`, the shared `Documentation/` or `Project_Knowledge/` has been modified. `AGENTS.md` and `docs/animation-pipeline/standard.md` still state the 4-direction rule; they must be amended with the user's 8-direction decision in coordination with the main session.
- Godot integration (import presets, SpriteFrames, live player) is not done. Frames follow the existing standard (256×256 RGBA, alpha 0/255, anchor 128,192, nearest, no mipmaps).

## Architecture

```text
build_master.py (bpy)  geometry → UV atlas → markings → toon material → rig → render rig → actions → .blend
blender_entry.py        headless: character.json + profile → render_character() → raw logical PNGs + manifest
build.py (Pillow)       raw → alpha {0,255} → palette → NN ×2 → frames → strips → sheet → metadata → contact → QA → preview.html
```

| Module | Purpose |
|---|---|
| `profiles/duskroot_pixel.json` | DUSKROOT_PIXEL_PROFILE: the only home of render and export constants |
| `blender_render_rig.py` | Fixed ortho camera, fixed light rig, direction root rotation, `render_character()`, clay review |
| `characters/rifthollow/character.json` | Blend path, object names, reference hash, per-animation sampling (`sample_frames`, `fps`, `loop`, rationale) |
| `characters/rifthollow/build_master.py` | Reproducible master construction |
| `characters/rifthollow/markings.py` | Deterministic white cracks, eyes and mouth texture (single source of `CHAR_SCALE`) |
| `characters/rifthollow/actions.py` | Key poses for `RIFTHOLLOW_IDLE` and `RIFTHOLLOW_WALK` |
| `characters/rifthollow/poses.py` | Rig stress poses (arms raised, crouch, leg lift, twist, jump/attack anticipation) |
| `pixelpost.py`, `sheets.py`, `qa.py`, `contact.py`, `preview.py` | Post-processing, sheet builder, validation, QA images, HTML preview |
| `dev_iterate.py`, `preview_static.py` | MCP authoring loop (rebuild, then static turnaround and clay) |

Phase 2 reuse: add `characters/<name>/{character.json, build_master.py, actions.py}`. The profile, render rig, post-processing, sheets and QA stay unchanged.

## RIFTHOLLOW_MASTER

- Collections: `RIFTHOLLOW` (`RIFTHOLLOW_GEO`: `RIFTHOLLOW_GEO_body`, `RIFTHOLLOW_GEO_head`; `RIFTHOLLOW_RIG`: `RIFTHOLLOW_ROOT` direction root, `RIFTHOLLOW_RIG` armature) and `DUSKROOT_RENDER` (`DUSKROOT_SPRITE_CAMERA`, `DUSKROOT_KEY`, `DUSKROOT_RIM`).
- Body: one skin-modifier quad mesh covering torso, arms and legs, subdivided. Head: separate ellipsoid, egg-tapered, rigid on `HEAD`, underside buried in the neck. No ears (South wins).
- Markings: `textures/rifthollow_marks.png` (256×128, Closest). It is a "paper doll" planar UV atlas: the left half is the front, the right half is the back painted as seen from behind. UVs stick to the rest mesh, so cracks deform with the rig and stay identical in every direction.
- Material `RH_MAT_skin`: Diffuse → Shader to RGB → constant ramp (deep, shadow, base, light), plus camera-space gloss contour and lit-edge sheen, plus marks, all through flat Emission. The Standard view transform keeps the band colours exact.
- Rig: `ROOT`, `COG`, `SPINE`, `CHEST`, `NECK`, `HEAD`, and `UPPERARM`/`FOREARM`/`HAND` and `THIGH`/`SHIN`/`FOOT` for `.L`/`.R` (deform). Controls: `IK_FOOT.L/R` (they own the feet, which keeps them planted) and `POLE_KNEE.L/R`; the pole angle is auto-calibrated. Rolls are aligned: local Z points forward on every spine and limb bone. Bone collections are `DEFORM` and `CONTROLS`. `COG` scale gives body squash. Stress poses were verified with clay renders.
- Actions are single and direction-independent: `RIFTHOLLOW_IDLE` (frames 1–36, loop) and `RIFTHOLLOW_WALK` (frames 1–16, in place, loop; linear planted-foot slide).

## PIXEL_RENDER_PROFILE

| Key | Value | Why |
|---|---|---|
| logical / output | 128² → 256² (NN ×2) | User choice. 64 lost the face and cracks. 80 and 96 do not scale to 256 by an integer, so the brief's candidates were not possible |
| camera | ortho, fixed, elevation 25°, `ortho_scale` 2.56 (0.01 m per output px) | User choice. 35.264° (the game camera) flattened the head |
| anchor | (128,192): the world origin maps to it through camera shift | Existing Duskroot standard |
| directions | N NE E SE S SW W NW; the character rotates about Z (S 0°, SE 45°, E 90°, … SW 315°) | Brief: 8 real renders, no mirroring |
| EEVEE | 1 sample, film filter 0, Standard view, transparent film, no motion blur | Native low-res composition, no AA |
| post | alpha ≥128 → 255 else 0; palette limit 24, no dither; outline none | Clean clusters; the band shading already gives a dark rim |

Community techniques adopted: native low-res render with AA off (KitagawaGameDev); Shader-to-RGB and constant ramp NPR (Blender Studio); rotating direction root with a fixed camera (DirectionalSpriteBatchRender, blender_renderActions); packing with rows as directions and columns as frames (blender_directional_spritesheets). Only the concepts were adopted; no third-party code or add-ons are used.

## SPRITESHEET_EXPORT

`build/sprites/<character>/`:

| Path | Contents |
|---|---|
| `renders/raw/<anim>/<dir>/` | Raw Blender output plus `manifest.json` |
| `renders/logical/` | 128² cleaned and paletted frames |
| `exports/frames/<anim>/<dir>/<char>_<anim>_<dir>_NNN.png` | 256² final frames |
| `exports/strips/<char>_<anim>_<dir>_strip.png` | Per-direction strips |
| `exports/sheets/<char>_<anim>_sheet.png` | Rows in canonical direction order; columns are the sampled frames |
| `exports/metadata/<char>_<anim>.json` | Sheet metadata, all generated from the profile and `character.json` |
| `exports/metadata/<char>_<anim>_qa.json` | QA report: sizes, counts, binary alpha, crop, NN blocks, naming, sheet size, palette, foot drift |
| `exports/contact_sheets/` | Visual QA images |
| `preview.html` | Player: animation and direction selection, play/pause, 1×/2×/4×, cycle directions |

Frame counts: Idle has 6 frames at 4 fps (1.5 s breathing loop). Walk has 8 frames at 12 fps (contact, down, passing and up for each leg). The rationale is recorded in `character.json`.
