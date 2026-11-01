shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled;
// The rift tool's block, row, piece and break ghost (dr_world_ghost.gdshaderinc): it goes behind
// what stands nearer the camera outside its own cells, never behind drawn surface inside them
// (user 2026-10-27: a cliff's drawn rock reaching into the cell cut it up, and it flickered on the
// face it touches; on a cliff it shows as on a block).
#include "res://art/shaders/fx/dr_depth_surface.gdshaderinc"
#define GHOST_OWN_CELLS
#include "res://art/shaders/world/dr_world_ghost.gdshaderinc"
