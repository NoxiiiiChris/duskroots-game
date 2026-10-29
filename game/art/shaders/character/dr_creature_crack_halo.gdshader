// Duskroot creature crack glow, halo pass (next_pass of dr_creature_crack_glow).
// Additive, unlit: every frame texel within halo_radius texels of a crack pixel adds the
// element tint with a stepped falloff. The UV is snapped to the texel grid so the halo
// stays pixel art (one value per sprite pixel, halo_steps levels).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, specular_disabled, fog_disabled;

#include "res://art/shaders/character/dr_creature_crack_halo.gdshaderinc"
