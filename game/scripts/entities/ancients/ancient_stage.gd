class_name AncientStage
extends Node
## The Ancients' test stage (user 2026-09-30: "eine Testbühne mit dem normalen
## Gras Biome generiert", small and bounded): the real world generator makes the
## grass biome everywhere (trees, bushes, cover, day and night), streaming stays
## on the stage centre and the player inside it; no mobs, only the Ancient and
## the Rifthollow. Never part of a saved world (alpha-plan §14.3). Opened by
## `--stage=ancient` (the Ancient stands there) or
## by a script that sets `app.developer_stage = AncientStage.ID` before
## `app.open_world(null)` and spawns the Ancient itself (AncientActor.spawn).

const ID := "ancient"
const SEED := "1"
const BIOME := "grass"
## Half the stage's side (m): the player stays this close to the centre; the
## resident chunks (ChunkRuntimeCoordinator.STREAMING active_radius) reach beyond.
const HALF_M := 28.0
## The Ancient's default spot: this far screen-up of the stage centre (m).
const SPOT_UP_M := 8.0
const DEFAULT_ANCIENT := "sylvaroth"
## A glade round the Ancient's spot kept free of props (m): room for the body,
## its effects and a few steps toward the camera; the trees stand round it.
const CLEARING_M := 6.5
## An Ancient whose body and effects need a wider glade (user 2026-10-04:
## per Ancient; Gaiathyr's column line and boulder reach 10 m).
const CLEARINGS_M := {"gaiathyr":11.0}

var app: Node
## The Ancient an interactive start spawned.
var actor: AncientActor
var _spawn_id := ""

## Makes an unsaved generated world the stage (before it enters the tree).
static func configure(world: GeneratedWorld) -> void:
	world.seed_text = SEED
	world.stage_biome = BIOME
	world.stage_half_m = HALF_M
	world.spawn_biome = BIOME

## Once the stage world is in the tree (its spawn anchor known), before any
## chunk is admitted: the glade round the Ancient's spot.
static func prepare(world: GeneratedWorld, owner_app: Node) -> void:
	world.prop_field.clearings.append([spot(owner_app),float(CLEARINGS_M.get(guest(owner_app),CLEARING_M))])

## The Ancient the stage is laid out for (App.developer_ancient).
static func guest(owner_app: Node) -> String:
	var id := str(owner_app.developer_ancient)
	return id if not id.is_empty() else DEFAULT_ANCIENT

## The Ancient's default spot on the open stage (ground height is snapped by
## AncientActor.spawn).
static func spot(owner_app: Node) -> Vector3:
	var centre: Vector3 = owner_app.world_root.spawn_anchor
	return centre+CardinalFacing.screen_to_world(Vector2(0,-SPOT_UP_M))

## A steady shot for captures (user 2026-10-02): the view does not shake
## under heavy footfalls and blows and the player is left out of the blows
## (no damage, no knockback); dust, scars and rocking props stay.
static func steady(owner_app: Node) -> void:
	if owner_app.tremor!=null: owner_app.tremor.enabled = false
	var impacts := WorldImpacts.of(owner_app.world_root)
	if impacts!=null: impacts.player = null

## The stage controller of an opened stage world: the mobs stay off (only the
## Ancient and the Rifthollow stand there); a `--stage=` launch also places the
## Ancient once the world is ready (`--ancient=<id>`, default Sylvaroth),
## scripts spawn their own.
static func attach(owner_app: Node) -> AncientStage:
	owner_app.mobs.process_mode = Node.PROCESS_MODE_DISABLED
	owner_app.mobs.visible = false
	var stage := AncientStage.new()
	stage.app = owner_app
	stage.name = "AncientStage"
	var launched := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="): launched = true
	if launched: stage._spawn_id = guest(owner_app)
	owner_app.add_child(stage)
	return stage

func _process(_delta: float) -> void:
	if _spawn_id.is_empty() or app==null or not app.world_ready or not app.started: return
	var id := _spawn_id
	_spawn_id = ""
	# Its library is loaded and built ahead; the figure comes when it is there.
	# The stage keeps it while it stands (CreatureLibraries).
	AncientActor.when_loaded(app,id,func() -> void:
		if CreatureFrameLoader.failed_roots.has(AncientActor.data_root(id)):
			push_warning("AncientStage: the library of %s failed to load; no figure" % id)
			return
		actor = AncientActor.spawn(app,id,spot(app),"south")
		if actor==null: push_warning("AncientStage: no runtime export for "+id),self,"",spot(app))
