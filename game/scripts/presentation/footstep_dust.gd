class_name FootstepDust
extends Node
## Footstep puffs (A3 feedback 2026-09-26): watches the player from outside
## (position, velocity, floor contact; the character's scripts and sprites
## stay untouched) and emits a small PixelParticles "footstep" burst every
## stride, alternating left/right, coloured like the ground: the top built
## material of the column, else the biome surface; lake water splashes.
## Each puff also plays the step sound of the surface (A8, GroundSurface),
## and landing or wading into water get their own sound. The player's body
## sounds (sitting down, rising, skidding, stretch/shiver/yawn voice; user
## 2026-09-30) arrive through Player.body_sound and are played here by surface.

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

## Voice sounds of Player.body_sound kinds (the rest are surface foley).
const BODY_VOICES := {&"stretch":&"sfx_vox_stretch",&"shiver":&"sfx_vox_shiver",&"yawn":&"sfx_vox_yawn"}

func configure(owner_app: Node, pool: PixelParticles) -> void:
	app = owner_app
	particles = pool
	name = "FootstepDust"
	if app.player!=null: app.player.body_sound.connect(_on_body_sound)

func _on_body_sound(kind: StringName) -> void:
	if app.audio==null or not is_instance_valid(app.player): return
	var feet: Vector3 = app.player.global_position
	if BODY_VOICES.has(kind): app.audio.play(BODY_VOICES[kind],feet)
	else: app.audio.play(GroundSurface.body_id(kind,GroundSurface.at(app.world_root as GeneratedWorld,feet)),feet)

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
	if _air_time>=LAND_MIN_AIR_S: _sound(GroundSurface.at(app.world_root as GeneratedWorld,feet),feet,LAND_STEP_DB)
	_air_time = 0.0
	_watch_water(feet)
	var flat := Vector2(feet.x-_last.x,feet.z-_last.z)
	_last = feet
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
	if speed<MIN_SPEED or flat.length()>1.0: return
	_travel += flat.length()
	var stride := SPRINT_STRIDE if speed>SPRINT_SPEED else STRIDE
	if _travel<stride: return
	_travel = 0.0
	_left = not _left
	var along := Vector3(player.velocity.x,0.0,player.velocity.z).normalized()
	var side := along.cross(Vector3.UP)*(SIDE_OFFSET if _left else -SIDE_OFFSET)
	var at := feet+side+Vector3.UP*0.02
	_sound(GroundSurface.at(app.world_root as GeneratedWorld,at),at,SPRINT_STEP_DB if speed>SPRINT_SPEED else 0.0)
	var colours := ground_colours(at)
	if colours.is_empty(): return
	particles.emit("splash" if colours[0]==Color("4f8fd0") else "footstep",at,colours,1.4 if speed>SPRINT_SPEED else 1.0,-along*0.4)

func _sound(surface: String, at: Vector3, volume_db: float) -> void:
	if app.audio!=null: app.audio.play(GroundSurface.step_id(surface),at,volume_db)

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
		return [Color("4f8fd0"),Color("a8d4f0")]
	var top := generated.edits.top_material(column)
	if top>0:
		var colour: Color = MaterialRegistry.COLOURS.get(MaterialRegistry.id_of(top),Color.GRAY)
		return [colour,colour.darkened(0.2)]
	var biome := str(generated.cell_at(at.x,at.z).get("biome","grass"))
	return BIOME_COLOURS.get(biome,BIOME_COLOURS.grass)
