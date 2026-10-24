// Look probe (visual-finish.md §16.6 R2, §16.3 item 7, §16.5 W2/W3,
// §16.11): what the open water shows of the sky and the wind. Off while
// probe_sky.a and probe_paws are zero, so the water stays today's.
//   * The sky mirror (R2): water is the window to a sky the iso camera never
//     shows. The camera is orthographic, so every texel looks along the same
//     reflected ray: the sky is a layer over the water, read where that ray
//     meets it. The clouds lie on LookProbeClouds' cloud layer (the clouds
//     whose shadows cross the land), stars and the moon's or sun's disc on
//     the water's own plane (the disc where the look puts it, toward the
//     light's side, stretched into a tall oval). The ripples shift each
//     texel's sky point along the view, so the mirror breaks into rows and
//     the disc into a glitter path. A sheet lightning's flash lights the
//     clouds (probe_sky_cloud.a).
//   * Gusts (cat's paws): the world's one wind's gust bands (WorldWind
//     through wind_gusts.gdshaderinc, the bands that bend the grass) ruffle
//     the water as they cross it: darker, with less mirror and a wider
//     wobble.
// Set by LookProbeClouds and LookProbeWind:
//   probe_paws: how much a gust darkens and ruffles the water (0: none).
//   probe_sky: rgb the sky's colour in the mirror, a the mirror's share.
//   probe_sky_cloud: rgb the clouds' colour, a a flash's brightness on them.
//   probe_sky_disc: rgb the disc's colour, a its radius (m; 0 none).
//   probe_sky_at: xy where on the water the disc shows (m, ground x z), z the
//     cloud layer's height (m), w the ripples' wobble (m at full height).
//   probe_sky_stars: x the share of water texels holding a star, y their
//     light.
// Include in terrain_water.gdshader after terrain_texel.gdshaderinc,
// terrain_water_surface.gdshaderinc and dr_probe_light.gdshaderinc.
#include "res://scripts/world/wind_gusts.gdshaderinc"

global uniform float probe_paws;
global uniform vec4 probe_sky;
global uniform vec4 probe_sky_cloud;
global uniform vec4 probe_sky_disc;
global uniform vec4 probe_sky_at;
global uniform vec2 probe_sky_stars;

// How much more a gust wobbles the mirror; star cells per metre (one water
// texel); the disc's stretch along the view (its radius there is radius /
// stretch) and its soft glow (reach in radii, share); the gusts' fray
// (noise features per metre, reach in bands) and step (the world's beat).
const float SKY_GUST_WOBBLE = 2.0;
const float SKY_STARS_PER_METRE = 24.0;
const float SKY_DISC_STRETCH = 0.35;
const float SKY_DISC_GLOW = 3.0;
const float SKY_DISC_GLOW_SHARE = 0.3;
const float SKY_FRAY_SCALE = 0.35;
const float SKY_FRAY = 0.35;
// Cat's paws: patch features per metre and the noise band that ruffles.
const float SKY_PAW_SCALE = 0.45;
const vec2 SKY_PAW_EDGE = vec2(0.4, 0.62);
const float SKY_BEAT = 10.0;
// A view this flat counts as this steep.
const float SKY_LOWEST = 0.05;

// The sky at sky point `p` (a water point shifted by its ripple) for a view
// along `forward` (unit), `away` its direction on the ground.
vec3 dr_probe_sky(vec2 p, vec3 forward, vec2 away) {
	vec2 slant = forward.xz / max(-forward.y, SKY_LOWEST);
	float cloud = dr_probe_cloud(p + slant * probe_sky_at.z);
	float star = step(1.0 - probe_sky_stars.x, terrain_hash(floor(p * SKY_STARS_PER_METRE) + vec2(91.0, 17.0))) * probe_sky_stars.y;
	vec3 clear = probe_sky.rgb + vec3(star);
	if (probe_sky_disc.a > 0.0) {
		vec2 d = p - probe_sky_at.xy;
		float r = length(vec2(dot(d, vec2(away.y, -away.x)), dot(d, away) * SKY_DISC_STRETCH)) / probe_sky_disc.a;
		clear += probe_sky_disc.rgb * max(step(r, 1.0), (1.0 - smoothstep(1.0, SKY_DISC_GLOW, r)) * SKY_DISC_GLOW_SHARE);
	}
	return mix(clear, probe_sky_cloud.rgb * (1.0 + probe_sky_cloud.a), cloud);
}

// The sky mirror and the gusts on a water texel at ground point `at` with
// the water's tone `color` and opacity `alpha` (both changed in place),
// `stepped` the water's stepped time (its ripples'), `inv_view` the camera,
// `time` the clock (s). Returns the mirror's light (an EMISSION term): the
// texel shows (1 - share) of the water as it was and share of the sky.
vec3 dr_probe_water(inout vec3 color, inout float alpha, vec2 at, float stepped, mat4 inv_view, float time) {
	float gust = 0.0;
	if (probe_paws > 0.0) {
		float stepped = floor(time * SKY_BEAT) / SKY_BEAT;
		float fray = (terrain_value_noise(at * SKY_FRAY_SCALE) - 0.5) * SKY_FRAY;
		// The band breaks into patches that travel with it (cat's paws).
		vec2 along = wind_along() * world_gust.y * stepped;
		float patch = smoothstep(SKY_PAW_EDGE.x, SKY_PAW_EDGE.y, terrain_value_noise((at - along) * SKY_PAW_SCALE));
		gust = wind_gust(at, stepped, fray) * patch;
		color *= 1.0 - probe_paws * gust;
	}
	float share = probe_sky.a * (1.0 - gust * min(probe_paws * 2.0, 1.0));
	if (share <= 0.0) return vec3(0.0);
	vec3 forward = -normalize(inv_view[2].xyz);
	vec2 away = normalize(forward.xz + vec2(1e-5));
	float wobble = (water_ripple(at, stepped) - 0.5) * probe_sky_at.w * (1.0 + gust * SKY_GUST_WOBBLE);
	vec3 sky = dr_probe_sky(at + away * wobble, forward, away);
	float seen = alpha + share * (1.0 - alpha);
	color *= (1.0 - share) * alpha / max(seen, 1e-4);
	alpha = seen;
	return sky * share / max(seen, 1e-4);
}
