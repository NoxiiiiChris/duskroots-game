// The fish flock's lit pass (FishFlock, Documentation/plan/fish-manager.md package 2): dr_creature_crack_glow.gdshader
// for every fish of one export as the instances of one MultiMesh (dr_fish_flock.gdshaderinc).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#define DR_FLOCK
#include "res://art/shaders/character/dr_creature_crack_glow.gdshaderinc"
