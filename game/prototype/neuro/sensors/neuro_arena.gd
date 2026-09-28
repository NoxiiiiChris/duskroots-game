extends RefCounted
## Pure-data test world for the neuro prototype: flat ground (x/z as Vector2),
## wall segments, players, noise events, scent trails, lamps and the game
## clock. No scene, no physics, fully deterministic, runs headless. This is the
## stand-in for the planned host-side StimulusField (neurobiological-ai.md §5).

const TimeSystem := preload("res://scripts/gameplay/time_system.gd")

## Footsteps: a noise event every STEP_METRES of travel.
const STEP_METRES := 0.8
const WALK_LOUDNESS := 0.2
const SPRINT_LOUDNESS := 0.5
const BLAST_LOUDNESS := 0.9
## A noise of loudness 1.0 is heard up to NOISE_RANGE metres.
const NOISE_RANGE := 30.0
## Walls let this share of a sound through.
const WALL_DAMP := 0.35
const NOISE_LIFE := 0.5
const TRAIL_SPACING := 1.0
const TRAIL_MAX := 90
## Light: darkness keeps some moonlight; lamps add within their radius.
const NIGHT_DARKNESS := 0.8

var walls: Array = []           # [[Vector2 a, Vector2 b], …]
var players: Dictionary = {}    # id -> {pos, vel, sprinting, step, trail: [[pos, t], …]}
var noises: Array = []          # [{pos, loudness, t}]
var lamps: Array = []           # [{pos, radius}]
var bounds := Rect2(-20.0, -20.0, 40.0, 40.0)
var time := 0.0
var minute := 720.0
## Game minutes since the start (memory decay clock).
var total_minutes := 0.0

func add_player(id: String, pos: Vector2) -> void:
	players[id] = {"pos": pos, "vel": Vector2.ZERO, "sprinting": false, "step": 0.0, "trail": [[pos, 0.0]]}

## Moves a player (scripted or keyboard), emitting footsteps and trail points.
func move_player(id: String, pos: Vector2, dt: float, sprinting: bool) -> void:
	var p: Dictionary = players[id]
	var travelled: float = (pos-p.pos).length()
	p.vel = (pos-p.pos)/dt if dt>0.0 else Vector2.ZERO
	p.sprinting = sprinting
	p.pos = pos
	p.step += travelled
	if p.step>=STEP_METRES:
		p.step = 0.0
		emit_noise(pos, SPRINT_LOUDNESS if sprinting else WALK_LOUDNESS)
	var trail: Array = p.trail
	if (trail.back()[0] as Vector2).distance_to(pos)>=TRAIL_SPACING:
		trail.append([pos, time])
		if trail.size()>TRAIL_MAX: trail.pop_front()

func emit_noise(pos: Vector2, loudness: float) -> void:
	noises.append({"pos": pos, "loudness": loudness, "t": time})

func step(dt: float) -> void:
	time += dt
	advance_minutes(dt*TimeSystem.MINUTES_PER_SECOND)
	while not noises.is_empty() and time-float(noises[0].t)>NOISE_LIFE:
		noises.pop_front()

## Skips game time (the "next day" of the memory scenarios).
func advance_minutes(minutes: float) -> void:
	minute = fposmod(minute+minutes, float(TimeSystem.END_OF_DAY))
	total_minutes += minutes

func light_at(pos: Vector2) -> float:
	var light := 1.0-NIGHT_DARKNESS*TimeSystem.night_factor(int(minute))
	for lamp: Dictionary in lamps:
		var d: float = pos.distance_to(lamp.pos)
		if d<float(lamp.radius): light = maxf(light, 1.0-d/float(lamp.radius))
	return clampf(light, 0.0, 1.0)

## Line of sight: true when no wall segment crosses a -> b.
func los(a: Vector2, b: Vector2) -> bool:
	for wall: Array in walls:
		if Geometry2D.segment_intersects_segment(a, b, wall[0], wall[1])!=null: return false
	return true

## Heard loudness at pos: the loudest live event (walls damp; overlapping
## footsteps do not add up) and where it came from (hearing localises roughly).
func hear(pos: Vector2) -> Array:
	var loudest := 0.0
	var from := Vector2.ZERO
	for n: Dictionary in noises:
		var d: float = pos.distance_to(n.pos)
		var reach: float = NOISE_RANGE*float(n.loudness)
		if d>=reach: continue
		var level: float = float(n.loudness)*(1.0-d/reach)
		if not los(pos, n.pos): level *= WALL_DAMP
		if level>loudest:
			loudest = level
			from = n.pos
	return [clampf(loudest, 0.0, 1.0), from]

## Keeps a body inside the arena and out of walls (slides back on a crossing).
func constrain(from: Vector2, to: Vector2) -> Vector2:
	var result := Vector2(clampf(to.x, bounds.position.x, bounds.end.x), clampf(to.y, bounds.position.y, bounds.end.y))
	return result if los(from, result) else from
