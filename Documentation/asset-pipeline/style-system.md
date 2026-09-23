# Staging generation style system

Status: retained PixelLab style/validator contract. It records the existing
eight-view implementation and its evidence. The binding future target is four
cardinal outputs (North, South, East, West) with normalized diagonal movement
resolved by the global dominant-axis/last-facing rule. Item 7/8 owns migration
of skills and adapter/schema internals; this document authorizes no generation.

The machine-readable source of truth is
`game/assets/registry/styles/duskroots_rifthollow_v2.json`. Every generated
Rifthollow staging candidate stores that exact profile ID. Runtime continues to
activate `duskroots_rifthollow_v1` until v2 candidates are approved. A style
change creates a new profile/version and a new asset version; approved assets are not silently
reinterpreted under changed rules.

## Visual language

- compact black silhouette with readable limbs;
- crisp luminous body rifts, used as restrained focal accents;
- deep indigo/violet values with moon-white, pale cyan or warm stellar energy;
- hard RGBA pixel edges and transparent background;
- low visual overload and stable full-body scale;
- low top-down/isometric readability in all eight directions;
- stable feet line and pivot across every animation frame;
- one continuous rounded cranium and a smooth rear dome without a center seam,
  cleft, paired lobes, heart shape or buttock-like split;
- a selected body preset that changes the silhouette in every direction, not
  merely color or highlights.

Text, logos, watermarks, photorealism, generic medieval-human rendering, busy
backgrounds, blur, painterly edges and soft alpha are forbidden.

## Retained pre-migration first-slice character contract

Canonical order:

```text
north, north-east, east, south-east,
south, south-west, west, north-west
```

Required clips per direction:

| Clip | Frames | FPS | Loop |
|---|---:|---:|---|
| `idle` | 1 | 1 | yes |
| `walk` | 8 | 8 | yes |
| `run` | 8 | 10 | yes |
| `action` | 8 | 8 | no |

The default target frame is 256×256 with anchor `[128, 192]`. PixelLab Pro is
limited by its API contract to at most 168×168; approved Pro output therefore
keeps its real dimensions and anchor in the registry and is scaled by the
runtime loader. Frames are never resampled merely to imitate the default size.

## Reference hierarchy

1. Binding style profile.
2. `game/assets/references/style/rifthollow_default_8view_v1/` with all eight
   default Rifthollow rotations, byte hashes and source provenance recorded in
   `game/assets/references/provenance/rifthollow_default_8view_v1.json`.
3. The matching PixelLab source character ID. Standard state edits and Pro
   style generation use this server-side character so every existing rotation
   guides the result; a single south-facing image is not treated as a body edit.
4. The binding body preset (`feminine-slender`, `neutral` or
   `masculine-broad`) and asset-specific subject description.
5. Accepted assets of the same style version for human comparison.

Old farming sheets are legacy runtime inputs, not automatic generation style
references. References are never loaded as gameplay assets.

## Review gates

Technical validation checks schema, safe IDs and paths, RGBA8 PNG structure,
hard alpha, transparent/opaque pixels, dimensions, exact direction/clip/frame
metadata, FPS, loop behavior and a four-pixel baseline tolerance. Human review
still decides silhouette, rift language, motion clarity, occlusion, day/night
readability and fit with accepted Duskroots assets. For every new character,
review the rear head for a single smooth dome and verify the requested body
preset from front, side, three-quarter and rear. The Asset Lab records these as
two separate reviewer acknowledgements and keeps Promote disabled until both
are checked. These semantic checks are not claimed by the pixel validator.
