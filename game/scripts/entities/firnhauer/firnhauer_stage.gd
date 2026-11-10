class_name FirnhauerStage
extends Node
## The Firnhauer's test stage (user 2026-10-31: the technique and a test stage first; nothing spawns in the world yet):
## the generator makes the snow biome everywhere, a round place is kept free of props, and a mother and her calf walk
## their gaits and play their clips on it round and round (FirnhauerTour), the player beside them. Never part of a
## saved world. The juvenile walks beside them. Opened by `--stage=firnhauer --play`, or by a script that sets `app.developer_stage =
## FirnhauerStage.ID` before `app.open_world(null)`.
## F9: next step. F10: they look an octant on. F11: the effects on stone or on snow.

const ID := "firnhauer"
const SEED := "1"
const BIOME := "snow"
const HALF_M := 40.0
## Their place, near this far screen-up of the stage's centre (m), kept free of props: the nearest cell whose
## FLAT_CELLS cells every way are on one level (TerrainSpots; a figure this large behind a 0.25 m step loses its legs),
## searched within FLAT_RINGS cells. The calf and the juvenile stand this far either side of the mother, on smaller rounds.
const SPOT_UP_M := 8.0
const FLAT_CELLS := 3
const FLAT_RINGS := 16
const CLEARING_M := 16.0
const CALF_APART_M := 5.0
const CALF_ROUND_M := 4.0
const JUVENILE_APART_M := -5.5
const JUVENILE_ROUND_M := 5.0
const NEXT_KEY := KEY_F9
const TURN_KEY := KEY_F10
const GROUND_KEY := KEY_F11
const STONE_UNIT := "set:stone"
const ROLE := "firnhauer_stage"
## The biome of the next stage (a capture sets it: the effects on stone).
static var biome := BIOME

var app: Node
var mother: FirnhauerActor
var calf: FirnhauerActor
var juvenile: FirnhauerActor
var tours: Array[FirnhauerTour] = []
var _pending := false
var _label: Label

static func configure(world: GeneratedWorld) -> void:
	world.seed_text = SEED
	world.stage_biome = biome
	world.stage_half_m = HALF_M
	world.spawn_biome = biome

static func prepare(world: GeneratedWorld, owner_app: Node) -> void:
	world.prop_field.clearings.append([spot(owner_app),CLEARING_M])

## The middle of their place.
static func spot(owner_app: Node) -> Vector3:
	var world: GeneratedWorld = owner_app.world_root
	var near := world.spawn_anchor+CardinalFacing.screen_to_world(Vector2(0,-SPOT_UP_M))
	return TerrainSpots.near(world.runtime.generator,near,FLAT_RINGS,FLAT_CELLS,Vector3.ZERO,0.0,TerracedWorldGenerator.ANY_LEVEL,"")

## The stage controller of an opened stage world: the mobs stay off; once the world is ready the two come.
static func attach(owner_app: Node) -> FirnhauerStage:
	owner_app.mobs.process_mode = Node.PROCESS_MODE_DISABLED
	owner_app.mobs.visible = false
	var stage := FirnhauerStage.new()
	stage.app = owner_app
	stage.name = "FirnhauerStage"
	stage._pending = true
	owner_app.add_child(stage)
	var layer := CanvasLayer.new()
	stage._label = Label.new()
	stage._label.position = Vector2(16.0,16.0)
	layer.add_child(stage._label)
	stage.add_child(layer)
	return stage

func _process(_delta: float) -> void:
	if _pending:
		if app==null or not app.world_ready or not app.started: return
		_pending = false
		for kind: String in FirnhauerActor.KINDS: FirnhauerActor.when_loaded(app,kind,_on_loaded.bind(kind),self,ROLE)
		return
	var shown := PackedStringArray()
	for tour: FirnhauerTour in tours:
		tour.tick()
		shown.append("%s: %s" % [tour.actor.kind,tour.current()])
	if _label!=null: _label.text = "\n".join(shown)

func _on_loaded(kind: String) -> void:
	if CreatureFrameLoader.failed_roots.has(FirnhauerActor.KINDS[kind]):
		push_warning("FirnhauerStage: the library of %s failed to load" % kind)
		return
	var centre := spot(app)
	var apart: float = {"firnhauer":0.0,"firnhauer_juvenile":JUVENILE_APART_M,"firnhauer_calf":CALF_APART_M}[kind]
	var at := centre+CardinalFacing.screen_to_world(Vector2(apart,0.0))
	var actor := FirnhauerActor.spawn(app,kind,at)
	if actor==null:
		push_warning("FirnhauerStage: no %s to show" % kind)
		return
	var tour := FirnhauerTour.new(actor,at)
	match kind:
		"firnhauer": mother = actor
		"firnhauer_juvenile":
			juvenile = actor
			tour.round_radius_m = JUVENILE_ROUND_M
		_:
			calf = actor
			tour.round_radius_m = CALF_ROUND_M
	tours.append(tour)

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match (event as InputEventKey).keycode:
		NEXT_KEY:
			for tour: FirnhauerTour in tours: tour.skip()
		TURN_KEY:
			for tour: FirnhauerTour in tours: tour.turn()
		GROUND_KEY: _switch_ground()

## The effects on stone or back on the snow: the stone set is a load unit of its own.
func _switch_ground() -> void:
	if mother==null: return
	var figure := mother.look
	if not figure.ground_worn.is_empty():
		figure.wear_ground("")
		mother.let_go_of_unit(STONE_UNIT)
		return
	figure.wear_ground(STONE_UNIT)
	mother.want_unit(STONE_UNIT)
