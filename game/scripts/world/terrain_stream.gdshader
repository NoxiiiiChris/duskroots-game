shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
// Pixel-art stream water (A4.7, TerrainContourStream), one family with the
// lakes (terrain_water.gdshader): the same foam, rim, shallow and mid tones
// and alphas, the same ordered dither and the same screen-horizontal glint
// dashes, here stepping downstream along the stream's flow direction. The
// water fills the cut bed; toward the banks (UV.x: distance to the bank's
// foot) a dark rim and translucent shallows over the gravel bed, mid water
// further out. Falling sheets (user 2026-09-29: a curtain) stream down in
// lanes of glint, shallow and mid streaks, each lane at its own pace, under a
// bright lip and over a foam foot; fallen water foams on. At night foam,
// glints and the lip shimmer faintly (global night_factor). Frozen streams
// take the ice tones of terrain_ice.gdshader. World texel grid, stepped time.

uniform float px_per_metre = 24.0;
uniform vec3 foam_color : source_color = vec3(0.886, 0.949, 0.918);
uniform vec3 rim_color : source_color = vec3(0.184, 0.408, 0.439);
uniform vec3 shallow_color : source_color = vec3(0.459, 0.769, 0.745);
uniform vec3 mid_color : source_color = vec3(0.255, 0.576, 0.643);
uniform vec3 glint_color : source_color = vec3(0.847, 0.957, 0.933);
uniform float shallow_alpha = 0.34;
uniform float mid_alpha = 0.58;
uniform vec3 snow_color : source_color = vec3(0.941, 0.965, 0.992);
uniform vec3 pale_color : source_color = vec3(0.780, 0.894, 0.953);
uniform vec3 ice_color : source_color = vec3(0.620, 0.800, 0.910);
uniform float ice_alpha = 0.8;
// Distance to the bank's foot (m): rim, then shallows, then mid water
// (dithered across blend_metres).
uniform float rim_metres = 0.08;
uniform float shallow_metres = 0.35;
uniform float blend_metres = 0.12;
uniform float step_fps = 4.0;
// Texels the glints move downstream per step; falling stripe speed.
uniform float flow_texels = 1.0;
uniform float fall_texels = 2.0;
// Foam foot and bright lip of a falling sheet (m); streak length of a lane
// (texels, x + lane share * y) and its extra pace (share of fall_texels).
uniform float foot_metres = 0.18;
uniform float lip_metres = 0.08;
uniform vec2 streak_texels = vec2(3.0, 5.0);
uniform float lane_pace = 1.0;
// Shares of a sheet's streak texels that are glints, then shallow tone (the
// rest mid tone).
uniform float sheet_glint = 0.36;
uniform float sheet_shallow = 0.8;
// Emission of foam, glints and the lip at full night (share of their tone).
uniform float shimmer = 0.35;
global uniform float night_factor;

varying vec3 world_pos;
varying vec2 flow;
varying float foam;
varying float frozen;
varying float bank;
varying float sheet;
varying float height;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n) * (1.0 / 4294967295.0);
}

float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[x + y * 4]) + 0.5) / 16.0;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flow = COLOR.rg * 2.0 - 1.0;
	foam = COLOR.b;
	frozen = COLOR.a;
	bank = UV.x;
	sheet = UV2.x;
	height = UV2.y;
}

void fragment() {
	float t = floor(TIME * step_fps);
	vec2 dir = normalize(flow + vec2(1e-4));
	vec3 color;
	float alpha;
	bool bright = false;
	if (sheet > 0.5) {
		// Falling sheet: lanes of texels along the lip, each streaking down
		// the drop at its own pace (UV.x: the drop, UV2.y: height above the
		// water below).
		float u = floor(dot(world_pos.xz, vec2(-dir.y, dir.x)) * px_per_metre);
		float lane = hash(vec2(u, 7.0));
		float run = streak_texels.x + floor(lane * streak_texels.y);
		float v = floor((world_pos.y * px_per_metre + t * fall_texels * (1.0 + lane * lane_pace)) / run);
		float h = hash(vec2(u, v));
		color = h < sheet_glint ? glint_color : (h < sheet_shallow ? shallow_color : mid_color);
		bright = h < sheet_glint;
		alpha = 0.85;
		if (bank - height < lip_metres) { color = glint_color; alpha = 0.9; bright = true; }
		if (height < foot_metres && bayer4(vec2(u, floor(world_pos.y * px_per_metre))) > height / foot_metres) { color = foam_color; alpha = 0.9; bright = true; }
		if (frozen > 0.5) { color = hash(vec2(u, floor(world_pos.y * px_per_metre / 4.0))) < 0.3 ? snow_color : pale_color; alpha = ice_alpha; }
	} else {
		vec2 px = floor(world_pos.xz * px_per_metre);
		float threshold = bayer4(px);
		bool shallow = (bank - shallow_metres) / blend_metres + 0.5 < threshold;
		color = shallow ? shallow_color : mid_color;
		alpha = shallow ? shallow_alpha : mid_alpha;
		bool rim = bank < rim_metres;
		if (rim) { color = rim_color; alpha = 0.6; }
		if (frozen > 0.5) {
			// Ice: a snow-dusted rim, pale edges, clear blue ice further out
			// with fixed frost streaks along the flow.
			color = rim ? snow_color : (shallow ? pale_color : ice_color);
			alpha = rim ? 0.95 : ice_alpha;
			float streak = floor(dot(px, dir) / 6.0);
			if (!rim && hash(vec2(streak, floor(dot(px, vec2(-dir.y, dir.x))))) < 0.05) color = snow_color;
		} else {
			// Lake glints (screen-horizontal dashes on every 4th diagonal row),
			// carried downstream a texel per step.
			vec2 moved = px - floor(dir * t * flow_texels + 0.5);
			float row = moved.x + moved.y - mod(moved.x + moved.y, 2.0);
			if (!rim && mod(row, 4.0) == 0.0) {
				float x = moved.x - moved.y + mod(moved.x + moved.y, 2.0);
				float h = hash(vec2(floor(x / 12.0), row));
				if (h < 0.14 && mod(x, 12.0) < 4.0) { color = glint_color; alpha = 0.95; bright = true; }
			}
			// Fallen water foams on, thinning out downstream.
			if (foam < 1.0 && threshold > foam) { color = foam_color; alpha = 0.9; bright = true; }
		}
	}
	ALBEDO = color;
	ALPHA = alpha;
	if (bright && frozen < 0.5) EMISSION = color * shimmer * night_factor;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
