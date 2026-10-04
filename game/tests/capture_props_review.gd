extends SceneTree
## Blender world props review captures (queue 4, not a test): real app,
## streamed world, fixed time. One noon shot inside each generated biome, then
## a line-up of crystal rocks (one per element) and trees at noon and night.
## Usage: Godot --path game --script res://tests/capture_props_review.gd -- [tag] [--traces-only] [--size=16]
## (--size: orthographic size of the line-up shots; 8 = pixel-exact close-up).
## Writes artifacts/props-review/<tag>_<shot>.png at 1280x720.

const LINEUP := [["bp_crystal_31_bare","stone"],["bp_crystal_31_magic","magic"],["bp_crystal_31_bare","ash"],["bp_crystal_31_snow","snow"],
	["bp_crystal_37_bare","stone"],["bp_crystal_18_snow","snow"],["bp_tree_03",""],["bp_tree_07",""],["bp_bush_45",""]]
const TRACES := [["trace_root",""],["trace_footprint",""],["trace_spiral",""],["trace_vent",""],["trace_frozen",""],["trace_meteor",""]]
## Trees and bushes on the spawn's grass (standing ground cover, 2026-09-28).
const TREES := [["bp_tree_03",""],["bp_tree_04",""],["bp_tree_08",""],["bp_bush_45",""]]

var app: Node
var directory := ""
var tag := "review"
var only_traces := false
var lineup_size := 16.0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument=="--traces-only": only_traces = true
		elif argument.begins_with("--size="): lineup_size = float(argument.trim_prefix("--size="))
		elif not argument.begins_with("--"): tag = argument
	root.size = Vector2i(1280,720)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.begin()
	for i in range(600):
		await process_frame
		if app.world_ready: break
	directory = ProjectSettings.globalize_path("res://../artifacts/props-review")
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.player.controls_enabled = false
	var generator = app.world_root.runtime.generator
	# Traces first, next to the spawn (the world there is resident).
	await lineup(TRACES,"traces")
	await lineup(TREES,"trees")
	if only_traces:
		quit(0)
		return
	for biome: String in TerracedWorldGenerator.BIOMES:
		var cell := find_biome(generator,biome)
		if cell.x==999999:
			print("No ",biome," cell nearby")
			continue
		await hop(generator,cell)
		await shot(biome,720,16.0)
	await lineup(LINEUP,"lineup")
	quit(0)

## Nearest dry cell of the biome whose 5x5 neighbourhood is the same biome.
func find_biome(generator, biome: String) -> Vector2i:
	var spawn: Vector3 = app.player.position
	for radius in range(2,400,3):
		for i in range(radius*8):
			var angle := TAU*i/(radius*8)
			var at := Vector2i(floori(spawn.x/2.0+cos(angle)*radius),floori(spawn.z/2.0+sin(angle)*radius))
			if interior(generator,at,biome): return at
	return Vector2i(999999,0)

func interior(generator, at: Vector2i, biome: String) -> bool:
	for dy in range(-2,3):
		for dx in range(-2,3):
			var cell: Dictionary = generator.cell(at.x+dx,at.y+dy)
			if cell.get("biome","")!=biome or str(cell.get("kind","")).begins_with("water"): return false
	return true

## Hop in 10 m steps so streaming keeps the ground resident.
func hop(generator, cell: Vector2i) -> void:
	var target := Vector3(cell.x*2.0+1.0,float(generator.cell(cell.x,cell.y).level)*TerracedWorldGenerator.STEP_METRES+1.0,cell.y*2.0+1.0)
	while Vector2(app.player.position.x-target.x,app.player.position.z-target.z).length()>0.5:
		var next: Vector3 = app.player.position.move_toward(target,10.0)
		next.y = target.y+2.0
		app.player.position = next
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = next
		for i in range(40): await physics_frame
	app.focus = app.player.position

func shot(name: String, minute: int, size: float) -> void:
	app.session.world.state.minute = minute
	app.zoom_target = size
	app.camera.size = size
	for i in range(240): await process_frame
	await RenderingServer.frame_post_draw
	var path: String = directory+"/"+tag+"_"+name+".png"
	root.get_texture().get_image().save_png(path)
	print("Captured ",path)

## Props in a row right of the player (crystal rocks per element, trees,
## Ancient traces), shot at noon and night; the row is removed afterwards.
func lineup(items: Array, name: String) -> void:
	var catalog := WorldPropCatalog.load_default()
	var byid := {}
	for prop: Dictionary in catalog.props: byid[prop.id] = prop
	var feet: Vector3 = app.player.position
	var space: PhysicsDirectSpaceState3D = app.player.get_world_3d().direct_space_state
	var holder := Node3D.new()
	app.world_root.add_child(holder)
	var x := 2.5
	for item: Array in items:
		if not byid.has(item[0]): continue
		var spot := feet+Vector3(x,0.0,1.5).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
		var ray := PhysicsRayQueryParameters3D.create(spot+Vector3.UP*20.0,spot+Vector3.DOWN*20.0)
		ray.collision_mask = 1
		var hit := space.intersect_ray(ray)
		var node := WorldPropScatter.build({"prop":byid[item[0]],"x":spot.x,"z":spot.z,"flip":false,"biome":item[1],
			"key":"capture_"+str(x)},hit.position.y if not hit.is_empty() else feet.y)
		holder.add_child(node)
		x += 2.6
	app.focus = feet+Vector3(x*0.5,0.0,1.5).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
	await shot(name+"_noon",720,lineup_size)
	await shot(name+"_night",1380,lineup_size)
	holder.queue_free()
