shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Look probe (visual-finish.md §16.3 item 5, §16.11): dust glinting in a
// light shaft. A MultiMesh of tiny camera-facing quads, each placed inside a
// shaft (LookProbeShafts); they drift slowly and twinkle at the world's
// 100 ms beat. INSTANCE_CUSTOM: x and y the drift's phases, z the twinkle's
// phase, w the mote's share of the shaft's light at its place.
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform vec4 colour : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float strength = 0.7;
// Side of a mote (m: about a texel) and how far it wanders (m).
uniform float size = 0.035;
uniform float wander = 0.25;
uniform float step_fps = 10.0;
varying float glint;
// The drift's rates (radians per second) on its three axes, how far below
// its place a mote dips, the twinkle's rate and its floor.
const vec3 DRIFT_RATES = vec3(0.37, 0.23, 0.31);
const float DIP = 0.5;
const float TWINKLE_RATE = 2.3;
const float TWINKLE_FLOOR = 0.35;

void vertex() {
	float t = floor(TIME * step_fps) / step_fps;
	vec4 custom = INSTANCE_CUSTOM;
	vec3 drift = vec3(sin(t * DRIFT_RATES.x + custom.x * TAU), sin(t * DRIFT_RATES.y + custom.y * TAU) - DIP, cos(t * DRIFT_RATES.z + custom.x * PI)) * wander;
	vec3 centre = MODEL_MATRIX[3].xyz + drift;
	vec3 right = normalize(MAIN_CAM_INV_VIEW_MATRIX[0].xyz) * size;
	vec3 up = normalize(MAIN_CAM_INV_VIEW_MATRIX[1].xyz) * size;
	vec3 world = centre + right * VERTEX.x + up * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	glint = custom.w * (TWINKLE_FLOOR + (1.0 - TWINKLE_FLOOR) * max(sin(t * TWINKLE_RATE + custom.z * TAU), 0.0));
}

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, false)) discard;
	ALBEDO = colour.rgb * strength * glint;
}
