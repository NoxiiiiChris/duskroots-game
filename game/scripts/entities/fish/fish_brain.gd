class_name FishBrain
extends RefCounted
## A fish's mind (fish F4, creatures.md §8.1c; user 2026-10-24/26): it only
## says what its body does, through the fish's wishes (wanted_way,
## wanted_mode, wanted_depth, wanted_height) and its leaps and snaps
## (FishSwim). It roams freely through its water (no home; a member of a
## school as its school steers it, FishSchool) and flees what comes too
## near: the player wading or swimming within FLEE_WATER_M or running on the
## bank within FLEE_BANK_M, a blow or digging within HEAR_M, a hunting
## predator within ALARM_M; it sprints off for FLEE_S, keeps still a few
## calm seconds and swims back to where it fled from (shy, coming back). A
## bottom fish that rests lies on the bed by day; a glowing kind hovers more
## by day and roams at night; a jumper leaps rarely by day, more at dusk and
## in rain; a predator (Frosthecht, Nebelwels) hunts a smaller fish now and
## then and eats what its snap reaches, never the player. The day's parts
## are the creatures' (SlimeHabitat.part_of_day).
## Deterministic: its rolls come from its own generator seeded by its spawn
## id, its senses from its spawner and the world; it looks round every
## THINK_S, the world's beat. Its state is plain values (a host's).

enum Mind {ROAM,FLEE,CALM,RETURN,REST,HUNT}

## The player in the water scares it from this far, the player running on
## the bank (faster than RUSH_SPEED, m/s) from the other, a blow or digging
## from HEAR_M, a hunting predator from ALARM_M (m).
const FLEE_WATER_M := 3.0
const FLEE_BANK_M := 5.0
const RUSH_SPEED := 3.0
const HEAR_M := 6.0
const ALARM_M := 3.0
## It flees this long, keeps still between these before it swims back, comes
## back this near to where it fled from, or gives up after RETURN_MAX_S (s, m).
const FLEE_S := 2.5
const CALM_S := Vector2(3.0,6.0)
const RETURN_M := 1.0
const RETURN_MAX_S := 12.0
## Roaming: a new heading after between these (s), turned at most this far
## (rad); it hovers this share of its turns, a glowing kind by day the other.
const ROAM_S := Vector2(3.0,8.0)
const ROAM_TURN := PI*0.5
const HOVER_SHARE := 0.25
const GLOW_DAY_HOVER_SHARE := 0.6
## Its depth wish lies in this share of its band.
const DEPTH_SPAN := Vector2(0.2,0.8)
## A jumper's chance to leap a second by day, times these at dusk and in
## rain (user 2026-10-26: about once a minute, more at dusk and in rain);
## a leap wished for is given JUMP_WISH_S to rise out of its band, its axis
## JUMP_RISE body lengths under the surface, and leap.
const JUMP_PER_S := 1.0/60.0
const DUSK_JUMPS := 6.0
const RAIN_JUMPS := 3.0
const JUMP_WISH_S := 6.0
const JUMP_RISE := 0.5
## A predator is hungry again after between these (s), sees prey this far
## (m), hunts at most HUNT_MAX_S; its prey is at most PREY_SHARE of its
## length; it snaps once its snout is this share of its length off the
## prey's edge, and its bite takes a prey whose middle lies within the
## prey's half length plus BITE_M of its snout.
const HUNGER_S := Vector2(40.0,90.0)
const SIGHT_M := 6.0
const HUNT_MAX_S := 8.0
const PREY_SHARE := 0.5
const SNAP_SHARE := 0.4
const BITE_M := 0.25
## It looks round this often (s; its body swims every tick).
const THINK_S := 0.1

var fish: FishBody
var spawner: FishSpawner
var school: FishSchool
var state := Mind.ROAM
var rng := RandomNumberGenerator.new()
## Time in its state, until its next roam turn, its calm's length, its
## hunger, a wished leap's time left (s).
var state_s := 0.0
var roam_s := 0.0
var calm_s := 0.0
var hunger_s := 0.0
var jump_wish_s := 0.0
## What it flees from, where it fled from, the fish (its body) it hunts.
var threat := Vector3.ZERO
var fled_from := Vector3.ZERO
var prey: WeakRef
var _think := 0.0
var _player_at := Vector3(NAN,NAN,NAN)
var _player_speed := 0.0
var _heard := false
var _heard_at := Vector3.ZERO

## The mind of `body` (dressed, its swim there), its spawner's senses, its
## school (null: none) and its spawn id (its generator's seed).
func _init(body: FishBody, owner_spawner: FishSpawner, of_school: FishSchool, spawn_id: String) -> void:
	fish = body
	spawner = owner_spawner
	school = of_school
	rng.seed = hash(spawn_id)
	hunger_s = rng.randf_range(HUNGER_S.x,HUNGER_S.y)
	fish.wanted_way = fish.swim.forward()
	fish.wanted_mode = FishSwim.SWIM
	fish.swim.bit.connect(_on_bit)

## Whether its kind hunts (fish.json's predator).
func predator() -> bool:
	return bool(fish.traits.get("predator",false))

## A blow or digging at `at` (its spawner hears it for every fish within HEAR_M).
func hear(at: Vector3) -> void:
	_heard = true
	_heard_at = at

## One physics step: it looks round every THINK_S.
func think(delta: float) -> void:
	_think += delta
	if _think<THINK_S: return
	var step := _think
	_think = 0.0
	state_s += step
	hunger_s -= step
	_watch_player(step)
	var from := _threat()
	if from.is_finite():
		prey = null
		_flee(from)
	match state:
		Mind.ROAM: _roam(step)
		Mind.FLEE: _fleeing()
		Mind.CALM: _calm()
		Mind.RETURN: _returning()
		Mind.REST: _rest()
		Mind.HUNT: _hunt()

func _go(next: Mind) -> void:
	state = next
	state_s = 0.0
	fish.wanted_height = NAN

# --- its senses ------------------------------------------------------------------

## The player's speed over the ground, from where it stood a look ago.
func _watch_player(step: float) -> void:
	var player := fish.player
	if not is_instance_valid(player):
		_player_at = Vector3(NAN,NAN,NAN)
		return
	var at := player.global_position
	_player_speed = Vector2(at.x-_player_at.x,at.z-_player_at.z).length()/step if _player_at.is_finite() else 0.0
	_player_at = at

## What scares it now (a point; not finite: nothing): a blow or digging it
## heard, a hunting predator near, the player in the water or running on
## the bank near.
func _threat() -> Vector3:
	if _heard:
		_heard = false
		return _heard_at
	if not predator():
		var hunter := spawner.hunter_near(fish,ALARM_M) if spawner!=null else Vector3(NAN,NAN,NAN)
		if hunter.is_finite(): return hunter
	var player := fish.player
	if not is_instance_valid(player) or not _player_at.is_finite(): return Vector3(NAN,NAN,NAN)
	var flat := Vector2(player.global_position.x-fish.global_position.x,player.global_position.z-fish.global_position.z).length()
	var level: Variant = player.get("water_level")
	var in_water := level is float and not is_nan(float(level))
	if in_water and flat<=FLEE_WATER_M: return player.global_position
	if not in_water and flat<=FLEE_BANK_M and _player_speed>RUSH_SPEED: return player.global_position
	return Vector3(NAN,NAN,NAN)

# --- its states ------------------------------------------------------------------

func _flee(from: Vector3) -> void:
	if state!=Mind.FLEE: fled_from = fish.global_position
	# A snap under way stops: it flees at once.
	fish.swim.stop_snap()
	threat = from
	_go(Mind.FLEE)
	jump_wish_s = 0.0

func _fleeing() -> void:
	var away := Vector3(fish.global_position.x-threat.x,0.0,fish.global_position.z-threat.z)
	fish.wanted_way = away.normalized() if away.length_squared()>0.0001 else -fish.swim.forward()
	fish.wanted_mode = FishSwim.SPRINT
	if state_s>=FLEE_S:
		calm_s = rng.randf_range(CALM_S.x,CALM_S.y)
		_go(Mind.CALM)

func _calm() -> void:
	fish.wanted_way = Vector3.ZERO
	fish.wanted_mode = FishSwim.HOVER
	if state_s>=calm_s: _go(Mind.RETURN)

func _returning() -> void:
	var back := Vector3(fled_from.x-fish.global_position.x,0.0,fled_from.z-fish.global_position.z)
	fish.wanted_way = back.normalized() if back.length_squared()>0.0001 else Vector3.ZERO
	fish.wanted_mode = FishSwim.SWIM
	if back.length()<=RETURN_M or state_s>=RETURN_MAX_S: _go(Mind.ROAM)

## Roams: its school's way, or its own heading turned now and then (away at
## once from what blocks it); a bottom fish that rests lies down by day, a
## predator that is hungry and sees prey hunts it, a jumper leaps now and then.
func _roam(step: float) -> void:
	var part := _part()
	if bool(fish.swim.table.get("rests",false)) and part==SlimeHabitat.DAY:
		_go(Mind.REST)
		return
	if predator() and hunger_s<=0.0 and _start_hunt(): return
	if school!=null:
		fish.wanted_way = school.way_for(fish)
		fish.wanted_mode = school.mode
		fish.wanted_depth = school.depth
	else:
		roam_s -= step
		if roam_s<=0.0 or fish.swim.blocked:
			var turn := rng.randf_range(-ROAM_TURN,ROAM_TURN)+(PI if fish.swim.blocked else 0.0)
			fish.wanted_way = fish.swim.forward().rotated(Vector3.UP,turn)
			var hover := GLOW_DAY_HOVER_SHARE if fish.data.has("glow") and part==SlimeHabitat.DAY else HOVER_SHARE
			fish.wanted_mode = FishSwim.HOVER if rng.randf()<hover else FishSwim.SWIM
			fish.wanted_depth = rng.randf_range(DEPTH_SPAN.x,DEPTH_SPAN.y)
			roam_s = rng.randf_range(ROAM_S.x,ROAM_S.y)
	_jumps(step,part)

## A jumper's leaps: rolled each look by its chance now; a leap wished for
## rises to the surface and leaps once its body may.
func _jumps(step: float, part: String) -> void:
	if not fish.swim.jumper(): return
	if jump_wish_s<=0.0 and rng.randf()<jump_chance(part,spawner.raining() if spawner!=null else false)*step: jump_wish_s = JUMP_WISH_S
	if jump_wish_s<=0.0: return
	jump_wish_s -= step
	var water := fish.swim.column(fish.global_position)
	fish.wanted_height = water.x-fish.swim.length()*JUMP_RISE if not is_nan(water.x) else NAN
	if fish.swim.leap() or jump_wish_s<=0.0:
		jump_wish_s = 0.0
		fish.wanted_height = NAN

## A jumper's chance to leap a second in `part` of the day, in rain or not.
static func jump_chance(part: String, rain: bool) -> float:
	return JUMP_PER_S*(DUSK_JUMPS if part==SlimeHabitat.DUSK else 1.0)*(RAIN_JUMPS if rain else 1.0)

func _rest() -> void:
	fish.wanted_way = Vector3.ZERO
	fish.wanted_mode = FishSwim.REST
	if _part()!=SlimeHabitat.DAY: _go(Mind.ROAM)

func _start_hunt() -> bool:
	var target := spawner.prey_near(fish,SIGHT_M,PREY_SHARE) if spawner!=null else null
	if target==null: return false
	prey = weakref(target)
	_go(Mind.HUNT)
	return true

## Hunts its prey: at a sprint toward it, at its height; snaps once its snout
## is near; gives up when the prey is gone, out of sight or the hunt too long.
func _hunt() -> void:
	var target := prey.get_ref() as FishBody if prey!=null else null
	if not FishSpawner.alive(target) or state_s>=HUNT_MAX_S or fish.global_position.distance_to(target.global_position)>SIGHT_M:
		_fed(false)
		return
	var to := target.global_position-fish.global_position
	fish.wanted_way = Vector3(to.x,0.0,to.z).normalized() if Vector2(to.x,to.z).length_squared()>0.0001 else fish.swim.forward()
	fish.wanted_mode = FishSwim.SPRINT
	fish.wanted_height = target.global_position.y
	var reach := fish.swim.length()*(0.5+SNAP_SHARE)+target.swim.length()*0.5
	if Vector2(to.x,to.z).length()<=reach and absf(to.y)<=fish.swim.back()+fish.swim.belly(): fish.swim.snap()

## Its snap bit at `at`: the prey whose middle lies within reach is eaten.
func _on_bit(at: Vector3) -> void:
	if state!=Mind.HUNT: return
	var target := prey.get_ref() as FishBody if prey!=null else null
	if FishSpawner.alive(target) and target.global_position.distance_to(at)<=target.swim.length()*0.5+BITE_M and spawner.eat(target): _fed(true)

## The hunt is over: hungry again later (sooner when it missed).
func _fed(ate: bool) -> void:
	prey = null
	hunger_s = rng.randf_range(HUNGER_S.x,HUNGER_S.y)*(1.0 if ate else 0.5)
	_go(Mind.ROAM)

## The part of the day now (the creatures' parts; DAY without a clock).
func _part() -> String:
	var minute := spawner.minute() if spawner!=null else -1
	return SlimeHabitat.DAY if minute<0 else SlimeHabitat.part_of_day(minute)
