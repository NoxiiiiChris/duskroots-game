shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;
// Rift focus crystal (A2): real geometry, flat pixel-art banding. Faces are
// quantised into three tones plus a dark outline by how directly they face
// the camera; a slow pulse shifts the bands. Colours follow the element.
// Drawn in the transparent pass, whole (ALPHA 1) and writing depth there for
// its own faces: the depth texture the projections rebuild the world from
// (the tool's cell projection, a spell's impact ring) is taken before it, so
// they never paint on the crystal floating over the aimed cell (look sweep,
// user 2026-10-27); RiftFx draws it after them (render_priority).
uniform vec3 core : source_color = vec3(0.86, 1.0, 0.96);
uniform vec3 mid : source_color = vec3(0.33, 0.86, 0.80);
uniform vec3 edge : source_color = vec3(0.10, 0.36, 0.48);
uniform vec3 outline : source_color = vec3(0.03, 0.06, 0.10);
uniform float glow = 0.0;

#include "res://art/shaders/world/cutaway.gdshaderinc"

void fragment() {
	// A crystal goes with the Riss-Sog as one piece, like a prop (a gate's chips, a splinter's crystal).
	if (sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float t = clamp(facing + 0.08 * sin(TIME * 3.0) + glow * 0.2, 0.0, 1.0);
	vec3 c = t > 0.72 ? core : (t > 0.42 ? mid : (t > 0.18 ? edge : outline));
	ALBEDO = c;
	ALPHA = 1.0;
}
