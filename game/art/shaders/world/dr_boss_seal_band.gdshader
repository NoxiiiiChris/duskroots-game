shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The rune band between a boss room's seal posts while the seal is lit
// (BossRoomLook, user 2026-10-26: a glowing rune band, not a wall): rows of
// stepped rune glyphs on a thin veil in the seal's lit colour, on the
// world's pixel grid (24 px per metre) and its 100 ms beat. It goes with the
// cave's cut like the rock (cutaway.gdshaderinc).
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform vec3 colour : source_color = vec3(1.0, 0.75, 0.38);
// The band's size (m), for its pixel grid.
uniform vec2 size = vec2(2.1, 2.0);
uniform float pixels_per_metre = 24.0;
// A glyph's cell (px), the rows' gap (px) and the veil's and the glyphs' alpha.
uniform float glyph_px = 6.0;
uniform float row_gap_px = 4.0;
uniform float veil_alpha = 0.12;
uniform float glyph_alpha = 0.85;
// The glyphs drift up one pixel per beat and flicker per beat.
uniform float beat_seconds = 0.1;
uniform float flicker = 0.25;
varying vec3 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cutaway_discards(world_position, FRAGCOORD.xy)) discard;
	float beat = floor(TIME / beat_seconds);
	vec2 px = floor(UV * size * pixels_per_metre);
	px.y += beat;
	float row = glyph_px + row_gap_px;
	vec2 cell = vec2(floor(px.x / glyph_px), floor(px.y / row));
	vec2 inner = vec2(mod(px.x, glyph_px), mod(px.y, row));
	float glyph = 0.0;
	if (inner.y < glyph_px && inner.x > 0.0 && inner.x < glyph_px - 1.0 && inner.y > 0.0 && inner.y < glyph_px - 1.0) {
		// A glyph: a 4 x 4 stroke pattern picked per cell.
		vec2 bit = inner - 1.0;
		glyph = step(0.5, hash(cell * 7.0 + bit));
		glyph *= step(0.35, hash(cell));
	}
	// Fade towards the band's top and bottom edge in whole pixel rows.
	float edge = min(UV.y, 1.0 - UV.y) * size.y * pixels_per_metre;
	float fade = clamp(floor(edge) / 6.0, 0.0, 1.0);
	float pulse = 1.0 - flicker * hash(vec2(beat, cell.x));
	ALBEDO = colour;
	ALPHA = max(veil_alpha, glyph * glyph_alpha * pulse) * fade;
}
