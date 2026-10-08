extends SceneTree
## Depth view and see-through review (A4.8 review tool, not a test): the
## real game at noon, started in one biome (App.developer_spawn_biome).
##   wall  a 2.5 m stone brick wall built across the view in front of the
##         player standing in the cover: the see-through silhouette shows
##         the whole body behind it (user 2026-10-08), the feet in the open
##         cover never shine through;
##   pit   a 3 m pit dug round the player: the depth view dithers the
##         ground in front of them (DepthCutaway), shot with the view on
##         and off.
## Usage: COVER_BIOME=grass Godot --path game --script res://tests/capture_depth_view.gd
## Writes artifacts/depth-view/<biome>_<shot>.png (1280x800).

const CoverSpot := preload("res://tests/cover_spot.gd")
const SETTLE_FRAMES := 120
const ZOOM := 12.0
const NOON := 720
## The wall: this many columns toward the camera from the player, this
## long across the view and thick, this many steps high.
const WALL_OUT := 3
const WALL_HALF := 5
const WALL_THICK := 2
const WALL_STEPS := 10
## The pit: half its side (columns) and its depth (steps), beside the wall.
const PIT_SHIFT := Vector2i(-16,0)
const PIT_HALF := 4
const PIT_STEPS := 12
## Matter credited per material, so the wall can be paid.
const MATTER := 2000

var app: Node
var world: GeneratedWorld
var serial := 0
var directory := ""
var biome := ""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	biome = OS.get_environment("COVER_BIOME")
	if biome.is_empty(): biome = "grass"
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/depth-view")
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
	print("cover at the player: '%s'" % world.cover.cover_set(app.player.position))
	await _shoot("open")
	# The wall across the view (screen x runs along (1, -1) in columns).
	var walls := []
	for t in range(-WALL_HALF,WALL_HALF+1):
		for d in range(WALL_THICK):
			var column := home+Vector2i(WALL_OUT+d,WALL_OUT+d)+Vector2i(t,-t)
			walls.append([column.x,column.y,world.authority.height(column)+WALL_STEPS])
	_terrain(walls,"fill","stone_brick")
	while not world.jobs_idle(): await process_frame
	await _shoot("wall")
	# The pit, the player on its floor.
	var pit := []
	var centre := home+PIT_SHIFT
	for z in range(-PIT_HALF,PIT_HALF):
		for x in range(-PIT_HALF,PIT_HALF):
			var column := centre+Vector2i(x,z)
			pit.append([column.x,column.y,world.authority.height(column)-PIT_STEPS])
	_terrain(pit,"cut","earth","soft")
	while not world.jobs_idle(): await process_frame
	var floor := (Vector2(centre)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	await CoverSpot.go(self,app,Vector3(floor.x,float(world.authority.height(centre))*TerrainEdits.STEP_METRES,floor.y))
	await _shoot("pit")
	print("pit view: %s" % world.structure_view.depth_view.view)
	RenderingServer.global_shader_parameter_set("cutaway_view_band",Vector4.ZERO)
	await _shoot("pit_off",8)
	quit(0)

func _shoot(shot: String, frames: int = SETTLE_FRAMES) -> void:
	for i in range(frames): await process_frame
	await RenderingServer.frame_post_draw
	var file := "%s/%s_%s.png" % [directory,biome,shot]
	root.get_texture().get_image().save_png(file)
	print("Captured ",file," (player at ",app.player.position,")")

func _terrain(targets: Array, fit: String, material: String, style: String = "hard") -> void:
	serial += 1
	var first: Array = targets[0]
	var result: Dictionary = world.submit_edit({"intent_id":"depth_view:%d" % serial,"actor":"local","op":"set","center":[first[0],first[1]],"size":1,
		"style":style,"base_revision":world.authority.revision(),"targets":targets,"fit":fit,"material":material})
	print("terrain ",fit," ",result.ok," ",result.get("reason",""))
