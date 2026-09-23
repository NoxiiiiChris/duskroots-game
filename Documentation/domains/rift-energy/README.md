# Rift energy

## Purpose

Own energy state, body-rift identity, shader-generated 3D tool manifestation,
costs, cooldowns and the personal rift-energy progression tree.

## Boundaries

This domain requests world mutations and combat effects through validated
interfaces. It does not own grid storage, networking transport or UI layout.
Stamina and general health belong to `player-state`; rift energy is a separate
resource and must never substitute for stamina.

## Code paths

No rift-energy gameplay runtime exists. The character's implemented 2D
body-rift glow shader is presentation evidence only. The planned boundary is a dedicated
gameplay service plus an `EnergyToolVisualSystem` rather than logic hidden in
`player.gd`. The visual system must generate real 3D mesh/material output and
use shaders to achieve the flat 2D-like appearance.

Individual tool records belong in [`tool-designs/`](tool-designs/). No tool is
considered final without its record and matching runtime/test evidence.

Tool icons, pickups and ground representations may use approved GPT Image 2.0
2D catalogue assets. They never substitute for the real-3D active energy-tool
mesh/shader required by this domain.
