// A pond's or puddle's rounded, lobed outline (TerrainPools.distance), for
// the water and ice shaders: a flat decal carries its centre, radius and
// outline phases per instance (radius 0: no pool, a meshed surface).

instance uniform vec2 pool_center = vec2(0.0);
instance uniform float pool_radius = 0.0;
instance uniform vec3 pool_phase = vec3(0.0);

// Metres inside the pool's outline at ground point p (negative: outside).
float pool_inside(vec2 p) {
	vec2 offset = p - pool_center;
	float angle = atan(offset.y, offset.x);
	float shape = 1.0 + 0.16 * sin(3.0 * angle + pool_phase.x) + 0.09 * sin(5.0 * angle + pool_phase.y) + 0.06 * sin(2.0 * angle + pool_phase.z);
	return (shape - length(offset) / pool_radius) * pool_radius;
}
