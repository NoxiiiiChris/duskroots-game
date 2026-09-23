# Future action clips

Punch and authored breathing frames are intentionally **not generated or
registered** in the current pass. The inspected Punching samples were combat
idle poses, not a real strike sequence, and cannot truthfully satisfy a Punch
one-shot. Experimental generated candidates were rejected before integration
because body width, limb proportions, twisted rear arms and the small ear
silhouette were not consistent across directions.

The next art pass may use a different external sprite workflow. Its acceptance
contract is eight directions from one locked body/proportion sheet, consistent
small ears in every visible angle, anatomically consistent limbs, no rear-arm
twist, and a readable wind-up/contact/recovery Punch. Authored, generated and
2D-derived frames must remain separately identified. Only validated candidate
sequences may be promoted through the asset pipeline.

Until then, tool/gather actions continue to use their current directional
fallback. Runtime Punch is fail-closed and the F6 Clips tab reports both
`breathe` and `punch` as unavailable rather than inventing frames.
