extends RefCounted
## Host-side creature simulation for the prototype (neurobiological-ai.md §9):
## fixed 60 Hz body steps, brains ticked at their tier rate and staggered,
## classical execution of intentions (steering, arrival, walls). Records a
## replay hash of every brain decision and the time spent in brain ticks.

const Arena := preload("res://prototype/neuro/sensors/neuro_arena.gd")
const Profile := preload("res://prototype/neuro/neural/brain_profile.gd")
const BrainClassic := preload("res://prototype/neuro/neural/brain_classic.gd")
const BrainBio := preload("res://prototype/neuro/neural/brain_bio.gd")
const TimeSystem := preload("res://scripts/gameplay/time_system.gd")

const STEP := 1.0/60.0
## LOD tiers: distance to the nearest player.
const ACTIVE_METRES := 24.0
const NEARBY_METRES := 60.0
const NEARBY_HZ := 2.0
const ARRIVE_METRES := 0.3

var arena := Arena.new()
var foxes: Array = []   # [{id, pos, vel, heading, home, brain, intention, accum, tier, skipped}]
var trace := HashingContext.new()
var brain_usec := 0
var brain_ticks := 0
## Benchmark switch: every creature ticks at the active rate.
var force_active := false

func _init() -> void:
	trace.start(HashingContext.HASH_SHA256)

static func make_brain(kind: String, seed_value: int) -> RefCounted:
	match kind:
		"classic": return BrainClassic.new(seed_value)
		"mushroom": return BrainBio.new(seed_value, true)
	return BrainBio.new(seed_value, false)

func add_fox(id: String, pos: Vector2, kind: String, seed_value: int) -> Dictionary:
	var fox := {"id": id, "pos": pos, "vel": Vector2.ZERO, "heading": Vector2(0, 1), "home": pos,
		"brain": make_brain(kind, seed_value), "intention": {"action": "idle", "target": pos, "speed": 0.0, "face": null},
		"accum": float(foxes.size()%6)/60.0, "tier": "active", "skipped": 0.0}
	foxes.append(fox)
	return fox

func _tier(pos: Vector2) -> String:
	if force_active: return "active"
	var nearest := INF
	for id: String in arena.players: nearest = minf(nearest, pos.distance_to(arena.players[id].pos))
	if nearest<=ACTIVE_METRES: return "active"
	return "nearby" if nearest<=NEARBY_METRES else "background"

func step() -> void:
	arena.step(STEP)
	for fox: Dictionary in foxes:
		var tier := _tier(fox.pos)
		if tier=="background":
			fox.skipped += STEP*TimeSystem.MINUTES_PER_SECOND
			fox.tier = tier
			continue
		if fox.tier=="background" and fox.skipped>0.0:
			fox.brain.catch_up(fox.skipped)
			fox.skipped = 0.0
		fox.tier = tier
		var hz: float = float(Profile.FOX.tick_hz) if tier=="active" else NEARBY_HZ
		fox.accum += STEP
		if fox.accum>=1.0/hz:
			var dt: float = fox.accum
			fox.accum = 0.0
			var started := Time.get_ticks_usec()
			fox.intention = fox.brain.tick(arena, fox, dt)
			brain_usec += Time.get_ticks_usec()-started
			brain_ticks += 1
			trace.update(("%s|%.3f|%s|%.2f,%.2f;" % [fox.id, arena.time, fox.intention.action, fox.pos.x, fox.pos.y]).to_utf8_buffer())
		_move(fox)

## Classical layer: steer toward the intention target, stop on arrival.
func _move(fox: Dictionary) -> void:
	var intention: Dictionary = fox.intention
	var desired := Vector2.ZERO
	var to: Vector2 = intention.target-fox.pos
	if float(intention.speed)>0.0 and to.length()>ARRIVE_METRES: desired = to.normalized()*float(intention.speed)
	fox.vel = (fox.vel as Vector2).move_toward(desired, Fadenfuchs.ACCELERATION*STEP)
	var next: Vector2 = arena.constrain(fox.pos, fox.pos+fox.vel*STEP)
	if next==fox.pos: fox.vel = Vector2.ZERO
	fox.pos = next
	if fox.vel.length()>0.05: fox.heading = fox.vel.normalized()
	elif intention.face!=null and (intention.face as Vector2)!=fox.pos: fox.heading = ((intention.face as Vector2)-fox.pos).normalized()

## Final replay hash. Single use per Sim: it finishes the running hash.
func digest() -> String:
	return trace.finish().hex_encode()
