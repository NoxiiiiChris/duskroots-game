// Duskroot creature fire, see-through pass (flame elemental, user 2026-10-15: real flames are
// partly transparent). The last pass of a figure of fire with `fire_fringe` (AncientLook): its rim
// heats, blended at their share (dr_fire_heat), unlit and emitting like the lit pass's fire. It
// tests the sprite depth and writes none, so the opaque heart keeps the depth rule and the
// player's silhouette.
shader_type spatial;
render_mode cull_disabled, specular_disabled, blend_mix, depth_draw_never;

#include "res://art/shaders/character/dr_creature_fire_fringe.gdshaderinc"
