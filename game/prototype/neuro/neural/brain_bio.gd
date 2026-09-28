extends RefCounted
## Brains B and C (neurobiological-ai.md §5, §17 Concept A): senses -> drives
## (leaky integrators) -> named weight matrix with winner-take-all and
## hysteresis -> intention. Only perception reaches the brain.
## B remembers with a few place/actor traces; C ("mushroom") replaces them by
## a mushroom-body style sparse code and uses the Ache et al. looming model.
## The brain never moves the body; it returns an intention the body executes.

const Profile := preload("res://prototype/neuro/neural/brain_profile.gd")
const Senses := preload("res://prototype/neuro/sensors/neuro_senses.gd")
const TimeSystem := preload("res://scripts/gameplay/time_system.gd")
const PlaceMemory := preload("res://prototype/neuro/neural/place_memory.gd")
const MushroomMemory := preload("res://prototype/neuro/neural/mushroom_memory.gd")
## Species-wide mushroom-body wiring seed (same "genome" for every fox).
const WIRING_SEED := 70519
const ARRIVE_METRES := 0.3
const WANDER_CANDIDATES := 3
const DANGER_WEIGHT := 3.0
const DISTANCE_WEIGHT := 0.3
const SLEEP_FATIGUE := 0.7

var kind := "bio"
var profile: Dictionary = Profile.FOX
var drives := {"fear": 0.0, "curiosity": 0.0, "fatigue": 0.3}
var action := "wander"
var held := 0.0
var last_theta := 0.0
var calm_time := 0.0
var wander_to: Variant = null
var threat_memory: Variant = null
var rng_state := 1
var rest_kind := "sit"
var scan_dir := Vector2(0, 1)
var scan_timer := 0.0
var places := PlaceMemory.new()
var mushroom := MushroomMemory.new()
var last := {}

func _init(seed_value: int = 1, use_mushroom: bool = false) -> void:
	rng_state = seed_value|1
	kind = "mushroom" if use_mushroom else "bio"
	# Own copy: an individual trait or a corruption edits this fox only.
	profile = Profile.FOX.duplicate(true)
	places.configure(profile)
	if use_mushroom: mushroom.configure(profile, WIRING_SEED)

func _roll() -> float:
	rng_state ^= rng_state<<13
	rng_state ^= rng_state>>7
	rng_state ^= rng_state<<17
	return float(absi(rng_state)%10000)/10000.0

static func _integrate(value: float, target: float, rise: float, decay: float, dt: float) -> float:
	var tau := rise if target>value else decay
	return value+(target-value)*minf(1.0, dt/maxf(tau, 0.001))

func _flags(senses: Dictionary, night: bool) -> Dictionary:
	return {"saw_player": 1.0 if senses.sight_player>0.0 else 0.0, "heard": 1.0 if senses.noise>0.05 else 0.0,
		"scent": 1.0 if senses.scent>0.2 else 0.0, "night": 1.0 if night else 0.0}

## Learned valence of a place for the current situation (-1 avoid .. +1 approach).
func _valence_at(pos: Vector2, home: Vector2, flags: Dictionary, now: float) -> float:
	if kind=="mushroom": return mushroom.valence(mushroom.code_for(pos, home, flags), now)
	return places.valence(PlaceMemory.place_key(pos, float(profile.place_cell)), now)

func tick(arena: RefCounted, body: Dictionary, dt: float) -> Dictionary:
	var pos: Vector2 = body.pos
	var home: Vector2 = body.home
	var now: float = arena.total_minutes
	var senses := Senses.sense(arena, pos, body.heading, profile, last_theta, dt, action=="rest" and rest_kind=="sleep")
	last_theta = senses.theta
	var night: bool = senses.light<0.5
	var flags := _flags(senses, night)
	var valence := _valence_at(pos, home, flags, now)
	var place_danger := maxf(0.0, -valence)
	# C has no actor channel: "seeing the player here" is part of its context code,
	# so the positive side of that valence stands for trust.
	var trust := maxf(0.0, places.valence("actor:any", now)) if kind=="bio" else maxf(0.0, valence)
	var looming: float = senses.looming_gf if kind=="mushroom" else senses.looming
	# Drives.
	var inputs := {"looming": looming, "noise": senses.noise, "place_danger": place_danger, "scent": senses.scent}
	var fear_target := 0.0
	for name: String in profile.fear_inputs: fear_target += float(profile.fear_inputs[name])*float(inputs.get(name, 0.0))
	drives.fear = _integrate(drives.fear, clampf(fear_target, 0.0, 1.0), profile.drives.fear.rise, profile.drives.fear.decay, dt)
	var curious_target := 0.0
	for name: String in profile.curiosity_inputs: curious_target += float(profile.curiosity_inputs[name])*float(senses.get(name, 0.0))
	curious_target *= maxf(0.0, 1.0-float(profile.curiosity_fear_brake)*drives.fear)
	drives.curiosity = _integrate(drives.curiosity, clampf(curious_target, 0.0, 1.0), profile.drives.curiosity.rise, profile.drives.curiosity.decay, dt)
	if action=="rest": drives.fatigue = maxf(0.0, drives.fatigue-dt/float(profile.drives.fatigue.decay))
	else: drives.fatigue = minf(1.0, drives.fatigue+dt/float(profile.drives.fatigue.rise))
	var noon := 0.5+0.5*cos((arena.minute-720.0)/1440.0*TAU)
	var tired: float = clampf(drives.fatigue+float(profile.circadian_fatigue)*noon*(1.0-drives.fatigue), 0.0, 1.0)
	# Learning (trust): calm watching of a player teaches approach.
	var startle: float = profile.startle
	if senses.player_pos!=null and drives.fear<0.1 and action in ["watch", "approach"]:
		calm_time += dt
		if calm_time>=float(profile.calm_seconds):
			calm_time = 0.0
			if kind=="mushroom": mushroom.teach(mushroom.code_for(pos, home, flags), false, 1.0, now)
			else: places.learn("actor:any", float(profile.trust_step), now)
	if senses.threat_from!=null and drives.fear>0.2: threat_memory = senses.threat_from
	# Action selection: named weights, winner-take-all with hysteresis.
	var extra := {"trust": trust, "fatigue": tired}
	var outputs := {}
	var best := action
	var best_value := -INF
	for unit: String in profile.actions:
		var value := 0.0
		for name: String in profile.weights[unit]:
			var w := float(profile.weights[unit][name])
			value += w if name=="bias" else w*(float(extra[name]) if extra.has(name) else Profile.input(name, senses, drives, extra))
		outputs[unit] = value
		var ranked := value+(float(profile.hold_bonus) if unit==action else 0.0)
		if ranked>best_value:
			best_value = ranked
			best = unit
	held += dt
	if best!=action and (held>=float(profile.min_hold) or (best=="flee" and drives.fear>=startle)):
		action = best
		held = 0.0
		if action=="wander": wander_to = null
		# Learning (danger): the onset of a flight is the teaching event, its
		# strength the fear at that moment (a dopamine-like pulse).
		if action=="flee": _punish(pos, home, flags, now)
	var intention := _intention(pos, home, senses, flags, now, dt)
	last = {"sensors": {"sight_player": senses.sight_player, "looming": looming, "noise": senses.noise, "scent": senses.scent,
			"light": senses.light, "place_danger": place_danger},
		"drives": {"fear": drives.fear, "curiosity": drives.curiosity, "fatigue": tired, "trust": trust},
		"outputs": outputs, "state": action, "intention": intention.action, "memory": _memory_view(now)}
	return intention

func _intention(pos: Vector2, home: Vector2, senses: Dictionary, flags: Dictionary, now: float, dt: float) -> Dictionary:
	if action=="rest" and rest_kind!="sleep" and drives.fatigue>SLEEP_FATIGUE: rest_kind = "sleep"
	elif action!="rest": rest_kind = "sit"
	var result := {"action": action, "target": pos, "speed": 0.0, "face": _face(pos, senses, dt), "rest_kind": rest_kind}
	match action:
		"flee":
			var from = senses.threat_from if senses.threat_from!=null else threat_memory
			var away: Vector2 = (pos-from).normalized() if from!=null and pos!=from else Vector2.RIGHT.rotated(_roll()*TAU)
			result.merge({"target": pos+away*float(profile.flee_distance), "speed": Fadenfuchs.FLEE_SPEED, "face": null}, true)
		"approach":
			if senses.player_pos!=null and pos.distance_to(senses.player_pos)>float(profile.comfort_distance):
				result.merge({"target": senses.player_pos, "speed": Fadenfuchs.WANDER_SPEED*0.8}, true)
		"wander":
			if wander_to==null or pos.distance_to(wander_to)<ARRIVE_METRES: wander_to = _pick_wander(pos, home, flags, now)
			result.merge({"target": wander_to, "speed": Fadenfuchs.WANDER_SPEED, "face": null}, true)
	return result

func _punish(pos: Vector2, home: Vector2, flags: Dictionary, now: float) -> void:
	var strength := maxf(float(profile.punish_min), drives.fear)
	if kind=="mushroom": mushroom.teach(mushroom.code_for(pos, home, flags), true, strength, now)
	else: places.learn(PlaceMemory.place_key(pos, float(profile.place_cell)), -float(profile.punish_scale)*strength, now)
	calm_time = 0.0

## Where a standing creature looks: a seen player, else toward a sound
## (orienting reflex), else it scans around every few seconds.
func _face(pos: Vector2, senses: Dictionary, dt: float):
	if senses.player_pos!=null: return senses.player_pos
	if senses.noise_from!=null and float(senses.noise)>float(profile.orient_noise): return senses.noise_from
	scan_timer -= dt
	if scan_timer<=0.0:
		scan_timer = float(profile.scan_seconds)*(0.5+_roll())
		scan_dir = Vector2.RIGHT.rotated(_roll()*TAU)
	return pos+scan_dir

## Best of a few random spots around home; learned danger pushes it away.
func _pick_wander(pos: Vector2, home: Vector2, flags: Dictionary, now: float) -> Vector2:
	var best := home
	var best_score := -INF
	for i in range(WANDER_CANDIDATES):
		var angle := _roll()*TAU
		var spot := home+Vector2(cos(angle), sin(angle))*(1.5+_roll()*(float(profile.home_range)-1.5))
		var score := DANGER_WEIGHT*minf(0.0, _valence_at(spot, home, flags, now))-DISTANCE_WEIGHT*pos.distance_to(spot)/float(profile.home_range)
		if score>best_score:
			best_score = score
			best = spot
	return best

func _memory_view(now: float) -> Array:
	if kind=="mushroom":
		var depressed := 0
		for k in range(mushroom.w_approach.size()):
			if mushroom.w_approach[k]<0.95 or mushroom.w_avoid[k]<0.95: depressed += 1
		return ["KC synapses changed: %d/%d" % [depressed, mushroom.w_approach.size()]]
	return places.slots.map(func(s: Dictionary) -> String: return "%s %+.2f (s%.2f)" % [s.key, s.valence, places.strength_of(s, now)])

## Background tier: drives decay in closed form; memories decay on their own clock.
func catch_up(minutes: float) -> void:
	var seconds := minutes/TimeSystem.MINUTES_PER_SECOND
	drives.fear *= exp(-seconds/float(profile.drives.fear.decay))
	drives.curiosity *= exp(-seconds/float(profile.drives.curiosity.decay))

func debug() -> Dictionary:
	return last

func as_data() -> Dictionary:
	# Saved at full precision (JSON full_precision) so a restored brain replays exactly;
	# the 64-bit RNG state goes as a string (JSON numbers are doubles).
	var data := {"kind": kind, "drives": drives.duplicate(),
		"action": action, "held": held, "last_theta": last_theta, "calm": calm_time, "rng": str(rng_state),
		"rest_kind": rest_kind, "scan": [scan_dir.x, scan_dir.y, scan_timer],
		"wander_to": null if wander_to==null else [wander_to.x, wander_to.y],
		"threat": null if threat_memory==null else [threat_memory.x, threat_memory.y]}
	data["memory"] = mushroom.as_data() if kind=="mushroom" else places.as_data()
	return data

func from_data(value: Dictionary) -> void:
	drives = value.drives.duplicate()
	action = value.action
	held = value.held
	last_theta = value.last_theta
	calm_time = value.calm
	rng_state = str(value.rng).to_int()
	rest_kind = value.rest_kind
	scan_dir = Vector2(value.scan[0], value.scan[1])
	scan_timer = value.scan[2]
	wander_to = null if value.wander_to==null else Vector2(value.wander_to[0], value.wander_to[1])
	threat_memory = null if value.threat==null else Vector2(value.threat[0], value.threat[1])
	if kind=="mushroom": mushroom.from_data(value.memory)
	else: places.from_data(value.memory)
