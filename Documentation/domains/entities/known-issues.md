# Known issues

- `ENTITY-001` — `Planned`, P1: shared Entity base, components, archetypes,
  registry, progression, elements, factions and lifecycle are absent.
- `ENTITY-002` — `Planned`, P1: the active player has no Entity, level, XP or
  persistent element state.
- `MOB-001` — `Planned`, P1: accepted Moosling-v3 presentation is not imported
  or integrated as the M4 friendly Entity.
- `MOB-002` — `Planned`, P1: accepted Slime-v2 presentation and `SlimeMotion`
  are not integrated as the M6 hostile Entity.
- `ANIM-MOOS-001` — `Blocked`, P2: no dedicated reviewed K.O. clip exists; this
  blocks only visible K.O. presentation, not Idle/Walk integration or taming.

The generated-world-asset count of 0/500 does not block the two explicitly
accepted creature packages. Both still require candidate-specific hashes,
Godot import, external backup and runtime playback evidence before activation.
