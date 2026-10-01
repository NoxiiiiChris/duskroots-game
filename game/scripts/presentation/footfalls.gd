class_name Footfalls
extends Node
## What a foot does to the world where it lands (user 2026-10-01: every
## character and mob meets the world by one rule): the step sound of the
## surface (GroundSurface), a puff in the ground's colours or a splash
## (PixelParticles), the print and the flattened cover (GroundCoverField) and,
## under a heavy foot, a tremor (CameraTremor). The player's strides
## (FootstepDust), the footfalls of actors with known feet (ActorFeet), every
## creature's strides (CreatureVoice) and its landings and first step into
## water (follow) come through here. Presentation only: it follows events, it
## drives nothing.

const GROUP := "footfalls"
## Weight 1 is the Rifthollow. From HEAVY up a foot throws earth and shakes
## the ground; particle counts follow the weight between MIN_SCALE and
## MAX_SCALE (the player's strides: 1 and above).
const HEAVY := 3.0
const MIN_SCALE := 0.34
const MAX_SCALE := 4.0
## Stepping into water, and a landing: its weight grows by this per metre
## fallen (over at most DROP_MAX_M) and its surface sound is this much louder
## (dB). A creature's stride plays the surface's step sound CREATURE_STEP_DB
## under its own.
const SPLASH_ENTER := &"sfx_wx_splash_enter"
const DROP_WEIGHT_PER_M := 0.5
const DROP_MAX_M := 4.0
const LAND_DB := 4.0
const CREATURE_STEP_DB := -6.0
## Puffs start this far above the ground (m) and drift against the way
## walked at this share of their speed.
const LIFT_M := 0.02
const BACK_DRIFT := 0.4
## Ground particle colours of the biomes and of water.
const BIOME_COLOURS := {"grass":[Color("5f8a34"),Color("6d5a3c")],"grove":[Color("7a8a3c"),Color("6d5a3c")],
	"forest":[Color("4d7433"),Color("5a4a32")],"stone":[Color("8a8e96"),Color("6c6f76")],"snow":[Color("e6ecf6"),Color("c8d2e2")],
	"desert":[Color("d2b87e"),Color("b89a62")],"beach":[Color("d8c28a"),Color("bfa874")],"swamp":[Color("4a5a30"),Color("3e3a2a")],
	"magic":[Color("7a6aa8"),Color("5a8a6a")],"ice":[Color("bfe0f0"),Color("e6f4fa")],
	"ash":[Color("3a3a42"),Color("5a4640")]}
const WATER_COLOURS := [Color("4f8fd0"),Color("a8d4f0")]
const MATERIAL_SHADE := 0.2

var app: Node
var particles: PixelParticles

func configure(owner_app: Node, pool: PixelParticles) -> void:
	app = owner_app
	particles = pool
	name = "Footfalls"
	add_to_group(GROUP)

## The footfalls of the scene tree `node` lives in, or null (tests, tools).
static func of(node: Node) -> Footfalls:
	if node==null or not node.is_inside_tree(): return null
	return node.get_tree().get_first_node_in_group(GROUP) as Footfalls

## A foot of `radius` m and `weight` lands at `at`, moving along `heading`
## (ground plane, may be zero); a radius of 0 leaves no print (the cover
## field presses that actor's prints by distance). `volume_db` trims the
## surface's step sound.
func land(at: Vector3, weight: float = 1.0, radius: float = 0.0, heading: Vector3 = Vector3.ZERO, volume_db: float = 0.0) -> void:
	var world := app.world_root as GeneratedWorld
	var heavy := weight>=HEAVY
	if app.audio!=null: app.audio.play(GroundSurface.step_id(GroundSurface.at(world,at)),at,volume_db)
	var colours := ground_colours(at)
	if not colours.is_empty():
		var wet: bool = colours==WATER_COLOURS
		var scale := clampf(weight,MIN_SCALE,MAX_SCALE)
		particles.emit("splash" if wet else ("stomp" if heavy else "footstep"),at+Vector3.UP*LIFT_M,colours,scale,-heading.normalized()*BACK_DRIFT if not heading.is_zero_approx() else Vector3.ZERO)
	if world!=null and world.cover!=null and radius>0.0: world.cover.footfall(at,radius,Vector2(heading.x,heading.z),heavy)
	if heavy and app.tremor!=null: app.tremor.kick(at,weight)

## A body of `weight` steps from dry ground into water at `at`.
func splash(at: Vector3, weight: float) -> void:
	if app.audio!=null: app.audio.play(SPLASH_ENTER,at)
	particles.emit("splash",at+Vector3.UP*LIFT_M,WATER_COLOURS,clampf(weight,MIN_SCALE,MAX_SCALE))

## Shows and sounds what a creature's world contact reports: its landings
## (heavier the farther it fell) and its first step into water.
static func follow(body: Node3D, contact: ActorContact, weight: float) -> void:
	contact.touched_down.connect(func(drop: float, _hopped: bool) -> void:
		var falls := Footfalls.of(body)
		if falls!=null: falls.land(body.global_position,weight*(1.0+clampf(drop,0.0,DROP_MAX_M)*DROP_WEIGHT_PER_M),0.0,Vector3.ZERO,LAND_DB))
	contact.entered_water.connect(func() -> void:
		var falls := Footfalls.of(body)
		if falls!=null: falls.splash(body.global_position,weight))

## Particle colours of the ground under `at`.
func ground_colours(at: Vector3) -> Array:
	var world: Variant = app.world_root
	if not world is GeneratedWorld: return BIOME_COLOURS.grass
	var generated: GeneratedWorld = world
	if GroundSurface.is_water(generated,at): return WATER_COLOURS
	var top := generated.edits.top_material(TerrainEdits.column_at(at.x,at.z))
	if top>0:
		var colour: Color = MaterialRegistry.COLOURS.get(MaterialRegistry.id_of(top),Color.GRAY)
		return [colour,colour.darkened(MATERIAL_SHADE)]
	var biome := str(generated.cell_at(at.x,at.z).get("biome","grass"))
	return BIOME_COLOURS.get(biome,BIOME_COLOURS.grass)
