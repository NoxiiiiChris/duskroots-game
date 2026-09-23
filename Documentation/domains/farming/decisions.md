# Decisions

- R2 removes the coupled farming implementation/data outright; clock/weather
  survive independently. M3 must define new resource ownership before farming
  returns; do not resurrect old aliases, capacities or transfer semantics.

- Farming remains an equal core pillar, not a decorative side activity.
- Farming mutations target stable grid cells.
- Shared farm state is authoritative. A new personal/shared resource model
  requires an explicit decision and must not reuse the deprecated inventory.
- Designated strenuous farming actions may consume stamina, but farming cannot
  mutate `PlayerVitalsState` outside its validated authority boundary.
- Plants, harvestable resources and destructible farming objects participate in
  the common Entity identity/element/level contract through minimal archetypes;
  ordinary static pickups need not enable XP progression.
