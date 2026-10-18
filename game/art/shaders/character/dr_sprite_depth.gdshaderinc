// Sprite depth rule (A4, binding user rule 2026-09-27): players and mobs never
// sink into objects, walls, blocks or the ground. A sprite is a flat card, so
// the camera-tilted player card leans back into whatever stands behind the
// figure and a wide mob card cuts into things beside it. Every sprite pixel
// therefore takes the depth of an upright plane through the figure's feet,
// moved `depth_radius` (its body radius) toward the camera: only what is really
// in front of the body hides it (the player then shows its see-through
// silhouette). Depth is only ever pulled toward the camera, never pushed back.
//
// Usage in a spatial sprite shader:
//   #include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
//   void fragment() { ... DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD,
//       VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0); }

uniform float depth_radius = 0.35;

// The pixel's view ray toward the camera (orthographic: along view z).
vec3 dr_view_ray(vec3 view_pos, mat4 projection) {
	return projection[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : -normalize(view_pos);
}

// Distance along `ray` from `view_pos` to the upright plane `radius` in front
// of the feet (facing the camera's yaw); 0 when the camera looks straight down.
float dr_upright_pull(vec3 view_pos, vec3 feet, mat4 view, mat4 inv_view, vec3 ray, float radius) {
	vec3 back = vec3(inv_view[2].x, 0.0, inv_view[2].z);
	if (length(back) <= 0.001) return 0.0;
	back = normalize(back);
	vec3 anchor = (view * vec4(feet + back * radius, 1.0)).xyz;
	vec3 normal = (view * vec4(back, 0.0)).xyz;
	float along = dot(ray, normal);
	return abs(along) > 0.001 ? dot(anchor - view_pos, normal) / along : 0.0;
}

// The depth buffer value of a view-space point (renderer dependent).
float dr_view_depth(vec3 corrected, mat4 projection) {
	vec4 clip = projection * vec4(corrected, 1.0);
	float ndc = clip.z / clip.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return ndc * 0.5 + 0.5;
#else
	return ndc;
#endif
}

// `view_pos`: the fragment in view space; `feet`: the sprite's world anchor;
// `bias`: extra pull toward the camera (view units) for coplanar overlays.
float dr_sprite_depth(vec3 view_pos, vec3 feet, mat4 view, mat4 inv_view, mat4 projection, float radius, float bias) {
	vec3 ray = dr_view_ray(view_pos, projection);
	vec3 corrected = view_pos + ray * max(dr_upright_pull(view_pos, feet, view, inv_view, ray, radius), 0.0);
	corrected.z += bias;
	return dr_view_depth(corrected, projection);
}

// Effect layers whose parts stand or lie on the ground round the figure (an
// Ancient's root spikes, shockwave rings, torn soil; user 2026-09-30): below
// the feet line the card reaches under the terrain. Every effect pixel
// therefore takes the depth of the ground point under the foot of its own
// opaque column (`drop`: view metres from the pixel down to that foot; see
// dr_column_rows): an upright spike sorts at its base, a flat ring like the
// ground there. Never behind the upright plane `radius` in front of the feet.
float dr_sprite_depth_grounded(vec3 view_pos, vec3 feet, mat4 view, mat4 inv_view, mat4 projection, float radius, float bias, float drop) {
	vec3 ray = dr_view_ray(view_pos, projection);
	float pull = dr_upright_pull(view_pos, feet, view, inv_view, ray, radius);
	vec3 up = (view * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 base = view_pos - up * drop;
	float rise = dot(ray, up);
	vec3 ground = (view * vec4(feet, 1.0)).xyz;
	float to_ground = abs(rise) > 0.001 ? dot(ground - base, up) / rise : 0.0;
	vec3 corrected = view_pos + ray * max(max(pull, to_ground), 0.0);
	corrected.z += bias;
	return dr_view_depth(corrected, projection);
}

// A picture of something lying flat on the ground (a spell's ground mark, spells v1 2026-10-17):
// every pixel takes the depth of the point where its view ray meets the ground plane through
// `feet`, both ways along the ray (unlike the rules above, also pushed back), so whatever stands
// on it, in front of its middle or behind, draws over it; `bias` pulls it toward the camera
// against the terrain it lies on.
float dr_sprite_depth_flat(vec3 view_pos, vec3 feet, mat4 view, mat4 projection, float bias) {
	vec3 ray = dr_view_ray(view_pos, projection);
	vec3 up = (view * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 ground = (view * vec4(feet, 1.0)).xyz;
	float rise = dot(ray, up);
	float along = abs(rise) > 0.001 ? dot(ground - view_pos, up) / rise : 0.0;
	vec3 on_ground = view_pos + ray * along;
	on_ground.z += bias;
	return dr_view_depth(on_ground, projection);
}

// Opaque texels below `uv` in the same texture column, up to `max_rows`
// (the foot of an effect part; dr_sprite_depth_grounded).
float dr_column_rows(sampler2D tex, vec2 uv, vec2 texel, int max_rows) {
	vec2 at = (floor(uv / texel) + 0.5) * texel;
	float rows = 0.0;
	for (int i = 1; i <= max_rows; i++) {
		if (texture(tex, at + vec2(0.0, float(i) * texel.y)).a < 0.5) break;
		rows += 1.0;
	}
	return rows;
}
