extends SceneTree
## Ground cover against player-built structures (review tool, not a test;
## user 2026-09-29: no cover through pieces or floors, binding for all
## cover): the real game at noon, started right in one biome
## (App.developer_spawn_biome). Next to the player it builds a rift core,
## a wooden floor on the ground, a fence and a rug, then shoots the spot
## before, with the structures (player on the floor), and after the floor
## is removed again (the cover grows back).
## Usage: COVER_BIOME=snow Godot --path game --script res://tests/capture_cover_structures.gd
## Writes artifacts/cover-structures/<biome>_<before|built|removed>.png.

const CoverSpot := preload("res://tests/cover_spot.gd")
const SETTLE_FRAMES := 90
const ZOOM := 12.0
const NOON := 720
## Layout in columns from the player's column: the core, the floor's corner
## and size, the fence row and the rug.
const CORE := Vector2i(-6,0)
## A blocked core spot (a prop, a rock form) tries this far along x.
const CORE_TRIES := 6
## Timed builds of one quadrant.
const BUILD_RUNS := 9
## Matter credited per material, so every piece can be paid.
const MATTER := 2000
const FLOOR_FROM := Vector2i(1,1)
const FLOOR_SIZE := Vector2i(6,4)
const FENCE_ROW := 7
const RUG := Vector2i(-3,4)

var app: Node
var world: GeneratedWorld
var serial := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var biome := OS.get_environment("COVER_BIOME")
	if biome.is_empty(): biome = "grass"
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var directory := ProjectSettings.globalize_path("res://../artifacts/cover-structures")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not await CoverSpot.start_in(self,app,biome):
		push_error("The world did not get ready")
		quit(1)
		return
	world = app.world_root
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.player.controls_enabled = false
	for layer: Node in root.find_children("*","CanvasLayer",true,false): (layer as CanvasLayer).visible = false
	for actor: Node in get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
		if actor!=app.player: actor.process_mode = Node.PROCESS_MODE_DISABLED
	app.zoom_target = ZOOM
	app.camera.size = ZOOM
	var gains := {}
	for id: String in MaterialRegistry.IDS.slice(1): gains[id] = MATTER
	(app.session.world as DuskrootWorld).credit_matter("local",gains)
	var home := TerrainEdits.column_at(app.player.position.x,app.player.position.z)
	await _shoot("%s/%s_before.png" % [directory,biome])
	_measure(home,"without structures")
	for step in range(CORE_TRIES):
		var core := _structure("place",{"kind":"core","column":[home.x+CORE.x-step,home.y+CORE.y],"rot":0})
		print("core ",_report(core))
		if core.ok: break
	var cells := []
	var keys := []
	for z in range(FLOOR_SIZE.y):
		for x in range(FLOOR_SIZE.x):
			var column := home+FLOOR_FROM+Vector2i(x,z)
			var ground := world.authority.height(column)
			cells.append([column.x,column.y,ground,1])
			keys.append([column.x,ground,column.y])
	print("floor ",_report(_structure("plates",{"cells":cells,"material":"planks"})))
	for x in range(FLOOR_SIZE.x):
		var column := home+Vector2i(FLOOR_FROM.x+x,FENCE_ROW)
		print("fence ",_report(_structure("place",{"kind":"fence","column":[column.x,column.y],"rot":0,"level":world.authority.height(column)})))
	var rug := home+RUG
	print("rug ",_report(_structure("place",{"kind":"rug","column":[rug.x,rug.y],"rot":0,"level":world.authority.height(rug)})))
	while not world.jobs_idle(): await process_frame
	_measure(home,"with structures")
	# The player stands on the floor (no cover, no particles, no prints).
	var middle := (Vector2(home+FLOOR_FROM)+Vector2(FLOOR_SIZE)*0.5)*TerrainEdits.COLUMN_METRES
	app.player.position = Vector3(middle.x,app.player.position.y+TerrainEdits.STEP_METRES*2.0,middle.y)
	app.player.velocity = Vector3.ZERO
	await _shoot("%s/%s_built.png" % [directory,biome])
	print("on floor: cover set '%s'" % world.cover.cover_set(app.player.position))
	app.player.position = Vector3((home.x+0.5)*TerrainEdits.COLUMN_METRES,app.player.position.y,(home.y+0.5)*TerrainEdits.COLUMN_METRES)
	print("floor removed ",_report(_structure("remove",{"plates":keys})))
	while not world.jobs_idle(): await process_frame
	await _shoot("%s/%s_removed.png" % [directory,biome])
	quit(0)

## Build time of the quadrant under the floor (median of BUILD_RUNS, ms),
## before and after building.
func _measure(home: Vector2i, label: String) -> void:
	var at := Vector2(home+FLOOR_FROM)*TerrainEdits.COLUMN_METRES
	var coord := ChunkRuntimeCoordinator.coord_for_position(Vector3(at.x,0.0,at.y))
	var body: StaticBody3D = world.terrain[ChunkRuntimeCoordinator.key_for(coord)]
	var origin := Vector2(floorf(at.x/GroundCoverField.QUADRANT_METRES),floorf(at.y/GroundCoverField.QUADRANT_METRES))*GroundCoverField.QUADRANT_METRES
	var times: Array[float] = []
	for i in range(BUILD_RUNS):
		var start := Time.get_ticks_usec()
		var node := GroundCover.build(world,body,origin,GroundCoverField.QUADRANT_METRES)
		times.append((Time.get_ticks_usec()-start)/1000.0)
		if node!=null: node.free()
	times.sort()
	print("build %s: median %.2f ms, max %.2f ms" % [label,times[BUILD_RUNS/2],times[-1]])

func _shoot(file: String) -> void:
	for i in range(SETTLE_FRAMES): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("Captured ",file)

func _structure(op: String, fields: Dictionary) -> Dictionary:
	serial += 1
	var intent := {"intent_id":"cover_structures:%d" % serial,"actor":"local","op":op,"base_revision":world.builds.revision()}
	intent.merge(fields)
	return world.submit_structure(intent)

func _report(result: Dictionary) -> String:
	return "%s %s" % [result.ok,result.get("reason","")]
