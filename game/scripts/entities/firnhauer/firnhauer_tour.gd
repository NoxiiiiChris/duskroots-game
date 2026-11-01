class_name FirnhauerTour
extends RefCounted
## What one Firnhauer does on its test stage (FirnhauerStage), step by step and round again: it walks its round in each
## gait, then plays every other clip of its export in the order they join (in, loop, out), a load unit's first when it
## has been loaded. A clip's unit is let go when the clips move on to another. `skip` jumps to the next step.

## Each gait's stretch of the round (m), and how often a looping clip plays.
const GAIT_METRES := 14.0
const LOOP_CYCLES := 2
const ROUND_RADIUS_M := 7.0
const CENTRE_M := 0.5
const IN := "_in"
const OUT := "_out"
const FOLLOWERS: Array[String] = ["turn_","_start","_stop_","_left_","_right_","_to_","_hit_"]

var actor: FirnhauerActor
var centre: Vector3
var round_radius_m := ROUND_RADIUS_M
var steps: Array[Dictionary] = []
var index := -1
var _metres := 0.0
var _last := Vector3.ZERO
var _playing := false
var _look := Vector3.ZERO
var _unit := ""

func _init(on_actor: FirnhauerActor, round_centre: Vector3) -> void:
	actor = on_actor
	centre = round_centre
	steps = plan(actor.data)

## The tour of an export: its gaits, then its other clips, the phases of one clip together.
static func plan(data: Dictionary) -> Array[Dictionary]:
	var planned: Array[Dictionary] = []
	for gait: String in data.runtime.gaits: planned.append({"gait":gait})
	var clips: Array[String] = []
	for clip: String in data.timing_ms:
		if not _follower(clip,data): clips.append(clip)
	clips.sort_custom(func(a: String, b: String) -> bool: return _order(a,data)<_order(b,data))
	for clip: String in clips: planned.append({"clip":clip,"cycles":LOOP_CYCLES if bool(data.loop.get(clip,false)) else 1})
	return planned

## A locomotion clip: the gaits play it.
static func _follower(clip: String, data: Dictionary) -> bool:
	if data.runtime.gaits.has(clip): return true
	for part: String in FOLLOWERS:
		if clip.contains(part): return true
	return false

## A clip's place: by its load unit, then its stem, then in, loop, out.
static func _order(clip: String, data: Dictionary) -> String:
	var stem := clip.trim_suffix(IN).trim_suffix(OUT)
	var phase := 0 if clip.ends_with(IN) else (2 if clip.ends_with(OUT) else 1)
	return "%s|%s|%d" % [str(data.load_units.clips.get(clip,"")),stem,phase]

func current() -> String:
	if index<0 or index>=steps.size(): return ""
	var step := steps[index]
	return str(step.get("gait",step.get("clip","")))

func skip() -> void:
	_playing = false
	actor.told_clip = ""
	_next()

## It looks an octant on when it stands.
func turn() -> void:
	var ahead := CardinalFacing.screen_to_world(OctantFacing.screen_vector(actor.facing))
	_look = ahead.rotated(Vector3.UP,TAU/float(OctantFacing.DIRECTIONS.size()))

func tick() -> void:
	if index<0: _next()
	var step := steps[index]
	if step.has("gait"): _walk(str(step.gait))
	else: _clip(str(step.clip),int(step.cycles))

func _walk(gait: String) -> void:
	# A gait of a load group waits for its group: without its frames the body would slide along in the rest pose.
	if not _unit_ready(actor.look.unit_of(gait)):
		_last = actor.global_position
		return
	_metres += actor.global_position.distance_to(_last)
	_last = actor.global_position
	if _metres>=GAIT_METRES:
		actor.walker.lead(Vector3.ZERO,gait)
		if actor.walker.resting(): _next()
		return
	var out := actor.global_position-centre
	out.y = 0.0
	# In the middle of its round it sets out the way it faces.
	var way := out.rotated(Vector3.UP,PI*0.5).normalized() if out.length()>=CENTRE_M else CardinalFacing.screen_to_world(OctantFacing.screen_vector(actor.facing))
	if out.length()>round_radius_m: way = (way-out.normalized()).normalized()
	actor.walker.lead(way,gait)

func _clip(clip: String, cycles: int) -> void:
	if _playing:
		if actor.told_clip.is_empty():
			_playing = false
			_next()
		return
	actor.walker.lead(Vector3.ZERO,"",_look)
	if _unit_ready(actor.look.unit_of(clip)): _playing = actor.play(clip,cycles)

## The step's load unit is held; the last step's goes when it was another, one that cannot load is left out (fails
## closed). While it is on its way the figure stands.
func _unit_ready(unit: String) -> bool:
	if unit!=_unit:
		actor.let_go_of_unit(_unit)
		_unit = unit
	if actor.want_unit(unit): return true
	actor.walker.lead(Vector3.ZERO,"",_look)
	if CreatureFrameLoader.failed_roots.has(CreatureLibraries.part(actor.root,unit)): _next()
	return false

func _next() -> void:
	index = (index+1)%steps.size()
	_metres = 0.0
	_last = actor.global_position
