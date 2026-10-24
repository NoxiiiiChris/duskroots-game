// The world's wind for everything that sways (the standing ground cover,
// the props, floating leaves): its strength follows the weather (the global
// world_wind, set by DuskrootSession: 1 in clear weather, more under clouds
// and in rain; world_rain is 1 while it rains), and gust bands travel with
// it (gust_dir) over the ground, the same bands for all of them.
// Look probe (visual-finish.md §16.11): while probe_wind.w is set, its one
// shared direction and gust bands stand in for the material's own.
#include "res://art/shaders/probe/dr_probe_wind.gdshaderinc"
global uniform float world_wind;
global uniform float world_rain;
uniform vec2 gust_dir = vec2(0.94, 0.33);
uniform float gust_metres = 11.0;
uniform float gust_speed = 2.4;
uniform float gust_width = 0.2;

// 1 while a gust band passes ground point p (x, z) at the stepped time,
// else 0: the band's front travels with the wind; `fray` (the caller's
// noise across the band) keeps its edge from reading as a straight line.
// Stronger wind widens the bands.
float wind_gust(vec2 p, float stepped, float fray) {
	bool shared = probe_wind.w > 0.0;
	vec2 along = shared ? probe_wind.xy : normalize(gust_dir);
	float metres = shared ? probe_gust.x : gust_metres;
	float speed = shared ? probe_gust.y : gust_speed;
	float width = shared ? probe_gust.z : gust_width;
	return step(1.0 - min(width * world_wind, 0.9), fract(dot(p, along) / metres - stepped * speed / metres + fray));
}

// The side the wind blows to along the screen's right axis `right` (x, z): +1 or -1.
float wind_side(vec2 right) {
	vec2 along = probe_wind.w > 0.0 ? probe_wind.xy : normalize(gust_dir);
	return dot(along, right) >= 0.0 ? 1.0 : -1.0;
}
