# Decisions

- Use real-time action, not a separate turn-based battle scene.
- Riss tools can affect farming, combat, protection and the environment.
- Do not let combat replace the farming and exploration loop.
- Slime is the first hostile M6 reference Entity. Perception, AI, damage and
  hit-window authority remain outside the `SlimeMotion` presentation adapter.
- Its nine elements and three authored sizes are deterministic gameplay
  variants; it initially drops no loot and cannot revive legacy inventory.
- Moosling has no offensive attack; its future support contribution is healing.
