# Farming

## Purpose

Own soil, planting, watering, growth, harvesting, crop quality, resource
production and the farming side of the daily loop.

## Boundaries

Farming requests grid and future resource mutations through domain contracts.
It does not own UI, transport, rift progression or stamina. A farming action may
declare a stamina cost, but `player-state` validates and commits that cost.

## Current code paths

`farming_system.gd`, `farming_presenter.gd` and `farming.json` were removed in
R1/R2. `duskroot_world.gd` is now a minimal clock/authority record, not farming.
The new grid/resource design remains `Planned` until M3.
