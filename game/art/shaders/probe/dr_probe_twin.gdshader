shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;
// Look probe (visual-finish.md §16.11, "Light shadows"): a shadow twin, the
// ground silhouette a figure or prop casts from one of the nearest pooled
// lights (the Graveyard Keeper technique, beside SpriteSunShadow and
// ContactShadow; no omni-light shadow maps). A box round the shadow's reach:
// each pixel finds the surface behind it in the depth texture, follows the
// ray from the light through it back to the caster's card (an upright plane
// through its feet, facing the light) and is in shadow where the card's
// frame is opaque. Only points beyond the card from the light are shaded, so
// the caster never shades itself; the shadow fades with the light's soft
// falloff. The stencil keeps overlapping twins at one shadow's darkness:
// the first twin that shades a pixel marks it, the others skip it.
#include "res://art/shaders/world/cutaway.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D card : source_color, filter_nearest, repeat_disable;
uniform vec3 light_at = vec3(0.0, 1.5, 0.0);
uniform vec3 foot = vec3(0.0);
// The card's horizontal axis (unit) and its size (m); the feet's place in
// the frame (UV).
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform vec2 card_size = vec2(1.0);
uniform vec2 anchor = vec2(0.5, 1.0);
// The caster is drawn mirrored (its frame read right to left).
uniform bool flip = false;
// Receivers closer than this (m) behind the card count as the card itself.
uniform float self_bias = 0.04;
// The caster's own pixels (a sprite's depth stands an upright plane in front
// of its feet, dr_sprite_depth): what lies within this reach of the feet and
// higher than body_lift above them is the caster and stays unshaded.
uniform float body_radius = 0.9;
uniform float body_lift = 0.05;
uniform vec3 box_low = vec3(-1.0);
uniform vec3 box_high = vec3(1.0);
uniform float darkness = 0.4;
uniform float range = 6.0;
uniform float falloff = 2.0;
uniform vec4 tint : source_color = vec4(0.04, 0.05, 0.09, 1.0);

void fragment() {
	if (piece_discards(foot, FRAGCOORD.xy, false)) discard;
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	if (any(lessThan(world, box_low)) || any(greaterThan(world, box_high))) discard;
	if (world.y > foot.y + body_lift && distance(world.xz, foot.xz) < body_radius) discard;
	vec3 normal = normalize(vec3(-across.z, 0.0, across.x));
	vec3 ray = world - light_at;
	float facing = dot(ray, normal);
	if (abs(facing) < 0.0001) discard;
	float t = dot(foot - light_at, normal) / facing;
	if (t <= 0.0 || t >= 1.0 || (1.0 - t) * length(ray) < self_bias) discard;
	vec3 rel = light_at + ray * t - foot;
	vec2 uv = anchor + vec2(dot(rel, across) / card_size.x, -rel.y / card_size.y);
	if (flip) uv.x = 1.0 - uv.x;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) discard;
	if (texture(card, uv).a < 0.5) discard;
	float share = clamp(distance(world, light_at) / range, 0.0, 1.0);
	float strength = darkness * pow(clamp(1.0 - share * share, 0.0, 1.0), falloff);
	if (strength <= 0.002) discard;
	ALBEDO = tint.rgb;
	ALPHA = strength;
}
