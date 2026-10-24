// Look probe (visual-finish.md §16.6 R5, §16.11): stepped pixel glints on
// wet stone, crystals, ice and the rift's core. Each texel has a facet of
// its own (its surface normal tilted by a hash of the texel); where a
// facet mirrors a light into the view the texel flashes whole, so the
// glints wander from texel to texel as the light or the view moves, and a
// share of them blinks off at each of the world's 100 ms beats (the
// twinkle). Off while probe_glint is zero.
// Set by the look:
//   probe_glint: x the strength on wet stone (the look sets it with the
//     wetness, 0 when dry), y on crystals, z on ice, w on the rift's core.
//   probe_glint_shape: x the facets' tilt, y how tightly a facet must face
//     (the highlight's power), z the share of a highlight that makes a
//     glint, w the share of glints dark at each beat (the twinkle; the rift
//     core's sparkle, which no light makes, lights a quarter of that share
//     of its opening's texels).

global uniform vec4 probe_glint;
global uniform vec4 probe_glint_shape;

// The world's beat (s); the rift's sparkles light this share of the
// twinkle's share of its opening's texels at each beat.
const float GLINT_BEAT = 0.1;
const float SPARKLE_SHARE = 0.25;
// Glitter: the light's screen direction in this many steps per axis; this
// share of the cut's remainder of the texels flashes.
const float GLITTER_STEPS = 4.0;
const float GLITTER_SHARE = 0.25;

vec2 dr_probe_glint_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// A glint (0 or 1) of texel `px` (whole texel coordinates) with surface
// normal `normal` toward a light at view-space direction `light`, seen
// along `view`; `time` the clock (s) for the twinkle; `rough` scales the
// facets' tilt (a crystal's many faces: more).
float dr_probe_glint(vec2 px, vec3 normal, vec3 light, vec3 view, float time, float rough) {
	vec2 h = dr_probe_glint_hash(px);
	vec3 facet = normalize(normal + vec3(h.x - 0.5, h.y - 0.5, 0.0) * probe_glint_shape.x * rough);
	float facing = pow(clamp(dot(reflect(-light, facet), view), 0.0, 1.0), probe_glint_shape.y);
	float beat = floor(time / GLINT_BEAT);
	float twinkle = dr_probe_glint_hash(px + vec2(beat * 0.618, beat * 1.303)).x;
	return step(probe_glint_shape.z, facing) * step(probe_glint_shape.w, twinkle);
}

// A glint (0 or 1) of a sprite's texel `px` with no surface of its own to
// mirror a light (a crystal's many faces drawn flat): a share of its texels
// flashes (the cut's), another set for each step of the light's direction
// `light` on screen, so the glints jump as the light moves; the twinkle as
// dr_probe_glint's.
float dr_probe_glitter(vec2 px, vec3 light, float time) {
	vec2 turn = floor((light.xy * 0.5 + 0.5) * GLITTER_STEPS);
	float pick = dr_probe_glint_hash(px + turn * 31.7).x;
	float beat = floor(time / GLINT_BEAT);
	float twinkle = dr_probe_glint_hash(px + vec2(beat * 0.618, beat * 1.303)).x;
	return step(1.0 - (1.0 - probe_glint_shape.z) * GLITTER_SHARE, pick) * step(probe_glint_shape.w, twinkle);
}

// A sparkle (0 or 1) of texel `px` at this beat of `time`: the twinkle's
// share of the texels (probe_glint_shape.w), another set every beat. For
// what glows by itself and catches no light (the rift's core).
float dr_probe_sparkle(vec2 px, float time) {
	float beat = floor(time / GLINT_BEAT);
	return step(1.0 - probe_glint_shape.w * SPARKLE_SHARE, dr_probe_glint_hash(px + vec2(beat * 1.618, beat * 0.707)).y);
}
