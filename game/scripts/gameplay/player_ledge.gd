class_name PlayerLedge
extends RefCounted
## The ledge pull-up (movement package II, user 2026-10-24): a body that
## jumps toward an edge within reach grabs it and pulls itself up, in tiers
## by the edge's height over the ground it jumped from (TIER_HEIGHTS), each
## costing rift energy (TIER_COSTS). The low tier puts the hands on the edge
## and climbs straight on (LOW_CLIP); the higher ones grab, hang, pull and
## climb (HIGH_CLIP), the body lifted by the height. In the first half (the
## grab and the hang) the back key or a hit lets go and the body falls back;
## from the pull on it finishes, and the energy is charged when the pull
## starts. An edge with no room on top, too high for the unlocked tiers or
## without the energy is not grabbed: the jump stays a jump and `refused`
## tells why, once a jump. Locked until A6 (MovementUnlocks).
## Edges are read from the physics space (terrain, hollows and structures
## together); the way up is checked with the body's shape before the grab,
## and each tick moves the body along it by move_and_collide, so nothing is
## passed through: a way blocked for BLOCKED_SECONDS lets go. Cliff rails
## do not hold it (the pull-up is the unlocked way up a wall).
## Reads the body's intent, jump, place, status, unlocks and the physics
## space; writes, while it climbs, the body's place, velocity, facing and
## support. Transient movement state: sent with the body's motion, never
## saved.

signal refused(reason: StringName)

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

enum Phase {NONE,GRAB,HANG,PULL,MANTLE}
## Why an edge was not grabbed.
const NO_ROOM := &"room"
const TOO_HIGH := &"high"
const NO_ENERGY := &"energy"
## The tiers' highest edges over the ground jumped from (m) and their rift
## energy (user 2026-10-24); an edge up to TIER_SLACK over a tier's height
## still counts for it (heights come in terrain steps).
const TIER_HEIGHTS: Array[float] = [1.5,2.0,2.5]
const TIER_COSTS: Array[float] = [5.0,10.0,15.0]
const TIER_SLACK := 0.02
## Tiers up to this one climb by the low clip, the higher by the high clip.
const LOW_TIERS := 1
const LOW_CLIP := "pullup_low"
const HIGH_CLIP := "pullup_high"
## The phases' lengths (s) while a clip names none: the low clip has no hang.
const LOW_SECONDS := {"grab":0.2,"hang":0.0,"pull":0.3,"mantle":0.3}
const HIGH_SECONDS := {"grab":0.1,"hang":0.3,"pull":0.4,"mantle":0.3}
## The hands reach an edge up to this high over the feet (m); holding it,
## the feet are HANG_DROPS (by clip) under it: where the grab poses have the
## hands (measured on the master 2026-10-24: 0.45 and 0.92 master m over the
## ground, 0.0177 / 0.0133 game m per master m). An edge less than LIP_MIN
## over the feet is landed on, not grabbed.
const HANG_REACH := 1.75
const HANG_DROPS := {LOW_CLIP:0.6,HIGH_CLIP:1.22}
const LIP_MIN := 0.1
## A rising jump whose feet will still come this far over the edge clears
## it by itself: no grab (m).
const CLEAR_MARGIN := 0.05
## A wall is looked for this far beyond the body's radius (m), at these
## heights over the feet, on what the body stands on; its face stands within
## WALL_NORMAL of upright and faces against the jump by FACING_DOT.
const WALL_REACH := 0.2
const WALL_HEIGHTS: Array[float] = [0.15,0.6,1.1,1.5]
const WALL_NORMAL := 0.3
const FACING_DOT := 0.6
const EDGE_MASK := PhysicsLayers.GROUND|PhysicsLayers.CLIFFS|PhysicsLayers.STRUCTURES
## The top is read TOP_INSET behind the wall's face, down from TOP_ABOVE
## over the hands' reach; it is a floor this upright.
const TOP_INSET := 0.15
const TOP_ABOVE := 0.3
const TOP_NORMAL := 0.7
## Hanging, the body keeps WALL_GAP from the wall's face (m); it rises to
## LIP_CLEAR over the edge and stands MANTLE_IN behind it beyond its radius.
const WALL_GAP := 0.03
const LIP_CLEAR := 0.04
const MANTLE_IN := 0.1
## Places checked along each part of the way.
const WAY_SAMPLES := 6
## The back key lets go when it points this much away from the wall.
const BACK_DOT := 0.5
const BACK_MIN := 0.3
## A way blocked this long lets go (s); a step shorter than MOVE_EPS (m)
## counts as blocked. A phase ends only once the body is within ARRIVE_EPS
## (m) of its end, however long it took.
const BLOCKED_SECONDS := 0.2
const MOVE_EPS := 0.0005
const ARRIVE_EPS := 0.005
## Letting go pushes the body off the wall at this speed (m/s).
const LET_GO_SPEED := 0.6

## The owning player (player.gd has no class_name, so it stays untyped).
var player
## The climb's clips must exist (a missing clip fails closed); a test of the
## mechanics alone clears it.
var needs_clips := true
var phase := Phase.NONE
## The running climb's tier (1-based) and clip, 0 and "" without one.
var tier := 0
var clip := ""
## Pull-ups finished (tests read it).
var climbs := 0
## Seconds into the running phase (the clip's frame is read from it).
var elapsed := 0.0
var _blocked := 0.0
var _hit := false
# The rift energy the pull charges.
var _cost := 0.0
var _start := Vector3.ZERO
var _hang := Vector3.ZERO
var _rise := Vector3.ZERO
var _stand := Vector3.ZERO
# Into the wall (ground plane, unit).
var _into := Vector3.ZERO
# The last ground the body stood on (the jump's take-off), NAN in the air
# from elsewhere.
var _ground_y := NAN
# One refusal a jump.
var _refused := false

func _init(owner: CharacterBody3D) -> void:
	player = owner

func active() -> bool:
	return phase!=Phase.NONE

## The running phase's name as the clip's phases name it ("grab", "hang",
## "pull", "mantle"; "" without a climb).
func phase_name() -> String:
	return "" if phase==Phase.NONE else String(Phase.keys()[phase]).to_lower()

## The grab and the hang: the back key or a hit still lets go.
func first_half() -> bool:
	return phase==Phase.GRAB or phase==Phase.HANG

## Ends a running climb without a fall (a reset, a respawn, a scripted move).
func reset() -> void:
	phase = Phase.NONE
	tier = 0
	clip = ""
	_hit = false

## A blow hit the body (DuskrootSession): in the first half it lets go.
func hit() -> void:
	if active(): _hit = true

## After the body's move: while it jumps toward an edge it may grab, the
## climb begins (the next tick moves it).
func watch() -> void:
	if active(): return
	if player.grounded() and not player.jump_active:
		_ground_y = player.global_position.y
		_refused = false
		return
	if not _may(): return
	var wanted := _wanted()
	if wanted.length_squared()<PlayerStep.MIN_MOTION_SQ: return
	var plan := _plan(wanted)
	if plan.is_empty(): return
	if plan.has("refused"):
		if not _refused: refused.emit(plan.refused)
		_refused = true
		return
	if not _has_clip(plan): return
	_begin(plan)

## Step 1 while it climbs: the held input (`direction`, screen axes) lets
## go in the first half when it points away from the wall.
func hold(direction: Vector2) -> void:
	if not first_half() or direction.length()<BACK_MIN: return
	var world := CardinalFacing.screen_to_world(direction.limit_length(1.0))
	if Vector2(world.x,world.z).normalized().dot(Vector2(_into.x,_into.z))<-BACK_DOT: let_go()

## Instead of the body's own move while it climbs: along the checked way by
## the phase's share, by move_and_collide.
func climb(delta: float) -> void:
	# Another hand takes the body (a scripted move), or the water or a death
	# does: the climb ends.
	if player.scripted:
		reset()
		return
	if player.swim.active or player.fate.active() or (first_half() and (_hit or player.status.staggered or player.status.shove_began)):
		let_go()
		return
	elapsed += delta
	var seconds := _seconds(phase_name())
	# A phase whose end the body has not reached (something in the way) goes
	# on pressing toward it until it lets go (Codex 2026-10-24).
	if elapsed>=seconds and player.global_position.distance_to(_target(1.0))<=ARRIVE_EPS:
		elapsed = maxf(0.0,elapsed-seconds)
		if not _next(): return
		seconds = _seconds(phase_name())
	var share := clampf(elapsed/seconds,0.0,1.0) if seconds>0.0 else 1.0
	var target := _target(share)
	var before: Vector3 = player.global_position
	var motion := target-before
	if motion.length()>MOVE_EPS:
		player.move_and_collide(motion)
		if (target-player.global_position).length()>MOVE_EPS: _blocked += delta
		else: _blocked = 0.0
		if _blocked>=BLOCKED_SECONDS:
			let_go()
			return
	player.velocity = (player.global_position-before)/delta

## Lets go of the edge: the body falls back, pushed off the wall.
func let_go() -> void:
	reset()
	player.velocity = -_into*LET_GO_SPEED

# --- the edge ------------------------------------------------------------------

func _may() -> bool:
	var unlocks: MovementUnlocks = player.unlocks
	if unlocks==null or unlocks.pullup_tier<=0: return false
	if not player.jump_active or player.jump_windup or player.jump_landing: return false
	if not player.controls_enabled or player.action_locked or player.sitting or player.scripted or player.status.staggered: return false
	return not (player.swim.active or player.unstuck.hopping() or player.fate.active())

## Whether the climb `plan` has its clip toward the wall (the pull-ups face
## the four wall diagonals; a missing clip fails closed).
func _has_clip(plan: Dictionary) -> bool:
	if not needs_clips: return true
	var frames: SpriteFrames = player.visual.sprite_frames if player.visual!=null else null
	var name: String = (LOW_CLIP if int(plan.tier)<=LOW_TIERS else HIGH_CLIP)+"_"+player.facing_for_world_direction(plan.into)
	return frames!=null and frames.has_animation(name)

## The way the jump goes (ground plane, unit): its take-off motion, else the
## held input.
func _wanted() -> Vector3:
	var motion: Vector3 = player.jump_motion
	if Vector2(motion.x,motion.z).length_squared()<PlayerStep.MIN_MOTION_SQ and player.move_input:
		motion = CardinalFacing.screen_to_world((player.intent.move as Vector2).limit_length(1.0))
	motion.y = 0.0
	return motion.normalized() if motion.length_squared()>=PlayerStep.MIN_MOTION_SQ else Vector3.ZERO

## The climb toward the edge ahead along `wanted`: {hang, rise, stand, into,
## tier, cost}, {"refused": why}, or empty without an edge in reach.
func _plan(wanted: Vector3) -> Dictionary:
	var feet: Vector3 = player.global_position
	var wall := _wall(feet,wanted)
	if wall.is_empty(): return {}
	var into := -(wall.normal as Vector3)
	var face: Vector3 = wall.position
	var top := _floor(Vector3(face.x,0.0,face.z)+into*TOP_INSET,feet.y+HANG_REACH+TOP_ABOVE,(face.y as float))
	if is_nan(top) or top-feet.y<=LIP_MIN or top-feet.y>HANG_REACH: return {}
	var rising := maxf(float(player.velocity.y),0.0)
	if feet.y+rising*rising/(2.0*float(player.GRAVITY))>=top+CLEAR_MARGIN: return {}
	var ground: float = _ground_y if not is_nan(_ground_y) else feet.y
	var height := top-ground
	var reached := -1
	for index in range(TIER_HEIGHTS.size()):
		if height<=TIER_HEIGHTS[index]+TIER_SLACK:
			reached = index
			break
	var unlocks: MovementUnlocks = player.unlocks
	if reached<0 or reached+1>unlocks.pullup_tier: return {"refused":TOO_HIGH}
	var radius: float = player.BODY_RADIUS
	var drop: float = HANG_DROPS[LOW_CLIP if reached+1<=LOW_TIERS else HIGH_CLIP]
	var hang := Vector3(face.x,maxf(feet.y,top-drop),face.z)-into*(radius+WALL_GAP)
	var column := Vector3(face.x,0.0,face.z)+into*(radius+MANTLE_IN)
	var stand_y := _floor(column,top+LIP_MIN+TOP_ABOVE,top-LIP_MIN)
	if is_nan(stand_y): return {"refused":NO_ROOM}
	var stand := Vector3(column.x,stand_y,column.z)
	var rise := Vector3(hang.x,maxf(top,stand_y)+LIP_CLEAR,hang.z)
	if not (_free(feet,hang) and _free(hang,rise) and _free(rise,stand)): return {"refused":NO_ROOM}
	var cost := TIER_COSTS[reached]
	if player.rift_energy()<cost: return {"refused":NO_ENERGY}
	return {"hang":hang,"rise":rise,"stand":stand,"into":into,"tier":reached+1,"cost":cost}

## The nearest wall ahead along `wanted` from the feet at `feet`: the ray's
## hit with its normal flattened, or empty. Terrain walls collide from both
## sides (backface_collision) whatever their winding, so a wall's back face
## counts too, its normal turned toward the ray.
func _wall(feet: Vector3, wanted: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var reach: float = player.BODY_RADIUS+WALL_REACH
	for height: float in WALL_HEIGHTS:
		var from := feet+Vector3.UP*height
		var query := PhysicsRayQueryParameters3D.create(from,from+wanted*reach,EDGE_MASK,[player.get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty(): continue
		var normal: Vector3 = hit.normal
		if normal.dot(wanted)>0.0: normal = -normal
		if absf(normal.y)>=WALL_NORMAL: continue
		var flat := Vector3(normal.x,0.0,normal.z).normalized()
		if flat.dot(wanted)>-FACING_DOT: continue
		return {"position":hit.position,"normal":flat}
	return {}

## The height of the first floor down a column at `at` (x, z) from `from` to
## `to` (m), NAN without one (a ray started inside a wall meets none; a
## hollow's ceiling met from above is no floor: front faces only).
func _floor(at: Vector3, from: float, to: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(at.x,from,at.z),Vector3(at.x,to,at.z),EDGE_MASK,[player.get_rid()])
	query.hit_back_faces = false
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.normal as Vector3).y<TOP_NORMAL: return NAN
	return (hit.position as Vector3).y

## Whether the body's shape is free all the way from `from` to `to`.
func _free(from: Vector3, to: Vector3) -> bool:
	for index in range(1,WAY_SAMPLES+1):
		if PlayerStep.overlaps(player,from.lerp(to,float(index)/float(WAY_SAMPLES))): return false
	return true

# --- the climb -----------------------------------------------------------------

func _begin(plan: Dictionary) -> void:
	tier = int(plan.tier)
	clip = LOW_CLIP if tier<=LOW_TIERS else HIGH_CLIP
	_hang = plan.hang
	_rise = plan.rise
	_stand = plan.stand
	_into = plan.into
	_start = player.global_position
	elapsed = 0.0
	_blocked = 0.0
	_hit = false
	_cost = float(plan.cost)
	phase = Phase.GRAB
	# The jump ends on the edge; nothing else moves the body meanwhile.
	player.jump_phase = PlayerPhases.Jump.NONE
	player.jump_motion = Vector3.ZERO
	player.glide.stop()
	player.velocity = Vector3.ZERO
	player.facing = player.facing_for_world_direction(_into)

## The phase after this one; false when the climb ended (stood up, or let go
## for want of energy).
func _next() -> bool:
	match phase:
		Phase.GRAB:
			phase = Phase.HANG if _seconds("hang")>0.0 else Phase.PULL
		Phase.HANG:
			phase = Phase.PULL
		Phase.PULL:
			phase = Phase.MANTLE
		Phase.MANTLE:
			_finish()
			return false
	if phase==Phase.PULL and not player.spend_rift(_cost):
		refused.emit(NO_ENERGY)
		let_go()
		return false
	return true

func _finish() -> void:
	reset()
	climbs += 1
	# A climb is no fall; the body stands on the edge.
	player.fall_watch.forget()
	player.velocity = Vector3.ZERO
	player.support_y = _stand.y
	player.jump_cooldown = PlayerJump.COOLDOWN

## Where the body is at `share` (0..1) of the running phase: it starts and
## stops softly in each (user 2026-10-29: the figure goes with it).
func _target(share: float) -> Vector3:
	var eased := smoothstep(0.0,1.0,share)
	match phase:
		Phase.GRAB: return _start.lerp(_hang,eased)
		Phase.PULL: return _hang.lerp(_rise,eased)
		Phase.MANTLE: return _rise.lerp(_stand,eased)
	return _hang

## The length of phase `name` (s): from the clip's phases once it has them,
## else LOW_SECONDS / HIGH_SECONDS.
func _seconds(name: String) -> float:
	var fallback: Dictionary = LOW_SECONDS if clip==LOW_CLIP else HIGH_SECONDS
	var layout := AssetCatalog.clip_phases("characters",player.CHARACTER_ID,clip)
	if not layout.has(name) or player.visual==null: return float(fallback.get(name,0.0))
	return player.phase_seconds(clip+"_"+player.facing,layout[name])
