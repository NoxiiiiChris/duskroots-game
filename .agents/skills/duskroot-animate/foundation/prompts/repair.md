# Local Repixel Repair Prompt Template

Pixel-art only: repixel the failed logical region directly. Do not use a
normal image, blur, smoothing, interpolation, or fractional transform.

Repair only the failed logical-pixel region of `{DIRECTION}`.

Failure:
- class: `{FAILURE_CLASS}`
- metric: `{METRIC}`
- measured: `{MEASURED}`
- expected/tolerance: `{EXPECTED}`
- region: `{REGION}`

Locked evidence:
- canonical SOUTH anchor
- accepted regions of current view
- canonical character manifest
- feature inventory
- relevant accepted parent/adjacent views

Rules:

- preserve all already-valid regions pixel-for-pixel when possible
- repixel on the logical grid
- do not globally resize or warp
- do not blur/smooth
- do not introduce new colors without an approved palette update
- do not change unrelated anatomy
- do not mirror asymmetric identity details to the wrong side

After repair, rerun the failed measurement and all dependent regression checks.
