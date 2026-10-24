// Duskroot shader-drawn fire effects of the flame elemental (user 2026-10-15: the impact of its
// ember rain and its fire trail as real, partly transparent fire, drawn by a shader instead of
// rendered clips). One card per effect (ElementalFireCard): an upright billboard about world Y
// whose rect is set per effect; everything is computed in view space on the screen's texel grid
// (the camera is orthographic), anchored at the card's node, so a pixel never crawls.
//   effect 0 (TRAIL): one stretch of the fire trail's ring, a wall of tongues standing on its
//     segment of the ring. Each stretch owns the screen columns its segment covers and its tongues
//     follow the ring's arc length, so the stretches of a ring join into one wall and never draw
//     over each other; scorched ground lies under it.
//   effect 1 (EMBER): one ember of the ember rain: a smouldering ring that tightens round its spot
//     (the mark), a falling teardrop of fire, then a dome and a column of fire, a ring of flame
//     running out over the ground and sparks.
//   effect 2 (PUDDLE): the slag puddle it leaves: crust plates drifting on glowing melt, cracks
//     and a lip that glow, small flames licking up; at its end the melt cools heat by heat.
//   effect 3 (BREATH): a fire breathed from seg_a (the hand) to seg_b (spells v1, Glutatem): a
//     jet on the screen that widens from a few texels at the hand to `spread` at its end, its
//     flames streaming outward beat by beat and tearing into tongues toward the tip.
// The including shader decides the pass: the opaque one draws what is opaque and writes the
// depth, the blended one (DR_FIRE_FRINGE) what is see-through and only tests it.

#include "res://art/shaders/fx/dr_fire_heat.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"

const int EFFECT_TRAIL = 0;
const int EFFECT_EMBER = 1;
const int EFFECT_PUDDLE = 2;
const int EFFECT_BREATH = 3;
// Ground parts stand this far toward the camera (view m), so they never fight the ground.
const float GROUND_LIFT_M = 0.004;
// Ground parts sort as if they lay this high above their ground (m): over cover flattened under
// them and the small bumps of contoured ground, yet behind a body standing in them (its sprite
// sorts a radius in front of its feet; the play test of 2026-10-16: lava "verbuggt" on the ground).
const float GROUND_RAISE_M = 0.15;
// Cooled slag from dark to warm, and the trail's scorch (sRGB 0..255), with its see-through share.
const vec3 CRUST_DARK = vec3(62.0, 40.0, 38.0);
const vec3 CRUST_MID = vec3(88.0, 54.0, 44.0);
const vec3 CRUST_WARM = vec3(118.0, 66.0, 46.0);
// The share of crust plates on a hot puddle, and how wide a glowing seam between two (cell units).
const float PLATE_SHARE = 0.62;
const float SEAM = 0.08;
const vec3 SCORCH = vec3(40.0, 22.0, 20.0);
const float SCORCH_ALPHA = 0.45;
const float SCORCH_TEXELS = 14.0;
// The trail's tongues: texels a tongue, how far its tip wanders, texels its flicker rises a beat.
const float TRAIL_PERIOD = 34.0;
const float TRAIL_SWAY = 7.0;
const float TRAIL_RISE = 2.0;
// The ember: its mark tightens to this share of its reach; texels high its fall begins; beats it
// falls; its column's height per beat after the burst (texels); its sparks.
const float MARK_TIGHTEN = 0.15;
const float FALL_TEXELS = 330.0;
const float FALL_BEATS = 4.0;
const float COLUMN[6] = float[](190.0, 170.0, 130.0, 85.0, 45.0, 15.0);
const int SPARKS = 14;
const float SPARK_GRAVITY = 9.0;
// The puddle: texels a crust plate, how many beats it drifts a texel, its flames.
const float PLATE_TEXELS = 26.0;
const float DRIFT_BEATS = 3.0;
const int LICKS = 5;
// The breath: its half width at the hand (texels), how many texels its flames stream out a beat,
// the size of its noise along and across (texels) and how much its tip frays.
const float BREATH_ROOT = 2.0;
const float BREATH_FLOW = 6.0;
const float BREATH_GRAIN_ALONG = 9.0;
const float BREATH_GRAIN_ACROSS = 5.0;
const float BREATH_FRAY = 0.6;

uniform vec3 fire_heats[DR_FIRE_HEATS];
uniform int fire_count = 0;
uniform float fire_glow : hint_range(0.0, 4.0) = 1.0;
uniform int effect = 0;
uniform float texel = 0.0079;           // metres a texel on screen
uniform vec4 card_rect = vec4(-1.0, -1.0, 1.0, 1.0);   // left, bottom, right, top (m; right, world up)
uniform float seed = 0.0;
// Trail: the segment's ends (world), their arc lengths along the ring (texels), the wall's height
// (texels, 0 when burnt down).
uniform vec3 seg_a = vec3(0.0);
uniform vec3 seg_b = vec3(0.0);
uniform float arc_a = 0.0;
uniform float arc_b = 0.0;
uniform float wall = 0.0;
// Ember and puddle: the beat of the effect, the ember's burst beat, the puddle's cooling beat
// (0 while hot), the reach (texels).
uniform int stage = 0;
uniform int burst = 8;
uniform int cooling = 0;
uniform float reach = 114.0;
// The breath (seg_a, seg_b are its hand and end): its half width at the end (texels) and how far
// below its line the ground lies (m, its depth's foot).
uniform float spread = 0.0;
uniform float foot_drop = 0.0;
// The ground parts' own layer (view m nearer): overlapping effects of one kind never fight.
uniform float layer = 0.0;

void vertex() {
	// An upright billboard about world Y spanning card_rect, in view space.
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec2 corner = VERTEX.xy + 0.5;
	vec3 world = NODE_POSITION_WORLD + right * mix(card_rect.x, card_rect.z, corner.x) + vec3(0.0, mix(card_rect.y, card_rect.w, corner.y), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

// What a texel shows: its sRGB colour, how opaque, whether it glows, and the depth it sorts at.
struct DrFire {
	vec3 colour;
	float alpha;
	bool glows;
	bool ground;       // sorts like the ground under it (else upright at `foot`)
	vec3 foot;         // world: the ground point it stands on
	vec3 lie;          // view: the ground point it lies on
};

vec3 dr_heat(int heat) {
	return fire_heats[clamp(heat, 0, max(fire_count - 1, 0))];
}

// The flame of a heat, see-through by its heat.
void dr_flame(inout DrFire fire, int heat, vec3 foot) {
	if (heat < 0) return;
	fire.colour = dr_heat(heat);
	fire.alpha = dr_fire_alpha(heat);
	fire.glows = true;
	fire.ground = false;
	fire.foot = foot;
}

// Something lying on the ground: opaque unless `alpha` says otherwise.
void dr_lying(inout DrFire fire, vec3 colour, float alpha, bool glows, vec3 lie) {
	fire.colour = colour;
	fire.alpha = alpha;
	fire.glows = glows;
	fire.ground = true;
	fire.lie = lie;
}

// The ground point (view) behind the screen point `q` on the level of `anchor` (view), along the
// orthographic view ray.
vec3 dr_ground_point(vec3 q, vec3 anchor, vec3 up_view) {
	float facing = -up_view.z;
	float along = abs(facing) > 0.0001 ? dot(anchor - q, up_view) / facing : 0.0;
	return q + vec3(0.0, 0.0, -1.0) * along;
}

void dr_trail(inout DrFire fire, vec3 q, float beat, mat4 view, mat4 inv_view, vec3 up_view, vec3 anchor) {
	vec3 a = (view * vec4(seg_a, 1.0)).xyz;
	vec3 b = (view * vec4(seg_b, 1.0)).xyz;
	// This stretch owns the screen columns its segment covers (half open: a neighbour takes the edge).
	if (q.x >= min(a.x, b.x) && q.x < max(a.x, b.x)) {
		float t = abs(b.x - a.x) > 0.00001 ? (q.x - a.x) / (b.x - a.x) : 0.5;
		vec3 base = mix(a, b, t);
		float up = (q.y - base.y) / texel;
		float heat = dr_fire_tongues(mix(arc_a, arc_b, t), up, beat, wall, TRAIL_PERIOD, seed, TRAIL_SWAY, TRAIL_RISE);
		dr_flame(fire, dr_fire_level(heat), mix(seg_a, seg_b, t));
		if (fire.alpha > 0.0) return;
	}
	// The scorched ground under its own stretch of the ring.
	vec3 g = (inv_view * vec4(dr_ground_point(q, anchor, up_view), 1.0)).xyz;
	vec2 span = seg_b.xz - seg_a.xz;
	float u = dot(g.xz - seg_a.xz, span) / max(dot(span, span), 0.000001);
	if (u >= 0.0 && u < 1.0 && length(g.xz - (seg_a.xz + span * u)) / texel < SCORCH_TEXELS)
		dr_lying(fire, SCORCH, SCORCH_ALPHA, false, dr_ground_point(q, anchor, up_view));
}

void dr_breath(inout DrFire fire, vec3 q, float beat, mat4 view) {
	vec3 a = (view * vec4(seg_a, 1.0)).xyz;
	vec3 b = (view * vec4(seg_b, 1.0)).xyz;
	vec2 axis = b.xy - a.xy;
	float length_texels = length(axis) / texel;
	if (length_texels < 1.0) return;
	vec2 along_dir = normalize(axis);
	vec2 rel = (q.xy - a.xy) / texel;
	float along = dot(rel, along_dir);
	if (along < 0.0 || along > length_texels) return;
	float across = dot(rel, vec2(-along_dir.y, along_dir.x));
	float t = along / length_texels;
	float side = abs(across) / max(mix(BREATH_ROOT, spread, t), 1.0);
	float flow = dr_fire_noise(vec2((along - beat * BREATH_FLOW) / BREATH_GRAIN_ALONG, across / BREATH_GRAIN_ACROSS + seed));
	float body = 1.0 - pow(side, 1.4) - pow(t, 2.0) * BREATH_FRAY;
	float heat = clamp(body + (flow - 0.5) * 0.8 * (0.3 + t), 0.0, 1.0);
	dr_flame(fire, dr_fire_level(heat), mix(seg_a, seg_b, t) - vec3(0.0, foot_drop, 0.0));
}

void dr_ember(inout DrFire fire, vec3 q, vec3 anchor, float beat, mat4 inv_view, vec3 up_view, vec3 node) {
	vec3 lie = dr_ground_point(q, anchor, up_view);
	vec3 g = (inv_view * vec4(lie, 1.0)).xyz - node;
	vec2 ground = g.xz / texel;
	float r = length(ground) / reach;
	float ang = atan(ground.y, ground.x);
	float x = (q.x - anchor.x) / texel;
	float up = (q.y - anchor.y) / texel;
	float sin_e = up_view.z;
	float s = float(stage);
	if (stage < burst) {
		// The mark: a smouldering ring tightening round the spot, hotter each beat, cracks running in.
		float k = s / max(float(burst - 1), 1.0);
		float ring = 1.0 - MARK_TIGHTEN * k;
		int heat = -1;
		if (abs(r - ring) < 0.035 + 0.03 * k && dr_fire_noise(vec2(ang * 6.0, s * 0.5)) > 0.25 - 0.25 * k)
			heat = min(4, int(dr_fire_noise(vec2(ang * 9.0, floor(s / 2.0))) * 2.0 + k * 2.5));
		if (abs(fract(ang / TAU * 9.0 + dr_fire_noise(vec2(r * 3.0, 1.0)) * 0.6) - 0.5) < 0.035 && r > 1.0 - 0.55 * k && r < ring)
			heat = max(heat, int(1.0 + k * 2.0));
		if (r < 0.08 + 0.05 * mod(s, 2.0)) heat = 3 + int(mod(s, 2.0));
		if (heat >= 0) dr_lying(fire, dr_heat(heat), dr_fire_alpha(heat), true, lie);
		// The falling ember: a teardrop of fire with its tail above it.
		if (s >= float(burst) - FALL_BEATS) {
			float fall = (float(burst) - s) / FALL_BEATS;
			float head = FALL_TEXELS * pow(fall, 1.6);
			float length_px = 40.0 + 50.0 * fall;
			float above = max(up - head, 0.0);
			float width = 13.0 * clamp(1.0 - above / length_px, 0.0, 1.0) + 0.01;
			float wob = (dr_fire_noise(vec2(above / 7.0 + beat, beat * 0.7)) - 0.5) * 6.0 * above / length_px;
			float tear = 1.05 - abs(x - wob) / width - above / length_px * 0.6 - max(head - up, 0.0) / 12.0;
			int drop = dr_fire_level(clamp(tear + (dr_fire_noise(vec2(x / 3.0, (above + beat * 4.0) / 4.0)) - 0.5) * 0.3, 0.0, 1.0));
			if (drop >= 0) dr_flame(fire, drop, node);
		}
		return;
	}
	// The burst: the struck ground flashes, a dome of fire swells and breaks up, a column rises,
	// a ring of flame runs out over the ground, sparks fly.
	float t = s - float(burst);
	int beat_after = int(t);
	float column = beat_after < 6 ? COLUMN[beat_after] : 0.0;
	float within = clamp(1.3 - abs(x) / (reach * (0.5 + 0.1 * t)), 0.0, 1.0);
	float heat = dr_fire_tongues(x + 200.0, up + 10.0, beat, column * within, 22.0, 5.0 + seed, 4.0, 5.0);
	float rise = up + 5.0;
	if (beat_after < 4 && rise > -12.0) {
		float dome = clamp(1.1 - length(vec2(x / (reach * (0.5 + 0.12 * t)), rise / (50.0 + 35.0 * t))), 0.0, 1.0);
		if (dome > 0.0) heat = max(heat, clamp(dome - (dr_fire_noise(vec2(x / 5.0, (rise - beat * 6.0) / 5.0)) - 0.3) * 0.25 * (t + 1.0), 0.0, 1.0));
	}
	float ring = (0.35 + 0.17 * t) * reach;
	vec3 foot = node;
	if (beat_after < 5 && abs(x) <= ring) {
		// The ring's back and front halves, each standing on its own ground point.
		float deep = sqrt(max(ring * ring - x * x, 0.0));
		float arc = acos(clamp(x / max(ring, 1.0), -1.0, 1.0)) * ring;
		float back = dr_fire_tongues(-arc + 400.0, up - deep * sin_e, beat, 30.0 * (1.0 - t / 5.0), 8.0, 7.0 + seed, 3.0, 2.0);
		float front = dr_fire_tongues(arc + 400.0, up + deep * sin_e, beat, 30.0 * (1.0 - t / 5.0), 8.0, 9.0 + seed, 3.0, 2.0);
		if (max(back, front) > heat) {
			vec3 right = normalize(vec3(inv_view[0].x, 0.0, inv_view[0].z));
			vec3 toward = normalize(vec3(inv_view[2].x, 0.0, inv_view[2].z));
			foot = node + (right * x + toward * (front > 0.0 ? deep : -deep)) * texel;
		}
		heat = max(heat, max(back, front));
	}
	for (int i = 0; i < SPARKS; i++) {
		float fi = float(i);
		float a0 = dr_fire_hash(vec2(fi, 1.0)) * TAU;
		float v0 = 15.0 + 25.0 * dr_fire_hash(vec2(fi, 2.0));
		float up0 = 40.0 + 50.0 * dr_fire_hash(vec2(fi, 3.0));
		float tt = t + 0.5;
		vec2 spark = vec2(cos(a0) * v0 * tt, up0 * tt - SPARK_GRAVITY * tt * tt - sin(a0) * v0 * tt * sin_e);
		if (abs(x - spark.x) < 2.0 && abs(up - spark.y) < 2.0) heat = max(heat, 0.9 - 0.12 * t);
	}
	dr_flame(fire, dr_fire_level(heat), foot);
	if (fire.alpha <= 0.0 && beat_after < 2 && r < 0.5 - 0.1 * t) dr_lying(fire, dr_heat(4), 1.0, true, lie);
}

void dr_puddle(inout DrFire fire, vec3 q, vec3 anchor, float beat, mat4 inv_view, vec3 up_view, vec3 node) {
	vec3 lie = dr_ground_point(q, anchor, up_view);
	vec3 g = (inv_view * vec4(lie, 1.0)).xyz - node;
	vec2 ground = g.xz / texel;
	float r = length(ground) / reach;
	float ang = atan(ground.y, ground.x);
	float x = (q.x - anchor.x) / texel;
	float up = (q.y - anchor.y) / texel;
	float s = float(stage);
	float c = float(cooling);
	// Small flames licking up from the melt (while it is hot).
	if (cooling < 3) {
		float licks = 0.0;
		vec3 foot = node;
		for (int i = 0; i < LICKS; i++) {
			float fi = float(i);
			if (dr_fire_hash(vec2(fi + seed, floor(s / 4.0))) <= 0.3) continue;
			vec2 site = vec2(dr_fire_hash(vec2(fi, 7.0)) - 0.5, dr_fire_hash(vec2(fi, 9.0)) - 0.5) * vec2(1.05, 0.53) * reach;
			float base = -site.y * up_view.z;
			float tall = (22.0 + 16.0 * dr_fire_hash(vec2(fi, s))) * clamp(1.0 - abs(x - site.x) / 14.0, 0.0, 1.0);
			float lick = dr_fire_tongues(x - site.x + 300.0, up - base, beat, tall, 9.0, fi + seed, 2.5, 2.0);
			if (lick > licks) {
				licks = lick;
				foot = node + vec3(site.x, 0.0, site.y) * texel;
			}
		}
		dr_flame(fire, dr_fire_level(licks), foot);
		if (fire.alpha > 0.0) return;
	}
	float edge = r + (dr_fire_noise(vec2(ang * 5.0, 3.0)) - 0.5) * 0.18;
	if (edge >= 0.92) return;
	// Crust plates (voronoi cells) drifting on the melt.
	vec2 p = vec2(ground.x + floor(s / DRIFT_BEATS), ground.y) / PLATE_TEXELS;
	vec2 cell = floor(p);
	float f1 = 9.0;
	float f2 = 9.0;
	float own = 0.0;
	for (int ox = -1; ox <= 1; ox++) {
		for (int oy = -1; oy <= 1; oy++) {
			vec2 at = cell + vec2(float(ox), float(oy));
			float d = length(at + vec2(dr_fire_hash(at), dr_fire_hash(at.yx)) - p);
			if (d < f1) {
				f2 = f1;
				f1 = d;
				own = dr_fire_hash(at * vec2(3.1, 1.0));
			} else {
				f2 = min(f2, d);
			}
		}
	}
	bool plate = own < PLATE_SHARE + 0.08 * c;
	float gap = plate ? f2 - f1 : 0.0;
	// The melt burns a heat below the heart, with hot spots welling up and a cooler edge.
	float well = dr_fire_noise(vec2(ground.x / 6.0, ground.y / 6.0 + s * 0.3));
	int melt = int(clamp(3.0 - c - (r > 0.7 ? 1.0 : 0.0) + (well > 0.72 ? 1.0 : 0.0) - (well < 0.25 ? 1.0 : 0.0), 0.0, 4.0));
	// At its very end the cooled slag fades in steps.
	float fade = cooling >= 4 ? max(0.0, 1.0 - (c - 3.0) / 3.0) : 1.0;
	if (edge > 0.82) dr_lying(fire, dr_heat(max(0, 2 - cooling)), fade, true, lie);
	else if ((!plate || gap < SEAM) && melt >= 1) dr_lying(fire, dr_heat(melt), fade, true, lie);
	else dr_lying(fire, gap > 0.25 ? CRUST_MID : (r > 0.8 ? CRUST_DARK : CRUST_WARM), fade, false, lie);
}

// The fire of this texel; `fire.alpha` 0 where there is none.
DrFire dr_fire(vec3 vertex, vec3 node, mat4 view, mat4 inv_view, float time) {
	DrFire fire = DrFire(vec3(0.0), 0.0, false, false, node, vertex);
	vec3 anchor = (view * vec4(node, 1.0)).xyz;
	// The texel grid on the screen, anchored at the card's node.
	vec3 q = vec3(anchor.xy + (floor((vertex.xy - anchor.xy) / texel) + 0.5) * texel, vertex.z);
	vec3 up_view = normalize((view * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float beat = floor(time / DR_FIRE_BEAT_S);
	if (effect == EFFECT_TRAIL) dr_trail(fire, q, beat, view, inv_view, up_view, anchor);
	else if (effect == EFFECT_EMBER) dr_ember(fire, q, anchor, beat, inv_view, up_view, node);
	else if (effect == EFFECT_BREATH) dr_breath(fire, q, beat, view);
	else dr_puddle(fire, q, anchor, beat, inv_view, up_view, node);
	return fire;
}

// Lit like the ground under it; what glows is unlit and emits its own colour (as the body's fire).
#define DR_FIRE_SHADE(fire) \
	vec3 dr_lin = dr_fire_srgb_to_linear(fire.colour / 255.0); \
	ALBEDO = fire.glows ? dr_lin * 0.25 : dr_lin; \
	EMISSION = fire.glows ? dr_lin * fire_glow : vec3(0.0);

// The depth a texel sorts at: the ground it lies on, or upright where it stands.
#define DR_FIRE_DEPTH(fire) \
	DEPTH = fire.ground \
		? dr_view_depth(fire.lie + vec3(0.0, 0.0, GROUND_RAISE_M / max(normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz).z, 0.05) + GROUND_LIFT_M + layer), PROJECTION_MATRIX) \
		: dr_sprite_depth(VERTEX, fire.foot, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
