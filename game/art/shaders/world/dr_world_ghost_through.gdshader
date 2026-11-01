shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled;
// The rift tool's ghost drawn through the ground (dr_world_ghost.gdshaderinc):
// Graben's track, the grid and the reach ring.
#include "res://art/shaders/world/dr_world_ghost.gdshaderinc"
