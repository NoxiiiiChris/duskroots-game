class_name FootstepDust
extends Node
## Footstep puffs (A3 feedback 2026-09-26): watches the player from outside
## (position, velocity, floor contact; the character's scripts and sprites
## stay untouched) and emits a small PixelParticles "footstep" burst every
## stride, alternating left/right, coloured like the ground: the top built
## material of the column, else the biome surface; lake water splashes.

const STRIDE := 0.62
const SPRINT_STRIDE := 0.9
const MIN_SPEED := 0.6
const SIDE_OFFSET := 0.09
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

func configure(owner_app: Node, pool: PixelParticles) -> void:
	app = owner_app
	particles = pool
	name = "FootstepDust"

func _physics_process(_delta: float) -> void:
	if app==null or particles==null or not app.started or app.player==null or not is_instance_valid(app.player): return
	var player: CharacterBody3D = app.player
	var feet := player.global_position
	if _last==Vector3.INF or not player.is_on_floor():
		_last = feet
		return
	var flat := Vector2(feet.x-_last.x,feet.z-_last.z)
	_last = feet
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
	if speed<MIN_SPEED or flat.length()>1.0: return
	_travel += flat.length()
	var stride := SPRINT_STRIDE if speed>4.5 else STRIDE
	if _travel<stride: return
	_travel = 0.0
	_left = not _left
	var along := Vector3(player.velocity.x,0.0,player.velocity.z).normalized()
	var side := along.cross(Vector3.UP)*(SIDE_OFFSET if _left else -SIDE_OFFSET)
	var at := feet+side+Vector3.UP*0.02
	var colours := ground_colours(at)
	if colours.is_empty(): return
	particles.emit("splash" if colours[0]==Color("4f8fd0") else "footstep",at,colours,1.4 if speed>4.5 else 1.0,-along*0.4)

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
