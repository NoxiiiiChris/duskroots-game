# Duskroot reference assets

## Generated-asset boundary — 2026-09-08

References remain non-runtime inputs. The binding
`duskroots_rifthollow_v1` profile currently selects
`game/assets/references/style/rifthollow_south_v1.png` as the curated PixelLab
character reference. That file is a byte-identical controlled copy of
`character/Idle/rotations/south.png`; its hash and source path are recorded in
`game/assets/references/provenance/rifthollow_south_v1.json`. The local
generator records the controlled path in `request.json` and writes output only
to `game/assets/staging/`.

No other legacy farming sheet is an automatic style reference. Changing the
curated file or reference hierarchy requires a new style-profile version and a
new candidate version. See `Documentation/asset-pipeline/style-system.md`.

These files are the source and provenance records for the Duskroot presentation.
The runtime never loads them directly; the active player stores runtime-owned
copies/extractions under `game/art/2d/`.

| File | Status | Use |
|---|---|---|
| `game_style/main_logo.png` | Implemented | Provisional title-screen logo used by the runtime menu. PNG: 1448×1086 RGBA. |
| `character/character_base.png` | Reference | Binding character direction. PNG: 1536×1024 RGB; not loaded as a runtime sprite. |
| `character/Idle/rotations/*.png` | Implemented source | Eight directional idle readings. PNG: 256×256 RGBA; copied byte-for-byte to the active player variant. |
| `character/Idle/animations/The_character_performs_a_rhythmic_walking_cycle_sh/south/` | Declared immutable source — missing in this checkout | Earlier provenance names this nine-frame external South source, but the directory is not present locally. The relationship cannot be re-verified or regenerated from the current checkout; do not treat `Walk/south/` as proof of the missing source. |
| `character/Idle/animations/Walk/` | Implemented source | Eight-direction walk reference, nine frames each. The active North walk is copied byte-for-byte from `Walk/north/`. |
| `character/Idle/animations/new generated/*.gif` | Implemented source | Supplied walk GIFs for east, north-east, north-west, south, south-east, south-west and west; extracted losslessly to runtime PNG frames. |

## Character reference contract

The character reference establishes a compact, near-black body silhouette with
bright crack/highlight structures, a pixel-art treatment and eight directional
readings. The runtime turns it into a `duskroot_default` image-sequence entry
under `game/art/2d/characters/player/duskroot/variants/default/`, with stable
feet/pivot data and manifest-owned locomotion playback. `player.gd` now selects
that entry instead of `farmer_male`; no save or future network ID changes are
required. Tool and gather actions use the matching idle pose only until supplied
directional action frames exist.

## Walk reference provenance

`Idle/animations/Walk/` holds all eight walk directions at nine frames each.
The eight `Walk/<direction>/` folders remain the complete nine-frame
in-repository walk reference and the current runtime contract. Earlier
provenance declared `south` as a byte-identical copy of the external clip in
`Idle/animations/The_character_performs_a_rhythmic_walking_cycle_sh/south/`,
but that immutable source directory is missing in this checkout. The claimed
byte relationship therefore remains an unresolved provenance gap; neither the
runtime copy nor the reference folder was edited in this pass.

The other seven directions were derived in this repository by
`artifacts/duskroot-character-walk/build_walk.py`, not by the external
character generator that produced `metadata.json`'s `export_version 3.1`
bundle. No image generation was involved. The script cuts each idle rotation
into head, torso/arms and two legs and applies integer-pixel translations only,
so every output pixel is copied verbatim from that direction's own idle
rotation: identical palette, identical hard pixel edges, strictly binary alpha
and direction-correct crack structures. The motion — vertical bob, foot-lift
phases and stride — is measured from the authored south clip and recorded in
`artifacts/duskroot-character-walk/motion_spec.json`.

Two properties are deliberately cleaner than the authored south clip: the foot
baseline is held exactly constant per direction instead of drifting by two
pixels, and the stride is symmetrised. Two limitations are equally deliberate:
the derived frames do not redraw the crack structures per frame the way the
authored clip does, so they read calmer; and in `east`, `west` and
`north-west` the source legs are a single fused silhouette, so the leg seam and
the edges a swinging leg exposes are invented rather than taken from a source
that separates them. `artifacts/duskroot-character-walk/verify_walk.py` checks
the contract, and `contact_sheet.png` beside it is the visual record.

The current runtime intentionally uses `Walk/north/` only for North. The seven
other active walk directions are pixel-preserving PNG extractions from the
matching supplied GIF in `Idle/animations/new generated/`, so the earlier
derived `Walk/` frames remain provenance/reference material for those directions.
The production loader now supports validated image sequences inside
`game/art/2d/`; packing the frames into an atlas is optional rather than a
runtime prerequisite.

## Character-animation reference boundary — 2026-09-07

The purchased pack is permitted only as a character-only motion, timing and
composition reference. The allowed scope is:

- `generative ai/**/Character/Character/PNG/1. Idle/`
- `generative ai/**/Character/Character/PNG/2. Walk/`
- `generative ai/**/Character/Character/PNG/3. Run/`
- `generative ai/**/Character/Character/PNG/18. Setting/`
- `generative ai/**/Character/Character/PNG/19. Sleep/`
- `generative ai/**/Character/Character/Pre-made/Alex/Idle.png`
- `generative ai/**/Character/Character/Pre-made/Alex/Walk.png`
- `generative ai/**/Character/Character/Pre-made/Alex/Run.png`
- `generative ai/**/Character/Character/Pre-made/Alex/Sitting .png`
- `generative ai/**/Character/Character/Pre-made/Alex/Sleep.png`

These references are not Duskroot runtime sources. No purchased-pack pixels
were copied into the current runtime. The requested idle/run/jump/sit/sleep
asset pass is blocked: the diagnostic output did not preserve Duskroot identity,
and the deterministic rig cannot author credible sit/sleep anatomy from the
upright source without a new approved pose set. No new runtime PNGs and no
manifest entries were created. The rejected South pilots remain only under
`artifacts/duskroot-character-animations/pilot/` and are not implementation.

## Logo contract

`main_logo.png` is the active Duskroot title treatment. The title screen keeps
an accessible text fallback in the scene logic, but the supplied image is the
visible primary mark. Do not alter the source PNG pixel-by-pixel; create a new
versioned reference if the mark is revised.

Deferred character production and further atmosphere systems are tracked in
[`Project_Knowledge/ideas/duskroot-light-isolation/README.md`](../../../Project_Knowledge/ideas/duskroot-light-isolation/README.md).
