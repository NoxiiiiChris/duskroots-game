// Look probe (visual-finish.md §16.3 item 10, §16.11): a rim light from a
// sprite's silhouette, for figures, creatures and props without normal
// maps. A texel is rim where its neighbour one step toward the light (on
// screen, the light's direction rounded to the eight pixel directions) is
// empty: a line of whole texels on the side facing the light. Off while
// probe_rim is zero. Set by the look (LookProbeLook, LookProbeCaveLook):
//   probe_rim: x the rim's strength on figures and creatures, y on props,
//     z its width (texels), w the sun or moon's share of it (local lights:
//     full).

global uniform vec4 probe_rim;

// sin(22.5 deg): a light's screen direction rounds to the nearest of eight.
const float RIM_OCTANT = 0.38268343;
// At most this many texels of rim.
const int RIM_MAX_TEXELS = 3;

// 1 where texel `uv` of `tex` (`texels` its size; `mirrored` read right to
// left) is opaque and has an empty texel within the rim's width toward a
// light whose view-space direction is `light`; else 0.
float dr_probe_rim_edge(sampler2D tex, vec2 uv, vec2 texels, bool mirrored, vec3 light) {
	vec2 d = light.xy;
	if (dot(d, d) < 1e-6) return 0.0;
	d = normalize(d);
	vec2 step_px = vec2(sign(d.x) * step(RIM_OCTANT, abs(d.x)), sign(d.y) * step(RIM_OCTANT, abs(d.y)));
	// Texture rows run down the screen; a mirrored sprite reads its columns backwards.
	vec2 step_uv = vec2(mirrored ? -step_px.x : step_px.x, -step_px.y) / texels;
	int width = clamp(int(probe_rim.z + 0.5), 1, RIM_MAX_TEXELS);
	for (int i = 1; i <= RIM_MAX_TEXELS; i++) {
		if (i > width) break;
		vec2 next = uv + step_uv * float(i);
		if (next.x < 0.0 || next.y < 0.0 || next.x > 1.0 || next.y > 1.0) return 1.0;
		if (texture(tex, next).a < 0.5) return 1.0;
	}
	return 0.0;
}

// The rim's light (a SPECULAR_LIGHT term) for one light: `share` the
// strength (probe_rim.x or .y), `edge` from dr_probe_rim_edge, `colour` the
// light's LIGHT_COLOR, `att` its attenuation.
vec3 dr_probe_rim(float share, float edge, vec3 colour, float att, bool directional) {
	if (share <= 0.0 || edge <= 0.0) return vec3(0.0);
	return colour * att * share * edge * (directional ? probe_rim.w : 1.0) / PI;
}
