# Duskroot animate foundation

This directory is the cultivated, staged foundation for the existing
`.agents/skills/duskroot-animate` skill. It contains the measurement and
validation utilities selected from the user-supplied foundation pack, the
machine-readable schemas, and the four direction-stage prompts.

Migration item 7 preserves this hash-bound eight-direction foundation as a
local legacy workflow and historical evidence. Its active pointer, schemas,
configuration, scripts and approval records are not a four-cardinal
Sprite-Fusion foundation and do not authorize new provider outputs. The
future workflow is routed by the parent skill and shared standard; it needs
its own reviewed and human-approved four-cardinal inputs before animation.

The active project profile is measured in `config/defaults.yaml`: native
256x256 frames, integer scale 1, binary alpha, and the existing `[128, 192]`
ground anchor. The pack's generic 64x64/8x fallback is intentionally not used.

The milestone is foundation-only. A candidate must complete the SOUTH hard
gate, N/E/W/S, the four adjacent-parent diagonals, feature continuity, and
retained-component regressions before the skill can be promoted. Animation
generation and Godot integration remain separate later milestones.

All generated or edited art is pixel art: native logical pixels, integer
placement, nearest-neighbor only, binary alpha unless an explicit project
exception is recorded. Normal images, soft illustrations, blur, smoothing,
fractional transforms, and blind mirroring are outside this skill.

The promoted foundation is under
`artifacts/duskroot-skill-foundation/foundation/20260913/`. Its locked
semantic authority is in `semantic/`, its measured authority is in
`measurements/`, and its explicit promotion records are
`foundation_version.json`, `human_approval.json`, and
`animation_foundation_manifest.json`. Legacy staged inputs remain preserved;
they are not silently treated as the promoted semantic model.

The active animation gate is
`foundation/active_foundation.json`. Animation generation is rejected unless
that pointer resolves to `FOUNDATION_PROMOTED` with matching approval and
handoff hashes.

`scripts/measure_sprite.py` and `tests/smoke_test.py` are copied from the
verified user pack. Original pack hashes are preserved in
`pack-source-sha256.txt`; `pack-component-sha256.txt` records the cultivated
files after the explicit pixel-art-only prompt additions.
