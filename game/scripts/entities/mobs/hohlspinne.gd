class_name Hohlspinne
extends FragmentMob
## Hohlspinne (cave creature, user decisions 2026-10-09/10,
## Documentation/domains/entities/cave-creatures-brief.md): a lurking hunter
## of the dark in the element of its cave's rift (its mark wears the key ramp
## `mark`, its bite deals that element). It lurks unseen above the picture,
## only its shadow on the ground, and lets itself down on a thread the game
## draws; or it sits head down on a wall and leaps from there. On the ground
## it scuttles after the player, bites, and throws a lump of web that slows.
## It attacks where it is dark: it keeps out of light islands (`avoid`), backs
## away from a player who stands in one and flinches from the flash of the
## player's blows; the player's own glow does not hold it off.
## It walks by its gaits (FragmentStride): creep and scuttle, no step sound
## of its own. All values are test values (user 2026-10-10).

## Its web lump is the projectile spec `web_lump` (Creature.fling; the
## spawner sets it flying), its blow and its hold the spec's.
const LUMP_SPEC := "web_lump"

const DATA_ROOT := "res://assets/runtime/creatures/hohlspinne/v1/"
const KIND := "hohlspinne"
const PIXEL_SIZE := 0.0079
const BODY_RADIUS := 0.3
const BODY_HEIGHT := 0.5
const CONTACT_SHADOW_SIZE := Vector2(1.0,0.55)
const PUSH_RADIUS := 0.45
## character.json bands.glow: reserved, no pixel wears it (nothing on it glows).
const GLOW_COLOUR := Vector3(255.0,0.0,128.0)
const GLOW_STRENGTH := 0.0
const FOOTFALL_WEIGHT := 0.35
const MAX_HEALTH := 90.0
const GAIT_CREEP := "creep"
const GAIT_SCUTTLE := "scuttle"
## How it lurks (the spawn's site).
const LURK_THREAD := "thread"
const LURK_WALL := "wall"
## It hangs this high, out of sight and out of reach (m), comes down at this
## speed and lets itself down when the player comes this close.
const HANG_HEIGHT := 5.0
const DESCEND_SPEED := 4.0
const DESCEND_RADIUS := 3.5
## Its thread: a texel wide, drawn from its spinnerets this far up (m), silk pale.
const THREAD_LENGTH := 9.0
const THREAD_COLOUR := Color8(178,170,150)
const MARKER_SPINNERETS := "spinnerets"
## From a wall it leaps at a player this close, landing this far before the
## player, at most this far (m).
const LEAP_RADIUS := 5.0
const LEAP_SHORT := 0.5
const LEAP_DAMAGE := 22.0
const LEAP_REACH := 0.7
const SIGHT_RADIUS := 9.0
const LEASH_RADIUS := 16.0
const BITE_REACH := 0.5
const BITE_ARC_COS := 0.3
const BITE_DAMAGE := 16.0
const BITE_COOLDOWN := 1.6
## Its bite poisons (damage per second and stack, seconds; user 2026-10-11,
## test values).
const POISON_DPS := 1.5
const POISON_SECONDS := 8.0
## It sets out again when the player is this far beyond its bite (m).
const CHASE_RESUME := 0.2
## The web lump: thrown from WEB_RANGE (m) away.
const WEB_RANGE := Vector2(3.0,8.0)
const WEB_COOLDOWN := 6.0
## It keeps this far from a player who stands in the light (m).
const LIGHT_KEEP := 5.0
## The flash of a player's blow this close makes it flinch (its clip), then
## it scuttles away for BACK_OFF_SECONDS.
const FLASH_RADIUS := 5.0
const BACK_OFF_SECONDS := 1.6
const FLINCH_COOLDOWN := 3.0
const HOME_RADIUS := 0.8
const BLOCKED_M := 0.15
const REST_SECONDS := Vector2(3.0,7.0)
const IDLE_VARIANTS := ["idle_clean","idle_feel"]
const UNBROKEN_STATES := ["descend","land","wall_leap"]
## It takes up the hunt again from home within this share of its leash.
const HOME_SHARE := 0.5
## A player on another level for this long is lost (s).
const LOST_SECONDS := 3.0

## How and where it lurks, set by the spawner before it enters the tree
## (CaveSpawns: a thread spot or a wall spot with the wall's normal into the cave).
var lurk := ""
var wall_normal := Vector3.ZERO
var bite_cooldown := 0.0
var web_cooldown := 0.0
var flinch_cooldown := 0.0
var web_at := Vector3.ZERO
var leap_way := Vector3.ZERO
var leap_speed := 0.0
var away := Vector3.ZERO
var dwell := 0.0
var rest_clip := ""
var waiting := false
var lost := 0.0
var thread := MeshInstance3D.new()

func _init() -> void:
	fight_states = ["descend","land","hunt","wall_leap","bite","web","back_off","flinch"]
	data_root = DATA_ROOT
	pixel_size = PIXEL_SIZE
	body_radius = BODY_RADIUS
	body_height = BODY_HEIGHT
	contact_shadow_size = CONTACT_SHADOW_SIZE
	push_radius = PUSH_RADIUS
	footfall_weight = FOOTFALL_WEIGHT
	glow_colour = GLOW_COLOUR
	glow_strength = GLOW_STRENGTH
	# Hanging or on its wall no blow reaches it; an attack resumes in the hunt.
	flinch_resume = {"lurk_thread":"","descend":"","land":"","lurk_wall":"","wall_leap":"","bite":"hunt","web":"hunt",
		"flinch":"hunt","back_off":"hunt","home":"hunt"}
	reactions = {"hunt":"alert","descend":"alert","wall_leap":"alert","home":"question","rest":"sleep","bite":"anger","web":"anger",
		"back_off":"sweat"}

## It walks only by its gaits: without them in its export it fails closed.
func _ready() -> void:
	var mesh := BoxMesh.new()
	mesh.material = thread_look()
	thread.mesh = mesh
	thread.visible = false
	add_child(thread)
	super._ready()
	if data.is_empty(): return
	if stride==null or not walker.runtime.gaits.has(GAIT_CREEP) or not walker.runtime.gaits.has(GAIT_SCUTTLE) \
			or not data.get("events",{}).get("wall_leap",{}).get("air_ms") is Array:
		push_warning("Hohlspinne: no gait table with its gaits or no leap times in %s" % data_root)
		set_physics_process(false)
		return
	mesh.size = Vector3(pixel_size,THREAD_LENGTH,pixel_size)
	stride.feet.step_gap_m = float(data.runtime.get("step_gap_m",0.0))*size_factor
	dress_key(KIND,entity.primary_element)

func _first_state() -> String:
	match lurk:
		LURK_THREAD: return "lurk_thread"
		LURK_WALL: return "lurk_wall"
	return "rest"

func _after_recoil() -> String:
	return "hunt"

## Coming down, landing or in its leap a blow hurts it but does not break the
## move off (it would hang in the air or stand in the wall).
func _on_hurt(from: Vector3) -> void:
	if not state in UNBROKEN_STATES: super._on_hurt(from)

## Hanging above the picture it is out of every blow's reach.
func grounded() -> bool:
	return super.grounded() and state!="lurk_thread"

func _physics_process(delta: float) -> void:
	bite_cooldown = maxf(0.0,bite_cooldown-delta)
	web_cooldown = maxf(0.0,web_cooldown-delta)
	flinch_cooldown = maxf(0.0,flinch_cooldown-delta)
	super._physics_process(delta)
	_draw_thread()

## The flash of a blow the player dealt at `at`: on the ground and near, it
## flinches and backs away for a moment.
func flash(at: Vector3) -> void:
	if not alive() or flinch_cooldown>0.0 or not state in ["hunt","rest","home"]: return
	var from := global_position-at
	from.y = 0.0
	if from.length()>FLASH_RADIUS: return
	flinch_cooldown = FLINCH_COOLDOWN
	away = from.normalized() if from.length_squared()>0.0001 else -to_player().normalized()
	set_state("flinch")

func _in_light(point: Vector3) -> bool:
	return avoid.is_valid() and bool(avoid.call(point))

func _sees_player() -> bool:
	return player_distance()<=SIGHT_RADIUS and _player_level()

## Its thread's look: unshaded silk that goes with the Riss-Sog's raster
## (A4.8, user 2026-10-16: everything drawn in the world); its cave cut is
## the spider's own, CutawayPieces hides it with its root (WorldPieces).
static func thread_look() -> ShaderMaterial:
	var look := WorldPieces.material(null,false,THREAD_COLOUR)
	look.set_shader_parameter(&"sog_only",true)
	return look

## The thread from its spinnerets upward, while it hangs on it.
func _draw_thread() -> void:
	var hangs := alive() and (state=="descend" or (state=="land" and _thread_holds()))
	thread.visible = hangs
	if hangs: thread.global_position = stride.marker(MARKER_SPINNERETS)+Vector3.UP*(THREAD_LENGTH/2.0)

func _thread_holds() -> bool:
	var span: Variant = data.get("events",{}).get("land",{}).get("thread_ms")
	return span is Array and clip_ms<=float(span[1])

## --- lurking above: only its shadow ---

func _enter_lurk_thread() -> void:
	altitude = HANG_HEIGHT
	visual.visible = false
	play_loop("descend")

func _tick_lurk_thread(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if player_near(DESCEND_RADIUS) and not _in_light(global_position): set_state("descend")

func _enter_descend() -> void:
	visual.visible = true
	play_loop("descend")

func _tick_descend(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	altitude = maxf(0.0,altitude-DESCEND_SPEED*delta)
	if altitude<=0.0: set_state("land")

func _enter_land() -> void:
	play_once("land")

func _tick_land(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if event_now("touch_ms"): _touch_down()
	if clip_done("land"): set_state("hunt")

func _touch_down() -> void:
	var footfalls := Footfalls.of(self)
	if footfalls!=null: footfalls.land(global_position,footfall_weight*size_factor,body_radius)

## --- lurking on a wall, head down ---

func _enter_lurk_wall() -> void:
	if not wall_normal.is_zero_approx(): face(wall_normal)
	play_loop("wall_lurk")

func _tick_lurk_wall(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta,ACCELERATION,true,false)
	if player_near(LEAP_RADIUS) and not player_guarded(): set_state("wall_leap")

## It leaps at where the player stands: the clip's poses in the air carry it there.
func _enter_wall_leap() -> void:
	var to := to_player()
	face(to)
	var span: Array = data.events.wall_leap.air_ms
	leap_way = to.normalized()
	leap_speed = maxf(0.0,to.length()-LEAP_SHORT-body_radius)/maxf(0.001,(float(span[1])-float(span[0]))/1000.0)
	play_once("wall_leap")

func _tick_wall_leap(delta: float) -> void:
	var span: Array = data.events.wall_leap.air_ms
	var flying := clip_ms>=float(span[0]) and clip_ms<float(span[1])
	drive(leap_way if flying else Vector3.ZERO,leap_speed if flying else 0.0,delta,INF,false,false)
	if event_now("land_ms"):
		_touch_down()
		strike(LEAP_DAMAGE,[],LEAP_REACH,-1.0,{"spare_player":not player_in_reach(LEAP_REACH)})
	if clip_done("wall_leap"): set_state("hunt")

## --- the hunt in the dark ---

func _tick_hunt(delta: float) -> void:
	var to := to_player()
	var distance := to.length()
	# Out of reach for good: beyond its leash, or on a ledge or storey it cannot follow to.
	lost = 0.0 if _player_level() else lost+delta
	if not is_instance_valid(player) or distance>LEASH_RADIUS or way_to(home).length()>LEASH_RADIUS or lost>=LOST_SECONDS:
		lost = 0.0
		set_state("home")
		return
	# Light: it leaves an island it stands in and keeps off a player who stands in one.
	var lit := player_guarded()
	if _in_light(global_position) or (lit and distance<LIGHT_KEEP):
		walk(-to,GAIT_SCUTTLE,delta)
		return
	var throwing := web_cooldown<=0.0 and distance>=WEB_RANGE.x and distance<=WEB_RANGE.y and _player_level()
	var close := not lit and player_in_reach(BITE_REACH+(CHASE_RESUME if waiting and bite_cooldown>0.0 else 0.0))
	waiting = close
	if not lit and not throwing and not close:
		walk(to,GAIT_SCUTTLE,delta)
		return
	var biting := close and bite_cooldown<=0.0 and player_in_reach(BITE_REACH,BITE_ARC_COS)
	var clear := biting and strike_clear(BITE_REACH,BITE_ARC_COS,delta)
	# It holds its bite while another creature stands in it, then circles.
	if biting and not clear and circle_player(stride.speed_of(GAIT_CREEP),delta,GAIT_CREEP): return
	# It strikes and throws only standing and turned (a wide turn in quick steps).
	if walk(Vector3.ZERO,GAIT_SCUTTLE,delta,to,true): return
	play_loop("idle")
	if clear: set_state("bite")
	elif throwing: set_state("web")

func _enter_bite() -> void:
	play_once("bite")

func _tick_bite(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if event_now("impact_ms") and player_in_reach(BITE_REACH,BITE_ARC_COS): strike(BITE_DAMAGE,[{"id":"poisoned","duration":POISON_SECONDS,"magnitude":POISON_DPS}],BITE_REACH,BITE_ARC_COS)
	if clip_done("bite"):
		bite_cooldown = BITE_COOLDOWN
		set_state("hunt")

## The lump flies to where the player stood when the telegraph began.
func _enter_web() -> void:
	web_at = player.global_position if is_instance_valid(player) else global_position
	play_once("web_throw")

func _tick_web(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if event_now("impact_ms"):
		var lump := ProjectileSpec.of(LUMP_SPEC)
		if lump!=null:
			var at: Array[Vector3] = [web_at]
			fling(ProjectileLaunch.make(LUMP_SPEC,self,stride.marker(MARKER_SPINNERETS),at,lump.damage*size_factor,lump.status.duplicate(true),str(entity.archetype_id),size_factor))
	if clip_done("web_throw"):
		web_cooldown = WEB_COOLDOWN
		set_state("hunt")

func _enter_flinch() -> void:
	play_once("flinch")

func _tick_flinch(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if clip_done("flinch"): set_state("back_off")

func _tick_back_off(delta: float) -> void:
	if state_time<BACK_OFF_SECONDS:
		walk(away,GAIT_SCUTTLE,delta)
	elif not walk(Vector3.ZERO,GAIT_SCUTTLE,delta):
		set_state("hunt")

## --- at home in the dark ---

func _enter_home() -> void:
	stride.blocked_m = 0.0

func _tick_home(delta: float) -> void:
	var to := way_to(home)
	if _sees_player() and not player_guarded() and to.length()<LEASH_RADIUS*HOME_SHARE:
		set_state("hunt")
		return
	var going := to.length()>HOME_RADIUS and stride.blocked_m<BLOCKED_M
	if not walk(to if going else Vector3.ZERO,GAIT_CREEP,delta): set_state("rest")

func _enter_rest() -> void:
	dwell = lerpf(REST_SECONDS.x,REST_SECONDS.y,roll())
	rest_clip = ""

func _tick_rest(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	react("sleep")
	if _sees_player() and not player_guarded():
		set_state("hunt")
	elif rest_clip.is_empty():
		play_loop("idle")
		if state_time>=dwell:
			rest_clip = IDLE_VARIANTS[int(roll()*float(IDLE_VARIANTS.size()))%IDLE_VARIANTS.size()]
			play_once(rest_clip)
	elif clip_done(rest_clip):
		set_state("rest")
