shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;
// Rift lightning (spells v1, Documentation/plan/spells.md §5; user 2026-10-17: the Rissentladung
// as dynamic lightning; 2026-10-18: real lightning after the user's references, a narrow white
// heart in a glow): SpellLightning rebuilds its strips on every beat. Blended premultiplied: the
// heart and the glow cover what lies behind (pieces crossing at a kink never add up to a white
// blot), the halo mostly adds its light to it. UV.y is how far across a strip's middle (m,
// signed), UV2 says what the strip is (x: 0 a bolt, 2 the ground ring) and how wide its half is
// there (y, m); COLOR.a is how bright the strip is (a fork dimmer than its bolt). Across a strip
// the shader counts whole texels of `texel` m from its middle, so its bands step like pixel art:
// the heart and the glow, then the halo's two steps. `life` is the bolt's brightness on this beat
// (its strobe), `ring_life` the ring's.
uniform vec3 core : source_color = vec3(0.86, 1.0, 0.96);
uniform vec3 mid : source_color = vec3(0.33, 0.86, 0.80);
uniform vec3 edge : source_color = vec3(0.10, 0.36, 0.48);
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float ring_life : hint_range(0.0, 1.0) = 1.0;
uniform float texel = 0.0158;
// The look's soft halo (spells improvement plan 2026-10-21: a pixel core with a soft halo; 0: the
// two hard halo steps) and how many times wider than its bands a strip reaches with it (the
// ribbon is built that wide, the bands keep their size). An after-image strip (UV2.x 3) is only
// this soft glow, at its own brightness whatever the strobe.
uniform float halo_soft : hint_range(0.0, 1.0) = 0.0;
uniform float halo_reach = 1.0;
// Its intensity, apart from its bands' width: a lightning past the shared flash budget shows steady
// at FlashLimiter.DIMMED of it (FlashGate; spells improvement plan 2026-10-21, Codex 2026-10-23).
uniform float dim : hint_range(0.0, 1.0) = 1.0;
// A soft halo's light and its cover at its inner edge, falling to nothing at its outer.
const float SOFT_LIGHT = 0.7;
const float SOFT_COVER = 0.35;
// A bolt's bands as shares of its half width: heart and glow covering, then the halo's two steps
// in the glow's tone: the light each adds and how much of what lies behind it covers.
const float HEART = 0.3;
const float GLOW = 0.55;
const float HALO_NEAR = 0.78;
const float HALO_NEAR_LIGHT = 0.6;
const float HALO_NEAR_COVER = 0.3;
const float HALO_FAR_LIGHT = 0.3;
const float HALO_FAR_COVER = 0.12;
// The ground ring's bands as shares of its half width: heart, then glow, then rim.
const float RING_HEART = 0.4;
const float RING_GLOW = 0.75;

// The ground the lightning goes with in the cave and home cuts, the depth views and the Riss-Sog
// (user 2026-10-16: everything drawn in the world goes with the views): a strike's ground under its
// end, a crackle's caster's feet (SpellLightning.foot; the node itself stands at the origin, its
// vertices are world points).
uniform vec3 piece_foot = vec3(0.0);

#include "res://art/shaders/world/cutaway.gdshaderinc"

void fragment() {
	if (piece_discards(piece_foot, FRAGCOORD.xy, false)) discard;
	bool ring = UV2.x > 1.5 && UV2.x < 2.5;
	bool after = UV2.x > 2.5;
	// The strip's half width with its halo (UV2.y) and the bands' half without it.
	float outer = max(UV2.y, texel);
	float half_width = ring ? outer : max(outer / max(halo_reach, 1.0), texel);
	float metres = abs(UV.y);
	// Whole texels from the strip's middle (UV.y: signed metres across), as a share of its half.
	float across = (floor(metres / texel) + 0.5) * texel / half_width;
	float width = ring ? ring_life : (after ? 1.0 : life);
	float t = across / max(width, 0.001);
	vec3 colour;
	float alpha;
	if (ring) {
		// The ground ring: a hard band, bright in its middle, cool at its edges.
		if (across > width) discard;
		colour = t < RING_HEART ? core : (t < RING_GLOW ? mid : edge);
		alpha = 1.0;
	} else if (!after && t < GLOW) {
		colour = t < HEART ? core : mid;
		alpha = 1.0;
	} else if (halo_soft > 0.0 || after) {
		// The soft halo from the glow's edge out to the strip's reach, smooth, never stepped
		// (visual-finish.md §16.11: soft gradients for glow); an after-image is only this glow.
		float inner = after ? 0.0 : GLOW * width * half_width;
		float fall = 1.0 - clamp((metres - inner) / max(outer * width - inner, 0.0001), 0.0, 1.0);
		if (fall <= 0.0) discard;
		fall *= fall;
		float strength = after ? 1.0 : halo_soft;
		colour = mid * SOFT_LIGHT * fall * strength;
		alpha = SOFT_COVER * fall * strength;
	} else {
		if (across > width) discard;
		colour = mid * (t < HALO_NEAR ? HALO_NEAR_LIGHT : HALO_FAR_LIGHT);
		alpha = t < HALO_NEAR ? HALO_NEAR_COVER : HALO_FAR_COVER;
	}
	ALBEDO = colour * COLOR.a * dim;
	ALPHA = alpha * COLOR.a * dim;
}
