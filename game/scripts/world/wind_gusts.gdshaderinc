// The world's one wind (WorldWind, world_wind.gd; visual-finish.md §16.3
// item 7) for everything that sways (the standing ground cover, the props,
// floating leaves) and everything that moves with the air later: global
// uniforms, the same for all of them, set by DuskrootSession through
// WorldWind. world_wind_dir: the direction on the ground (x, z; not unit,
// wind_along() normalises it); world_wind: its strength, which follows the
// weather (1 in clear weather, more under clouds and in rain, 0 in a cave);
// world_gust: the gust bands travelling with it (x their spacing in m, y
// their speed in m/s, z their width as a share of the spacing); world_rain:
// 1 while it rains.
global uniform vec2 world_wind_dir;
global uniform float world_wind;
global uniform vec3 world_gust;
global uniform float world_rain;

// The wind's direction on the ground (x, z), unit.
vec2 wind_along() {
	return normalize(world_wind_dir);
}

// 1 while a gust band passes ground point p (x, z) at the stepped time,
// else 0: the band's front travels with the wind; `fray` (the caller's
// noise across the band) keeps its edge from reading as a straight line.
// Stronger wind widens the bands.
float wind_gust(vec2 p, float stepped, float fray) {
	vec2 along = wind_along();
	return step(1.0 - min(world_gust.z * world_wind, 0.9), fract(dot(p, along) / world_gust.x - stepped * world_gust.y / world_gust.x + fray));
}

// The side the wind blows to along the screen's right axis `right` (x, z): +1 or -1.
float wind_side(vec2 right) {
	return dot(wind_along(), right) >= 0.0 ? 1.0 : -1.0;
}
