// A4.8 cave discovery (user 2026-10-01, 2026-10-09): ground the player has
// seen stays visible as a weak, cold, desaturated grey once the light has
// left it; what was never seen stays black. `cave_memory` is the open cave's
// raster of seen ground (CaveMemory: red 0 never .. 1 in the light's core)
// lying at `cave_memory_rect` (x, y: its low corner on the ground in m;
// z, w: one over its extent in m; off while z is 0). Remembered ground emits
// `cave_memory_glow` of its own grey, so its drawing stays readable; the
// memory's soft rim is cut into steps by the views' screen raster (2x2 pixel
// cells, as the Riss-Sog). An emission term because the Compatibility
// renderer limits the lights per mesh. Set by CaveMemory.show.
global uniform sampler2D cave_memory : filter_linear, repeat_disable;
global uniform vec4 cave_memory_rect;
global uniform float cave_memory_glow;
// The remembered grey's cold cast, and the steps its rim thins out in.
const vec3 CAVE_MEMORY_TONE = vec3(0.78, 0.9, 1.0);
const float CAVE_MEMORY_STEPS = 3.0;

// The emission of remembered ground at `ground` (world x, z) drawn with
// `albedo` (frag: FRAGCOORD.xy).
vec3 cave_memory_emission(vec3 albedo, vec2 ground, vec2 frag) {
	if (cave_memory_rect.z <= 0.0 || cave_memory_glow <= 0.0) return vec3(0.0);
	float seen = texture(cave_memory, (ground - cave_memory_rect.xy) * cave_memory_rect.zw).r;
	vec2 cell = floor(frag * 0.5);
	float threshold = fract(cell.x * 0.5 + cell.y * cell.y * 0.75);
	float level = floor(seen * CAVE_MEMORY_STEPS + threshold * 0.999) / CAVE_MEMORY_STEPS;
	float grey = dot(albedo, vec3(0.299, 0.587, 0.114));
	return CAVE_MEMORY_TONE * grey * cave_memory_glow * level;
}
