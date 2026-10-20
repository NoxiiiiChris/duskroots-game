shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Look probe scene 2 (visual-finish.md §16.11, user 2026-10-18): embers
// rising over lava. A MultiMesh of tiny camera-facing quads (LookProbeEmbers)
// laid over a pool; each rises `rise` metres over its life, sways a little,
// cools from `colour` to `cool_colour` and fades out, at the world's 100 ms
// beat. Their place is a pure function of the time, so a still is the same
// in every variant when the probe pins `frozen_time` (below 0: the clock).
// They go with the pool's ground under the cave view (piece_discards at the
// MultiMesh's node, which stands on the pool). INSTANCE_CUSTOM: x the phase
// in its life, y its sway's phase, z its life (s), w its brightness share.
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform vec4 colour : source_color = vec4(1.0, 0.62, 0.22, 1.0);
uniform vec4 cool_colour : source_color = vec4(0.62, 0.14, 0.04, 1.0);
uniform float strength = 1.2;
// Side of an ember (m: about a texel), how high it rises and how far it sways (m).
uniform float size = 0.035;
uniform float rise = 1.6;
uniform float sway = 0.18;
uniform float step_fps = 10.0;
uniform float frozen_time = -1.0;
varying float glow;
varying vec3 tint;
// The sway's rates on its two axes (radians per second), the flicker's rate
// and floor, and the share of a life an ember takes to light up.
const vec2 SWAY_RATES = vec2(1.7, 1.3);
const float FLICKER_RATE = 9.0;
const float FLICKER_FLOOR = 0.55;
const float KINDLE = 0.08;
const float SHORTEST_LIFE = 0.1;

void vertex() {
	float clock = frozen_time >= 0.0 ? frozen_time : TIME;
	float t = floor(clock * step_fps) / step_fps;
	vec4 custom = INSTANCE_CUSTOM;
	float life = fract(t / max(custom.z, SHORTEST_LIFE) + custom.x);
	vec3 drift = vec3(sin(t * SWAY_RATES.x + custom.y * TAU), 0.0, cos(t * SWAY_RATES.y + custom.y * TAU)) * sway * life;
	vec3 centre = MODEL_MATRIX[3].xyz + vec3(0.0, life * rise, 0.0) + drift;
	vec3 right = normalize(MAIN_CAM_INV_VIEW_MATRIX[0].xyz) * size;
	vec3 up = normalize(MAIN_CAM_INV_VIEW_MATRIX[1].xyz) * size;
	vec3 world = centre + right * VERTEX.x + up * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	float flicker = FLICKER_FLOOR + (1.0 - FLICKER_FLOOR) * (0.5 + 0.5 * sin(t * FLICKER_RATE + custom.y * TAU * 3.0));
	glow = custom.w * smoothstep(0.0, KINDLE, life) * (1.0 - life) * flicker;
	tint = mix(colour.rgb, cool_colour.rgb, life);
}

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, false)) discard;
	ALBEDO = tint * strength * glow;
}
