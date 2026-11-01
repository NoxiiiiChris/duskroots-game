// A fish flock's instance data (FishFlock, Documentation/plan/fish-manager.md package 2): every fish of
// one export is an instance of one MultiMesh, drawn by the same crack glow and halo passes as a fish
// sprite (dr_creature_crack_glow.gdshaderinc, dr_creature_crack_halo.gdshaderinc with DR_FLOCK defined).
// What a sprite's material holds per fish comes from the flock's data texture, one column per instance
// (INSTANCE_ID), in full floats (the Compatibility renderer hands INSTANCE_CUSTOM in half floats):
//   row 0: the page origin of its frame (x, y), its cell on the canvas (x, y)
//   row 1: the cell's size (w, h), the sprite's offset on the canvas (x, y; CreatureLook.pivot)
//   row 2: its pixel size, water_line, water_mix, depth_cut (dr_creature_water)
//   row 3: depth_radius (dr_sprite_depth)
// The quad's vertices are the canvas corners in texels; DR_FLOCK_VERTEX places them as a Sprite3D does
// ((offset + corner) * pixel_size), so the billboard (DR_SPRITE_WORLD_VERTEX) gets the sprite's vertices.
// Its place is MODEL_MATRIX[3] in vertex() (the instance's); NODE_POSITION_WORLD would be the flock's.

uniform sampler2D flock_data : filter_nearest;

varying flat vec3 dr_instance_origin;

#define DR_NODE_ORIGIN dr_instance_origin

#define DR_FLOCK_VERTEX \
	vec4 dr_flock_a = texelFetch(flock_data, ivec2(INSTANCE_ID, 0), 0); \
	vec4 dr_flock_b = texelFetch(flock_data, ivec2(INSTANCE_ID, 1), 0); \
	vec4 dr_flock_c = texelFetch(flock_data, ivec2(INSTANCE_ID, 2), 0); \
	vec4 dr_flock_d = texelFetch(flock_data, ivec2(INSTANCE_ID, 3), 0); \
	frame_page_origin = ivec2(dr_flock_a.xy); \
	frame_cell = ivec4(ivec2(dr_flock_a.zw), ivec2(dr_flock_b.xy)); \
	VERTEX.xy = (VERTEX.xy + dr_flock_b.zw) * dr_flock_c.x; \
	water_line = dr_flock_c.y; \
	water_mix = dr_flock_c.z; \
	depth_cut = dr_flock_c.w; \
	depth_radius = dr_flock_d.x; \
	dr_instance_origin = MODEL_MATRIX[3].xyz;
