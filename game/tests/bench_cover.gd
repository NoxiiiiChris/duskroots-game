extends SceneTree
## What a quadrant's ground cover costs on the main thread (performance
## review tool, not a test; user 2026-10-26: the cover's jobs ran past the
## world's frame budget, up to 5.8 ms): the real game on a developer seed,
## the player at its start or at `--at=x,z`, then every resident chunk's four
## quadrants built again step by step as GroundCoverQueue builds them, each
## step timed: the inputs read (and each of its reads on its own: the height
## grid's rays, the ground cells, the props near, the paving, the pools, the
## bare cells), the signature, the plan, the growth (a worker's, timed here
## on the main thread), the nodes finished, and the swap GroundCoverQueue's
## _place makes: the old node out of the tree, the new one in, the old one
## freed (in the game at the frame's end). Then the queue's own jobs: a band
## of GRID_ROWS_PER_JOB grid rows ("rows job"), the other inputs with the
## signature ("inputs job"), a band of LAYER_ROWS_PER_JOB rows of a layered
## set's columns ("layer job"), the plan
## ("plan job"). Run it in a window to time the nodes against the real
## renderer (a headless run's renderer is a dummy).
## `--structures` builds a core, a floor, a fence and a rug by the player
## first (CoverSpot.build_by) and times the quadrants with structures in
## reach apart: their plan job (the structures' snapshot) and their growth,
## which ran on the main thread before 2026-10-27.
## Usage: Godot --path game --script res://tests/bench_cover.gd -- [--seed=<digits>] [--at=<x>,<z>] [--structures]
## Prints each step's mean and maximum (ms a quadrant), the slowest finishes
## with their sets, and the slowest quadrants.

const CoverSpot := preload("res://tests/cover_spot.gd")

const DEFAULT_SEED := "1"
const WAIT_MSEC := 180000
const SETTLE_FRAMES := 300
## The slowest quadrants printed.
const SLOWEST := 6

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed_text := DEFAULT_SEED
	var at := Vector2(NAN,NAN)
	var structures := false
	for argument: String in OS.get_cmdline_user_args():
		if argument=="--structures": structures = true
		elif argument.begins_with("--seed="): seed_text = argument.trim_prefix("--seed=")
		elif argument.begins_with("--at="):
			var parts := argument.trim_prefix("--at=").split(",")
			if parts.size()==2: at = Vector2(float(parts[0]),float(parts[1]))
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = seed_text
	app.open_world(null)
	var waiting := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waiting<WAIT_MSEC: await process_frame
	if not app.world_ready:
		print("BENCH COVER: the world did not get ready")
		quit(1)
		return
	app.begin()
	var world: GeneratedWorld = app.world_root
	if not is_nan(at.x):
		var stand := Vector3(at.x,0.0,at.y)
		stand.y = float(world.authority.height(TerrainEdits.column_at(stand.x,stand.z)))*TerrainEdits.STEP_METRES
		await CoverSpot.go(self,app,stand)
	for i in range(SETTLE_FRAMES): await process_frame
	if structures:
		print("BENCH COVER: floor of %d columns built" % CoverSpot.build_by(app,"bench_cover").size())
		while not world.jobs_idle(): await process_frame
	var size := GroundCoverField.QUADRANT_METRES
	var steps := {"read":[],"grid":[],"cells":[],"near":[],"paving":[],"pools":[],"bare":[],"signature":[],"plan":[],"grow":[],"finish":[],
		"out":[],"in":[],"free":[],"whole":[],"rows job":[],"inputs job":[],"layer job":[],"plan job":[],
		"plan job, structures":[],"grow, structures":[]}
	var quadrants: Array = []
	for key: String in world.terrain:
		var body := world.terrain[key] as StaticBody3D
		if body==null: continue
		var chunk_origin := _origin(key)
		for quadrant in range(4):
			var origin := chunk_origin+Vector2(quadrant%2,quadrant/2)*size
			_time_reads(world,body,origin,size,steps)
			_time_jobs(world,body,origin,size,steps)
			var t0 := Time.get_ticks_usec()
			var read := GroundCoverInputs.read(world,body,origin,size)
			var t1 := Time.get_ticks_usec()
			GroundCoverInputs.signature(size,read)
			var t2 := Time.get_ticks_usec()
			var plan := GroundCoverBuild.plan(world,body,origin,size,read)
			var t3 := Time.get_ticks_usec()
			var grown := GroundCoverBuild.grow(plan)
			var t4 := Time.get_ticks_usec()
			var node := GroundCoverBuild.finish(plan,grown)
			var t5 := Time.get_ticks_usec()
			# The swap as GroundCoverQueue._place makes it; the cover built
			# here is the one the world had (the same inputs).
			var old := body.get_node_or_null(GroundCover.NAME+str(quadrant))
			if old!=null: body.remove_child(old)
			var t6 := Time.get_ticks_usec()
			if node!=null:
				node.name = GroundCover.NAME+str(quadrant)
				body.add_child(node)
			var t7 := Time.get_ticks_usec()
			if old!=null: old.free()
			var t8 := Time.get_ticks_usec()
			steps.read.append(t1-t0)
			steps.signature.append(t2-t1)
			steps.plan.append(t3-t2)
			steps.grow.append(t4-t3)
			if not (plan.built as Dictionary).is_empty(): steps["grow, structures"].append(t4-t3)
			steps.finish.append(t5-t4)
			steps["out"].append(t6-t5)
			steps["in"].append(t7-t6)
			steps["free"].append(t8-t7)
			# What the main thread does for a quadrant grown on a worker.
			var whole := (t3-t0)+(t7-t4)
			steps.whole.append(whole)
			var sets := PackedStringArray()
			if node!=null:
				for child: Node in node.get_children():
					sets.append("%s %s" % [child.name,str((child as MultiMeshInstance3D).multimesh.instance_count) if child is MultiMeshInstance3D else "layer"])
			quadrants.append([whole,"%s q%d" % [key,quadrant],t1-t0,t3-t2,t7-t4,", ".join(sets)])
	print("BENCH COVER: %d quadrants of %d chunks" % [quadrants.size(),world.terrain.size()])
	for step: String in steps:
		var times: Array = steps[step]
		var total := 0
		var most := 0
		for usec: int in times:
			total += usec
			most = maxi(most,usec)
		print("BENCH COVER: %s mean %.3f ms, max %.3f ms (%d)" % [step,float(total)/1000.0/float(maxi(times.size(),1)),float(most)/1000.0,times.size()])
	quadrants.sort_custom(func(a: Array, b: Array) -> bool: return int(a[4])>int(b[4]))
	for entry: Array in quadrants.slice(0,SLOWEST):
		print("BENCH COVER: %s finish and swap %.2f ms, its sets: %s" % [entry[1],float(entry[4])/1000.0,entry[5]])
	quadrants.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0])>int(b[0]))
	for entry: Array in quadrants.slice(0,SLOWEST):
		print("BENCH COVER: %s main thread %.2f ms (read %.2f, plan %.2f, finish and swap %.2f)" % [entry[1],float(entry[0])/1000.0,float(entry[2])/1000.0,float(entry[3])/1000.0,float(entry[4])/1000.0])
	quit(0)

## Times each read of GroundCoverInputs.read on its own (the same calls).
func _time_reads(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float, steps: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var cells := GroundCover._ground_cells(world,origin,size)
	var t1 := Time.get_ticks_usec()
	var view := 0.0
	for cell: Variant in cells:
		if cell!=null: view = maxf(view,GroundCover.cover_height(cell[0])*GroundCoverClear.POOL_VIEW)
	GroundCover.heights(world,body,origin,size)
	var t2 := Time.get_ticks_usec()
	GroundCoverProps.props_near(world,origin,size)
	var t3 := Time.get_ticks_usec()
	GroundCoverProps.paving(world.get_tree(),body,origin-Vector2.ONE*GroundCover.GRID_PAD,size+2.0*GroundCover.GRID_PAD)
	var t4 := Time.get_ticks_usec()
	GroundCoverClear.pools_near(world,origin,size,view)
	var t5 := Time.get_ticks_usec()
	GroundCoverClear.bare_cells(world,origin,size)
	var t6 := Time.get_ticks_usec()
	steps.cells.append(t1-t0)
	steps.grid.append(t2-t1)
	steps.near.append(t3-t2)
	steps.paving.append(t4-t3)
	steps.pools.append(t5-t4)
	steps.bare.append(t6-t5)

## Times the queue's jobs of the quadrant (GroundCoverQueue: _read_rows a
## band at a time, _read_inputs, _read_layer a layered set at a time, then
## _plan_read's part before its worker).
func _time_jobs(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float, steps: Dictionary) -> void:
	var grid := GroundCover.unread_heights(origin,size)
	var nodes: int = grid.nodes
	for row in range(0,nodes,GroundCoverQueue.GRID_ROWS_PER_JOB):
		var started := Time.get_ticks_usec()
		GroundCover.read_heights(world,body,grid,row,mini(row+GroundCoverQueue.GRID_ROWS_PER_JOB,nodes))
		steps["rows job"].append(Time.get_ticks_usec()-started)
	var started := Time.get_ticks_usec()
	var read := GroundCoverInputs.read(world,body,origin,size,grid)
	GroundCoverInputs.signature(size,read)
	steps["inputs job"].append(Time.get_ticks_usec()-started)
	var columns := {}
	for cell: Variant in read.cells:
		if cell==null or not GroundCover.has_layer(cell[0]) or columns.has(cell[0]): continue
		columns[cell[0]] = {}
		var rows := GroundCover.layer_rows(origin,size)
		for row in range(0,rows,GroundCoverQueue.LAYER_ROWS_PER_JOB):
			started = Time.get_ticks_usec()
			GroundCover.read_layer_columns(world,cell[0],origin,size,columns[cell[0]],row,mini(row+GroundCoverQueue.LAYER_ROWS_PER_JOB,rows))
			steps["layer job"].append(Time.get_ticks_usec()-started)
	started = Time.get_ticks_usec()
	var plan := GroundCoverBuild.plan(world,body,origin,size,read,columns)
	var took := Time.get_ticks_usec()-started
	steps["plan job"].append(took)
	if not (plan.built as Dictionary).is_empty(): steps["plan job, structures"].append(took)

## The chunk `key`'s low corner on the ground (m).
func _origin(key: String) -> Vector2:
	var xy := key.get_slice("/",key.get_slice_count("/")-1).split(",")
	return Vector2(float(xy[0]),float(xy[1]))*ChunkRuntimeCoordinator.CHUNK_METRES
