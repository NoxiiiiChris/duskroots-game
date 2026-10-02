class_name FootstepDust
extends Node
## Footstep puffs (A3 feedback 2026-09-26): watches the player from outside
## (position, velocity, floor contact; the character's scripts and sprites
## stay untouched) and emits a small PixelParticles "footstep" burst every
## stride, alternating left/right, coloured like the ground: the top built
## material of the column, else the biome surface; lake water splashes.
## Each puff also plays the step sound of the surface (A8, GroundSurface),
## and landing or wading into water get their own sound.

const STRIDE := 0.62
const SPRINT_STRIDE := 0.9
const MIN_SPEED := 0.6
const SIDE_OFFSET := 0.09
const SPRINT_SPEED := 4.5
const SPRINT_STEP_DB := 2.0
## A landing after this much air time plays a (louder) step.
const LAND_MIN_AIR_S := 0.25
const LAND_STEP_DB := 4.0
## A jump in position larger than this is a teleport (spawn, respawn), not a fall.
const TELEPORT_M := 2.0
const SPLASH_COOLDOWN_S := 1.0
## Wading and trudging (user 2026-09-30): stronger splashes and water rings
## per step in water, rings now and then while standing in it, snow or mud
## kicked up per trudging step. Gaits come from Player.gait.
const WATER_GAITS := ["wade","stream","brook","pond","swim"]
const WADE_SPLASH_SCALE := 1.8
const WADE_RIPPLE_SCALE := 1.0
const TRUDGE_KICK_SCALE := 0.5
## Share of the stride direction the kicked-up chunks fly back with.
const TRUDGE_KICK_BACK := 0.3
## Particles start this far above the ground or the water surface.
const SURFACE_LIFT := 0.02
const RIPPLE_IDLE_SECONDS := 1.1
const RIPPLE_IDLE_SCALE := 0.6
## Gaits with their own step sound instead of the surface's (wading at a lake
## shore, a step in a brook's shallow water, a swimming stroke), and the
## sound of staying on the spot in them.
const GAIT_STEP_SOUNDS := {"wade":&"sfx_step_wade","brook":&"sfx_step_water","swim":&"sfx_step_swim"}
const GAIT_IDLE_SOUNDS := {"swim":&"sfx_step_tread"}
const WATER_COLOUR := Color("4f8fd0")
const RIPPLE_COLOURS := [Color("a8d4f0"),Color("e6f4fa")]
const BIOME_COLOURS := {"grass":[Color("5f8a34"),Color("6d5a3c")],"grove":[Color("7a8a3c"),Color("6d5a3c")],
	"forest":[Color("4d7433"),Color("5a4a32")],"stone":[Color("8a8e96"),Color("6c6f76")],"snow":[Color("e6ecf6"),Color("c8d2e2")],
	"desert":[Color("d2b87e"),Color("b89a62")],"beach":[Color("d8c28a"),Color("bfa874")],"swamp":[Color("4a5a30"),Color("3e3a2a")],
	"magic":[Color("7a6aa8"),Color("5a8a6a")],"ice":[Color("bfe0f0"),Color("e6f4fa")],
	"ash":[Color("3a3a42"),Color("5a4640")]}

var app: Node
var particles: PixelParticles
var _travel := 0.0
var _left := false
var _last := Vector3.INF
var _air_time := 0.0
var _in_water := false
var _splash_wait := 0.0
var _ripple_wait := 0.0

static func create(owner_app: Node, pool: PixelParticles) -> FootstepDust:
	var dust := FootstepDust.new()
	dust.app = owner_app
	dust.particles = pool
	dust.name = "FootstepDust"
	return dust

func _physics_process(delta: float) -> void:
	if app==null or particles==null or not app.started or app.player==null or not is_instance_valid(app.player): return
	var player: CharacterBody3D = app.player
	var feet := player.global_position
	_splash_wait = maxf(0.0,_splash_wait-delta)
	if _last==Vector3.INF or feet.distance_to(_last)>TELEPORT_M: _air_time = 0.0
	elif not player.is_on_floor(): _air_time += delta
	if _last==Vector3.INF or not player.is_on_floor():
		_last = feet
		return
	var gait: String = app.player.gait
	if _air_time>=LAND_MIN_AIR_S: _sound(gait,feet,LAND_STEP_DB)
	_air_time = 0.0
	_watch_water(feet)
	var flat := Vector2(feet.x-_last.x,feet.z-_last.z)
	_last = feet
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
	if gait in WATER_GAITS and speed<MIN_SPEED: _idle_ripples(gait,feet,delta)
	if speed<MIN_SPEED or flat.length()>1.0: return
	_travel += flat.length()
	var stride := SPRINT_STRIDE if speed>SPRINT_SPEED else STRIDE
	if _travel<stride: return
	_travel = 0.0
	_left = not _left
	var along := Vector3(player.velocity.x,0.0,player.velocity.z).normalized()
	var side := along.cross(Vector3.UP)*(SIDE_OFFSET if _left else -SIDE_OFFSET)
	var at := feet+side+Vector3.UP*SURFACE_LIFT
	_sound(gait,at,SPRINT_STEP_DB if speed>SPRINT_SPEED else 0.0)
	var colours := ground_colours(at)
	if colours.is_empty(): return
	var wading: bool = gait in WATER_GAITS
	var on_water: bool = colours[0]==WATER_COLOUR
	var splash_scale := WADE_SPLASH_SCALE if wading else (1.4 if speed>SPRINT_SPEED else 1.0)
	# Wading over a bed that is not lake water (a flooded edit, lava) splashes in the ripple colours.
	var splash_colours: Array = RIPPLE_COLOURS if wading and not on_water else colours
	particles.emit("splash" if wading or on_water else "footstep",at,splash_colours,splash_scale,-along*0.4)
	if wading: _ripple(at,WADE_RIPPLE_SCALE)
	elif gait=="trudge": particles.emit("chunks",at,colours,TRUDGE_KICK_SCALE,-along*TRUDGE_KICK_BACK)

## A water ring at the surface round `at` (a brook's lies over the bed the
## player stands on).
func _ripple(at: Vector3, scale: float) -> void:
	var level: float = app.player.water_level
	if is_nan(level): level = app.player.global_position.y+TerrainContourStream.LIFT if app.player.gait=="brook" else at.y
	particles.emit("ripple",Vector3(at.x,level+SURFACE_LIFT,at.z),RIPPLE_COLOURS,scale)

func _idle_ripples(gait: String, feet: Vector3, delta: float) -> void:
	_ripple_wait -= delta
	if _ripple_wait>0.0: return
	_ripple_wait = RIPPLE_IDLE_SECONDS
	_ripple(feet,RIPPLE_IDLE_SCALE)
	if GAIT_IDLE_SOUNDS.has(gait) and app.audio!=null: app.audio.play(GAIT_IDLE_SOUNDS[gait],feet)

## The step sound at `at`: the gait's own, else the ground surface's.
func _sound(gait: String, at: Vector3, volume_db: float) -> void:
	if app.audio==null: return
	var id: StringName = GAIT_STEP_SOUNDS[gait] if GAIT_STEP_SOUNDS.has(gait) else GroundSurface.step_id(GroundSurface.at(app.world_root as GeneratedWorld,at))
	app.audio.play(id,at,volume_db)

## Wading from dry ground into water splashes once.
func _watch_water(feet: Vector3) -> void:
	var wet := GroundSurface.is_water(app.world_root as GeneratedWorld,feet)
	if wet and not _in_water and _splash_wait<=0.0 and app.audio!=null:
		app.audio.play(&"sfx_wx_splash_enter",feet)
		_splash_wait = SPLASH_COOLDOWN_S
	_in_water = wet

## Particle colours of the ground under `at`.
func ground_colours(at: Vector3) -> Array:
	var world: Variant = app.world_root
	if not world is GeneratedWorld: return [BIOME_COLOURS.grass[0],BIOME_COLOURS.grass[1]]
	var generated: GeneratedWorld = world
	var column := TerrainEdits.column_at(at.x,at.z)
	if generated.authority!=null and generated.authority.water(column)!=TerrainEdits.NO_WATER and generated.authority.water(column)>=generated.authority.height(column):
		return [WATER_COLOUR,RIPPLE_COLOURS[0]]
	var top := generated.edits.top_material(column)
	if top>0:
		var colour: Color = MaterialRegistry.COLOURS.get(MaterialRegistry.id_of(top),Color.GRAY)
		return [colour,colour.darkened(0.2)]
	var biome := str(generated.cell_at(at.x,at.z).get("biome","grass"))
	return BIOME_COLOURS.get(biome,BIOME_COLOURS.grass)
