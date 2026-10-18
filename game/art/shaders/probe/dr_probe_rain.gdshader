shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Look probe (visual-finish.md §16.5 W5, §16.11): rain drops. A MultiMesh of
// thin streaks in a box round the focus (LookProbeRain): each falls from the
// box's top to the ground and starts over (INSTANCE_CUSTOM.x its phase),
// slanted by the wind, turned round its fall line to face the camera. A drop
// is lit like the mist (no N.L): it shines up near a lamp.
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"

uniform vec4 colour : source_color = vec4(0.72, 0.8, 0.94, 1.0);
uniform float opacity = 0.35;
// Fall speed (m/s), the box's height (m), the slant per metre of fall and
// the streak's length and width (m).
uniform float speed = 8.0;
uniform float height = 9.0;
uniform vec2 slant = vec2(0.22, 0.08);
uniform float streak = 0.5;
uniform float width = 0.025;
uniform float sky_share = 0.6;
varying vec3 world_pos;
// The streak fades in and out over these shares of its length.
const float FADE_IN = 0.35;
const float FADE_OUT = 0.65;

void vertex() {
	float fall = fract(INSTANCE_CUSTOM.x + TIME * speed / height) * height;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(slant.x * fall, -fall, slant.y * fall);
	vec3 axis = normalize(vec3(slant.x, -1.0, slant.y));
	vec3 toward = normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xyz);
	vec3 side = cross(axis, toward);
	if (dot(side, side) < 0.000001) side = vec3(1.0, 0.0, 0.0);
	vec3 right = normalize(side) * width;
	world_pos = at + right * VERTEX.x - axis * VERTEX.y * streak;
	VERTEX = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(toward, 0.0)).xyz;
}

void fragment() {
	if (piece_discards(NODE_POSITION_WORLD, FRAGCOORD.xy, false)) discard;
	float across = abs(UV.x * 2.0 - 1.0);
	ALBEDO = colour.rgb;
	ALPHA = opacity * (1.0 - across) * smoothstep(0.0, FADE_IN, UV.y) * (1.0 - smoothstep(FADE_OUT, 1.0, UV.y));
}

void light() {
	float att = dr_probe_attenuation(ATTENUATION, LIGHT_IS_DIRECTIONAL, world_pos.xz);
	DIFFUSE_LIGHT += LIGHT_COLOR * att * (1.0 / PI) * (LIGHT_IS_DIRECTIONAL ? sky_share : 1.0);
}
