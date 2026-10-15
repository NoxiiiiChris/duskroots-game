shader_type canvas_item;
// Codex book (A4.95; shared with the Dämmerkodex in A7): one frame of a clip
// strip with its pages and its glow.
// The uv map names, per pixel, the page that shows there: R, G = page texel,
// B = slot | (tone + 1) << 4 (tone 0 deep, 1 shadow, 2 base, 3 light), A = 1
// where a page may draw. A page texel replaces the art in the C+ tone the
// frame's light gives it, so pages bend and shade with the turning sheets.
// The glow mask is screened on in the rift tint.
// Underglow (the title's altar, user 2026-10-15): the rows just above the
// book's lower edge take the rune teal in three stepped bands, the top rows
// of each band on a checker, as the title's mockup shows it; `underglow`
// (0..1) breathes with the glow, 0 leaves the book as it is.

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
uniform vec2 frame_size = vec2(432.0, 360.0);
uniform float underglow = 0.0;
uniform vec4 underglow_tint : source_color = vec4(0.247, 0.788, 0.722, 1.0);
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
// Rows above the lower edge each band reaches, its share of the teal, the
// checker rows at a band's top.
const int UNDER_REACH = 18;
const float BAND_REACH[3] = float[3](4.0, 10.0, 18.0);
const float BAND_SHARE[4] = float[4](0.42, 0.28, 0.14, 0.0);
const float BAND_CHECKER = 2.0;
const float GLOW_FREE = 0.16;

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

// Rows of art below this pixel before the book's edge (-1: farther than UNDER_REACH).
float rows_to_edge(vec2 pixel) {
	for (int k = 1; k <= UNDER_REACH; k++) {
		vec2 below = vec2((frame_index * frame_size.x + pixel.x + 0.5) / (frame_count * frame_size.x),
			(pixel.y + float(k) + 0.5) / frame_size.y);
		if (pixel.y + float(k) >= frame_size.y || texture(frames, below).a < 0.5) return float(k - 1);
	}
	return -1.0;
}

float band_share(float rows, vec2 pixel) {
	for (int band = 0; band < 3; band++) {
		if (rows < BAND_REACH[band]) {
			bool checker = rows >= BAND_REACH[band] - BAND_CHECKER && mod(pixel.x + pixel.y, 2.0) > 0.5;
			return checker ? BAND_SHARE[band + 1] : BAND_SHARE[band];
		}
	}
	return 0.0;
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
	float glowing = texture(glow, at).r;
	if (underglow > 0.0 && art.a > 0.5 && glowing < GLOW_FREE) {
		vec2 pixel = floor(UV * frame_size);
		float rows = rows_to_edge(pixel);
		if (rows >= 0.0) art.rgb = mix(art.rgb, underglow_tint.rgb, band_share(rows, pixel) * underglow);
	}
	float lit = glowing * glow_strength;
	art.rgb = 1.0 - (1.0 - art.rgb) * (1.0 - glow_tint.rgb * lit);
	COLOR = art;
}
