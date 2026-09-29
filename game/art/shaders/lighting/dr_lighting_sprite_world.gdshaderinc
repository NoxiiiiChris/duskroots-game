// Duskroot world-sprite lighting (user request 2026-09-26: repair the world lighting
// for every lit sprite, now and in future).
//
// World sprites (mobs, animals, sprite props) are upright Y billboards. Lit with
// their own camera-facing normal they caught almost no sun (the sun stands 38-62 deg
// high and comes from the side) and were left with the blue-grey ambient: dark,
// desaturated colours next to a bright terrain. Every lit world sprite therefore
// takes the GROUND normal (world up): it receives exactly the sun, moon and ambient
// light of the terrain it stands on, keeps receiving shadows, and does not change
// brightness with the camera yaw or the facing.
//
// Usage in a spatial shader (see character/dr_character_world_sprite.gdshader):
//   #include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
//   void vertex() { DR_SPRITE_WORLD_VERTEX }
//   void fragment() { ... DR_SPRITE_WORLD_NORMAL ... }

// Upright billboard about the world Y axis, the same framing as BILLBOARD_FIXED_Y,
// keeping the node's scale: upright sprites stand CardinalFacing.UPRIGHT_ROW_SCALE
// tall on Y so their texels are square on screen (user 2026-09-29).
#define DR_SPRITE_WORLD_VERTEX \
	vec3 dr_right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z)); \
	vec3 dr_up = vec3(0.0, 1.0, 0.0); \
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(dr_right * length(MODEL_MATRIX[0].xyz), 0.0), vec4(dr_up * length(MODEL_MATRIX[1].xyz), 0.0), vec4(cross(dr_right, dr_up) * length(MODEL_MATRIX[2].xyz), 0.0), MODEL_MATRIX[3]); \
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);

// Ground normal in view space: lit like the terrain below the sprite.
#define DR_SPRITE_WORLD_NORMAL \
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
