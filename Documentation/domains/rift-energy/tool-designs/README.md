# Energy tool design records

Every rift-energy tool generated during implementation receives its own design
record in this directory. A tool is not final until its record, runtime path,
visual evidence and behavior tests agree.

## Required record

Each record must document:

- stable `EnergyToolId`;
- gameplay purpose and verbs;
- moon/stars/rift energy source;
- silhouette and readable 2D-like visual language;
- procedural mesh or primitive construction;
- shader stages and parameters;
- animation and energy-flow states;
- depth, occlusion and interaction volume;
- collision or target semantics;
- energy cost, cooldown and upgrade nodes;
- fallback behavior on unsupported rendering features;
- performance budget;
- accessibility and colour-independent readability;
- screenshots or runtime captures;
- automated and manual validation;
- known issues and remaining art/design work.

The final implementation must use real 3D runtime geometry and shader-driven
materials. A 2D sprite or billboard is not an accepted final substitute.
