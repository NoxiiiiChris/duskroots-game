# Duskroot pixel surface textures

Run `python3 game/art/3d/tools/generate_textures.py` from the workspace root to
rebuild the package. The generator owns ten 64×64, tileable families: Wood,
Plank, Plaster, Stone, Shingle, Thatch, Metal, Cloth, Foliage and Ground.

Each family provides albedo, normal and ORM maps. Patterns use four-pixel
blocks, a small warm palette and nearest-filtered sampling; they are designed
to remain legible under the Indigo night grade, not to imitate photographs.
`manifest.json` records parameters and SHA-256 hashes. Matching Godot
`ShaderMaterial` resources are generated under `../materials/surfaces/` and use
`dr_world_duskroot_surface.gdshader` without requiring authored UVs.

Do not hand-edit generated PNGs or `.tres` resources. Change the generator,
rebuild, run Godot import, then inspect the material lab visually.
