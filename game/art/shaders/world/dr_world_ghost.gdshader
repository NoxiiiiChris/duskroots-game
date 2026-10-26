shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// The rift tool's depth-tested ghost (dr_world_ghost.gdshaderinc): ground in
// front of it hides it.
#include "res://art/shaders/world/dr_world_ghost.gdshaderinc"
