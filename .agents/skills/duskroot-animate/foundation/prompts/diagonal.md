# Diagonal Direction Prompt Template

Pixel-art only: work on the measured logical grid with integer placement,
binary alpha, and nearest-neighbor operations only. Never return a normal,
soft, photographic, or anti-aliased image.

Create `{TARGET_DIRECTION}` as a true intermediate 45° facing of the same locked Duskroot character.

Use both accepted parent views:

- parent A: `{PARENT_A}`
- parent B: `{PARENT_B}`

plus the canonical SOUTH anchor, character manifest, feature inventory, palette, and landmark data.

Do not bitmap-rotate an existing sprite.
Do not redesign the character.
Do not average away asymmetric features.

The result must interpolate the viewpoint while preserving anatomy and character-local feature identity.

Validate the result against BOTH parents for:

- silhouette logic,
- head/torso scale,
- limb dimensions,
- appendage topology,
- expected occlusions,
- feature continuity,
- palette,
- frame anchor,
- pixel grid.
