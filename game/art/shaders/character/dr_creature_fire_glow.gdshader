// Duskroot creature fire, lit pass (flame elemental, user 2026-10-10: its body is real fire and
// must feel like it). dr_creature_crack_glow.gdshader with fire added: the frames carry every
// flame in a few exact heat colours, from its rim inward (character.json cplus "fire", library
// runtime "fire_heats"). Those pixels are unlit and emit their own colour, so fire never goes dark
// at night or in a cave, and while `fire_alive` a stepped noise rises through them at the world's
// 100 ms beat and moves a pixel one heat up or down: the flames lick upward even while a pose
// holds. The hottest heat is the crack colour (the glowing heart, with the halo pass). Everything
// else is lit like the ground, as in the crack shader. With `fire_fringe` its see-through rim
// heats are left to the fringe pass (dr_creature_fire_fringe, user 2026-10-15).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;

#include "res://art/shaders/character/dr_creature_fire_glow.gdshaderinc"
