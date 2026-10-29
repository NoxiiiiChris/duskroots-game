// The fish flock's halo pass (FishFlock, Documentation/plan/fish-manager.md package 2): dr_creature_crack_halo.gdshader
// for every fish of one export as the instances of one MultiMesh (dr_fish_flock.gdshaderinc).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, specular_disabled, fog_disabled;

#define DR_FLOCK
#include "res://art/shaders/character/dr_creature_crack_halo.gdshaderinc"
