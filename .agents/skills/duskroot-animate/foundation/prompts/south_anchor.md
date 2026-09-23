# SOUTH Anchor Prompt Template

Pixel-art only: create native logical pixels with binary alpha and integer
placement. Do not output a normal image, soft illustration, or anti-aliased
render.

Intended use: create the canonical SOUTH-facing neutral idle anchor for a Duskroot character.

The image is not merely a visual concept; it is a measurable production sprite source.

## Inputs

- character reference image(s)
- canonical project pixel profile
- feature inventory draft
- logical frame size
- output frame size / exact integer scale

## Subject

`{CHARACTER_NAME}`, `{ARCHETYPE}`, facing SOUTH/front directly toward the camera in Duskroot’s 3/4 top-down game perspective.

This is the canonical neutral idle measurement frame.

Preserve exactly:

- `{SILHOUETTE_NOTES}`
- `{ANATOMY_NOTES}`
- `{FACE_DETAILS}`
- `{COSTUME_DETAILS}`
- `{MARKINGS}`
- `{APPENDAGES}`
- `{ASYMMETRY}`

## Pose

- one character only
- full body visible
- centered
- project-standard foot/root anchor at bottom-center
- calm neutral idle expression
- arms slightly separated from torso
- hands readable where applicable
- legs and feet separated enough to read independently
- no crossed limbs
- no attack/action pose
- no exaggerated gesture
- do not intentionally hide identity features

## Pixel construction

- obey the measured logical pixel grid
- exact integer nearest-neighbor delivery scale only
- crisp hard pixel edges
- no anti-aliasing
- no semi-transparent edge halos
- no painterly blending
- no subpixel placement
- canonical project palette behavior
- limited deliberate pixel shading
- consistent project top-left light source unless the active profile states otherwise

## Background

Transparent outside the sprite silhouette, or the configured removable chroma background only during an intermediate generation step. Production result must follow the project alpha profile.

No scenery, UI, borders, text, logo, watermark, or extra characters.

## Acceptance intent

Every identity-relevant body feature should be visually readable whenever the SOUTH viewpoint physically permits it. This frame will be measured and locked before any alternate direction is built.
