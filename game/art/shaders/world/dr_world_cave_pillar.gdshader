shader_type spatial;
// The placeholder pillars of a cave warden's chamber (CavePillarLook, A4.8
// user 2026-10-16): plain rock-coloured cylinders, darker toward the foot,
// until their props come through the Blender pipeline. They go with the
// cave's rock: the cave view, the depth views and the Riss-Sog cut them as
// they cut the terrain (cutaway.gdshaderinc).
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.353, 0.294, 0.275);
// The share of the colour kept at the foot, rising to all of it at the top.
uniform float foot_shade : hint_range(0.0, 1.0) = 0.7;
uniform float height = 2.4;
varying vec3 world_position;
varying float rise;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rise = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
}

void fragment() {
	if (cutaway_discards(world_position, FRAGCOORD.xy)) discard;
	ALBEDO = colour * mix(foot_shade, 1.0, rise);
	ROUGHNESS = 1.0;
}
