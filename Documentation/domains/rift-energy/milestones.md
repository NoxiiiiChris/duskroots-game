# Milestones

- M0: define moon energy, stellar energy, costs and progression vocabulary.
- M1: implement energy state, regeneration, one sprite-/sheet-/decal-/mask-
  based visible tool action and personal data; integrate with
  `PlayerVitalsState` without consuming the separate stamina resource unless
  an action explicitly has both costs.
- M6: expand the sprite-based tool/magic/effect library, protection and
  real-time combat branches while retaining independent spatial interaction,
  logical depth, collision and authority.

Acceptance requires invalid actions to fail without spending energy or mutating
world state. It also requires visible tools and magic to pass their sprite,
anchor, depth/occlusion and effect contracts in the real Godot presentation;
Node3D/world coordinates and invisible collision proxies remain technical
infrastructure, not visible 3D production authority.
