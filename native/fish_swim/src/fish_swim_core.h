#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/templates/local_vector.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector3.hpp>

namespace godot {

// The computing parts of a fish's swim step (FishSwim, game/scripts/entities/fish/fish_swim.gd):
// the evasion's reach and fronts, the way, the look ahead's point, the glide with its hold-off,
// the bank's hold and the aim. A prototype for a measurement (Documentation/plan/performance.md
// section 10, user 2026-10-29: logic only): the reads (bed rays, surface reads) stay FishSwim's
// GDScript calls and come in as arguments. Between the calls of one step it holds the fronts,
// the ceiling and the glide; the rules (FishSwim's constants) and the fish's body come in once
// (configure). Scalars are doubles and vectors real_t, as in GDScript.
class FishSwimCore : public RefCounted {
	GDCLASS(FishSwimCore, RefCounted)

	// A body it cannot dive under or is not under yet: the flat way from the body to it, how far
	// its snout is from the body's edge.
	struct Front {
		Vector3 normal;
		double gap = 0.0;
	};

	// Its body (m, m/s) and the rules (FishSwim's constants).
	double length = 0.0;
	double back = 0.0;
	double belly = 0.0;
	double band_top = 0.0;
	double band_bottom = 1.0;
	double swim_pace = 0.0;
	double player_radius = 0.0;
	double belly_clearance = 0.0;
	double surface_margin = 0.0;
	double ahead_m = 0.0;
	double acceleration = 0.0;
	double rise_share = 0.0;
	double evade_gap = 0.0;
	double dive_slack = 0.0;
	double still_speed = 0.0;
	double gather_slack = 0.0;

	// This step's evasion: the bodies that may reach it (indices of the gathered places, their
	// count for the player), the lowest its axis keeps over the bed, the fronts and the ceiling.
	LocalVector<int64_t> candidates;
	double floor_y = 0.0;
	LocalVector<Front> fronts;
	double ceiling = 0.0;
	// This step's look ahead (whether it looked), its glide, whether its bank's hold looks (the
	// glide is not still) and whether no stroke goes on.
	bool looking = false;
	Vector2 glide_flat;
	bool holding = false;
	bool blocked = false;

	bool deep_enough(const Vector2 &p_water) const;
	bool faces_into(const Vector3 &p_heading) const;
	Vector2 hold_off(Vector2 p_glide) const;
	double aim_y(const Vector2 &p_water, double p_wanted_height, double p_wanted_depth) const;

protected:
	static void _bind_methods();

public:
	void configure(const Dictionary &p_rules);
	int64_t evade(const Vector3 &p_at, double p_bed, const PackedFloat32Array &p_places, const Vector3 &p_player);
	int64_t candidate(int64_t p_index) const;
	bool within(const Vector3 &p_at, const Vector3 &p_body, double p_radius) const;
	void add_body(const Vector3 &p_at, const Vector3 &p_body, double p_radius, double p_feet, double p_bed_there, const Vector3 &p_forward);
	double get_ceiling() const;
	Vector3 way(const Vector3 &p_wanted) const;
	Vector3 ahead(const Vector3 &p_at, const Vector3 &p_heading, const Vector3 &p_velocity, double p_pace, double p_delta);
	Vector3 glide(const Vector3 &p_at, const Vector3 &p_heading, const Vector3 &p_velocity, double p_pace, const Vector2 &p_seen, double p_delta);
	Vector3 velocity(const Vector3 &p_at, const Vector2 &p_water, const Vector2 &p_kept, double p_wanted_height, double p_wanted_depth, bool p_rest, double p_delta);
	bool is_blocked() const;
	double band_y(const Vector2 &p_water, double p_share) const;
};

} // namespace godot
