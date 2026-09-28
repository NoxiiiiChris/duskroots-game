extends RefCounted
## Perception instead of omniscience (neurobiological-ai.md §6): turns the
## arena into a normalised sensor vector for one creature under physical
## limits (range shrinking with darkness, field of view, line of sight, sound
## falloff and walls, scent trails). The creature never reads a player's
## position unless one of its senses delivers it.

## Output keys: sight_player, near_player, looming, looming_gf, noise, scent,
## light, and the vectors player_pos / threat_from (or null) plus theta.
## Asleep: eyes closed (no sight), hearing damped.
static func sense(arena: RefCounted, pos: Vector2, heading: Vector2, profile: Dictionary, last_theta: float, dt: float, asleep: bool = false) -> Dictionary:
	var light: float = arena.light_at(pos)
	var sight_range: float = float(profile.sight_range_day)*lerpf(float(profile.sight_range_min), 1.0, light)
	var half_angle := deg_to_rad(float(profile.sight_half_angle_deg))
	var result := {"sight_player": 0.0, "near_player": 0.0, "looming": 0.0, "looming_gf": 0.0,
		"noise": 0.0, "scent": 0.0, "light": light, "player_pos": null, "threat_from": null, "noise_from": null, "theta": 0.0}
	# Sight: nearest visible player.
	var best := INF
	for id: String in ([] if asleep else arena.players.keys()):
		var p: Dictionary = arena.players[id]
		var to: Vector2 = p.pos-pos
		var d := to.length()
		if d>sight_range or d>=best: continue
		if d>0.01 and heading.length_squared()>0.0 and absf(heading.angle_to(to))>half_angle: continue
		if not arena.los(pos, p.pos): continue
		best = d
		result.player_pos = p.pos
	if result.player_pos!=null:
		result.sight_player = 1.0-best/sight_range
		result.near_player = clampf(1.0-best/float(profile.comfort_distance), 0.0, 1.0)
		# Looming: angular size and its growth (LPLC2/LC4 idea). Only a seen body looms.
		var theta := 2.0*atan(float(profile.body_radius)/maxf(best, 0.05))
		result.theta = theta
		var growth := maxf(0.0, (theta-last_theta)/dt) if last_theta>0.0 and dt>0.0 else 0.0
		result.looming = clampf(growth/float(profile.looming_ref), 0.0, 1.0)
		# Ache et al. 2019 giant-fibre model: velocity term + Gaussian size term.
		var size_term := exp(-pow(theta-float(profile.gf_theta0), 2.0)/(2.0*pow(float(profile.gf_sigma), 2.0)))
		result.looming_gf = clampf(float(profile.gf_velocity)*result.looming+float(profile.gf_size)*size_term, 0.0, 1.0)
		result.threat_from = result.player_pos
	# Hearing.
	var heard: Array = arena.hear(pos)
	result.noise = clampf(float(heard[0])*float(profile.hearing_gain)*(float(profile.sleep_hearing) if asleep else 1.0), 0.0, 1.0)
	result.noise_from = heard[1] if heard[0]>0.0 else null
	if result.threat_from==null and heard[0]>0.0: result.threat_from = heard[1]
	# Scent: freshest trail point within reach (works behind walls).
	var scent_range: float = profile.scent_range
	for id: String in arena.players:
		for point: Array in arena.players[id].trail:
			if (point[0] as Vector2).distance_to(pos)<=scent_range:
				result.scent = maxf(result.scent, 1.0-(arena.time-float(point[1]))/float(profile.scent_life))
	result.scent = clampf(result.scent, 0.0, 1.0)
	return result
