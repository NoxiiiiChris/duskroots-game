shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Natural rock cliff walls (A4.7, rebuilt 2026-09-29 after the user's
// references). TerrainCliffRelief builds the rock (TerrainCliffRock: columns
// of blocks with bevels and ridges, caps, crevices; the rim fringe; a backing
// face) and marks every face as cap, face, fringe or backing; this shader
// paints it in stepped tones:
//   face    lit, mid or dark by its normal against the sun's azimuth plus its
//           tilt toward the sky (user 2026-09-29: sides turned away from the
//           sun stay dark; the sun comes from the screen's top left, so walls
//           on the left of the view read lit, fronts mid, walls on the right
//           dark; its elevation only changes the ground-like lighting); a
//           light texel line under a cap's front edge, shade under an
//           overhang, a dark crevice line at the column joints, sparse grain
//           and cracks, a darker foot
//   cap     the rock's cap tone; many carry the ground above (grass, snow,
//           sand, moss in the tops' base texels)
//   ledge   a wide cap or one on the rim: the terrace's own ground carried
//           out (TerrainCliffRelief.GROUND), its front row shaded
//   fringe  the top's base texels continued over the rim and hanging down
//           in blades or lumps, so top and rim meet without a line (the
//           tops' overlay motifs and biome blends are not continued)
//   backing the dark face behind the rock (closes gaps between columns)
// All of it is lit like flat ground (NORMAL = up), so day, night and the moon
// tint it like the tops; sun shadows fall on the ground only.
// Inputs (TerrainCliffRelief): UV.x = code * CODE + 0.5 + texels below the
// face's top edge (caps: tops' rows behind their front edge; the fringe:
// below its top), UV.y = random * CODE + 0.5 + texels to the column joint,
// UV2 = (metres above the wall foot, overhang depth above in metres), COLOR
// = the top's tint and level shade; code = kind + KIND_CODE * rock set +
// SET_CODE * cover set (TerrainCliffRelief ROCK_CODE, COVER_CODE).
#include "res://art/shaders/world/cutaway.gdshaderinc"
#include "res://art/shaders/world/cave_memory.gdshaderinc"
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/terrain_moss.gdshaderinc"
#include "res://scripts/world/terrain_stone_moss.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_light.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_wet.gdshaderinc"

// Face kinds (TerrainCliffRelief enum) and the code layout.
const int KIND_CAP = 0;
const int KIND_FACE = 1;
const int KIND_FRINGE = 2;
const int KIND_BACKING = 3;
const int KIND_LEDGE = 4;
const float CODE = 256.0;
const int KIND_CODE = 8;
const int SET_CODE = 64;
// Tones per rock set (TerrainCliffRelief.ROCK_TONES rows) and their order.
const int TONES = 5;
const int TONE_CAP = 0;
const int TONE_LIT = 1;
const int TONE_MID = 2;
const int TONE_DARK = 3;
const int TONE_DEEP = 4;
// Fringe styles (TerrainCliffRelief.FRINGE_STYLE).
const int FRINGE_BLADES = 1;
// Hash salts of the per-texel and per-block choices.
const int SALT_FOOT = 3;
const int SALT_CLUMP = 5;
const int SALT_COVER = 7;
const int SALT_BLADE = 9;
const int SALT_CRACK = 13;
const int SALT_CRACK_START = 29;
const int SALT_CRACK_LENGTH = 31;
const int SALT_LIP = 37;
// Offsets (noise units) that keep the value-noise fields independent.
const vec2 PATCH_SHIFT = vec2(41.3, 17.9);
const vec2 GRAIN_SHIFT = vec2(47.1, 83.3);
const vec2 ROCK_MACRO_SHIFT = vec2(43.7, 61.1);
// Keeps the sun's azimuth defined when it stands straight overhead.
const float AZIMUTH_GUARD = 0.00001;

// Direction toward the sun (or the moon); App.apply_atmosphere sets it.
global uniform vec3 sun_direction;
// Linear rock palettes: 7 sets x TONES (cap, lit, mid, dark, deep).
uniform vec3 rock_tones[35];
// The cover set of the ash fields' ground (TerrainCliffRelief.ASH_COVER):
// the stone tile in grey, without its moss.
uniform int ash_cover;
// The tops' atlas (TerrainPresenter) and per cover set its slot, a shade,
// the share of caps it covers and its fringe (0 none, 1 blades, 2 lumps).
uniform sampler2D base_atlas : source_color, filter_nearest, repeat_disable;
uniform float atlas_slots = 7.0;
uniform float tile_metres = 8.0;
uniform int cover_slot[10];
uniform float cover_shade[10];
uniform float cover_chance[10];
uniform int fringe_style[10];
// Sun tones: facing = the normal's horizontal part against the sun's azimuth
// plus tilt_gain times its tilt toward the sky; lit above lit_from, mid
// above mid_from, else dark.
uniform float tilt_gain = 2.0;
uniform float lit_from = -0.3;
uniform float mid_from = -0.8;
// Fringe: metres it reaches above the rim (over the top's edge band); blades
// clump over clump_texels, the clump adds up to clump_reach rows and each
// column up to blade_max - 1 more; lumps reach 1 + lump_max rows; how dark
// blade tips and cover edges are.
uniform float fringe_up = 0.1;
uniform float clump_texels = 3.0;
uniform float clump_reach = 2.0;
uniform float blade_max = 5.0;
uniform float lump_max = 3.0;
uniform float tip_shade = 0.55;
// Shade under an overhang: rows per metre of overhang, at most overhang_max,
// from overhang_min metres on.
uniform float overhang_rows = 20.0;
uniform float overhang_max = 3.0;
uniform float overhang_min = 0.005;
// Foot shade (m above the foot) with a ragged top (texels).
uniform float foot_metres = 0.3;
uniform float foot_ragged = 3.0;
// Vertical cracks: share of texel columns per block, start (plus up to
// crack_spread) and length range (texels).
uniform float crack_share = 0.06;
uniform float crack_start = 3.0;
uniform float crack_spread = 8.0;
uniform float crack_min = 3.0;
uniform float crack_max = 12.0;
// Cover on a cap starts cover_lip rows (plus up to lip_spread) behind its
// front edge; it gathers in patches: value noise over patch_metres,
// patch_weight of it against the block's own chance.
uniform float cover_lip = 1.0;
uniform float lip_spread = 2.0;
uniform float patch_metres = 2.5;
uniform float patch_weight = 0.7;
// Rock grain: sparse clusters of about grain_texels one tone darker above
// grain_dark or lighter below grain_light (value noise), so faces are not
// flat fills yet stay calm.
uniform float grain_texels = 4.0;
uniform float grain_dark = 0.84;
uniform float grain_light = 0.14;
// Rock macro tone: value noise over rock_macro_metres of the wall, three steps.
uniform float rock_macro_metres = 9.0;
uniform float rock_macro_strength = 0.06;

varying vec3 world_pos;
varying vec3 face_normal;

// Hashed value in 0..1 of two integers (the tops' hash).
float cliff_unit(int a, int b) {
	return terrain_hash(vec2(float(a), float(b)));
}

// The top's own base colour at ground point `point` in cover set `cover`
// (with the stone moss, as the top paints it).
vec3 top_colour(vec2 point, int cover, vec3 tint) {
	vec2 centre;
	vec2 ground;
	vec2 px = terrain_texel(point, centre, ground);
	vec3 base = texture(base_atlas, terrain_atlas_uv(cover_slot[cover], centre / tile_metres, atlas_slots)).rgb;
	if (cover == ash_cover) base = vec3(dot(base, vec3(0.299, 0.587, 0.114)));
	else if (cover_slot[cover] == moss_slot) base = terrain_stone_moss(base, px, ground);
	return base * tint * cover_shade[cover] * terrain_macro(ground);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	if (CUTAWAY_APPLIES && cutaway_discards(world_pos, FRAGCOORD.xy)) discard;
	float code_f = floor(UV.x / CODE);
	float edge = UV.x - code_f * CODE - 0.5;
	float row = floor(edge);
	float random_f = floor(UV.y / CODE);
	float joint = floor(UV.y - random_f * CODE - 0.5);
	int code = int(code_f + 0.5);
	int kind = code % KIND_CODE;
	int rock = (code % SET_CODE) / KIND_CODE;
	int cover = code / SET_CODE;
	int block = int(random_f + 0.5);
	int column = terrain_column(world_pos.xz);
	vec3 colour;
	if (kind == KIND_FRINGE) {
		// The top continued: the ground point at the rim's height that shows
		// at this pixel (along the view ray), in the top's texel grid.
		float lift = edge / TERRAIN_TEXELS - fringe_up;
		vec2 centre;
		vec2 ground;
		vec2 texel = terrain_texel(world_pos.xz + vec2(lift), centre, ground);
		vec2 rim_centre;
		vec2 rim_ground;
		vec2 rim = terrain_texel(world_pos.xz, rim_centre, rim_ground);
		float below = texel.y - rim.y;
		float clump = terrain_value_noise(vec2(texel.x / clump_texels, float(SALT_CLUMP)));
		float jitter = cliff_unit(int(texel.x), SALT_BLADE);
		float reach = fringe_style[cover] == FRINGE_BLADES ? floor(clump * clump_reach + jitter * (blade_max - 1.0)) : floor(1.0 + clump * lump_max);
		if (below >= reach) discard;
		colour = top_colour(world_pos.xz + vec2(lift), cover, COLOR.rgb);
		if (below >= 0.0 && below >= reach - 1.0) colour *= tip_shade;
	} else if (kind == KIND_LEDGE) {
		// The ground of the terrace above, carried out onto the ledge; its
		// front edge row is shaded like a fringe tip.
		colour = top_colour(world_pos.xz, cover, COLOR.rgb);
		if (row < 1.0) colour *= tip_shade;
	} else if (kind == KIND_BACKING) {
		colour = rock_tones[rock * TONES + TONE_DEEP];
	} else {
		int step = TONE_CAP;
		bool covered = false;
		if (kind == KIND_CAP) {
			float lip = cover_lip + floor(cliff_unit(column, block + SALT_LIP) * lip_spread);
			float patch = terrain_value_noise(world_pos.xz / patch_metres + PATCH_SHIFT) * patch_weight + cliff_unit(block, SALT_COVER) * (1.0 - patch_weight);
			covered = cover > 0 && patch < cover_chance[cover] && row >= lip;
			if (covered) {
				colour = top_colour(world_pos.xz, cover, COLOR.rgb);
				if (row < lip + 1.0) colour *= tip_shade;
			}
		} else if (kind == KIND_FACE) {
			// The face against the sun, in steps.
			vec3 n = normalize(face_normal);
			vec2 sun = normalize(sun_direction.xz + vec2(AZIMUTH_GUARD, 0.0));
			float facing = dot(n.xz, sun) + n.y * tilt_gain;
			step = facing > lit_from ? TONE_LIT : (facing > mid_from ? TONE_MID : TONE_DARK);
			float grain = terrain_value_noise(vec2(float(column), floor(world_pos.y * TERRAIN_TEXELS)) / grain_texels + GRAIN_SHIFT);
			if (grain > grain_dark) step = min(step + 1, TONE_DARK);
			else if (grain < grain_light) step = max(step - 1, TONE_LIT);
			float shaded = min(overhang_max, ceil(UV2.y * overhang_rows));
			if (UV2.y > overhang_min && row < shaded) step = TONE_DEEP;
			else if (row < 1.0) step = max(step - 1, TONE_CAP);
			else if (cliff_unit(column, block + SALT_CRACK) < crack_share) {
				float start = crack_start + floor(cliff_unit(column, block + SALT_CRACK_START) * crack_spread);
				float length = crack_min + floor(cliff_unit(column, block + SALT_CRACK_LENGTH) * (crack_max - crack_min));
				if (row >= start && row < start + length) step = min(step + 1, TONE_DEEP);
			}
			if (joint < 1.0) step = TONE_DEEP;
		}
		float foot = UV2.x * TERRAIN_TEXELS + floor(cliff_unit(column, SALT_FOOT) * foot_ragged);
		if (!covered && foot < foot_metres * TERRAIN_TEXELS) step = min(step + 1, TONE_DEEP);
		if (!covered) {
			float n = terrain_value_noise(vec2(world_pos.x - world_pos.z, world_pos.y) / rock_macro_metres + ROCK_MACRO_SHIFT);
			colour = rock_tones[rock * TONES + step] * terrain_steps(n, rock_macro_strength);
		}
	}
	// Look probe (visual-finish.md §16.11): wet rock; nothing while its
	// switches are off.
	colour = dr_probe_wet_tone(colour);
	ALBEDO = colour;
	EMISSION = cave_memory_emission(colour, world_pos.xz, FRAGCOORD.xy);
	ROUGHNESS = dr_probe_wet_roughness(1.0);
	METALLIC = 0.0;
	SPECULAR = dr_probe_wet_specular(0.0);
	// Lit like the flat ground around it (stylised wall light).
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void light() {
	DR_PROBE_LIGHT(world_pos.xz, dr_probe_wet_specular(0.0), false)
}
