extends "res://tests/capture_tunnels.gd"
## Underground water review tool (A4.8 underground water and lava; not a
## test): the real game, reusing the tunnel review tool's helpers.
##   --stage=stream   a corridor dug from a stream's bank down into the ground
##                    (Graben's steepest slope from open ground: an open ramp,
##                    then a roofed corridor); the water model fills it:
##                    stream_before, stream_ramp (seen from the bank),
##                    stream_ramp_cut (everything CUT_METRES over the ramp's
##                    foot hidden), stream_inside (the figure in the corridor,
##                    the game's own tunnel view and light), stream_lit
##   --stage=stream_pit  the same footprint as an open pit (no tunnel), for
##                    comparison: stream_pit_ramp
##   --stage=cave     MOCKUP, no model yet (caves have no source): a pit in
##                    the first hall and a corridor into its wall are dug,
##                    then the liquid the tool is told is laid into the
##                    model's state by hand: cave_lava_pool, cave_lava_corridor,
##                    cave_water_pool, cave_water_corridor (a still pool and a
##                    stream flowing along the corridor)
## Usage: Godot --path game --script res://tests/capture_underground_water.gd -- --stage=<stage> [--biome=<biome>]
## Writes artifacts/underground_water/<shot>.png (1280x800).

## The corridor from the stream: columns long and wide, steps down per column.
const RAMP_LENGTH := 14
const RAMP_WIDTH := 3
const RAMP_SINK := 2
## Stream cells searched round the player (stream regions) and from a
## trace's ends (cells); open ground beside a cell (cells).
const STREAM_REGIONS := 2
const TRACE_MARGIN := 4
const OPEN_CELLS := 3
## A real bank: reached within BED_REACH columns from the cell's middle,
## BANK_COLUMNS columns of dry higher ground outside the stream.
const BED_REACH := 6
const BANK_COLUMNS := 3
const NO_BANK := Vector2i(2147483647,2147483647)
## The figure stands this many columns beside the ramp on the bank.
const BANK_STAND := 6
## The cave mockup: the pit's side and depth, the liquid's depth over the
## corridor's floor (steps).
const POOL_SIDE := 6
const POOL_STEPS := 4
const MOCK_DEPTH := 2

func run() -> void:
	var stage := "stream"
	var biome := "grass"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="): stage = argument.trim_prefix("--stage=")
		elif argument.begins_with("--biome="): biome = argument.trim_prefix("--biome=")
	root.size = VIEWPORT
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	directory = ProjectSettings.globalize_path("res://../artifacts/underground_water")
	DirAccess.make_dir_recursive_absolute(directory)
	RenderingServer.frame_pre_draw.connect(_apply_cut)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if not await CoverSpot.start_in(self,app,biome):
		push_error("The world did not get ready")
		quit(1)
		return
	app.session.time_frozen = true
	app.session.world.state.minute = NOON
	app.player.controls_enabled = false
	app.zoom_target = ZOOM
	_hide_ui()
	world = app.world_root
	_free_edits()
	if stage=="cave": await _cave_mock()
	elif stage=="stream_pit": await _stream(true)
	else: await _stream()
	quit(0)

## A stream cell near the player with open dry ground beside it: {cell,
## dir, bed}, {} without one.
func _stream_site() -> Dictionary:
	var generator: TerracedWorldGenerator = world.runtime.generator
	var field := TerracedWorldGenerator.Field.new(generator)
	var metres := generator.cell_metres()
	var home := Vector2i(floori(app.player.position.x/metres),floori(app.player.position.z/metres))
	# The corridor runs away from the camera: its mouth faces the view.
	var up3 := CardinalFacing.screen_to_world(Vector2.UP)
	var up := Vector2(up3.x,up3.z).normalized()
	var region := TerrainStreams.region_of(home)
	for ring in range(STREAM_REGIONS+1):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				var at := (region+Vector2i(dx,dy))*TerrainStreams.REGION_CELLS
				for record: Dictionary in generator.stream_network().traces_around(generator,at):
					if bool(record.lava): continue
					var cells: Array = record.cells
					for k in range(TRACE_MARGIN,cells.size()-TRACE_MARGIN):
						var cell: Vector2i = cells[k]
						for dir: Vector2i in DIRS:
							if Vector2(dir).dot(up)<0.2: continue
							var open := true
							for step in range(1,OPEN_CELLS+1):
								var other: Vector2i = cell+dir*step
								open = open and field.stream_info(other.x,other.y).is_empty() and not field.is_water(other.x,other.y)
							if not open: continue
							var bed := field.level(cell.x,cell.y)
							var bank := _bank(cell,dir,bed)
							if bank!=NO_BANK: return {"cell":cell,"dir":dir,"bed":bed,"bank":bank}
	return {}

## The bank beside a stream cell toward `dir`: the first column past the
## bed's water (from the cell's middle) when the ground there and the next
## BANK_COLUMNS columns stand above the bed and outside any stream cell (a
## real bank, not a rise in a wide bed), else NO_BANK.
func _bank(cell: Vector2i, dir: Vector2i, bed: int) -> Vector2i:
	var field := TerracedWorldGenerator.Field.new(world.runtime.generator)
	var column := cell*TerrainContourMesher.CELL_COLUMNS+Vector2i(2,2)
	var steps := 0
	while world.authority.height(column)<=bed and steps<BED_REACH:
		column += dir
		steps += 1
	if steps>=BED_REACH or steps==0: return NO_BANK
	for k in range(BANK_COLUMNS):
		var at := column+dir*k
		var home := TerrainWater.cell_of(at)
		if world.authority.height(at)<=bed or not field.stream_info(home.x,home.y).is_empty(): return NO_BANK
	return column

## The stream stage: a corridor from the bank down into the ground; `open`:
## the same footprint dug as an open pit instead (stream_pit_*: what the
## water model does there without a tunnel, for comparison).
func _stream(open: bool = false) -> void:
	var site := _stream_site()
	if site.is_empty():
		push_error("No stream with open ground beside it near the player")
		return
	var dir: Vector2i = site.dir
	var bed: int = site.bed
	var across := Vector2i(-dir.y,dir.x)
	var start: Vector2i = site.bank
	var stand := start-across*BANK_STAND
	await _stand(stand,world.authority.height(stand))
	_clear((Vector2(stand)+Vector2(0.5,0.5))*COLUMN)
	print("stream cell ",site.cell," dir ",dir," bed ",bed," bank ",start," at ",world.authority.height(start))
	await _shoot("stream_before")
	var cells := {}
	for along in range(RAMP_LENGTH):
		for side in range(-(RAMP_WIDTH/2),-(RAMP_WIDTH/2)+RAMP_WIDTH): cells[start+dir*along+across*side] = bed-RAMP_SINK*(along+1)
	if open:
		prefix = "stream_pit_"
		var targets := []
		for column: Vector2i in cells: targets.append([column.x,column.y,int(cells[column])])
		serial += 1
		var dug: Dictionary = world.submit_edit({"intent_id":"water:%d" % serial,"actor":ACTOR,"op":"set","center":[targets[0][0],targets[0][1]],"size":1,
			"style":"hard","base_revision":world.authority.revision(),"targets":targets,"fit":"cut"})
		print("open pit ",dug.ok," ",dug.reason)
		await _settle()
		_clear((Vector2(stand)+Vector2(0.5,0.5))*COLUMN)
		await _shoot("ramp")
		return
	await _dig(cells)
	_clear((Vector2(stand)+Vector2(0.5,0.5))*COLUMN)
	var held := 0
	for column: Vector2i in cells:
		for i in range(0,world.authority.hollows.spans(column).size(),2): held += 1
	print("hollow places ",held," holding liquid ",world.water.below.size())
	await _shoot("stream_ramp")
	# Everything CUT_METRES over the corridor's middle floor hidden.
	var foot := start+dir*(RAMP_LENGTH/2)
	cut = float(int(cells[foot]))*STEP+CUT_METRES
	await _shoot("stream_ramp_cut")
	cut = INF
	CutawayGlobals.put(CutawayGlobals.CAVE_CUT,DepthCutaway.CAVE_OFF)
	# The figure in the corridor where it is roofed.
	for along in range(RAMP_LENGTH):
		if not world.authority.hollows.spans(start+dir*along).is_empty():
			foot = start+dir*mini(along+1,RAMP_LENGTH-1)
			break
	await _stand(foot,int(cells[foot]))
	print("inside: roofed ",world.ground.roofed(app.player.position)," gait ",WorldGait.at(world,app.player.position)," water ",WorldGait.water_level(world,app.player.position))
	await _shoot("stream_inside")
	var lamp := _light(foot,int(cells[foot]))
	await _shoot("stream_lit")
	lamp.queue_free()

## The cave mockup: liquid laid by hand into a dug pit and corridor.
func _cave_mock() -> void:
	var mount := TerrainRifts.GROUND
	var rift := {}
	for tier in range(CaveLayout.TIER_COUNT):
		rift = _find(world.runtime.generator,app.player.position,tier,mount)
		if not rift.is_empty(): break
	if rift.is_empty():
		push_error("No rift found")
		return
	var hall := await _hall(rift)
	if hall.is_empty(): return
	_free_edits()
	var wall: Vector2i = hall.wall
	var dir: Vector2i = hall.dir
	var level: int = hall.level
	var across := Vector2i(-dir.y,dir.x)
	await _stand(wall-dir*STAND,level)
	await _dig(_cells(wall,dir,WIDTH,LENGTH,level))
	var pit := []
	var corner := wall-dir*(STAND+2)-across*(POOL_SIDE/2)
	for along in range(POOL_SIDE):
		for side in range(POOL_SIDE):
			var column: Vector2i = corner-dir*along+across*side
			pit.append([column.x,column.y,level-POOL_STEPS])
	serial += 1
	var dug: Dictionary = world.submit_edit({"intent_id":"water:%d" % serial,"actor":ACTOR,"op":"set","center":[pit[0][0],pit[0][1]],"size":1,
		"style":"hard","base_revision":world.authority.revision(),"targets":pit,"fit":"cut"})
	print("pit ",dug.ok," ",dug.reason)
	await _settle()
	await _stand(wall-dir*STAND+across*(POOL_SIDE/2+2),level)
	for kind: String in ["lava","water"]:
		_lay(pit,_cells(wall,dir,WIDTH,LENGTH,level),dir,level,kind=="lava")
		await _settle()
		await _shoot("cave_%s_pool" % kind)
		await _stand(wall+dir*(LENGTH/2),level)
		await _shoot("cave_%s_corridor" % kind)
		await _stand(wall-dir*STAND+across*(POOL_SIDE/2+2),level)

## Lays the mockup's liquid into the model's state (no source yet): the pit
## a pool up to the hall's floor, the corridor a stream along `dir` MOCK_DEPTH
## over its floor; re-meshes the chunks.
func _lay(pit: Array, corridor: Dictionary, dir: Vector2i, level: int, lava: bool) -> void:
	var water: TerrainWater = world.water
	water.columns.clear()
	water.below.clear()
	var flag := TerrainWater.FLAG_LAVA if lava else 0
	var flow := TerrainWater.direction_index(Vector2(dir))<<TerrainWater.DIR_SHIFT
	var chunks := {}
	for entry: Array in pit:
		var column := Vector2i(int(entry[0]),int(entry[1]))
		water.columns[column] = Vector4i(level-1,int(entry[2]),TerrainWater.FLAG_POOL|flag,0)
		chunks[TerrainEdits.chunk_of(column)] = true
	var along := 0
	for column: Vector2i in corridor:
		var floor := int(corridor[column])
		water.below[Vector3i(column.x,column.y,floor)] = Vector4i(floor,floor,flag|flow,along)
		chunks[TerrainEdits.chunk_of(column)] = true
		along += 1
	for chunk: Vector2i in chunks:
		var coord := ChunkCoord.create(chunk.x,chunk.y)
		world.rebuilds.mark_dirty(ChunkRuntimeCoordinator.key_for(coord),world.rebuilds.all_cells(coord))
