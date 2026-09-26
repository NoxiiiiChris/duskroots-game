# Decisions

- Rifts are natural life channels, not inherently a curse.
- Sun, Moon and Star energy are all extremely rare and bound to lore
  (user decision 2026-09-26; supersedes "moon energy is common"). Everyday
  rift energy is the teal base energy.
- Rifts are natural life channels. Per force they may show that force's
  Ancient (e.g. green Sylvaroth rifts, moon-energy rifts where Selunara's
  boundary is unstable); see [ancients.md](../narrative-and-cultures/ancients.md).
- Progression is personal in co-op.
- Rift energy and stamina are separate player resources. Dual-cost actions must
  declare and validate both costs atomically.
- The authority validates unlock, cost, cooldown, target and revision.
- Energy tools are procedural 3D runtime visuals rendered with shader-driven
  flat/graphic treatment; they are not 2D sprites.
- Tool designs are generated and documented during implementation by the AI
  agent, using Godot-compatible mesh and shader techniques.
- The 500-object 2D catalogue may contain tool/weapon icons and ground forms;
  active energy manifestations remain procedural 3D shader output and do not
  count as 2D replacements for this acceptance contract.
