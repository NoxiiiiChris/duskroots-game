# Duskroot shader package

All runtime shaders use `dr_<domain>_<name>.gdshader` and live below their
consumer domain. Godot runs with the OpenGL Compatibility renderer; shaders in
this package avoid renderer-specific compute or Forward+ features.

- `character/`: billboard halo and white-rift overlay.
- `environment/`: water and world environment effects.
- `lighting/`: flashlight/light-volume presentation.
- `post/`: full-frame colour treatment.
- `ui/`: HUD-only canvas shaders.
- `world/`: reusable 3D surfaces. `dr_world_duskroot_surface.gdshader` uses
  nearest-filtered world-space triplanar sampling, quantised colour bands and
  restrained indigo/amber response.

The 3D surface resources and generated texture provenance are documented in
`../3d/textures/README.md`. Shader compilation is part of Godot import and the
art/UI regression suite.
