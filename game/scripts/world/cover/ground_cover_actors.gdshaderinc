// The actors standing in a ground layer (standing cover, snow, sand), fed by
// GroundCoverField every frame.
// Actors: xyz = feet, w = push radius (0 = unused slot); the first
// actor_count slots are used.
uniform vec4 actors[16];
uniform int actor_count = 0;
// Their sprite depth radius (dr_sprite_depth.gdshaderinc): the sprite sorts
// on a plane this far in front of the feet. Cover between the feet and that
// plane (within the push radius sideways) is drawn nearer by the gap, so
// cover really in front of the feet covers them; cover behind stays behind.
uniform float actor_depth_radius[16];
uniform float feet_margin = 0.02;
// Their contact shadows on the layer (it hides their flat shadow): (centre
// x, centre z, half width, half depth) per actor as screen-aligned ellipses,
// 0 half width = none; two steps like ContactShadow (GroundCover sets the
// values).
uniform vec4 actor_shadows[16];
uniform float actor_shadow_core = 0.34;
uniform float actor_shadow_rim = 0.18;
uniform float shadow_core_radius = 0.6;
uniform float shadow_rim_radius = 0.95;

// Shade factor of the actors' contact shadows at ground point p (x, z);
// `yaw` is the screen axis on the ground.
float actor_shade(vec2 p, float yaw) {
	vec2 right = vec2(cos(yaw), -sin(yaw));
	vec2 toward = vec2(sin(yaw), cos(yaw));
	float result = 1.0;
	for (int i = 0; i < actor_count; i++) {
		vec4 s = actor_shadows[i];
		if (s.z <= 0.0) continue;
		vec2 d = p - s.xy;
		float r = length(vec2(dot(d, right) / s.z, dot(d, toward) / s.w));
		result = min(result, r < shadow_core_radius ? 1.0 - actor_shadow_core : (r < shadow_rim_radius ? 1.0 - actor_shadow_rim : 1.0));
	}
	return result;
}

// How much nearer (view depth, m) cover at ground point p must be drawn so
// it lies in front of the sprites whose feet it stands before (0 outside
// every actor's window). Along the view ray the ground distance grows by
// cos(elevation) per metre, so the gap (radius - ahead) is
// (radius - ahead) / cos there.
float actor_depth_bias(vec3 p, float yaw) {
	vec2 right = vec2(cos(yaw), -sin(yaw));
	vec2 toward_view = vec2(sin(yaw), cos(yaw));
	float view_cos = 0.81649658;
	float result = 0.0;
	for (int i = 0; i < actor_count; i++) {
		vec4 a = actors[i];
		if (a.w <= 0.0 || abs(a.y - p.y) > 1.2) continue;
		vec2 d = p.xz - a.xz;
		float ahead = dot(d, toward_view);
		if (ahead <= 0.0 || ahead >= actor_depth_radius[i] || abs(dot(d, right)) >= a.w) continue;
		result = max(result, (actor_depth_radius[i] - ahead) / view_cos + feet_margin);
	}
	return result;
}
