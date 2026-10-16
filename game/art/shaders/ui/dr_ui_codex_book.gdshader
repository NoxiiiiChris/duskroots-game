shader_type canvas_item;
// Codex book (A4.95; shared with the Dämmerkodex in A7): one frame of a clip
// strip with its pages and its glow.
// The uv map names, per pixel, the page that shows there: R, G = page texel,
// B = slot | (tone + 1) << 4 (tone 0 deep, 1 shadow, 2 base, 3 light), A = 1
// where a page may draw. A page texel replaces the art in the C+ tone the
// frame's light gives it, so pages bend and shade with the turning sheets.
// The glow mask is screened on in the rift tint.

uniform sampler2D frames : filter_nearest;
uniform sampler2D uv_map : filter_nearest;
uniform sampler2D glow : filter_nearest;
uniform sampler2D page_0 : filter_nearest;
uniform sampler2D page_1 : filter_nearest;
uniform sampler2D page_2 : filter_nearest;
uniform sampler2D page_3 : filter_nearest;
// 1 where the slot has a page to show.
uniform vec4 page_shown = vec4(0.0);
uniform float frame_count = 1.0;
uniform float frame_index = 0.0;
uniform vec2 page_size = vec2(172.0, 228.0);
uniform vec4 glow_tint : source_color = vec4(0.47, 0.96, 0.88, 1.0);
uniform float glow_strength = 0.3;

// The C+ ramp of the Blender props (tools/blender_pixel/props/world_props.py
// ramp): shadows lean navy, lights warm yellow.
const float SHADOW_HUE = 0.64;
const float LIGHT_HUE = 0.14;
// Hue share, value factor and saturation step of the deep, shadow and light tones.
const vec3 TONE_DEEP = vec3(0.16, 0.5, 0.1);
const vec3 TONE_SHADOW = vec3(0.07, 0.74, 0.05);
const vec3 TONE_LIGHT = vec3(0.14, 1.25, -0.06);
const float SLOT_STEP = 16.0;
const float BYTE = 255.0;

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// The hue moves a share of the short way towards `hue`.
vec3 shifted(vec3 colour, float hue, vec3 tone) {
	vec3 hsv = rgb_to_hsv(colour);
	float delta = fract(hue - hsv.x + 0.5) - 0.5;
	hsv.x = fract(hsv.x + delta * tone.x);
	hsv.y = clamp(hsv.y + tone.z, 0.0, 1.0);
	hsv.z = clamp(hsv.z * tone.y, 0.0, 1.0);
	return hsv_to_rgb(hsv);
}

vec3 toned(vec3 colour, float tone) {
	if (tone < 0.5) return shifted(colour, SHADOW_HUE, TONE_DEEP);
	if (tone < 1.5) return shifted(colour, SHADOW_HUE, TONE_SHADOW);
	if (tone < 2.5) return colour;
	return shifted(colour, LIGHT_HUE, TONE_LIGHT);
}

void fragment() {
	vec2 at = vec2((frame_index + UV.x) / frame_count, UV.y);
	vec4 art = texture(frames, at);
	vec4 map = texture(uv_map, at);
	if (map.a > 0.5) {
		float code = floor(map.b * BYTE + 0.5);
		float slot = mod(code, SLOT_STEP);
		float tone = floor(code / SLOT_STEP) - 1.0;
		vec2 texel = (floor(map.rg * BYTE + 0.5) + 0.5) / page_size;
		vec4 page = vec4(0.0);
		if (slot < 0.5) page = texture(page_0, texel) * page_shown.x;
		else if (slot < 1.5) page = texture(page_1, texel) * page_shown.y;
		else if (slot < 2.5) page = texture(page_2, texel) * page_shown.z;
		else if (slot < 3.5) page = texture(page_3, texel) * page_shown.w;
		if (page.a > 0.5) art = vec4(toned(page.rgb / page.a, tone), 1.0);
	}
	float lit = texture(glow, at).r * glow_strength;
	art.rgb = 1.0 - (1.0 - art.rgb) * (1.0 - glow_tint.rgb * lit);
	COLOR = art;
}
