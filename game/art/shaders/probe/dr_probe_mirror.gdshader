shader_type spatial;
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, ambient_light_disabled, shadows_disabled, skip_vertex_transform;
// Look probe (visual-finish.md §16.6 R1, §16.11): a mirror twin, a sprite's
// image in still water or ice (the SpriteSunShadow idea: the same frame
// drawn again). The frame hangs upside down from the mirror image of the
// caster's feet, at its own size on screen, so it is the reflection of the
// upright thing the sprite shows (the classic pixel-art flip). It is lit
// where the caster stands (its vertices sit there; only the clip position
// moves to the mirror), so sun, moon, clouds and lamps light it as they
// light the caster. It shows only over the water map's water or ice where
// the opaque scene behind lies at or below the mirror (a caster in front
// of the water hides it), tinted and darkened toward the water's colour,
// fading away from the feet and broken by the ripples into rows shifted by
// whole texels. Drawn after the water (the material's render priority).
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D card : source_color, filter_nearest, repeat_disable;
// The caster's feet (world), its frame's size (m) and the feet's place in
// the frame (UV); drawn mirrored (read right to left).
uniform vec3 foot = vec3(0.0);
uniform vec2 card_size = vec2(1.0);
uniform vec2 anchor = vec2(0.5, 1.0);
uniform bool flip = false;
// The mirror's height (m) and the surfaces it lies on (the water map's red
// for water, blue for ice); how far above the plane the scene behind may lie
// (ice: the surface itself; water: its bed lies below).
uniform float plane = 0.0;
uniform bool on_ice = false;
uniform float clip_above = -0.02;
// Figures keep their frame's own light (dr_probe_figure); props take the
// ambient light as the world's prop shader does.
uniform bool figure = false;
uniform vec3 ambient = vec3(0.0);
// The image's opacity at the feet and how much of it fades toward the far
// end; the water's colour mixed in (a: share) and the darkening.
uniform float strength = 0.5;
uniform float fade = 0.5;
uniform vec4 tint : source_color = vec4(0.1, 0.3, 0.5, 0.3);
uniform float darkness = 0.3;
// Ripples: the rows' greatest sideways shift (texels), the rows per band,
// their beat (steps per second, the water's); ice: the share of the
// neighbours' mean (softer).
uniform float ripple_px = 1.0;
uniform float ripple_rows = 2.0;
uniform float step_fps = 4.0;
uniform float soft = 0.0;
// A prop's own light (world_prop_wind's crystal and glow texels), so what
// glows glows in its image too.
uniform sampler2D crystal_tex : filter_nearest, repeat_disable;
uniform bool has_crystal = false;
uniform vec3 crystal_tint : source_color = vec3(1.0);
uniform float crystal_glow = 0.55;
uniform sampler2D glow_tex : filter_nearest, repeat_disable;
uniform bool has_glow = false;
uniform float glow_strength = 0.8;

void vertex() {
	vec2 local = vec2((UV.x - anchor.x) * card_size.x, (anchor.y - UV.y) * card_size.y);
	vec3 feet = (VIEW_MATRIX * vec4(foot, 1.0)).xyz;
	vec3 mirrored = (VIEW_MATRIX * vec4(foot.x, 2.0 * plane - foot.y, foot.z, 1.0)).xyz;
	VERTEX = feet + vec3(local, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	POSITION = PROJECTION_MATRIX * vec4(mirrored + vec3(local.x, -local.y, 0.0), 1.0);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	vec3 scene = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	if (scene.y > plane + clip_above) discard;
	vec2 map_uv = (scene.xz - light_mask_rect.xy) * light_mask_rect.zw;
	if (light_mask_rect.z <= 0.0 || any(lessThan(map_uv, vec2(0.0))) || any(greaterThan(map_uv, vec2(1.0)))) discard;
	vec3 map = texture(probe_water_map, map_uv).rgb;
	if ((on_ice ? map.b : map.r) < 0.5) discard;
	vec2 texels = vec2(textureSize(card, 0));
	float row = floor(UV.y * texels.y);
	float band = floor(row / max(ripple_rows, 1.0));
	float t = floor(TIME * step_fps);
	float shift = floor((terrain_hash(vec2(band, t) + foot.xz * 7.0) - 0.5) * 2.0 * ripple_px + 0.5);
	float column = floor(UV.x * texels.x) + shift;
	if (flip) column = texels.x - 1.0 - column;
	vec2 uv = (vec2(column, row) + 0.5) / texels;
	vec4 c = texture(card, uv);
	if (soft > 0.0) {
		vec3 beside = texture(card, uv + vec2(1.0 / texels.x, 0.0)).rgb + texture(card, uv - vec2(1.0 / texels.x, 0.0)).rgb;
		c.rgb = mix(c.rgb, (c.rgb + beside) / 3.0, soft);
	}
	if (c.a < 0.5) discard;
	float away = clamp((anchor.y - UV.y) / max(anchor.y, 1e-3), 0.0, 1.0);
	vec3 base = c.rgb;
	vec3 own = vec3(0.0);
	if (has_crystal && texture(crystal_tex, uv).r > 0.5) {
		float grey = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		base = crystal_tint * (0.35 + 1.1 * grey);
		own = crystal_tint * grey * crystal_glow;
	}
	if (has_glow && texture(glow_tex, uv).r > 0.5) own = c.rgb * glow_strength;
	float keep = 1.0 - darkness;
	vec3 colour = mix(base, tint.rgb, tint.a) * keep;
	ALBEDO = colour;
	EMISSION = (figure ? colour : colour * ambient) + mix(own, tint.rgb * dot(own, vec3(0.333)), tint.a) * keep;
	ALPHA = strength * (1.0 - fade * away);
}

void light() {
	float att = dr_probe_attenuation(ATTENUATION, LIGHT_IS_DIRECTIONAL, foot.xz);
	if (!(figure && LIGHT_IS_DIRECTIONAL)) DIFFUSE_LIGHT += LIGHT_COLOR * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * att / PI;
}
