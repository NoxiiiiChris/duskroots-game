# Cardinal Direction Prompt Template

Pixel-art only: work on the measured logical grid with integer placement,
binary alpha, and nearest-neighbor operations only. Never return a normal,
soft, photographic, or anti-aliased image.

Create `{TARGET_DIRECTION}` for the exact same canonical Duskroot character.

Sources of truth:

1. locked SOUTH anchor,
2. canonical character manifest,
3. feature inventory,
4. accepted adjacent views when available.

Do not redesign the character.

Preserve:

- logical pixel architecture,
- frame anchor,
- body proportions,
- head/torso scale,
- limb anatomical thickness/length,
- appendage dimensions,
- palette,
- outline behavior,
- light convention,
- character-local left/right identity,
- stable markings and asymmetry.

Perspective may occlude geometry. It may not make a limb malformed, thinner, shorter, or incomplete.

For NORTH: show a true rear view. Do not leak front-only face/chest features through the body.

For EAST/WEST: do not use blind mirroring when the character is asymmetric.

Pose remains the same neutral idle anchor pose expressed from the requested angle.

Return a frame suitable for logical-grid measurement and hard QA, not a stylized approximation.
