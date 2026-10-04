shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://scripts/world/terrain_texel.gdshaderinc"
#include "res://scripts/world/terrain_water_fill.gdshaderinc"
// Pixel-art lava of the ash fields (fragment mobs, user 2026-09-29/30), the
// stream system's second liquid (TerrainContourStream surface "lava", the
// vertex data of terrain_stream.gdshader): it fills the sunk beds of lava
// streams, their plunge pools and lava lakes, and falls over steps and walls
// as a curtain. Liquid look ("more liquid", then "darker and calmer"):
// slowly flowing molten bands with hot veins and dark crust plates carried
// downstream (in a still lake along a slowly turning drift); toward the bank
// (UV.x: distance to its foot) an incandescent seam, then a cooling crust
// band. Below a fall the lava churns bright (COLOR.b, the water's foam).
// Falling sheets run down in molten lanes, each at its own pace, under a hot
// lip and over a bright foot. World texel grid, stepped time; molten parts
// emit, so the lava lights up the night. Where the lava meets water (meets,
// TerrainWater) it has cooled to a dark crust with glowing cracks, ragged
// and dithered toward the melt. The fresh lava of an edit runs in
// (terrain_water_fill.gdshaderinc).

uniform float px_per_metre = 24.0;
uniform vec3 deep_color : source_color = vec3(0.620, 0.160, 0.050);
uniform vec3 molten_color : source_color = vec3(0.900, 0.350, 0.080);
uniform vec3 bright_color : source_color = vec3(1.000, 0.600, 0.180);
uniform vec3 hot_color : source_color = vec3(1.000, 0.850, 0.450);
uniform vec3 crust_color : source_color = vec3(0.140, 0.080, 0.070);
uniform vec3 crust_warm_color : source_color = vec3(0.340, 0.100, 0.050);
uniform float glow = 0.9;
// Emission per tone (share of the tone times glow).
uniform float deep_emit = 0.55;
uniform float molten_emit = 0.7;
uniform float bright_emit = 0.9;
uniform float hot_emit = 1.2;
uniform float warm_emit = 0.3;
// Molten bands: noise scale (1/m), the thresholds of molten and bright; hot
// veins: scale (1/m) and width around the noise's middle.
uniform float band_scale = 2.0;
uniform float band_molten = 0.46;
uniform float band_bright = 0.86;
uniform float vein_scale = 2.6;
uniform float vein_width = 0.02;
// Drift speed (m/s) along the flow, in steps of step_fps; a still pool
// (flow shorter than still_flow) drifts along a direction that turns over
// turn_scale (1/m).
uniform float flow_speed = 0.08;
uniform float step_fps = 3.0;
uniform float still_flow = 0.5;
uniform float turn_scale = 0.08;
// Crust plates: the cells of a jittered cellular pattern (cell size m); the
// share of cells that carry a plate, the melt left open between plates and
// the warm rim inside a plate's edge (cell units); plates drift at
// plate_drift of the melt. Their edges are warped by value noise (amount,
// scale in cells).
uniform float plate_metres = 1.1;
uniform float plate_share = 0.38;
uniform float plate_gap = 0.1;
uniform float plate_rim = 0.06;
uniform float plate_drift = 0.6;
uniform float plate_jitter = 0.8;
uniform float plate_wobble = 0.12;
uniform float plate_wobble_scale = 3.0;
// Bank (m from its foot): a bright seam with a thin hot core (hot_share of
// it), then cooling crust with dithered embers.
uniform float seam_metres = 0.1;
uniform float hot_share = 0.4;
uniform float cooling_metres = 0.42;
uniform float ember_share = 0.15;
// Churn below a fall: foam values under churn_reach glow, dithered out.
uniform float churn_reach = 0.45;
// Falling sheets: lane streaks (texels, x + lane share * y), their fall
// speed (texels per step) and extra pace per lane; the shares of a streak
// that are bright and molten (the rest deep, a few crust); the hot lip and
// bright foot (m); hot sparks cover spark_share of lip and foot. Sheets
// face sideways, away from the sun, so they glow sheet_glow times as much to
// read as molten as the flat lava.
uniform vec2 streak_texels = vec2(3.0, 6.0);
uniform float fall_texels = 1.0;
uniform float lane_pace = 0.8;
uniform float sheet_bright = 0.22;
uniform float sheet_molten = 0.7;
uniform float sheet_crust = 0.94;
uniform float lip_metres = 0.08;
uniform float foot_metres = 0.18;
uniform float spark_share = 0.25;
uniform float sheet_glow = 2.0;
// Meeting points with water (ground x, z; the first meet_count hold one;
// the array's size is TerrainPresenter.MAX_MEETS, keep them in step):
// the crust reaches meet_metres from each, its edge ragged by value noise
// (meet_ragged of the reach, scale 1/m) and dithered over the outer
// meet_fade of it; cracks follow a fixed cellular pattern (cell size m,
// width in cell units) and glow.
uniform vec2 meets[8];
uniform int meet_count = 0;
uniform float meet_metres = 1.7;
uniform float meet_ragged = 0.35;
uniform float meet_ragged_scale = 1.8;
uniform float meet_fade = 0.3;
uniform float meet_crack_metres = 0.45;
uniform float meet_crack = 0.05;

varying vec3 world_pos;
varying vec2 flow;
varying float churn;
varying float bank;
varying float sheet;
varying float height;

// Molten colour and emission at ground point p (bands plus hot veins).
vec3 molten(vec2 p, out float emit) {
	float band = terrain_value_noise(p * band_scale);
	vec3 color = deep_color;
	emit = deep_emit;
	if (band > band_bright) { color = bright_color; emit = bright_emit; }
	else if (band > band_molten) { color = molten_color; emit = molten_emit; }
	if (abs(terrain_value_noise(p * vein_scale + vec2(19.0, 7.0)) - 0.5) < vein_width) { color = hot_color; emit = hot_emit; }
	return color;
}

// Cellular plates at q (cell units): distance to the nearest plate border
// (cell units) and that plate's cell.
float plate_edge(vec2 q, out vec2 owner) {
	vec2 base = floor(q);
	float f1 = 9.0;
	float f2 = 9.0;
	owner = base;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			vec2 point = c + 0.5 + (vec2(terrain_hash(c * 5.0 + vec2(1.0, 2.0)), terrain_hash(c * 5.0 + vec2(2.0, 9.0))) - 0.5) * plate_jitter;
			float d = length(q - point);
			if (d < f1) { f2 = f1; f1 = d; owner = c; }
			else if (d < f2) { f2 = d; }
		}
	}
	return (f2 - f1) * 0.5;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flow = COLOR.rg * 2.0 - 1.0;
	churn = COLOR.b;
	bank = UV.x;
	sheet = UV2.x;
	height = UV2.y;
	if (sheet <= 0.5) {
		float sink = water_fill_sink(world_pos.xz);
		VERTEX.y -= sink;
		world_pos.y -= sink;
	}
}

// How far the lava at ground point p has cooled beside water (0 molten .. 1
// at a meeting point), its edge ragged.
float cooled(vec2 p) {
	float reach = 0.0;
	for (int i = 0; i < meet_count; i++) reach = max(reach, 1.0 - length(p - meets[i]) / meet_metres);
	if (reach <= 0.0) return 0.0;
	return reach + (terrain_value_noise(p * meet_ragged_scale) - 0.5) * meet_ragged;
}

void fragment() {
	vec2 texel = floor(world_pos.xz * px_per_metre);
	if (water_fill_hidden(texel, px_per_metre)) discard;
	float steps = floor(TIME * step_fps);
	vec3 color;
	float emit;
	if (sheet > 0.5) {
		// Falling sheet: lanes of texels along the lip, each streaking down
		// the drop at its own pace (UV.x: the drop, UV2.y: height above the
		// lava below).
		vec2 dir = normalize(flow + vec2(1e-4));
		float u = floor(dot(world_pos.xz, vec2(-dir.y, dir.x)) * px_per_metre);
		float lane = terrain_hash(vec2(u, 7.0));
		float run = streak_texels.x + floor(lane * streak_texels.y);
		float v = floor((world_pos.y * px_per_metre + steps * fall_texels * (1.0 + lane * lane_pace)) / run);
		float h = terrain_hash(vec2(u, v));
		color = deep_color;
		emit = deep_emit;
		if (h < sheet_bright) { color = bright_color; emit = bright_emit; }
		else if (h < sheet_molten) { color = molten_color; emit = molten_emit; }
		else if (h > sheet_crust) { color = crust_warm_color; emit = warm_emit; }
		float threshold = bayer4(vec2(u, floor(world_pos.y * px_per_metre)));
		bool edge = bank - height < lip_metres || (height < foot_metres && threshold > height / foot_metres);
		if (edge) { color = bright_color; emit = bright_emit; }
		if (edge && terrain_hash(vec2(u, v + 3.0)) < spark_share) { color = hot_color; emit = hot_emit; }
		emit *= sheet_glow;
	} else {
		vec2 px = texel;
		vec2 p = (px + 0.5) / px_per_metre;
		// Downstream along the flow; a still pool drifts along a slowly
		// turning direction.
		vec2 dir = flow;
		if (length(dir) < still_flow) {
			float turn = terrain_value_noise(p * turn_scale) * 6.2831853;
			dir = vec2(cos(turn), sin(turn));
		}
		vec2 drift = normalize(dir) * flow_speed * steps / step_fps;
		color = molten(p - drift, emit);
		// Crust plates carried a little slower than the melt.
		vec2 q = (p - drift * plate_drift) / plate_metres;
		q += (vec2(terrain_value_noise(q * plate_wobble_scale), terrain_value_noise(q * plate_wobble_scale + vec2(13.0, 5.0))) - 0.5) * plate_wobble * 2.0;
		vec2 owner;
		float edge = plate_edge(q, owner);
		if (terrain_hash(owner * 5.0 + vec2(3.0, 11.0)) < plate_share && edge > plate_gap) {
			if (edge > plate_gap + plate_rim) { color = crust_color; emit = 0.0; }
			else { color = crust_warm_color; emit = warm_emit; }
		}
		// Below a fall the lava churns bright, thinning out downstream.
		if (churn < churn_reach && bayer4(px) > churn / churn_reach) { color = bright_color; emit = bright_emit; }
		// Bank: the incandescent seam at the rock, then cooling crust with
		// dithered embers fading into the melt.
		if (bank < seam_metres * hot_share) { color = hot_color; emit = hot_emit; }
		else if (bank < seam_metres) { color = bright_color; emit = bright_emit; }
		else if (bank < cooling_metres) {
			float cool = (bank - seam_metres) / (cooling_metres - seam_metres);
			if (bayer4(px) > cool) { color = crust_color; emit = 0.0; }
			else if (terrain_hash(px) < ember_share) { color = crust_warm_color; emit = warm_emit; }
		}
		// Beside water the lava has set: a still crust with glowing cracks.
		float crust = cooled(p);
		if (crust > 0.0 && crust / meet_fade > bayer4(px)) {
			vec2 plate;
			bool crack = plate_edge(p / meet_crack_metres, plate) < meet_crack;
			color = crack ? crust_warm_color : crust_color;
			emit = crack ? warm_emit : 0.0;
		}
	}
	ALBEDO = color;
	EMISSION = color * glow * emit;
	ROUGHNESS = 0.9;
}
