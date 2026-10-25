extends SceneTree
## Standing ground cover looks of one biome (review tool, not a test): the
## real game at noon, started right on open ground of that biome
## (App.developer_spawn_biome), the player
## having just walked a few metres through the cover (trail) and standing in
## it; one shot at the default zoom and one close-up per look. Looks come
## from a JSON file ({"name": style}, GroundCover.STYLES entries with the
## cell as [w, h]); "current" (the set's STYLES entry) is always shot first.
## COVER_POND=1 stands beside the nearest pond of the biome instead,
## COVER_AT=x,z at that ground point.
## COVER_AS=<set> shows the biome (and the biomes sharing its set) as
## another covered set, ground tiles included (a biome the world does not
## generate yet, e.g. magic on grass). COVER_NIGHT=1 adds a close-up at night,
## COVER_DROP=1 a shot just after the player lands from a fall.
## COVER_DIG=1 first digs PITS beside the player through the real edit
## authority (a layer must follow the dug ground, not float over it).
## COVER_SPOTS=/path/<name>.json tries bare spots for the whole run
## (TerrainBare.try_spots: {biome: [share, [[kind, weight], ...]]}; set
## before the world opens, so every chunk's top takes them).
## Usage: COVER_BIOME=swamp [COVER_LOOKS=/path/looks.json] [COVER_POND=1]
##   [COVER_AS=magic] [COVER_NIGHT=1] [COVER_DROP=1] [COVER_DIG=1]
##   [COVER_SPOTS=/path/name.json] [COVER_AT=x,z]
##   Godot --path game --script res://tests/capture_cover_looks.gd
## Writes artifacts/cover-looks/<set>[_pond][_dug][_<spots name>]_<look>_<zoom|night>.png
## (1280x800; <set> is the stand-in when COVER_AS is given).

const CoverSpot := preload("res://tests/cover_spot.gd")
const SETTLE_FRAMES := 90
## The walk before each shot: length (m) and frames.
const WALK_METRES := 3.0
const WALK_FRAMES := 60
const ZOOMS := [21.0,12.0]
## COVER_DROP=1: the player falls this far onto the cover, the shot follows
## this long after the landing (s; frames run fast in a window kept on
## top), after at most DROP_FRAMES of falling.
const DROP_METRES := 1.6
const DROP_FRAMES := 120
const LANDED_SECONDS := 0.15
const NOON := 720
const NIGHT := 1380
## COVER_DIG=1: pits left of the player (clear of what stands round it),
## [screen offset of the first column (m: right, toward the camera),
## columns across and down, steps deep, style]: a deep pit, a lone deep
## column and a shallow soft dent.
const PITS := [
	[Vector2(-6.0,-1.2),Vector2i(3,3),4,"hard"],
	[Vector2(-3.4,-1.6),Vector2i(1,1),2,"hard"],
	[Vector2(-4.2,0.8),Vector2i(2,2),1,"soft"],
]
const DIG_ENERGY := 100.0
const DIG_FRAMES := 600
var serial := 0

var app: Node
var world: GeneratedWorld

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var biome := OS.get_environment("COVER_BIOME")
	if biome.is_empty(): biome = "swamp"
	var own_set := GroundCover.cover_id(biome)
	var stand_in := OS.get_environment("COVER_AS")
	var texture_set := own_set if stand_in.is_empty() else stand_in
	var looks := {"current":{}}
	var path := OS.get_environment("COVER_LOOKS")
	if not path.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		for name: String in parsed: looks[name] = _style(parsed[name])
	var spots_path := OS.get_environment("COVER_SPOTS")
	var spots_name := "" if spots_path.is_empty() else "_"+spots_path.get_file().get_basename()
	if not spots_path.is_empty(): TerrainBare.try_spots(JSON.parse_string(FileAccess.get_file_as_string(spots_path)))
	root.size = Vector2i(1280,800)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var directory := ProjectSettings.globalize_path("res://../artifacts/cover-looks")
	DirAccess.make_dir_recursive_absolute(directory)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	# The world starts right in the biome (no hop across the world).
	if not await CoverSpot.start_in(self,app,biome):
		push_error("The world did not get ready")
		quit(1)
		return
	world = app.world_root
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.player.controls_enabled = false
	for layer: Node in root.find_children("*","CanvasLayer",true,false): (layer as CanvasLayer).visible = false
	var generator: TerracedWorldGenerator = app.world_root.runtime.generator
	var pond := OS.get_environment("COVER_POND")=="1"
	var spot: Variant = CoverSpot.find_pond(generator,app.player.position,biome) if pond else app.player.position
	var at := OS.get_environment("COVER_AT").split(",")
	var placed := at.size()==2
	if placed: spot = Vector3(float(at[0]),app.player.position.y,float(at[1]))
	if spot==null:
		push_error("No %s pond within %d chunks" % [biome,CoverSpot.POND_CHUNKS])
		quit(1)
		return
	if pond or placed: await CoverSpot.go(self,app,spot)
	while not world.jobs_idle(): await process_frame
	var dug := OS.get_environment("COVER_DIG")=="1"
	if dug: await _dig(spot)
	if not stand_in.is_empty(): CoverSpot.show_as(root,TerrainPresenter.SURFACES[biome][0],stand_in)
	for look: String in looks:
		# Creatures stand still in the cover (and never hunt the player away).
		for actor: Node in get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
			if actor!=app.player: actor.process_mode = Node.PROCESS_MODE_DISABLED
		print("look %s at %s" % [look,app.player.position])
		GroundCover.try_look(texture_set,looks[look])
		for key: String in world.terrain:
			var body: StaticBody3D = world.terrain[key]
			if not body.get_meta("staging",true): world.cover.queue(body,ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD))
		while not world.jobs_idle(): await process_frame
		# Walk through the cover toward the camera's right, then stand.
		var from: Vector3 = spot
		var right := CardinalFacing.screen_to_world(Vector2.RIGHT)
		for i in range(WALK_FRAMES+1):
			app.player.position = Vector3(from.x+right.x*WALK_METRES*(float(i)/WALK_FRAMES-1.0),app.player.position.y,from.z+right.z*WALK_METRES*(float(i)/WALK_FRAMES-1.0))
			app.player.velocity = Vector3.ZERO
			await physics_frame
		if OS.get_environment("COVER_DROP")=="1":
			# A fall onto the cover: shot just after the landing (burst).
			app.zoom_target = ZOOMS[-1]
			app.camera.size = ZOOMS[-1]
			app.player.position.y += DROP_METRES
			var body := app.player as CharacterBody3D
			var left_ground := false
			for i in range(DROP_FRAMES):
				await physics_frame
				if not body.is_on_floor(): left_ground = true
				elif left_ground: break
			await create_timer(LANDED_SECONDS).timeout
			await RenderingServer.frame_post_draw
			var landing := "%s/%s_%s_landing.png" % [directory,texture_set,look]
			root.get_texture().get_image().save_png(landing)
			print("Captured ",landing)
		for zoom: float in ZOOMS:
			app.zoom_target = zoom
			app.camera.size = zoom
			for i in range(SETTLE_FRAMES): await process_frame
			await RenderingServer.frame_post_draw
			var file := "%s/%s%s%s%s_%s_%d.png" % [directory,texture_set,"_pond" if pond else "","_dug" if dug else "",spots_name,look,roundi(zoom)]
			root.get_texture().get_image().save_png(file)
			print("Captured ",file)
		if OS.get_environment("COVER_NIGHT")=="1":
			app.session.world.state.minute = NIGHT
			for i in range(SETTLE_FRAMES): await process_frame
			await RenderingServer.frame_post_draw
			var night := "%s/%s_%s_night.png" % [directory,texture_set,look]
			root.get_texture().get_image().save_png(night)
			print("Captured ",night)
			app.session.world.state.minute = NOON
	GroundCover.try_look(texture_set,{})
	TerrainBare.try_spots({})
	quit(0)

## Digs PITS before `spot` as the rift tool sends them (one stroke each),
## each from the ground at its first column down, and waits for the swap.
func _dig(spot: Vector3) -> void:
	for pit: Array in PITS:
		var offset: Vector2 = pit[0]
		var corner := Vector3(spot)+CardinalFacing.screen_to_world(offset)
		var first := TerrainEdits.column_at(corner.x,corner.z)
		var hit := world.terrain_ray((first.x+0.5)*TerrainEdits.COLUMN_METRES,(first.y+0.5)*TerrainEdits.COLUMN_METRES)
		if hit.is_empty(): continue
		var level := roundi(hit.position.y/TerrainEdits.STEP_METRES)-int(pit[2])
		var targets := []
		var span: Vector2i = pit[1]
		for dz in range(span.y):
			for dx in range(span.x): targets.append([first.x+dx,first.y+dz,level])
		app.session.world.player_vitals("local").rift_energy = DIG_ENERGY
		serial += 1
		var result := world.submit_edit({"intent_id":"cover-looks:%d" % serial,"actor":"local","op":"set","center":[first.x,first.y],"size":1,
			"style":pit[3],"base_revision":world.authority.revision(),"targets":targets,"fit":"cut"})
		print("pit %s at %s: %s %s, %d columns" % [span,first,result.ok,result.reason,(result.changed as Array).size()])
		for i in range(DIG_FRAMES):
			await process_frame
			if world.edits_settled() and world.jobs_idle(): break

## A look from JSON: the cell back to a Vector2i, shader lists to vectors.
func _style(entry: Dictionary) -> Dictionary:
	var style := entry.duplicate(true)
	if entry.has("cell"): style.cell = Vector2i(int(entry.cell[0]),int(entry.cell[1]))
	# Shader colours/vectors as [r, g, b].
	for group: String in ["shader","layer_shader"]:
		var overrides: Dictionary = style.get(group,{})
		for key: String in overrides:
			if overrides[key] is Array: overrides[key] = Vector3(overrides[key][0],overrides[key][1],overrides[key][2])
	return style
