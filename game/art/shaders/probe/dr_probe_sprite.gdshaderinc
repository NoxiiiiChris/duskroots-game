// Look probe (visual-finish.md §16.11): what the probe adds to a prop
// sprite's light (world_prop_wind.gdshader): the silhouette's rim light
// (dr_probe_rim), stepped glints on wet stone and crystals
// (dr_probe_glint) and the light water throws back onto what stands at its
// edge (dr_probe_caustics). Nothing while the probe's globals are off.
// Include after dr_probe_light.gdshaderinc.
#include "res://art/shaders/probe/dr_probe_rim.gdshaderinc"
#include "res://art/shaders/probe/dr_probe_glint.gdshaderinc"

// A texel's glint share: crystal texels and every texel of a material
// marked as a crystal (`stone` 2) take the crystals' strength; the rest of
// a material marked as stone (`stone` 1) takes the wet stone's, where the
// texel is grey enough to be stone (moss and lichen stay matt).
const vec2 STONE_SATURATION = vec2(0.15, 0.4);
const float CRYSTAL_MARK = 2.0;

float dr_probe_texel_glint(vec3 texel, bool crystal, float stone) {
	if (crystal || stone >= CRYSTAL_MARK) return probe_glint.y;
	if (stone <= 0.0 || probe_glint.x <= 0.0) return 0.0;
	float top = max(texel.r, max(texel.g, texel.b));
	float saturation = top > 0.0 ? (top - min(texel.r, min(texel.g, texel.b))) / top : 0.0;
	return stone * probe_glint.x * (1.0 - smoothstep(STONE_SATURATION.x, STONE_SATURATION.y, saturation));
}

// How a texel glints: 1 a wet stone's facet mirroring the light
// (dr_probe_glint), 0 a crystal's glitter (dr_probe_glitter).
float dr_probe_texel_facet(bool crystal, float stone) {
	return crystal || stone >= CRYSTAL_MARK ? 0.0 : 1.0;
}

// The body's addition in light(): `TEX` the sprite's texture, `TEXEL` a
// vec4 of the texel's UV, glint share and kind (dr_probe_texel_facet; set
// in fragment), `SIZE` the
// texture's size in texels, `MIRRORED` whether it is drawn mirrored, `ATT`
// the light's attenuation as the prop takes it.
#define DR_PROBE_SPRITE_LIGHT(TEX, TEXEL, SIZE, MIRRORED, ATT) \
	if (probe_rim.y > 0.0) SPECULAR_LIGHT += dr_probe_rim(probe_rim.y, dr_probe_rim_edge(TEX, TEXEL.xy, SIZE, MIRRORED, LIGHT), LIGHT_COLOR, ATT, LIGHT_IS_DIRECTIONAL); \
	if (TEXEL.z > 0.0) SPECULAR_LIGHT += LIGHT_COLOR * ATT * TEXEL.z * (TEXEL.w > 0.5 ? dr_probe_glint(floor(TEXEL.xy * SIZE), NORMAL, LIGHT, VIEW, TIME, 1.0) : dr_probe_glitter(floor(TEXEL.xy * SIZE), LIGHT, TIME)); \
	if (probe_water.x > 0.0) DIFFUSE_LIGHT += LIGHT_COLOR * ATT * dr_probe_caustics(dr_probe_world(SCREEN_UV, FRAGCOORD.z, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX)).y / PI;
