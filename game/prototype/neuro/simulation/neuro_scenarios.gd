extends RefCounted
## Scripted test situations for one fox (neurobiological-ai.md §18). Each
## scenario sets up the arena, drives the player every step and measures what
## the fox did. The same script runs against every brain kind.

const Sim := preload("res://prototype/neuro/simulation/neuro_sim.gd")
const Arena := preload("res://prototype/neuro/sensors/neuro_arena.gd")

const WALK := 1.9
const SPRINT := 3.9
const MORNING := 480.0
const NIGHT := 1380.0
const STOP_METRES := 1.5
const SCARE_EVERY := 30.0
const SCARES := 3
const AWAY := Vector2(18.0, 18.0)
const DANGER_RADIUS := 4.0
const OBSERVE_SECONDS := 180.0
const DAY_MINUTES := 1440.0

const NAMES := ["sneak_day", "sprint_day", "sneak_night", "sprint_behind_wall", "rift_blast_10m", "calm_presence", "scare_then_return"]

## Runs one scenario; returns metrics plus the replay digest.
static func run(name: String, kind: String, seed_value: int = 7, scare: bool = true) -> Dictionary:
	var sim := Sim.new()
	var fox: Dictionary = sim.add_fox("fox", Vector2.ZERO, kind, seed_value)
	sim.arena.minute = NIGHT if name=="sneak_night" else MORNING
	var metrics := {"scenario": name, "brain": kind, "first_flee_distance": null, "closest": INF, "actions": {}}
	match name:
		"sneak_day", "sprint_day", "sneak_night": _approach(sim, fox, metrics, name=="sprint_day")
		"sprint_behind_wall": _behind_wall(sim, fox, metrics)
		"rift_blast_10m": _blast(sim, fox, metrics)
		"calm_presence": _calm(sim, fox, metrics)
		"scare_then_return": _scare_return(sim, fox, metrics, scare)
	metrics.digest = sim.digest()
	metrics.closest = snappedf(metrics.closest, 0.01)
	return metrics

static func _observe(sim: RefCounted, fox: Dictionary, metrics: Dictionary) -> void:
	var player: Vector2 = sim.arena.players.p1.pos
	var d: float = fox.pos.distance_to(player)
	metrics.closest = minf(metrics.closest, d)
	var action: String = fox.intention.action
	metrics.actions[action] = snappedf(float(metrics.actions.get(action, 0.0))+Sim.STEP, 0.01)
	if action=="flee" and metrics.first_flee_distance==null: metrics.first_flee_distance = snappedf(d, 0.01)

## The player walks or sprints straight at the fox from 18 m and stops at 1.5 m.
static func _approach(sim: RefCounted, fox: Dictionary, metrics: Dictionary, sprint: bool) -> void:
	sim.arena.add_player("p1", Vector2(0.0, 18.0))
	for i in range(int(20.0/Sim.STEP)):
		var p: Vector2 = sim.arena.players.p1.pos
		var to: Vector2 = fox.pos-p
		var next := p
		if to.length()>STOP_METRES: next = p+to.normalized()*minf((SPRINT if sprint else WALK)*Sim.STEP, to.length()-STOP_METRES)
		sim.arena.move_player("p1", next, Sim.STEP, sprint)
		sim.step()
		_observe(sim, fox, metrics)

## A wall between: the player sprints past 5 m away on the far side.
static func _behind_wall(sim: RefCounted, fox: Dictionary, metrics: Dictionary) -> void:
	sim.arena.walls.append([Vector2(-15.0, 3.0), Vector2(15.0, 3.0)])
	sim.arena.add_player("p1", Vector2(-14.0, 5.0))
	for i in range(int(10.0/Sim.STEP)):
		var p: Vector2 = sim.arena.players.p1.pos
		sim.arena.move_player("p1", p+Vector2(SPRINT*Sim.STEP, 0.0), Sim.STEP, true)
		sim.step()
		_observe(sim, fox, metrics)

## The player stands 10 m away and dissolves terrain three times (loud).
static func _blast(sim: RefCounted, fox: Dictionary, metrics: Dictionary) -> void:
	sim.arena.add_player("p1", Vector2(0.0, -10.0))
	for i in range(int(12.0/Sim.STEP)):
		if i in [int(4.0/Sim.STEP), int(5.0/Sim.STEP), int(6.0/Sim.STEP)]:
			sim.arena.emit_noise(sim.arena.players.p1.pos, Arena.BLAST_LOUDNESS)
		sim.arena.move_player("p1", sim.arena.players.p1.pos, Sim.STEP, false)
		sim.step()
		_observe(sim, fox, metrics)

## The player walks to 5.5 m and stands still for 90 s.
static func _calm(sim: RefCounted, fox: Dictionary, metrics: Dictionary) -> void:
	sim.arena.add_player("p1", Vector2(0.0, 12.0))
	var stand := Vector2(0.0, 5.5)
	for i in range(int(100.0/Sim.STEP)):
		var p: Vector2 = sim.arena.players.p1.pos
		var next := p.move_toward(stand, WALK*Sim.STEP)
		sim.arena.move_player("p1", next, Sim.STEP, false)
		sim.step()
		_observe(sim, fox, metrics)

## Memory: three sprint scares at the fox's home, one game day away, then
## 180 s of observation: share of time within 4 m of the scare place, and the
## same after six more game days (forgetting). scare=false is the control.
static func _scare_return(sim: RefCounted, fox: Dictionary, metrics: Dictionary, scare: bool) -> void:
	sim.arena.add_player("p1", AWAY)
	var place: Vector2 = fox.home
	for n in range(SCARES):
		for i in range(int(SCARE_EVERY/Sim.STEP)):
			var p: Vector2 = sim.arena.players.p1.pos
			var target: Vector2 = fox.pos if scare and i<int(8.0/Sim.STEP) else AWAY
			sim.arena.move_player("p1", p.move_toward(target, SPRINT*Sim.STEP), Sim.STEP, scare and i<int(8.0/Sim.STEP))
			sim.step()
	metrics.near_place_next_day = _share_near(sim, fox, place, DAY_MINUTES)
	metrics.near_place_day_7 = _share_near(sim, fox, place, DAY_MINUTES*6.0)
	metrics.memory = fox.brain.debug().get("memory", [])

static func _share_near(sim: RefCounted, fox: Dictionary, place: Vector2, skip_minutes: float) -> float:
	sim.arena.advance_minutes(skip_minutes)
	sim.arena.minute = MORNING
	var near := 0
	var steps := int(OBSERVE_SECONDS/Sim.STEP)
	for i in range(steps):
		sim.arena.move_player("p1", AWAY, Sim.STEP, false)
		sim.step()
		if fox.pos.distance_to(place)<=DANGER_RADIUS: near += 1
	return snappedf(float(near)/float(steps), 0.001)
