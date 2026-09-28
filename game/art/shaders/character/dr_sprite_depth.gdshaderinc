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

// `view_pos`: the fragment in view space; `feet`: the sprite's world anchor;
// `bias`: extra pull toward the camera (view units) for coplanar overlays.
float dr_sprite_depth(vec3 view_pos, vec3 feet, mat4 view, mat4 inv_view, mat4 projection, float radius, float bias) {
	vec3 back = vec3(inv_view[2].x, 0.0, inv_view[2].z);
	vec3 corrected = view_pos;
	if (length(back) > 0.001) {
		back = normalize(back);
		vec3 anchor = (view * vec4(feet + back * radius, 1.0)).xyz;
		vec3 normal = (view * vec4(back, 0.0)).xyz;
		// Orthographic: the pixel's ray runs along view z; perspective: toward the eye.
		vec3 ray = projection[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : -normalize(view_pos);
		float along = dot(ray, normal);
		float t = abs(along) > 0.001 ? dot(anchor - view_pos, normal) / along : 0.0;
		corrected = view_pos + ray * max(t, 0.0);
	}
	corrected.z += bias;
	vec4 clip = projection * vec4(corrected, 1.0);
	float ndc = clip.z / clip.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return ndc * 0.5 + 0.5;
#else
	return ndc;
#endif
}
