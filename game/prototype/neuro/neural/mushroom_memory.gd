extends RefCounted
## Mushroom-body style associative memory (neurobiological-ai.md §1.3 and §10,
## variant C), after the published architecture (Aso et al. 2014), not after
## connectome data: a context vector is expanded into a sparse Kenyon-cell
## code (fixed random fan-in, k winners), two output neurons read it
## (approach, avoid), and a dopamine-like teaching signal depresses the
## synapses of the active cells onto the opposite output. Weights relax back
## to 1.0 with a half-life (forgetting). Similar contexts share cells, so the
## memory generalises to neighbouring places and similar situations.

## Context layout: grid x grid place features (with neighbour spill) + flags.
const FLAGS := ["saw_player", "heard", "scent", "night"]
const NEIGHBOUR_SPILL := 0.5

var fan_in: Array = []           # per KC: PackedInt32Array of feature indices
var w_approach := PackedFloat32Array()
var w_avoid := PackedFloat32Array()
var active := 10
var punish_rate := 0.5
var reward_rate := 0.35
var half_life := 2880.0
var grid := 9
var cell := 4.0
var last_minute := 0.0
## Sparse codes per (place cell, flags): the code only changes when the
## situation does, so it is computed once per situation (wiring is fixed).
var _codes := {}
const CODE_CACHE_MAX := 256

## The wiring is species-wide (seeded by the profile), like a genome.
func configure(profile: Dictionary, wiring_seed: int) -> void:
	grid = int(profile.grid_cells)
	cell = float(profile.place_cell)
	active = int(profile.kc_active)
	punish_rate = float(profile.mb_punish)
	reward_rate = float(profile.mb_reward)
	half_life = float(profile.mb_half_life_min)
	var features := grid*grid+FLAGS.size()
	var state := wiring_seed|1
	fan_in.clear()
	for k in range(int(profile.kc_count)):
		var inputs := PackedInt32Array()
		for i in range(int(profile.kc_fan_in)):
			state ^= state<<13
			state ^= state>>7
			state ^= state<<17
			inputs.append(absi(state)%features)
		fan_in.append(inputs)
	w_approach.resize(fan_in.size())
	w_avoid.resize(fan_in.size())
	w_approach.fill(1.0)
	w_avoid.fill(1.0)

## Context vector for a position (relative to home) and situation flags.
func context(pos: Vector2, home: Vector2, flags: Dictionary) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(grid*grid+FLAGS.size())
	var half := grid/2
	var c := Vector2i(floori((pos.x-home.x)/cell)+half, floori((pos.y-home.y)/cell)+half)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var gx := c.x+dx
			var gy := c.y+dy
			if gx<0 or gy<0 or gx>=grid or gy>=grid: continue
			x[gy*grid+gx] = 1.0 if dx==0 and dy==0 else NEIGHBOUR_SPILL
	for i in range(FLAGS.size()):
		x[grid*grid+i] = float(flags.get(FLAGS[i], 0.0))
	return x

## Sparse code: the `active` KCs with the highest summed input (ties by index).
## An all-zero context (far outside the place grid, no flags) gives an empty
## code: nothing is learned there. grid_cells x place_cell must cover the
## home range plus the flee distance.
func encode(x: PackedFloat32Array) -> PackedInt32Array:
	# Top-k by insertion (k is small); ties keep the lower index.
	var top_sum := PackedFloat32Array()
	var code := PackedInt32Array()
	for k in range(fan_in.size()):
		var sum := 0.0
		for f: int in fan_in[k]: sum += x[f]
		if sum<=0.0 or (code.size()==active and sum<=top_sum[active-1]): continue
		var at := code.size()
		while at>0 and sum>top_sum[at-1]: at -= 1
		top_sum.insert(at, sum)
		code.insert(at, k)
		if code.size()>active:
			top_sum.resize(active)
			code.resize(active)
	return code

func code_for(pos: Vector2, home: Vector2, flags: Dictionary) -> PackedInt32Array:
	var key := "%d,%d|%d%d%d%d" % [floori((pos.x-home.x)/cell), floori((pos.y-home.y)/cell),
		int(flags.get("saw_player", 0.0)), int(flags.get("heard", 0.0)), int(flags.get("scent", 0.0)), int(flags.get("night", 0.0))]
	if not _codes.has(key):
		if _codes.size()>=CODE_CACHE_MAX: _codes.clear()
		_codes[key] = encode(context(pos, home, flags))
	return _codes[key]

## -1 (avoid) .. +1 (approach); 0 for an unknown context.
func valence(code: PackedInt32Array, now: float) -> float:
	_relax(now)
	if code.is_empty(): return 0.0
	var approach := 0.0
	var avoid := 0.0
	for k: int in code:
		approach += w_approach[k]
		avoid += w_avoid[k]
	return clampf((approach-avoid)/float(code.size()), -1.0, 1.0)

## Punishment depresses active KC -> approach synapses (net avoid), reward the
## KC -> avoid synapses (net approach). strength 0..1 scales the dopamine pulse.
func teach(code: PackedInt32Array, punish: bool, strength: float, now: float) -> void:
	_relax(now)
	var rate := (punish_rate if punish else reward_rate)*clampf(strength, 0.0, 1.0)
	for k: int in code:
		if punish: w_approach[k] *= 1.0-rate
		else: w_avoid[k] *= 1.0-rate

## Closed-form forgetting: every weight relaxes toward 1.0.
func _relax(now: float) -> void:
	if now-last_minute<1.0: return
	var keep := pow(0.5, (now-last_minute)/half_life)
	for k in range(w_approach.size()):
		w_approach[k] = 1.0-(1.0-w_approach[k])*keep
		w_avoid[k] = 1.0-(1.0-w_avoid[k])*keep
	last_minute = now

func as_data() -> Dictionary:
	return {"approach": Array(w_approach), "avoid": Array(w_avoid), "minute": last_minute}

func from_data(value: Dictionary) -> void:
	w_approach = PackedFloat32Array(value.approach)
	w_avoid = PackedFloat32Array(value.avoid)
	last_minute = float(value.minute)
