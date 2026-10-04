// The fill animation of edit water (WaterFill, A4.8): the water, stream and
// lava shaders include it; only a chunk's copy made for the animation sets
// fill_active. fill_mask holds the chunk's fresh 0.5 m columns: r = when
// the water reaches the column (share of fill_max_delay s), g = how far it
// rises there (share of fill_max_rise m), b = 1 on a fresh column. A column
// rises over fill_rise_seconds from then and dithers in over the first
// 1 / fill_reveal of that. With fill_drain the copy shows only the masked
// columns of an old surface and runs backwards: they sink and thin out.
// Include after terrain_texel.gdshaderinc.

uniform bool fill_active = false;
uniform bool fill_drain = false;
uniform sampler2D fill_mask : filter_nearest, repeat_disable;
uniform vec2 fill_origin = vec2(0.0);
uniform float fill_metres = 16.0;
uniform float fill_time = 0.0;
uniform float fill_max_delay = 1.0;
uniform float fill_max_rise = 16.0;
uniform float fill_rise_seconds = 0.6;
uniform float fill_reveal = 3.0;

// How far the water at ground point p has risen (0 not reached .. 1 done)
// and the height (m) it rises by; (1, 0) where nothing fills.
vec2 water_fill(vec2 p) {
	if (!fill_active) return vec2(1.0, 0.0);
	vec2 uv = (p - fill_origin) / fill_metres;
	bool inside = uv.x >= 0.0 && uv.y >= 0.0 && uv.x < 1.0 && uv.y < 1.0;
	vec4 mask = inside ? texture(fill_mask, uv) : vec4(0.0);
	if (mask.b < 0.5) return vec2(fill_drain ? 0.0 : 1.0, 0.0);
	float run = clamp((fill_time - mask.r * fill_max_delay) / fill_rise_seconds, 0.0, 1.0);
	return vec2(fill_drain ? 1.0 - run : run, mask.g * fill_max_rise);
}

// The height (m) a vertex at ground point p still lies below its surface.
float water_fill_sink(vec2 p) {
	vec2 fill = water_fill(p);
	return fill.y * (1.0 - fill.x);
}

// Whether the world texel `px` (per_metre texels per metre) of the water is
// not shown yet.
bool water_fill_hidden(vec2 px, float per_metre) {
	float shown = water_fill((px + 0.5) / per_metre).x * fill_reveal;
	return shown < 1.0 && bayer4(px) >= shown;
}
