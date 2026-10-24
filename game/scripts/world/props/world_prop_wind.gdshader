shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://scripts/world/wind_gusts.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_sprite.gdshaderinc"
// Upright (Y-billboard) pixel-art prop with wind sway. Geometry never bends:
// each texel row is shifted by a whole number of texels, more towards the
// top (trunks stay planted), on stepped time, so the sprite keeps crisp
// pixels while crowns and bushes sway. Quads carry `pad` spare texels on both
// sides for the shifted rows. The phase comes from the world position (no
// per-instance uniforms: thousands of props share few materials). Rows stand
// 1/cos(elevation) tall (WorldPropScatter.row_metres): square texels on
// screen, the sprite at its rendered size.
//
// Volume (tools/blender_pixel/props/world_props.py): an optional normal/height map
// (RGB normal, A height, 0 outside the sprite) bends the lighting normal and
// offsets the written depth. The silhouette sits on the footprint's centre
// plane and the bulge reaches its front edge, so actors in front of or behind
// the footprint sort per pixel. Lighting is quantised into a few tone steps
// so the sprite stays pixel art instead of turning into smooth gradients.

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : filter_nearest, repeat_disable;
// Crystal rocks (Blender props): masked texels are light grey in the sprite;
// they take the biome element's tint and glow softly.
uniform sampler2D crystal_tex : filter_nearest, repeat_disable;
uniform bool has_crystal = false;
uniform vec3 crystal_tint : source_color = vec3(1.0);
uniform float crystal_glow = 0.55;
// Furniture (FurnitureSprites): masked texels (lamp shade, rift crystal) keep
// their colour and glow.
uniform sampler2D glow_tex : filter_nearest, repeat_disable;
uniform bool has_glow = false;
uniform float glow_strength = 0.8;
uniform bool has_normal = false;
// 0 = flat sprite; 1 = full normal-map depth.
uniform float depth_strength = 0.0;
// Share of the normal map in the lighting. The Blender props (look C+) carry
// their light and shadow in the sprite, so they are lit like the ground they
// stand on (0); a second shading made them darker than the ground and read
// pasted on (user 2026-09-27). The normal map still sorts depth per pixel.
uniform float normal_lighting = 0.0;
// Footprint depth in metres and the centre plane's distance behind the anchor.
uniform float footprint_depth = 0.0;
uniform float plane_behind = 0.0;
// True depth (world_props.py depth_fields): the normal map alpha's range and
// the ground origin's distance behind the sprite's nearest point, metres
// along the Blender view; 0 = unknown (volume model only).
uniform float depth_metres = 0.0;
uniform float depth_origin = 0.0;
// Pixels up to this true height take their true depth, blending into the
// volume model over ground_blend_metres above it: a tree's crown keeps the
// volume model, compact props (rocks, bushes) take their true depth all
// over, so nothing growing inside them shows through.
uniform float true_depth_metres = 1.0;
// Test aid (tests/capture_cover_props.gd): >= 0 draws pixels whose true
// point lies at most this high above the ground flat red, the rest blue.
uniform float debug_ground = -1.0;
uniform float tex_width = 32.0;
uniform float tex_height = 32.0;
uniform float pad = 4.0;
// The wind (wind_gusts.gdshaderinc: its strength follows the weather, and a
// gust band bends the prop a step further with it, as it bends the cover).
uniform float max_sway_px = 3.0;
uniform float step_fps = 8.0;
uniform float sway = 1.0;
// A gust adds this share of the prop's sway.
uniform float gust_share = 0.5;
// Water plants (user 2026-10-08: props answer the water): a plant under
// water (swell 1) wiggles slowly with the water instead of the wind, along
// its whole height; a plant standing in running water (flow 1: a brook, a
// river's current) sways twice as fast.
uniform float swell = 0.0;
uniform float swell_rate = 0.9;
uniform float flow = 0.0;
// Shakes (WorldPropScatter.shake: a blow struck the ground nearby): x, z,
// start time (s, the clock of prop_shake_now) and radius (m; 0 = unused). A
// prop inside one rocks for shake_seconds, harder the nearer it stands, in
// whole texels like the wind; stiff props (rocks) tremble by stiff_share of
// it. A touch (WorldPropScatter.touch: a body brushed the prop or ran into
// it) is a shake of the prop's own spot with a kick: the prop swings out
// that way first (positive: towards the screen's right) by the kick's
// share, then back and forth.
uniform vec4 shakes[16];
uniform float shake_kicks[16];
global uniform float prop_shake_now;
uniform float shake_seconds = 1.2;
uniform float shake_hz = 5.0;
uniform float shake_px = 4.0;
uniform float stiff_share = 0.3;
uniform bool mirrored = false;
// Look probe (visual-finish.md §16.11): 1 on stone props, whose grey texels
// glint when wet, 2 on crystal props, which glitter all over
// (dr_probe_sprite.gdshaderinc); 0 everywhere else.
uniform float probe_stone = 0.0;
// Yaw of the (fixed) game camera, CardinalFacing.SCREEN_YAW. The quad faces
// this yaw in EVERY pass: a view-derived billboard would turn toward the sun
// in the shadow pass and shade half of its own visible sprite.
uniform float view_yaw = 0.7853982;
// Upright sprites are lit like the ground they stand on (mostly up, a little
// toward the viewer), so a sun behind the view never blackens them.
uniform float face_tilt = 0.45;
// Shadow passes render from the light, whose view axis differs from the
// camera's. There the caster is sheared along the light ray in proportion to
// height: the shadow on the ground is unchanged and stays attached at the
// foot, while the caster no longer coincides with the visible sprite (no
// self-shadowed half, no acne stripes).
uniform vec3 camera_back = vec3(0.57735, 0.57735, 0.57735);
uniform float caster_shear = 0.25;
// The depth bulge fades in over this height so the bottom rows meet the
// ground exactly instead of sinking behind it.
uniform float ground_blend_metres = 0.35;
// Rows below the anchor sit this far (view depth, m) in front of the ground
// point on their own view ray: in front of the contact shadow (0.03 above
// the ground = 0.052) and ground decals, behind the grass rim tufts
// (GroundCoverProps.RIM_BIAS) and nests (props stand on level ground only,
// GeneratedWorld.is_open_ground).
uniform float base_clearance = 0.08;
uniform float light_steps = 4.0;
varying float phase;
varying float shake;
varying vec3 lit_normal;
varying vec3 right_axis;
varying vec3 facing_axis;
varying float local_height;
// The look probe's texel (UV, glint share, glint kind) for light().
varying vec4 probe_texel;

void vertex() {
	vec3 right = vec3(cos(view_yaw), 0.0, -sin(view_yaw));
	vec3 facing = vec3(sin(view_yaw), 0.0, cos(view_yaw));
	local_height = VERTEX.y;
	vec3 view_back = normalize(INV_VIEW_MATRIX[2].xyz);
	if (dot(view_back, camera_back) < 0.999) {
		vec3 shift = -view_back * caster_shear * max(VERTEX.y, 0.0);
		VERTEX += vec3(dot(shift, right), shift.y, dot(shift, facing));
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right, 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(facing, 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	lit_normal = normalize(vec3(0.0, 1.0, 0.0) + facing * face_tilt);
	right_axis = right;
	facing_axis = facing;
	phase = dot(NODE_POSITION_WORLD.xz, vec2(0.37, 0.23));
	shake = 0.0;
	for (int i = 0; i < 16; i++) {
		vec4 s = shakes[i];
		if (s.w <= 0.0) continue;
		float age = floor((prop_shake_now - s.z) * step_fps) / step_fps;
		if (age < 0.0 || age >= shake_seconds) continue;
		float dist = distance(NODE_POSITION_WORLD.xz, s.xy);
		if (dist >= s.w) continue;
		float kick = shake_kicks[i];
		float swing = kick == 0.0 ? sin(age * shake_hz * 6.2831853 + phase) : kick * cos(age * shake_hz * 6.2831853);
		shake += (1.0 - dist / s.w) * (1.0 - age / shake_seconds) * swing;
	}
}

void fragment() {
	// A prop standing in the depth view's dithered ground dithers whole.
	if (cutaway_view_discards(NODE_POSITION_WORLD, FRAGCOORD.xy)) discard;
	float padded = tex_width + 2.0 * pad;
	float tx = floor(UV.x * padded) - pad;
	float ty = floor(UV.y * tex_height);
	float t = floor(TIME * step_fps) / step_fps;
	float rate = 1.0 + flow;
	float wave = 0.65 * sin(t * 1.3 * rate + phase) + 0.35 * sin(t * 2.9 * rate + phase * 1.7);
	// 0 at the bottom row, 1 at the top row.
	float up = 1.0 - (ty + 0.5) / tex_height;
	// In the air the weather's wind and its gusts move the prop, under water the swell.
	float gust = wind_gust(NODE_POSITION_WORLD.xz, t, 0.0) * wind_side(right_axis.xz);
	float moved = mix((wave + gust * gust_share) * world_wind * pow(up, 1.8), sin(t * swell_rate + phase) * pow(up, 1.1), swell);
	// Never beyond the quad's spare texels (wind and a shake together).
	float shift = clamp(floor(moved * sway * max_sway_px + shake * shake_px * max(sway, stiff_share) * pow(up, 1.2) + 0.5), -pad, pad);
	float sx = tx - shift;
	if (mirrored) sx = tex_width - 1.0 - sx;
	if (sx < 0.0 || sx >= tex_width) discard;
	vec2 texel_uv = vec2((sx + 0.5) / tex_width, (ty + 0.5) / tex_height);
	vec4 texel = texture(albedo_tex, texel_uv);
	if (texel.a < 0.5) discard;
	ALBEDO = texel.rgb;
	bool crystal = has_crystal && texture(crystal_tex, texel_uv).r > 0.5;
	probe_texel = vec4(texel_uv, dr_probe_texel_glint(texel.rgb, crystal, probe_stone), dr_probe_texel_facet(crystal, probe_stone));
	if (crystal) {
		float grey = dot(texel.rgb, vec3(0.3, 0.59, 0.11));
		ALBEDO = crystal_tint * (0.35 + 1.1 * grey);
		EMISSION = crystal_tint * grey * crystal_glow;
	}
	if (has_glow && texture(glow_tex, texel_uv).r > 0.5) EMISSION = texel.rgb * glow_strength;
	vec3 world_normal = lit_normal;
	float toward = 0.0;
	float view_depth = 0.0;
	if (has_normal && depth_strength > 0.0) {
		vec4 packed = texture(normal_tex, texel_uv);
		view_depth = packed.a;
		vec3 n = packed.rgb * 2.0 - 1.0;
		if (mirrored) n.x = -n.x;
		// Tangent space: x = sprite right, y = up, z = toward the viewer.
		vec3 bent = normalize(right_axis * n.x + vec3(0.0, 1.0, 0.0) * n.y + facing_axis * n.z);
		// Keep the ground-like base so volume never flips a sprite into shade.
		world_normal = normalize(mix(lit_normal, normalize(bent + lit_normal * 0.6), clamp(depth_strength * normal_lighting, 0.0, 1.0)));
		// Silhouette on the footprint centre plane, bulge toward the front edge.
		toward = (packed.a * 0.5 * footprint_depth - plane_behind) * clamp(depth_strength, 0.0, 1.0);
		toward *= smoothstep(0.0, ground_blend_metres, local_height);
	}
	vec3 offset = toward != 0.0 ? (VIEW_MATRIX * vec4(facing_axis * toward, 0.0)).xyz : vec3(0.0);
	// Rows below the anchor are the base in front of the stand's middle. A
	// row h below the anchor shows the ground point where its own view ray
	// meets the ground, h / back.y further along that ray (view depth), so
	// it takes that point's depth. A horizontal shift fell 0.58 m per metre
	// short, sank the base behind the terrain and cut every prop straight a
	// few pixels below the anchor (user 2026-09-28).
	vec3 view_back = normalize(INV_VIEW_MATRIX[2].xyz);
	// The lowest rows above the anchor keep the clearance too (fading out
	// over ground_blend_metres), so ground decals never cut a line into them.
	bool camera_pass = dot(view_back, camera_back) >= 0.999;
	if (local_height < ground_blend_metres && camera_pass) {
		float ground = max(-local_height, 0.0) / view_back.y;
		offset.z = max(offset.z, ground + base_clearance * (1.0 - smoothstep(0.0, ground_blend_metres, local_height)));
	}
	// Pixels take their true depth (user 2026-09-28: grass round roots and
	// bottom edges, physically correct): the alpha is the Blender view depth
	// over depth_metres, so its point lies depth_origin - (1 - a) *
	// depth_metres in front of the ground origin along the view. The quad's
	// rows stand 1/cos(elevation) tall (WorldPropScatter.row_metres), so the
	// sprite shows at its rendered size and that point lies on the pixel's
	// own view ray, local_height * back.y behind the quad. Roots lying beside
	// a trunk sit behind the anchor plane and grass in front of them covers them.
	if (camera_pass && depth_metres > 0.0 && has_normal) {
		// Outline pixels (outside the silhouette) carry no depth: they take
		// the farthest of their neighbours', the silhouette's edge (a nearer
		// bulge next to a base outline would lift it over the grass).
		if (view_depth <= 0.0) {
			vec2 step_uv = vec2(1.0 / tex_width, 1.0 / tex_height);
			view_depth = 2.0;
			for (int i = 0; i < 4; i++) {
				vec2 step_to = i == 0 ? vec2(step_uv.x, 0.0) : (i == 1 ? vec2(-step_uv.x, 0.0) : (i == 2 ? vec2(0.0, step_uv.y) : vec2(0.0, -step_uv.y)));
				float next = texture(normal_tex, texel_uv + step_to).a;
				if (next > 0.0) view_depth = min(view_depth, next);
			}
			if (view_depth > 1.0) view_depth = 0.0;
		}
		if (view_depth > 0.0) {
			float true_z = depth_origin - (1.0 - view_depth) * depth_metres - local_height * view_back.y;
			float above_ground = local_height + view_back.y * true_z;
			offset.z = mix(offset.z, true_z + base_clearance, 1.0 - smoothstep(true_depth_metres - ground_blend_metres, true_depth_metres, above_ground));
			if (debug_ground >= 0.0) {
				ALBEDO = vec3(0.0);
				EMISSION = above_ground <= debug_ground ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
			}
		}
	}
	if (offset.z != 0.0) {
		vec3 view_position = VERTEX + offset;
		vec4 clip_position = PROJECTION_MATRIX * vec4(view_position, 1.0);
		float projected_depth = clip_position.z / clip_position.w;
		// Compatibility uses -1..1 clip Z; other renderers use 0..1.
		DEPTH = CLIP_SPACE_FAR < 0.0 ? projected_depth * 0.5 + 0.5 : projected_depth;
	} else {
		DEPTH = FRAGCOORD.z;
	}
	// Baked props take exactly the ground's light (up normal, smooth Lambert).
	world_normal = normalize(mix(vec3(0.0, 1.0, 0.0), world_normal, clamp(normal_lighting, 0.0, 1.0)));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION += dr_probe_mask_emission(ALBEDO, NODE_POSITION_WORLD.xz);
}

void light() {
	// Quantised Lambert: a few hard tone steps, like hand-shaded pixel art.
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	ndl = mix(ndl, floor(ndl * light_steps + 0.5) / light_steps, step(0.001, normal_lighting));
	// Rows below the anchor are shaded at their quad position, which lies
	// under the terrain (always in its shadow); they sit on the ground in
	// front (fragment DEPTH), so the sun reaches them like that ground.
	float attenuation = (LIGHT_IS_DIRECTIONAL && local_height < 0.0) ? 1.0 : ATTENUATION;
	// Look probe (visual-finish.md §16.11): the soft islands and the light
	// mask at the prop's foot; the same light while its switches are off.
	attenuation = dr_probe_attenuation(attenuation, LIGHT_IS_DIRECTIONAL, MODEL_MATRIX[3].xz);
	DIFFUSE_LIGHT += ndl * attenuation * LIGHT_COLOR / PI;
	// The rim, the glints and the water's thrown-back light; nothing while off.
	DR_PROBE_SPRITE_LIGHT(albedo_tex, probe_texel, vec2(tex_width, tex_height), mirrored, attenuation)
}
