#include "fish_swim_core.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/math.hpp>

#include <cmath>
#include <limits>

using namespace godot;

namespace {

// No point to read (the look ahead held, the glide still).
const Vector3 NO_POINT(NAN, NAN, NAN);

double rule(const Dictionary &p_rules, const char *p_key) {
	return double(p_rules.get(p_key, 0.0));
}

} // namespace

void FishSwimCore::configure(const Dictionary &p_rules) {
	length = rule(p_rules, "length");
	back = rule(p_rules, "back");
	belly = rule(p_rules, "belly");
	band_top = rule(p_rules, "band_top");
	band_bottom = rule(p_rules, "band_bottom");
	swim_pace = rule(p_rules, "swim_pace");
	player_radius = rule(p_rules, "player_radius");
	belly_clearance = rule(p_rules, "belly_clearance");
	surface_margin = rule(p_rules, "surface_margin");
	ahead_m = rule(p_rules, "ahead_m");
	acceleration = rule(p_rules, "acceleration");
	rise_share = rule(p_rules, "rise_share");
	evade_gap = rule(p_rules, "evade_gap");
	dive_slack = rule(p_rules, "dive_slack");
	still_speed = rule(p_rules, "still_speed");
	gather_slack = rule(p_rules, "gather_slack");
}

// FishSwim._evade's first half with the gathered bodies (its levers): the bodies whose place this
// physics tick lies within reach plus the slack, the player last; none and no player within reach
// answers 0 (CLEAR). The fronts and the ceiling start empty.
int64_t FishSwimCore::evade(const Vector3 &p_at, double p_bed, const PackedFloat32Array &p_places, const Vector3 &p_player) {
	candidates.clear();
	fronts.clear();
	ceiling = std::numeric_limits<double>::infinity();
	floor_y = p_bed + belly + belly_clearance;
	const float *places = p_places.ptr();
	const int64_t count = p_places.size() / 3;
	for (int64_t index = 0; index < count; index++) {
		const double dx = double(p_at.x) - double(places[index * 3]);
		const double dz = double(p_at.z) - double(places[index * 3 + 1]);
		const double within = length + double(places[index * 3 + 2]) + gather_slack;
		if (dx * dx + dz * dz <= within * within) {
			candidates.push_back(index);
		}
	}
	const double player_far = Vector2(real_t(double(p_at.x) - double(p_player.x)), real_t(double(p_at.z) - double(p_player.z))).length();
	if (candidates.is_empty() && !(player_far <= length + player_radius)) {
		return 0;
	}
	candidates.push_back(count);
	return candidates.size();
}

int64_t FishSwimCore::candidate(int64_t p_index) const {
	return p_index >= 0 && p_index < int64_t(candidates.size()) ? candidates[p_index] : -1;
}

// Whether a body at `p_body` with `p_radius` lies within reach (FishSwim._evade's exact check).
bool FishSwimCore::within(const Vector3 &p_at, const Vector3 &p_body, double p_radius) const {
	const Vector3 flat(real_t(double(p_at.x) - double(p_body.x)), 0.0, real_t(double(p_at.z) - double(p_body.z)));
	return !(double(flat.length()) > length + p_radius);
}

// A body within reach, seen and not cleared above (FishSwim._evade's second half): the highest it
// may swim under it, else a front.
void FishSwimCore::add_body(const Vector3 &p_at, const Vector3 &p_body, double p_radius, double p_feet, double p_bed_there, const Vector3 &p_forward) {
	const Vector3 flat(real_t(double(p_at.x) - double(p_body.x)), 0.0, real_t(double(p_at.z) - double(p_body.z)));
	const double under = p_feet - evade_gap - back;
	Front front;
	front.normal = flat.length_squared() > 0.0001 ? flat.normalized() : -p_forward;
	front.gap = double(flat.length()) - p_radius - length * 0.5;
	if (!std::isnan(p_bed_there) && under >= MAX(floor_y, p_bed_there + belly + belly_clearance)) {
		ceiling = MIN(ceiling, under);
		// Not under it yet: no closer than its edge until it is.
		if (double(p_at.y) > under + dive_slack) {
			fronts.push_back(front);
		}
	} else {
		fronts.push_back(front);
	}
}

double FishSwimCore::get_ceiling() const {
	return ceiling;
}

// FishSwim._way: nothing of the wanted way toward a front, and away from each.
Vector3 FishSwimCore::way(const Vector3 &p_wanted) const {
	Vector3 result = p_wanted;
	for (const Front &front : fronts) {
		result -= front.normal * real_t(MIN(double(result.dot(front.normal)), 0.0));
	}
	for (const Front &front : fronts) {
		result += front.normal;
	}
	return result;
}

bool FishSwimCore::faces_into(const Vector3 &p_heading) const {
	for (const Front &front : fronts) {
		if (p_heading.dot(front.normal) < 0.0f) {
			return true;
		}
	}
	return false;
}

// FishSwim._hold_off: never closing on a front faster than it can stop at the body's edge.
Vector2 FishSwimCore::hold_off(Vector2 p_glide) const {
	for (const Front &front : fronts) {
		const Vector2 normal(front.normal.x, front.normal.z);
		const double closing = -double(p_glide.dot(normal));
		const double allowed = std::sqrt(2.0 * acceleration * MAX(front.gap, 0.0));
		if (closing > allowed) {
			p_glide += normal * real_t(closing - allowed);
		}
	}
	return p_glide;
}

bool FishSwimCore::deep_enough(const Vector2 &p_water) const {
	return !std::isnan(p_water.x) && double(p_water.x) - double(p_water.y) >= belly + belly_clearance;
}

// The water ahead it looks at (FishSwim.step's look ahead): past its snout and its braking
// distance; no point while it holds its place.
Vector3 FishSwimCore::ahead(const Vector3 &p_at, const Vector3 &p_heading, const Vector3 &p_velocity, double p_pace, double p_delta) {
	const double speed = Vector2(p_velocity.x, p_velocity.z).length();
	looking = p_pace > 0.0 || speed > still_speed;
	if (!looking) {
		return NO_POINT;
	}
	return p_at + p_heading * real_t(length * 0.5 + ahead_m + speed * speed / (2.0 * acceleration) + speed * p_delta);
}

// Its glide this step with the water seen ahead (`p_seen`, read where ahead() pointed): no stroke on
// toward water that does not take it nor into a front, held off the fronts. Returns where its bank's
// hold reads the water (FishSwim._keep_in), no point for a still glide.
Vector3 FishSwimCore::glide(const Vector3 &p_at, const Vector3 &p_heading, const Vector3 &p_velocity, double p_pace, const Vector2 &p_seen, double p_delta) {
	blocked = looking && !deep_enough(p_seen);
	const Vector3 target = p_heading * real_t(blocked || faces_into(p_heading) ? 0.0 : p_pace);
	Vector2 flat = Vector2(p_velocity.x, p_velocity.z).move_toward(Vector2(target.x, target.z), real_t(acceleration * p_delta));
	glide_flat = hold_off(flat);
	holding = !glide_flat.is_zero_approx();
	if (!holding) {
		return NO_POINT;
	}
	const Vector3 way_on(glide_flat.x, 0.0, glide_flat.y);
	return p_at + way_on * real_t(p_delta) + way_on.normalized() * real_t(length * 0.5);
}

// Its velocity this step: the glide kept where the water `p_kept` (read where glide() pointed) takes
// its snout, else stopped; its height toward its aim (its mind's or its band's, under the bodies'
// ceiling, its belly clear of the bed) at most at its rise rate.
Vector3 FishSwimCore::velocity(const Vector3 &p_at, const Vector2 &p_water, const Vector2 &p_kept, double p_wanted_height, double p_wanted_depth, bool p_rest, double p_delta) {
	if (holding && !deep_enough(p_kept)) {
		blocked = true;
		glide_flat = Vector2();
	}
	const double low = double(p_water.y) + belly + belly_clearance;
	double y = p_rest ? low : MIN(aim_y(p_water, p_wanted_height, p_wanted_depth), ceiling);
	y = MAX(y, low);
	const double rate = swim_pace * rise_share;
	const double rise = CLAMP((y - double(p_at.y)) / p_delta, -rate, rate);
	return Vector3(glide_flat.x, real_t(rise), glide_flat.y);
}

bool FishSwimCore::is_blocked() const {
	return blocked;
}

// FishSwim._aim_y: its mind's height (its belly clear of the bed, its back under the surface) or its
// band's.
double FishSwimCore::aim_y(const Vector2 &p_water, double p_wanted_height, double p_wanted_depth) const {
	if (std::isnan(p_wanted_height)) {
		return band_y(p_water, p_wanted_depth);
	}
	const double low = double(p_water.y) + belly + belly_clearance;
	return CLAMP(p_wanted_height, low, MAX(double(p_water.x) - back - surface_margin, low));
}

// FishSwim.band_y: its axis in its band for a depth wish (0 the band's top, 1 its bottom), under
// the surface where the water allows, its belly clear of the bed always.
double FishSwimCore::band_y(const Vector2 &p_water, double p_share) const {
	const double depth = double(p_water.x) - double(p_water.y);
	const double y = double(p_water.x) - depth * Math::lerp(band_top, band_bottom, CLAMP(p_share, 0.0, 1.0));
	const double low = double(p_water.y) + belly + belly_clearance;
	const double high = double(p_water.x) - back - surface_margin;
	return MAX(low, MIN(y, high));
}

void FishSwimCore::_bind_methods() {
	ClassDB::bind_method(D_METHOD("configure", "rules"), &FishSwimCore::configure);
	ClassDB::bind_method(D_METHOD("evade", "at", "bed", "places", "player"), &FishSwimCore::evade);
	ClassDB::bind_method(D_METHOD("candidate", "index"), &FishSwimCore::candidate);
	ClassDB::bind_method(D_METHOD("within", "at", "body", "radius"), &FishSwimCore::within);
	ClassDB::bind_method(D_METHOD("add_body", "at", "body", "radius", "feet", "bed_there", "forward"), &FishSwimCore::add_body);
	ClassDB::bind_method(D_METHOD("get_ceiling"), &FishSwimCore::get_ceiling);
	ClassDB::bind_method(D_METHOD("way", "wanted"), &FishSwimCore::way);
	ClassDB::bind_method(D_METHOD("ahead", "at", "heading", "velocity", "pace", "delta"), &FishSwimCore::ahead);
	ClassDB::bind_method(D_METHOD("glide", "at", "heading", "velocity", "pace", "seen", "delta"), &FishSwimCore::glide);
	ClassDB::bind_method(D_METHOD("velocity", "at", "water", "kept", "wanted_height", "wanted_depth", "rest", "delta"), &FishSwimCore::velocity);
	ClassDB::bind_method(D_METHOD("is_blocked"), &FishSwimCore::is_blocked);
	ClassDB::bind_method(D_METHOD("band_y", "water", "share"), &FishSwimCore::band_y);
}
