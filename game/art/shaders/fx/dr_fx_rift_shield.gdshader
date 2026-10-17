shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
// The Rissschild's rune dome (spells v1, Documentation/plan/spells.md §5; user 2026-10-17: a
// real shield, not a bubble): a half dome of hexagonal rune cells round the figure. Only the
// cells' edges, a few runes and the dome's silhouette are drawn, in three hard tones of the
// element; the cells' faces are open, so the figure stays seen (no blending: no sorting, cheap).
// The edges pulse in steps on the world's 100 ms beat; `flash` lights the whole dome for the
// frames of a block or a parry; `break_t` (0 whole .. 1 gone) lets the cells fall away from
// the side the hit came from (`hit_dir`, object space).
uniform vec3 core : source_color = vec3(0.86, 1.0, 0.96);
uniform vec3 mid : source_color = vec3(0.33, 0.86, 0.80);
uniform vec3 edge : source_color = vec3(0.10, 0.36, 0.48);
uniform float beat_hz = 10.0;
uniform float cells = 7.0;
uniform float flash = 0.0;
uniform float break_t = 0.0;
uniform vec3 hit_dir = vec3(0.0, 0.0, 1.0);
// Where a cell's edge begins (0.5 is its border), how big a rune's mark is, how many cells
// carry one, and the silhouette band (1 - facing).
const float EDGE_FROM = 0.43;
const float RUNE_SIZE = 0.16;
const float RUNE_SHARE = 0.2;
const float SILHOUETTE = 0.78;

#include "res://art/shaders/world/cutaway.gdshaderinc"

varying vec3 object_point;

void vertex() {
	object_point = VERTEX;
}

float rune_hash(vec2 id) {
	return fract(sin(dot(id, vec2(91.7, 233.3))) * 43758.5453);
}

// The hexagonal cell of `p`: its id (xy) and how far toward its border the point lies (z: 0 its
// middle, 0.5 its border).
vec3 hex_cell(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 centres = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 offsets = vec4(p - centres.xy * s, p - (centres.zw + 0.5) * s);
	bool first = dot(offsets.xy, offsets.xy) < dot(offsets.zw, offsets.zw);
	vec2 local = first ? offsets.xy : offsets.zw;
	vec2 id = first ? centres.xy : centres.zw + 0.5;
	vec2 a = abs(local);
	return vec3(id, max(dot(a, s * 0.5), a.x));
}

void fragment() {
	if (sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	vec3 n = normalize(object_point);
	if (break_t > 0.0 && acos(clamp(dot(n, normalize(hit_dir)), -1.0, 1.0)) / PI < break_t) discard;
	float around = atan(n.z, n.x) / TAU + 0.5;
	float up = asin(clamp(n.y, 0.0, 1.0)) / (PI * 0.5);
	vec3 cell = hex_cell(vec2(around * cells * 3.4641, up * cells * 1.2));
	float beat = floor(TIME * beat_hz);
	float rune = rune_hash(cell.xy);
	bool rim = cell.z > EDGE_FROM;
	bool glyph = rune < RUNE_SHARE && cell.z < RUNE_SIZE;
	bool silhouette = 1.0 - abs(dot(NORMAL, VIEW)) > SILHOUETTE;
	if (!rim && !glyph && !silhouette && flash < 0.5) discard;
	bool lit = fract(rune * 7.0 + beat * 0.17) > 0.6;
	vec3 colour = glyph ? core : (rim ? (lit ? core : mid) : edge);
	ALBEDO = flash > 0.5 ? core : colour;
}
