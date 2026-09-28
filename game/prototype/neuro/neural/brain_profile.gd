extends RefCounted
## Species data for the bio-inspired brains (docs/systems/neurobiological-ai.md
## §5). Everything a designer tunes lives here as data: sensor ranges, drive
## time constants, the named weight matrix and memory limits. The brain code
## reads only this dictionary, so a corruption or an individual trait is an
## edit of named numbers, never new code.

## Fox (Concept A). Inputs of the action units are sensor or drive names.
const FOX := {
	"tick_hz": 10.0,
	"sight_range_day": 14.0,
	"sight_range_min": 0.35,       # share of the day range in full darkness
	"sight_half_angle_deg": 120.0, # wide field of view
	"body_radius": 0.4,            # angular size of an approaching body
	"looming_ref": 0.9,            # rad/s of angular growth that counts as 1.0
	"scent_range": 2.0,
	"scent_life": 60.0,            # seconds a trail point stays readable
	"hearing_gain": 1.6,           # foxes hear well
	"sleep_hearing": 0.6,          # asleep: no sight, damped hearing
	"orient_noise": 0.05,          # orienting reflex: turn toward a sound above this
	"scan_seconds": 3.0,           # a sitting or watching fox looks around
	"home_range": 7.0,
	"drives": {
		# rise/decay in seconds; persistent fear decays slowly (integrator)
		"fear": {"rise": 0.25, "decay": 8.0},
		"curiosity": {"rise": 3.0, "decay": 10.0},
		"fatigue": {"rise": 600.0, "decay": 60.0},
	},
	"fear_inputs": {"looming": 1.6, "noise": 1.3, "place_danger": 0.8, "scent": 0.15},
	"curiosity_inputs": {"sight_player": 1.0, "scent": 0.3},
	"curiosity_fear_brake": 2.0,
	"circadian_fatigue": 0.3,      # extra rest pressure around noon (crepuscular fox)
	"actions": ["rest", "wander", "watch", "approach", "flee"],
	"weights": {
		"rest":     {"bias": -0.4, "fatigue": 1.1, "fear": -1.5, "curiosity": -0.6},
		"wander":   {"bias": 0.35, "fatigue": -0.5, "fear": -0.4},
		"watch":    {"bias": -0.35, "curiosity": 0.9, "sight_player": 0.35, "fear": -0.3},
		"approach": {"bias": -0.55, "curiosity": 1.2, "trust": 0.6, "fear": -1.8, "near_player": -1.2},
		"flee":     {"bias": -0.45, "fear": 1.9},
	},
	"hold_bonus": 0.12,            # hysteresis for the current action
	"min_hold": 0.8,               # seconds before a calm switch
	"startle": 0.55,               # fear onset that interrupts anything and teaches
	"comfort_distance": 3.0,
	"flee_distance": 9.0,
	# Memory (B): place cells and one actor trace per player
	"place_cell": 4.0,
	"memory_slots": 4,
	"place_half_life_min": 2880.0, # two game days
	"actor_half_life_min": 14400.0,# ten game days
	"calm_seconds": 10.0,          # calm watching needed to learn trust
	"trust_step": 0.25,
	"punish_scale": 1.0,
	"punish_min": 0.3,             # weakest teaching pulse of a flight onset
	# Mushroom body (C)
	"kc_count": 200,
	"kc_fan_in": 6,
	"kc_active": 10,
	"mb_punish": 0.5,
	"mb_reward": 0.35,
	"mb_half_life_min": 2880.0,
	"grid_cells": 9,               # place code: 9 x 9 cells of place_cell around home
	# Looming after Ache et al. 2019: velocity term + Gaussian size term (C)
	"gf_velocity": 0.8,
	"gf_size": 0.5,
	"gf_theta0": 0.6,
	"gf_sigma": 0.25,
}

## Action unit input value: sensors first, then drives, then extras.
static func input(name: String, senses: Dictionary, drives: Dictionary, extra: Dictionary) -> float:
	if senses.has(name): return float(senses[name])
	if drives.has(name): return float(drives[name])
	return float(extra.get(name, 0.0))
