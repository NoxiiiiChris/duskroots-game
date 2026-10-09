// The world's wind for everything that sways (the standing ground cover,
// the props, floating leaves): its strength follows the weather (the global
// world_wind, set by DuskrootSession: 1 in clear weather, more under clouds
// and in rain; world_rain is 1 while it rains), and gust bands travel with
// it (WindParticles.WIND) over the ground, the same bands for all of them.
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
	vec2 along = normalize(gust_dir);
	return step(1.0 - min(gust_width * world_wind, 0.9), fract(dot(p, along) / gust_metres - stepped * gust_speed / gust_metres + fray));
}

// The side the wind blows to along the screen's right axis `right` (x, z): +1 or -1.
float wind_side(vec2 right) {
	return dot(normalize(gust_dir), right) >= 0.0 ? 1.0 : -1.0;
}
