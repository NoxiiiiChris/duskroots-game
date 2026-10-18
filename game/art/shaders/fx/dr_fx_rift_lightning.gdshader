shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// Rift lightning (spells v1, Documentation/plan/spells.md §5; user 2026-10-17: the Rissentladung
// as dynamic lightning; 2026-10-18: a thick bolt after the user's pixel-art references, white
// heart, glow halo, swirl streaks, a ring on the ground where it strikes). SpellLightning rebuilds
// its strips on every beat. UV.y runs across a strip, UV2 says what the strip is (x: 0 a bolt or
// an arc, 1 a swirl streak, 2 the ground ring) and how wide its half is (y, m). Across a strip
// the shader counts whole texels of `texel` m from its middle, so its bands step like pixel art:
// heart and glow are opaque, the halo round them two see-through steps. `life` thins it
// toward its end, `flick` (stepped by the caller) lets it pulse beat by beat.
uniform vec3 core : source_color = vec3(0.86, 1.0, 0.96);
uniform vec3 mid : source_color = vec3(0.33, 0.86, 0.80);
uniform vec3 edge : source_color = vec3(0.10, 0.36, 0.48);
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float flick : hint_range(0.0, 1.0) = 1.0;
uniform float texel = 0.0158;
// A bolt's bands as shares of its half width: heart and glow (opaque), then the halo's two
// see-through steps in the glow's tone and their alpha.
const float HEART = 0.32;
const float GLOW = 0.55;
const float HALO_NEAR = 0.78;
const float HALO_ALPHA_NEAR = 0.55;
const float HALO_ALPHA_FAR = 0.25;
// A swirl streak: its heart share; it goes once the bolt's life falls below STREAK_UNTIL.
const float STREAK_HEART = 0.45;
const float STREAK_UNTIL = 0.3;

#include "res://art/shaders/world/cutaway.gdshaderinc"

void fragment() {
	if (sog_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	float half_width = max(UV2.y, texel);
	// Whole texels from the strip's middle, as a share of its half.
	float across = (floor(abs(UV.y - 0.5) * 2.0 * half_width / texel) + 0.5) * texel / half_width;
	float width = clamp(life * (0.6 + 0.4 * flick), 0.0, 1.0);
	if (across > width) discard;
	float t = across / max(width, 0.001);
	if (UV2.x > 1.5) {
		// The ground ring: a hard band, bright in its middle, cool at its edges.
		ALBEDO = t < 0.4 ? core : (t < 0.75 ? mid : edge);
		ALPHA = 1.0;
	} else if (UV2.x > 0.5) {
		if (life < STREAK_UNTIL) discard;
		ALBEDO = t < STREAK_HEART ? mid : edge;
		ALPHA = 1.0;
	} else if (t < GLOW) {
		ALBEDO = t < HEART ? core : mid;
		ALPHA = 1.0;
	} else {
		ALBEDO = mid;
		ALPHA = t < HALO_NEAR ? HALO_ALPHA_NEAR : HALO_ALPHA_FAR;
	}
}
