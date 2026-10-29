class_name FishSwim
extends RefCounted
## How a fish's body swims (fish F2; user 2026-10-24/25). It glides on
## smoothly at the pace of the clip it shows while its poses change at the
## world's 100 ms beat (BeatLoops on its export's swim table: hover, swim,
## sprint and, for a kind that rests, rest; start and stop between hover and
## swim, the 45-degree turns; the paces of library.json runtime.swim). It
## swims where it faces and turns an octant a beat toward the way its mind
## wants. It keeps to its kind's depth band, a share of the water column
## where it is (game/data/creatures/fish.json), its belly clear of the bed;
## where the water is too shallow for its band it swims on with its back out
## of the water (wading water), and it takes no stroke on to where its belly
## would touch the bed, the water ends or lava begins: it looks as far ahead
## as it needs to stop, and its snout never glides past the water's edge. It
## never shoves a body nor is shoved: from its own length past another body's
## edge it dives under it where the water under that body allows, else it
## turns away first and closes on it no further than its snout at the body's
## edge. A jumper (its export's jump
## phases) leaps a ballistic arc under the world's gravity, its belly one
## body length over the surface at the top, on at its jump clip's pace; when
## it leaps is its mind's (F4, FishBrain), as when it snaps: the snap clip on
## its timing, lunging on as it slows, its bite at the snap's bite pose.
## Pure rules on the body's place and the world's queries (WorldRoot), the
## same on a host; what is seen and heard follows its signals.

## Left the water at `at` (a jump), came back into it, broke the surface
## with its back on a beat (wading water), found no water to swim in.
signal left_water(at: Vector3)
signal entered_water(at: Vector3)
signal broke_surface(at: Vector3)
signal stranded(at: Vector3)
## Its snap's bite at `at` (its snout).
signal bit(at: Vector3)

const PlayerScript := preload("res://scripts/gameplay/player.gd")

## Its ways of swimming (the swim table's loops) and the clips between them.
const HOVER := "hover"
const SWIM := "swim"
const SPRINT := "sprint"
const REST := "rest"
const START_CLIP := "swim_start"
const STOP_CLIP := "swim_stop"
const LEFT_CLIP := "turn_left"
const RIGHT_CLIP := "turn_right"
const JUMP_CLIP := "jump"
const SNAP_CLIP := "snap"
## The snap clip's pose its bite lands on.
const SNAP_BITE_POSE := 1
## The middle of its band (its mind's depth wish: 0 the band's top, 1 its
## bottom).
const BAND_MIDDLE := 0.5
## Its belly keeps this clear of the bed, its back this far under the surface
## while the water allows (m).
const BELLY_CLEARANCE := 0.05
const SURFACE_MARGIN := 0.02
## It looks this far past its snout and its braking distance for the water
## ahead (m).
const AHEAD_M := 0.2
## Its glide speeds up and slows down by this (m/s^2); it rises and sinks at
## most at this share of its swim pace.
const ACCELERATION := 4.0
const RISE_SHARE := 0.5
## Under a body it keeps this far below its feet (m); it counts as under it
## within DIVE_SLACK of that height.
const EVADE_GAP := 0.1
const DIVE_SLACK := 0.01
## The bed is looked for this far under the surface (m; GeneratedWorld's
## terrain_ray range) on these layers; walls, rocks and pieces stop it.
const BED_DEPTH := 50.0
const BED_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES
const WALL_MASK := PhysicsLayers.CLIFFS|PhysicsLayers.SOLID_PROPS|PhysicsLayers.PIECES
## Below this speed (m/s) and this step (m) it holds its place: no look
## ahead, no new bed under it (fish performance, user 2026-10-26: most fish
## hover most of the time).
const STILL_SPEED := 0.01
const STILL_STEP := 0.001
## The water's surface over a 0.5 m terrain column it swims over or looks at
## is read again after COLUMN_S (the water model moves slowly), at most
## COLUMN_MEMORY of them kept; the bed is always read by a ray at the point
## itself (an edge under water can lie inside a terrain column, Codex
## 2026-10-26), under it where it stands kept as long while it has not moved
## (a dug or filled bed shows within COLUMN_S). Fish performance, user 2026-10-26: four column reads
## a tick were most of a fish's cost. Counted in physics ticks (column_ticks:
## 6 at 60 Hz, 3 at 30 Hz; PhysicsRate).
const COLUMN_S := 0.1
const COLUMN_MEMORY := 8
## The bodies round the fish are gathered with their places once a physics
## tick (a body that went this far since is still found, m), and no body
## within reach answers at once (fish performance, user 2026-10-28, measured
## in bench_fish: the evasion 0.62 -> 0.42 of the untouched parts).
const GATHER_SLACK_M := 1.0
const CLEAR := {"ceiling":INF,"fronts":[]}
## The developer switch that leaves these out (a reading's comparison).
const OFF_SWITCH := "--no-fish-levers"
## Its jump's top: the belly this many body lengths over the surface.
const JUMP_LENGTHS := 1.0
## A leap's phases each end on the first tick past their time: its reach
## counts this many ticks more (takeoff, air, entry).
const JUMP_TICK_RESERVE := 3
## The phases of a jump: rising to the surface (the takeoff pose), in the
## air, diving back in (the entry pose).
enum Jump {NONE,TAKEOFF,AIR,ENTRY}

var fish: Fish
var loops: BeatLoops
## Its world (WorldRoot.of, found once while it is in the tree), the
## surfaces it read lately (terrain column -> [surface, physics frame]) and
## the bed it read under it last (x, z, bed) with the frame it was read in.
var _world: WorldRoot
var _columns := {}
## Whether the gathered bodies are used (the switch).
static var levers := not (OFF_SWITCH in OS.get_cmdline_user_args())
var _bed_here := Vector3(NAN,NAN,NAN)
var _bed_frame := -1
## Its export's swim table (library.json runtime.swim) and its kind's body
## (fish.json: band, back_m, belly_m).
var table: Dictionary
var body: Dictionary
## An individual's size (its paces and its body scale with it; F3).
var size := 1.0
## No stroke on: the water ahead ends, is too shallow or is lava.
var blocked := false
## It is out of water to swim in (noted once until it swims again).
var aground := false
## The surface over it at its last step (NAN: none; its look reads it).
var surface := NAN
var jump := Jump.NONE
var _jump_ms := 0.0
var _vy := 0.0
var _beat_shown := false
## It is snapping (the snap clip shown), its time in it and whether it bit.
var snapping := false
var _snap_ms := 0.0
var _bitten := false

func _init(owner: Fish) -> void:
	fish = owner
	table = fish.data.runtime.swim
	body = fish.traits
	loops = BeatLoops.new(fish,loop_table(table),fish.data.timing_ms)

## The beat table of a swim table: hover and swim turn with their turn
## clips, sprint turns on the beat; start and stop lead between hover and
## the strokes; rest only for a kind that rests.
static func loop_table(swim: Dictionary) -> Dictionary:
	var modes := {HOVER:{"loop":HOVER,"left":LEFT_CLIP,"right":RIGHT_CLIP},SWIM:{"loop":SWIM,"left":LEFT_CLIP,"right":RIGHT_CLIP},SPRINT:{"loop":SPRINT}}
	if bool(swim.get("rests",false)): modes[REST] = {"loop":REST}
	var changes := {HOVER:{SWIM:START_CLIP,SPRINT:START_CLIP},SWIM:{HOVER:STOP_CLIP},SPRINT:{HOVER:STOP_CLIP}}
	return {"modes":modes,"changes":changes}

## Whether its kind leaps (its export's jump phases).
func jumper() -> bool:
	return table.has("jump")

## Its length and how far its body reaches above and below its axis (m).
func length() -> float:
	return float(table.length_m)*size

func back() -> float:
	return float(body.back_m)*size

func belly() -> float:
	return float(body.belly_m)*size

## The pace (m/s) of a clip (0: one it holds still in: hover, rest).
func pace_of(clip: String) -> float:
	return float(table.paces_m_s.get(clip,0.0))*size

## The water column at `at` (x, z): Vector2(surface, bed), NAN for no water
## a fish swims in (dry, lava, or no bed found: its ground not built yet).
func column(at: Vector3) -> Vector2:
	return _under(at,_surface(at))

## The surface at `at`: the water model's and the courses' (ponds stay out,
## F3's habitat), NAN on dry ground and in lava.
func _surface(at: Vector3) -> float:
	if not is_instance_valid(_world): _world = WorldRoot.of(fish)
	if _world==null: return NAN
	if profiling: surface_reads += 1
	var level := _world.water_level_at(at)
	return NAN if is_nan(level) or _world.lava_at(at) else level

## The column at `at` under `level`: Vector2(level, bed), NAN without water
## or without a bed.
func _under(at: Vector3, level: float) -> Vector2:
	var bed := _bed_at(at,level)
	return Vector2(NAN,NAN) if is_nan(bed) else Vector2(level,bed)

## The bed at `at` read by a ray from `level` down (NAN without water or
## without a bed: a bed is never made up, the fish keeps out; Codex
## 2026-10-26).
func _bed_at(at: Vector3, level: float) -> float:
	if is_nan(level): return NAN
	if profiling: bed_rays += 1
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x,level,at.z),Vector3(at.x,level-BED_DEPTH,at.z),BED_MASK,[fish.get_rid()])
	var hit := fish.get_world_3d().direct_space_state.intersect_ray(ray)
	return NAN if hit.is_empty() else float(hit.position.y)

## Whether water at `at` takes the fish: its belly clears the bed there with
## its axis at the surface at the most.
func takes(at: Vector3) -> bool:
	return _deep_enough(column(at))

func _deep_enough(water: Vector2) -> bool:
	return not is_nan(water.x) and water.x-water.y>=belly()+BELLY_CLEARANCE

## A review's split of the steps' time (bench_fish), gathered only while
## `profiling` (off in play: one test a part): µs and laps by part (a part
## holds the reads made inside it), and the reads and bodies counted.
static var profiling := false
static var profile: Dictionary = {}      # part -> µs
static var laps: Dictionary = {}         # part -> count
static var bed_rays := 0
static var surface_reads := 0
static var evade_bodies := 0
static var evade_near := 0

## Adds the µs since `from` (Time.get_ticks_usec) to `part` and one lap;
## returns the time now.
static func lap(part: StringName, from: int) -> int:
	var now := Time.get_ticks_usec()
	profile[part] = int(profile.get(part,0))+now-from
	laps[part] = int(laps.get(part,0))+1
	return now

## Clears the split.
static func reset_profile() -> void:
	profile.clear()
	laps.clear()
	bed_rays = 0
	surface_reads = 0
	evade_bodies = 0
	evade_near = 0

## The physics ticks of COLUMN_S at the physics rate.
static func column_ticks() -> int:
	return maxi(1,roundi(COLUMN_S*float(Engine.physics_ticks_per_second)))

## column() at `at` with the surface of its terrain column as read within
## COLUMN_S, the bed read at `at` itself.
func _water_at(at: Vector3) -> Vector2:
	return _under(at,_kept_surface(at))

## The column under it at `at`: the bed read there last while it has not
## moved since and it was read within COLUMN_S, else read anew.
func _here(at: Vector3) -> Vector2:
	var level := _kept_surface(at)
	if is_nan(level): return Vector2(NAN,NAN)
	if Engine.get_physics_frames()-_bed_frame>=column_ticks() or Vector2(at.x-_bed_here.x,at.z-_bed_here.y).length()>STILL_STEP: _keep_bed(at,_bed_at(at,level))
	return Vector2(NAN,NAN) if is_nan(_bed_here.z) else Vector2(level,_bed_here.z)

func _keep_bed(at: Vector3, bed: float) -> void:
	_bed_here = Vector3(at.x,at.z,bed)
	_bed_frame = Engine.get_physics_frames()

## _surface() of the terrain column `at` lies in, as read within COLUMN_S.
func _kept_surface(at: Vector3) -> float:
	var key := TerrainEdits.column_at(at.x,at.z)
	var frame := Engine.get_physics_frames()
	var held: Variant = _columns.get(key)
	if held!=null and frame-int(held[1])<column_ticks(): return float(held[0])
	if _columns.size()>=COLUMN_MEMORY: _columns.clear()
	var level := _surface(at)
	_columns[key] = [level,frame]
	return level

## Its axis height in its band at `water` for a depth wish `share` (0 the
## band's top, 1 its bottom): under the surface where the water allows, its
## belly clear of the bed always (its back out in wading water).
func band_y(water: Vector2, share: float) -> float:
	var band: Array = Fish.band_of(str(body.band))
	var depth := water.x-water.y
	var y := water.x-depth*lerpf(float(band[0]),float(band[1]),clampf(share,0.0,1.0))
	var low := water.y+belly()+BELLY_CLEARANCE
	var high := water.x-back()-SURFACE_MARGIN
	return maxf(low,minf(y,high))

## Puts the fish just come into the world into its band where it is (its
## spawner, before its first tick); false when the water there does not
## take it (it is not to stay).
func settle() -> bool:
	var at := fish.global_position
	if not takes(at): return false
	fish.global_position.y = band_y(column(at),fish.wanted_depth)
	return true

## One physics step: it swims as its mind wants (Fish.wanted_*).
func step(delta: float) -> void:
	if delta<=0.0: return
	var t := Time.get_ticks_usec() if profiling else 0
	var at := fish.global_position
	var water := _here(at)
	surface = water.x
	if profiling: t = lap(&"here",t)
	if jump!=Jump.NONE:
		_jump(delta,water)
		if profiling: lap(&"jump",t)
		return
	if is_nan(water.x) or water.x-water.y<belly():
		if not aground: stranded.emit(at)
		aground = true
		fish.velocity = Vector3.ZERO
		loops.play(delta,HOVER)
		return
	aground = false
	if snapping:
		_snap(delta)
		if profiling: lap(&"snap",t)
		return
	var mode := fish.wanted_mode if loops.table.modes.has(fish.wanted_mode) else HOVER
	var evade := _evade(at,water)
	var fronts: Array = evade.fronts
	if profiling: t = lap(&"evade",t)
	loops.play(delta,mode,_way(fronts))
	if profiling: t = lap(&"loops",t)
	# On along its facing at the shown clip's pace: none while it faces a body it
	# cannot dive under, none toward water that does not take it within its stop.
	var heading := forward()
	var glide := Vector2(fish.velocity.x,fish.velocity.z)
	var speed := glide.length()
	var pace := pace_of(loops.clip)
	# Holding its place it looks ahead no further (nothing to stop for).
	blocked = (pace>0.0 or speed>STILL_SPEED) and not _deep_enough(_water_at(at+heading*(length()*0.5+AHEAD_M+speed*speed/(2.0*ACCELERATION)+speed*delta)))
	if profiling: t = lap(&"ahead",t)
	var target := heading*(0.0 if blocked or _faces_into(heading,fronts) else pace)
	glide = glide.move_toward(Vector2(target.x,target.z),ACCELERATION*delta)
	glide = _keep_in(at,_hold_off(glide,fronts),delta)
	if profiling: t = lap(&"keep_in",t)
	var y := (water.y+belly()+BELLY_CLEARANCE) if mode==REST else minf(_aim_y(water),float(evade.ceiling))
	y = maxf(y,water.y+belly()+BELLY_CLEARANCE)
	var rate := pace_of(SWIM)*RISE_SHARE
	var rise := clampf((y-at.y)/delta,-rate,rate)
	fish.velocity = Vector3(glide.x,rise,glide.y)
	if profiling: t = lap(&"aim",t)
	fish.slide()
	if profiling: t = lap(&"move_and_slide",t)
	# On the same spot the bed under it is the one just read; where it moved
	# it is read there and kept for its next step (_here).
	var now_at := fish.global_position
	if Vector2(now_at.x-at.x,now_at.z-at.z).length()>STILL_STEP: _keep_bed(now_at,_bed_at(now_at,water.x))
	var bed := _bed_here.z
	if not is_nan(bed): fish.global_position.y = maxf(now_at.y,bed+belly()+BELLY_CLEARANCE)
	_show_surface(water)
	if profiling: lap(&"after",t)

## Its belly never touches the bed: where the bed rises faster than it
## rises (a ramp, a bank), it is lifted over it at once.
func _clear_bed() -> void:
	var water := column(fish.global_position)
	if not is_nan(water.y): fish.global_position.y = maxf(fish.global_position.y,water.y+belly()+BELLY_CLEARANCE)

## Its heading on the ground plane: where it faces (each facing's worked out once).
static var _headings := {}

func forward() -> Vector3:
	var held: Variant = _headings.get(fish.facing)
	if held!=null: return held
	var ahead := CardinalFacing.screen_to_world(OctantFacing.screen_vector(fish.facing))
	ahead.y = 0.0
	_headings[fish.facing] = ahead.normalized()
	return _headings[fish.facing]

## Its axis height wished for in `water`: its mind's height (a hunt's, its
## belly clear of the bed and its back under the surface) or its band's.
func _aim_y(water: Vector2) -> float:
	if is_nan(fish.wanted_height): return band_y(water,fish.wanted_depth)
	var low := water.y+belly()+BELLY_CLEARANCE
	return clampf(fish.wanted_height,low,maxf(water.x-back()-SURFACE_MARGIN,low))

## Snaps (false when it may not: leaping, snapping, aground, no snap clip):
## the snap clip's poses on their timing, its bite (`bit`) at SNAP_BITE_POSE.
func snap() -> bool:
	if snapping or jump!=Jump.NONE or aground or not (fish.data.timing_ms as Dictionary).has(SNAP_CLIP): return false
	loops.halt()
	snapping = true
	_snap_ms = 0.0
	_bitten = false
	fish.show_pose(SNAP_CLIP,0)
	return true

## Its snap stops (its mind flees); the loops take over.
func stop_snap() -> void:
	snapping = false

## A step of its snap: it lunges on as it slows, its snout kept in the
## water and clear of every body it cannot dive under (as when it swims);
## the loops take over once the clip is through.
func _snap(delta: float) -> void:
	var timing: Array = fish.data.timing_ms[SNAP_CLIP]
	_snap_ms += delta*1000.0
	var pose := 0
	var left := _snap_ms
	while pose<timing.size() and left>=float(timing[pose]):
		left -= float(timing[pose])
		pose += 1
	if pose>=timing.size():
		snapping = false
		return
	fish.show_pose(SNAP_CLIP,pose)
	if pose>=SNAP_BITE_POSE and not _bitten:
		_bitten = true
		bit.emit(fish.global_position+forward()*length()*0.5)
	var at := fish.global_position
	var fronts: Array = _evade(at,column(at)).fronts
	var glide := Vector2(fish.velocity.x,fish.velocity.z).move_toward(Vector2.ZERO,ACCELERATION*delta)
	glide = _keep_in(at,_hold_off(glide,fronts),delta)
	fish.velocity = Vector3(glide.x,0.0,glide.y)
	fish.slide()
	_clear_bed()

## Whether it may leap now: a jumper, swimming near the surface, with water
## that takes it where it comes down and its snout where its leap ends.
func can_jump() -> bool:
	if not jumper() or jump!=Jump.NONE or aground or fish.wanted_mode==REST: return false
	var at := fish.global_position
	var water := column(at)
	if is_nan(water.x) or water.x-at.y>length(): return false
	var ahead := forward()
	var entry_s := float(fish.data.timing_ms[JUMP_CLIP][int(table.jump.entry)])/1000.0
	return takes(at+ahead*(jump_travel()-pace_of(JUMP_CLIP)*entry_s)) and takes(at+ahead*(jump_travel()+length()*0.5))

## How far a whole leap carries it on the ground plane (m): the takeoff, the
## arc and the entry at its jump clip's pace, and a tick more for each.
func jump_travel() -> float:
	var timing: Array = fish.data.timing_ms[JUMP_CLIP]
	var seconds := (float(timing[int(table.jump.takeoff)])+float(timing[int(table.jump.entry)]))/1000.0+_air_seconds()
	return pace_of(JUMP_CLIP)*(seconds+float(JUMP_TICK_RESERVE)/Engine.physics_ticks_per_second)

## Leaps (false when it may not, can_jump): the jump clip's takeoff pose
## brings it to the surface, then it flies its arc.
func leap() -> bool:
	if not can_jump(): return false
	loops.halt()
	jump = Jump.TAKEOFF
	_jump_ms = 0.0
	fish.show_pose(JUMP_CLIP,int(table.jump.takeoff))
	return true

## The upward speed (m/s) its leap leaves the surface with, and its time in
## the air (s): its belly JUMP_LENGTHS body lengths over the surface at the top.
func _leave_speed() -> float:
	return sqrt(2.0*PlayerScript.GRAVITY*(length()*JUMP_LENGTHS+belly()))

func _air_seconds() -> float:
	return 2.0*_leave_speed()/PlayerScript.GRAVITY

func _jump(delta: float, water: Vector2) -> void:
	var at := fish.global_position
	var poses: Dictionary = table.jump
	var timing: Array = fish.data.timing_ms[JUMP_CLIP]
	var surface := water.x if not is_nan(water.x) else at.y
	_jump_ms += delta*1000.0
	var glide := forward()*pace_of(JUMP_CLIP)
	match jump:
		Jump.TAKEOFF:
			# Up to the surface within the takeoff pose, then out of the water.
			var left_ms := maxf(float(timing[int(poses.takeoff)])-_jump_ms,delta*1000.0)
			_vy = (surface-at.y)/(left_ms/1000.0)
			if _jump_ms>=float(timing[int(poses.takeoff)]):
				jump = Jump.AIR
				_vy = _leave_speed()
				left_water.emit(Vector3(at.x,surface,at.z))
		Jump.AIR:
			_vy -= PlayerScript.GRAVITY*delta
			# The rise held, the top for its own pose round the apex, the fall held.
			var apex_vy: float = PlayerScript.GRAVITY*float(timing[int(poses.apex)])*0.5/1000.0
			var pose := int(poses.rise_hold) if _vy>apex_vy else (int(poses.apex) if _vy>=-apex_vy else int(poses.fall_hold))
			fish.show_pose(JUMP_CLIP,pose)
			if _vy<0.0 and at.y<=surface:
				jump = Jump.ENTRY
				_jump_ms = 0.0
				fish.show_pose(JUMP_CLIP,int(poses.entry))
				entered_water.emit(Vector3(at.x,surface,at.z))
		Jump.ENTRY:
			# Back under, its dive slowed to its rise rate; then it swims on.
			_vy = maxf(_vy,-pace_of(SWIM)*RISE_SHARE)
			if _jump_ms>=float(timing[int(poses.entry)]):
				jump = Jump.NONE
				_vy = 0.0
	# In the water (rising to the surface, diving back in) its snout keeps to it.
	var flat := Vector2(glide.x,glide.z) if jump==Jump.AIR else _keep_in(at,Vector2(glide.x,glide.z),delta)
	fish.velocity = Vector3(flat.x,_vy,flat.y)
	fish.slide()
	if jump==Jump.ENTRY: _clear_bed()

## The bodies it keeps clear of (the player and the mobs, ActorContact's group): the
## highest it may swim under them (its axis; INF: none over it) and the fronts
## of those it cannot dive under or is not under yet ({normal: the flat way from the body to it,
## gap: how far its snout is from the body's edge}). Whether it can dive under
## one is read in the water under that body: one standing on the bed or in
## water too shallow is never dived under, even from deeper water beside it.
func _evade(at: Vector3, water: Vector2) -> Dictionary:
	var ceiling := INF
	var fronts: Array[Dictionary] = []
	var floor_y := water.y+belly()+BELLY_CLEARANCE
	var bodies: Array = _actors(fish.get_tree()) if fish.is_inside_tree() else []
	if profiling: evade_bodies += bodies.size()+1
	var reach := length()
	# The first body its gathered place puts within reach, the player by its own.
	var first := 0
	if levers:
		first = bodies.size()
		for index in range(bodies.size()):
			if _may_reach(at,index,reach):
				first = index
				break
		var player := fish.player
		if first==bodies.size() and (not is_instance_valid(player) or Vector2(at.x-player.global_position.x,at.z-player.global_position.z).length()>reach+PlayerScript.BODY_RADIUS): return CLEAR
	# The player after the actors (no array built a fish a tick, fish performance).
	for index in range(first,bodies.size()+1):
		if levers and index<bodies.size() and not _may_reach(at,index,reach): continue
		var other: Variant = bodies[index] if index<bodies.size() else fish.player
		if not is_instance_valid(other): continue
		var near := other as Node3D
		if near==null or near==fish: continue
		var radius: float = PlayerScript.BODY_RADIUS if near==fish.player else float(near.get_meta(ActorContact.RADIUS_META,0.0))
		var flat := Vector3(at.x-near.global_position.x,0.0,at.z-near.global_position.z)
		# Out of reach first, the tree's visibility only near (it walks the parents).
		if flat.length()>reach+radius: continue
		if profiling: evade_near += 1
		# A hidden body is not there (ActorContact.occupants).
		if not near.is_visible_in_tree(): continue
		var span := _span(near)
		# Clear above it already.
		if at.y-belly()>span.y: continue
		var under := span.x-EVADE_GAP-back()
		var bed_there := column(near.global_position).y
		var front := {"normal":flat.normalized() if flat.length_squared()>0.0001 else -forward(),"gap":flat.length()-radius-length()*0.5}
		if not is_nan(bed_there) and under>=maxf(floor_y,bed_there+belly()+BELLY_CLEARANCE):
			ceiling = minf(ceiling,under)
			# Not under it yet: no closer than its edge until it is (a snap or a sprint outruns its dive).
			if at.y>under+DIVE_SLACK: fronts.append(front)
		else: fronts.append(front)
	return {"ceiling":ceiling,"fronts":fronts}

## The bodies of ActorContact's group, gathered once a physics frame for
## every fish (fish performance, user 2026-10-26), with their places and
## radii then (x, z, radius each; user 2026-10-28).
static var _bodies: Array = []
static var _places := PackedFloat32Array()
static var _bodies_frame := -1

static func _actors(tree: SceneTree) -> Array:
	var frame := Engine.get_physics_frames()
	if frame!=_bodies_frame:
		_bodies_frame = frame
		_bodies = tree.get_nodes_in_group(ActorContact.GROUP)
		_places.resize(_bodies.size()*3)
		for index in range(_bodies.size()):
			var body := _bodies[index] as Node3D
			var place := body.global_position if body!=null else Vector3(INF,0.0,INF)
			_places[index*3] = place.x
			_places[index*3+1] = place.z
			_places[index*3+2] = float(body.get_meta(ActorContact.RADIUS_META,0.0)) if body!=null else 0.0
	return _bodies

## Whether body `index` of the gathered may lie within `reach` of `at`: its
## place this frame, GATHER_SLACK_M for its way since.
static func _may_reach(at: Vector3, index: int, reach: float) -> bool:
	var dx := at.x-_places[index*3]
	var dz := at.z-_places[index*3+1]
	var within := reach+_places[index*3+2]+GATHER_SLACK_M
	return dx*dx+dz*dz<=within*within

## The way it turns to: its mind's, but an escape goes first: nothing of it
## toward a body it cannot dive under, and away from each such body.
func _way(fronts: Array) -> Vector3:
	var way := fish.wanted_way
	for front: Dictionary in fronts:
		var normal: Vector3 = front.normal
		way -= normal*minf(way.dot(normal),0.0)
	for front: Dictionary in fronts:
		var normal: Vector3 = front.normal
		way += normal
	return way

## Whether its heading points into a body it cannot dive under.
func _faces_into(heading: Vector3, fronts: Array) -> bool:
	for front: Dictionary in fronts:
		var normal: Vector3 = front.normal
		if heading.dot(normal)<0.0: return true
	return false

## It never closes on such a body faster than it can stop with its snout at
## the body's edge.
func _hold_off(glide: Vector2, fronts: Array) -> Vector2:
	for front: Dictionary in fronts:
		var flat: Vector3 = front.normal
		var normal := Vector2(flat.x,flat.z)
		var closing := -glide.dot(normal)
		var allowed := sqrt(2.0*ACCELERATION*maxf(float(front.gap),0.0))
		if closing>allowed: glide += normal*(closing-allowed)
	return glide

## No glide on to where the water does not take its snout next (a bank closer
## than its look ahead caught, a strip of dry ground): it stops there.
func _keep_in(at: Vector3, glide: Vector2, delta: float) -> Vector2:
	if glide.is_zero_approx(): return glide
	var way := Vector3(glide.x,0.0,glide.y)
	if _deep_enough(_water_at(at+way*delta+way.normalized()*length()*0.5)): return glide
	blocked = true
	return Vector2.ZERO

## A body's height span (feet, top; m) from its collision shapes.
func _span(other: Node3D) -> Vector2:
	var top := other.global_position.y
	for child: Node in other.get_children():
		var held := child as CollisionShape3D
		if held!=null and held.shape!=null: top = maxf(top,held.global_position.y+held.shape.get_debug_mesh().get_aabb().end.y)
	return Vector2(other.global_position.y,top)

## In wading water its back breaks the surface: on each beat it moves on a
## ripple is shown there.
func _show_surface(water: Vector2) -> void:
	var out := fish.global_position.y+back()>water.x
	if out and loops.beat and not _beat_shown and Vector2(fish.velocity.x,fish.velocity.z).length()>0.0:
		broke_surface.emit(Vector3(fish.global_position.x,water.x,fish.global_position.z))
	_beat_shown = loops.beat
