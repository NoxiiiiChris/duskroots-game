shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"

uniform sampler2D sprite_texture : source_color, filter_nearest;
uniform vec3 glow_colour : source_color = vec3(0.92, 0.97, 1.0);
uniform float white_threshold : hint_range(0.70, 1.0, 0.01) = 0.84;
uniform float glow_strength : hint_range(0.0, 4.0, 0.05) = 2.35;
uniform vec2 texel_size = vec2(0.00390625, 0.00390625);
uniform float night_factor : hint_range(0.0, 1.0, 0.01) = 0.0;
// Reach of the halo in source texels. The rift detail is always sampled at a
// fixed one-texel stride, so this widens the aura without ever stepping over
// the one-pixel cracks.
uniform float glow_radius : hint_range(1.0, 16.0, 0.5) = 6.0;
// Reach of the aura around the rift cracks only, in source texels. The body
// outline keeps glow_radius, so the cracks can stay subtle while the night
// outline keeps its width. Equal to glow_radius reproduces the shared halo.
uniform float rift_radius : hint_range(0.5, 16.0, 0.5) = 6.0;
// Blends the crisp max() dilation into a distance-weighted average. This is the
// blur; there is no second pass.
uniform float glow_softness : hint_range(0.0, 1.0, 0.01) = 0.45;
uniform float bloom_strength : hint_range(0.0, 2.0, 0.01) = 0.55;
uniform float light_power : hint_range(0.0, 3.0, 0.01) = 1.0;
// How far the glow colour replaces the sprite's own white rift pixels. The base
// sprite must stay material-free, so recolouring the character happens here.
// At 1.0 the accent is fully opaque and no white bleeds through.
uniform float core_tint : hint_range(0.0, 1.0, 0.01) = 1.0;
// Replacement for the figure's near-black body. Driven by the sprite's own
// luminance so the authored shading survives the recolour.
uniform vec3 body_colour : source_color = vec3(0.06, 0.06, 0.08);
uniform float body_tint : hint_range(0.0, 1.0, 0.01) = 0.0;
// How dark the deepest body pixel gets relative to the picked colour. Raising it
// keeps a bright dye reading bright; lowering it restores the dark separators
// that define hood, arms and legs.
uniform float body_depth : hint_range(0.0, 1.0, 0.01) = 0.30;
// Colour overrides are night-gated like the glow unless this is raised, which
// lets the lab inspect them at any hour.
uniform float daylight_tint : hint_range(0.0, 1.0, 0.01) = 0.0;
// Driven from player.gd so the sprite and the world light breathe on one phase.
uniform float glow_pulse : hint_range(0.0, 2.0, 0.001) = 1.0;
// Nudge towards the camera, in view-space units. The overlay quad is exactly
// coplanar with the actor sprite, which writes depth through its alpha scissor,
// so without this the two fight over every shared pixel.
uniform float camera_depth_bias : hint_range(0.0, 0.25, 0.001) = 0.03;

// AnimatedSprite3D implements `billboard` inside the StandardMaterial3D it
// generates for itself, and material_override replaces exactly that material.
// Without rebuilding the billboard here the overlay keeps the node's local
// XY plane while the actor sprite turns to face the camera, so the isometric
// view shears the glow into a diagonal smear across the ground.
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	VERTEX.z += camera_depth_bias;
}

// One fetch yields both masks: .x is the white rift mask, .y the silhouette.
// Sampling them separately doubled the texture reads of every kernel tap.
// The authored rift pixels top out around 0.96 and never reach pure white, so a
// ramp ending at 1.0 caps even the brightest crack near 84% coverage and lets
// the sprite's own grey bleed through any accent colour placed over it. Keep the
// ramp short so everything above the threshold saturates.
const float WHITE_RAMP = 0.06;
// Measured p1/p99 of the authored body luminance, excluding the rift pixels.
const float BODY_LUM_MIN = 0.010;
const float BODY_LUM_MAX = 0.430;

vec2 masks_from(vec4 sample_colour) {
	float darkest = min(sample_colour.r, min(sample_colour.g, sample_colour.b));
	float brightest = max(sample_colour.r, max(sample_colour.g, sample_colour.b));
	float chroma = brightest - darkest;
	float brightness = smoothstep(white_threshold, min(white_threshold + WHITE_RAMP, 1.0), darkest);
	float neutral = 1.0 - smoothstep(0.10, 0.24, chroma);
	return vec2(sample_colour.a * brightness * neutral, smoothstep(0.10, 0.55, sample_colour.a));
}

vec2 sprite_masks(vec2 sample_uv) {
	return masks_from(texture(sprite_texture, clamp(sample_uv, vec2(0.0), vec2(1.0))));
}

float white_mask(vec2 sample_uv) {
	return sprite_masks(sample_uv).x;
}

float silhouette_mask(vec2 sample_uv) {
	return sprite_masks(sample_uv).y;
}

void fragment() {
	float radius = max(glow_radius, 1.0);
	float rift = max(rift_radius, 0.5);
	float rift_ratio = rift / radius;
	bool rift_own_taps = abs(rift_ratio - 1.0) > 0.01;

	// The character occupies about a sixth of the 256px frame. Probing its
	// dilated reach first lets the empty padding leave before paying for the
	// full kernel, so a wider radius costs far less than its tap count suggests.
	float reach = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 probe = clamp(UV + vec2(float(i), float(j)) * max(radius, rift) * texel_size, vec2(0.0), vec2(1.0));
			reach = max(reach, texture(sprite_texture, probe).a);
		}
	}
	if (reach <= 0.004) {
		discard;
	}

	vec2 centre = sprite_masks(UV);
	float core = centre.x;
	float silhouette = centre.y;

	float sigma = max(1.0, radius * mix(0.30, 0.85, glow_softness));
	float sigma2 = sigma * sigma;
	float bloom2 = radius * radius * 1.8225;
	float sigma_w = max(1.0, rift * mix(0.30, 0.85, glow_softness));
	float sigma_w2 = sigma_w * sigma_w;
	float bloom2_w = rift * rift * 1.8225;
	float reach_w2 = (rift + 0.5) * (rift + 0.5);

	float nearby_white = 0.0;
	float nearby_silhouette = 0.0;
	float outer_white = 0.0;
	float outer_silhouette = 0.0;
	float soft_white = 0.0;
	float soft_silhouette = 0.0;
	float soft_weight = 0.0;
	float soft_weight_w = 0.0;
	float bloom_white = 0.0;
	float bloom_silhouette = 0.0;
	float bloom_weight = 0.0;
	float bloom_weight_w = 0.0;

	// Detail block at a fixed one-texel stride. The rift cracks are a single
	// pixel wide, so this stride must not scale with the radius.
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			vec2 step_px = vec2(float(x), float(y));
			vec2 masks = sprite_masks(UV + step_px * texel_size);
			// Rational falloff rather than exp(): same shape, far cheaper across
			// an unrolled kernel.
			float d2 = dot(step_px, step_px);
			float weight = 1.0 / (1.0 + d2 / sigma2);
			float weight_w = 1.0 / (1.0 + d2 / sigma_w2);
			if (d2 <= reach_w2) {
				nearby_white = max(nearby_white, masks.x);
			}
			nearby_silhouette = max(nearby_silhouette, masks.y);
			soft_white += masks.x * weight_w;
			soft_weight_w += weight_w;
			soft_silhouette += masks.y * weight;
			soft_weight += weight;
		}
	}
	outer_white = nearby_white;
	outer_silhouette = nearby_silhouette;

	// Rings carry the halo out to the radius. They read mostly the silhouette,
	// which is a solid blob and stays stable under sparse sampling in a way the
	// thin cracks would not. The golden angle decorrelates the three rings.
	for (int ring = 1; ring <= 3; ring++) {
		float ring_radius = radius * float(ring) / 3.0;
		float base_angle = float(ring) * 2.39996;
		for (int step_index = 0; step_index < 10; step_index++) {
			float angle = base_angle + float(step_index) * 0.62831853;
			vec2 offset_px = vec2(cos(angle), sin(angle)) * ring_radius;
			vec2 masks = sprite_masks(UV + offset_px * texel_size);
			float distance_squared = dot(offset_px, offset_px);
			// The rift aura uses the same ring pattern scaled to rift_radius; only
			// when the two radii differ does that cost a second fetch.
			vec2 offset_w = offset_px * rift_ratio;
			float white_tap = rift_own_taps ? white_mask(UV + offset_w * texel_size) : masks.x;
			float distance_w = dot(offset_w, offset_w);
			outer_white = max(outer_white, white_tap);
			outer_silhouette = max(outer_silhouette, masks.y);
			float weight = 1.0 / (1.0 + distance_squared / sigma2);
			float weight_w = 1.0 / (1.0 + distance_w / sigma_w2);
			soft_white += white_tap * weight_w;
			soft_weight_w += weight_w;
			soft_silhouette += masks.y * weight;
			soft_weight += weight;
			float bloom_falloff = 1.0 / (1.0 + distance_squared / bloom2);
			float bloom_falloff_w = 1.0 / (1.0 + distance_w / bloom2_w);
			bloom_white += white_tap * bloom_falloff_w;
			bloom_weight_w += bloom_falloff_w;
			bloom_silhouette += masks.y * bloom_falloff;
			bloom_weight += bloom_falloff;
		}
	}
	soft_white /= max(soft_weight_w, 0.0001);
	soft_silhouette /= max(soft_weight, 0.0001);
	bloom_white /= max(bloom_weight_w, 0.0001);
	bloom_silhouette /= max(bloom_weight, 0.0001);

	// Every term stays a difference against the local mask, so the glow remains
	// an aura around the rift and an outline around the body. Feeding the raw
	// blurred masks in would flood the whole silhouette with flat light.
	float soft_aura = max(soft_white - core, 0.0);
	float soft_edge = max(soft_silhouette - silhouette, 0.0);
	float inner_aura = mix(max(nearby_white - core, 0.0), soft_aura, glow_softness);
	float outer_aura = mix(max(outer_white - nearby_white, 0.0), soft_aura * 0.6, glow_softness);
	float inner_outline = mix(max(nearby_silhouette - silhouette, 0.0), soft_edge, glow_softness);
	float outer_outline = mix(max(outer_silhouette - nearby_silhouette, 0.0), soft_edge * 0.6, glow_softness);
	float bloom_field = max(max(bloom_white - core, 0.0), max(bloom_silhouette - silhouette, 0.0));

	// The overlay is a single quad, so the body override, the accent override
	// and the aura have to be composited here rather than by the blender.
	float tint_gate = max(night_factor, daylight_tint);

	vec4 base_colour = texture(sprite_texture, clamp(UV, vec2(0.0), vec2(1.0)));
	float base_luminance = dot(base_colour.rgb, vec3(0.2126, 0.7152, 0.0722));
	// The body art occupies a very narrow luminance band (measured p1..p99 =
	// 0.010..0.430, with half of it sitting on one flat value). Scaling that band
	// linearly compresses the whole figure into a few percent of output range and
	// a bright dye reads as one grey blob, so normalise the band first. The sqrt
	// lifts the heavily bottom-skewed midtones; body_depth then decides how dark
	// the separators between hood, arms and legs stay. The multiplier never
	// exceeds 1.0, or a saturated dye would clip per channel towards white.
	float body_shade = sqrt(clamp((base_luminance - BODY_LUM_MIN) / (BODY_LUM_MAX - BODY_LUM_MIN), 0.0, 1.0));
	vec3 body_rgb = body_colour * mix(clamp(body_depth, 0.0, 1.0), 1.0, body_shade);

	// Coverage over the accent AND its antialiased rim. Covering only the fully
	// masked core leaves the rim carrying the sprite's own grey, which fringes a
	// saturated accent back towards white.
	float base_darkest = min(base_colour.r, min(base_colour.g, base_colour.b));
	float accent_reach = base_colour.a * smoothstep(white_threshold - 0.28, white_threshold + WHITE_RAMP, base_darkest);
	float rift_alpha = accent_reach * core_tint * tint_gate;
	// Full colour on the core, a darkened version on the rim, so the edge falls
	// off in the accent's own hue instead of through grey. The accent never
	// exceeds unity: clipping the bright channels is what drains the hue.
	vec3 rift_rgb = glow_colour * (0.30 + 0.70 * core) * (0.55 + 0.39 * glow_pulse);
	float body_alpha = silhouette * (1.0 - accent_reach) * body_tint * tint_gate;

	// Brightness rides on alpha, never on the colour. Scaling the colour past
	// unity clips the bright channels first and drags a saturated pick towards
	// white, which is precisely the wash-out the colour control must avoid.
	float aura_shape = max(inner_aura * 0.46 + outer_aura * 0.18, inner_outline * 0.48 + outer_outline * 0.19)
		+ bloom_field * bloom_strength * 0.55;
	float aura_alpha = clamp(aura_shape * glow_strength * light_power * 0.45, 0.0, 1.0) * night_factor * glow_pulse;
	vec3 aura_rgb = glow_colour;

	float lower_alpha = rift_alpha + body_alpha * (1.0 - rift_alpha);
	vec3 lower_rgb = (rift_rgb * rift_alpha + body_rgb * body_alpha * (1.0 - rift_alpha)) / max(lower_alpha, 0.0001);
	float total_alpha = aura_alpha + lower_alpha * (1.0 - aura_alpha);
	vec3 total_rgb = (aura_rgb * aura_alpha + lower_rgb * lower_alpha * (1.0 - aura_alpha)) / max(total_alpha, 0.0001);
	if (total_alpha < 0.008) {
		discard;
	}
	// `unshaded` writes ALBEDO straight to the framebuffer and never reads
	// EMISSION, so the intensity has to ride on the albedo to be visible at all.
	// EMISSION stays for the bloom pass of renderers that do run one.
	ALBEDO = total_rgb;
	EMISSION = total_rgb;
	ALPHA = total_alpha;
	// Same depth rule as the player sprite, still just in front of it.
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, camera_depth_bias);
}
