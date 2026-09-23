# Duskroot character reference layout

`character_base.png` and `metadata.json` identify the external character
export. `Idle/rotations/` contains the eight directional idle readings.
`Idle/animations/Walk/` is the complete in-repository eight-direction walk
reference; each direction has nine numbered frames. The active player copies
`Walk/north/` byte-for-byte into `2d/characters/player/duskroot/`.

`Idle/animations/The_character_performs_a_rhythmic_walking_cycle_sh/south/`
is the immutable external South source. Keep it byte-identical and in place;
`Walk/south/` is its byte-identical canonical companion within the complete
walk clip. These remain source files; the runtime never loads them directly.

`Idle/animations/new generated/` contains the seven supplied directional walk
GIF sources used by the active runtime variant: east, north-east, north-west,
south, south-east, south-west and west. Their PNG frame extractions belong under
`2d/characters/player/duskroot/`; `north` deliberately remains the `Walk/north/`
PNG sequence.

For the production sprite sheet and manifest boundary, see
[`../../2d/README.md`](../../2d/README.md) and the parent
[`README.md`](../README.md).

## Deferred Breathe and Punch sources

No Breathe or Punch source is active in this reference tree. Samples inspected
during the 2026-09-08 follow-up were not retained or promoted: Breathe lacked a
complete eight-direction set, while the files labelled Punching showed combat
idle poses and no actual punch. Generated studies also failed the locked
stature, limb-proportion, rear-arm and consistent-small-ear requirements.

An external sprite authoring/generation workflow may be used in a later pass.
It must land first as immutable candidates with provenance and contact-sheet
review; it must not write directly into the active default variant.
