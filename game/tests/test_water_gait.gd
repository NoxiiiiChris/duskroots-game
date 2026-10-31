extends SceneTree
## The gait reads the water model on open ground (A4.8 exit criterion "the
## player's gait reads the new water model: dug pits, diverted streams and
## lava"; WorldGait serves the player and every mob), headless on the
## generator, the natural field, edit columns and TerrainWater (a bare
## GeneratedWorld with one resident chunk's cells, no scene):
##   * a body on the floor of a pit dug into a stream's bed wades, at the
##     pool's surface;
##   * a body in a stream's bed walks the brook; once a trench diverts the
##     stream, the dried bed is plain ground;
##   * a body on the floor of a pit dug into a lava stream's bed is in a
##     pond of lava.
## The tunnel's water is test_underground_water.gd's.

const SEED := "1"
## The edited stream cells (indices into WaterScenes.trace): the pit, the
## diverting trench's first cell and its shortest length (cells) tried.
const PIT_AT := 4
const TRENCH_FROM := 6
const TRENCH_MIN := 4
## Rings of cells round a resident chunk (as the presenter keeps them).
const RING := 2
const STEP := TerrainEdits.STEP_METRES
const COLUMN := TerrainEdits.COLUMN_METRES

var checks := 0
var failures := 0
var scenes: WaterScenes

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	scenes = WaterScenes.create(SEED)
	var trace := scenes.trace()
	var lava := scenes.trace(true)
	check(not trace.is_empty() and not lava.is_empty(),"Seed %s: a stream and a lava stream near the spawn to edit" % SEED)
	if not trace.is_empty() and not lava.is_empty():
		_pit(trace)
		_diverted(trace)
		_lava(lava)
	print("WATER GAIT TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

## A body on a water pit's floor wades at the pool's surface.
func _pit(trace: Array) -> void:
	var edits := TerrainEdits.new()
	var plan := scenes.pit_plan(trace[PIT_AT])
	WaterScenes.apply(edits,plan)
	var world := _world(edits,trace[PIT_AT])
	var column: Variant = _pooled(world.water,plan,false)
	check(column!=null,"The pit holds a pool to stand in")
	if column!=null:
		var feet := _feet(column,int(plan[column]))
		var surface := float((world.water.at(column) as Vector4i).x)*STEP
		check(WorldGait.at(world,feet)=="wade" and is_equal_approx(WorldGait.water_level(world,feet),surface),"A body on the pit's floor wades at the pool's surface (%s, %.2f of %.2f m)" % [WorldGait.at(world,feet),WorldGait.water_level(world,feet),surface])
	world.free()

## A body in the bed walks the brook; with the stream diverted by a trench
## the bed it left dry is plain ground.
func _diverted(trace: Array) -> void:
	# The shortest trench from TRENCH_FROM on whose course leaves a column of
	# the old bed dry: neither dug nor under the new course's water (a short
	# one's course still covers the bed beside it).
	var edits := TerrainEdits.new()
	var dried: Variant = null
	var spot := Vector2i.ZERO
	for end in range(TRENCH_FROM+TRENCH_MIN,trace.size()):
		edits = TerrainEdits.new()
		var plan := scenes.trench_plan(trace[TRENCH_FROM],trace[end])
		WaterScenes.apply(edits,plan)
		var water := scenes.water(edits)
		water.solve_all()
		for k in range(TRENCH_FROM+1,end):
			var cell: Vector2i = trace[k]
			if not water.dry.has(cell): continue
			for column: Vector2i in WaterScenes.cell_columns(cell):
				if not plan.has(column) and water.at(column)==null:
					dried = cell
					spot = column
					break
			if dried!=null: break
		if dried!=null: break
	check(dried!=null,"A trench diverting the stream leaves a column of its old bed dry")
	if dried==null: return
	var before := _world(TerrainEdits.new(),dried)
	var after := _world(edits,dried)
	var feet := _feet(spot,scenes.natural.column(spot).x)
	check(WorldGait.at(before,feet)=="brook","A body in the stream's bed walks the brook (%s)" % WorldGait.at(before,feet))
	check(WorldGait.at(after,feet)=="" and is_nan(WorldGait.water_level(after,feet)),"In the bed the diverted stream left dry the ground is plain (%s, %.2f m)" % [WorldGait.at(after,feet),WorldGait.water_level(after,feet)])
	before.free()
	after.free()

## A body on a lava pit's floor stands in a pond of lava.
func _lava(lava: Array) -> void:
	var cell: Vector2i = lava[lava.size()/2]
	var edits := TerrainEdits.new()
	var plan := scenes.pit_plan(cell)
	WaterScenes.apply(edits,plan)
	var world := _world(edits,cell)
	var column: Variant = _pooled(world.water,plan,true)
	check(column!=null,"The lava pit holds a pool of lava")
	if column!=null:
		var feet := _feet(column,int(plan[column]))
		check(WorldGait.at(world,feet)=="pond" and not is_nan(WorldGait.lava_level(world,feet)),"A body on the lava pit's floor is in a pond of lava (%s)" % WorldGait.at(world,feet))
	world.free()

## A bare world over `edits` with its water solved and the cells of the
## chunk holding `cell` resident (GeneratedWorld.cell_at reads them).
func _world(edits: TerrainEdits, cell: Vector2i) -> GeneratedWorld:
	var world := GeneratedWorld.new()
	world.edits = edits
	world.authority = TerrainEditAuthority.create(edits,scenes.natural)
	world.ground = WorldGround.create(world)
	world.water = scenes.water(edits)
	world.water.solve_all()
	var at := _middle(cell)
	var coord := ChunkRuntimeCoordinator.coord_for_position(_feet(at,0))
	var chunk := Node3D.new()
	chunk.set_meta("cells",scenes.generator.cells_around(coord,RING))
	chunk.set_meta("pools",[])
	world.terrain[ChunkRuntimeCoordinator.key_for(coord)] = chunk
	world.add_child(chunk)
	return world

## A column of `plan` under its pool's surface (lava's or water's), or null.
static func _pooled(water: TerrainWater, plan: Dictionary, lava: bool) -> Variant:
	for column: Vector2i in plan:
		var value: Variant = water.at(column)
		if value==null: continue
		var flags := (value as Vector4i).z
		if flags&TerrainWater.FLAG_POOL and bool(flags&TerrainWater.FLAG_LAVA)==lava and (value as Vector4i).x>int(plan[column]): return column
	return null

static func _middle(cell: Vector2i) -> Vector2i:
	return cell*TerrainContourMesher.CELL_COLUMNS+WaterScenes.MIDDLE

static func _feet(column: Vector2i, step: int) -> Vector3:
	return Vector3((column.x+0.5)*COLUMN,float(step)*STEP,(column.y+0.5)*COLUMN)
