class_name SwimStage
extends WorldRoot
## The stage of the swim test (test_player_swim.gd): real terrain chunks
## from the contour mesher on level ground with
##   * a dug basin full of water to the ground's level: a ramp down from the
##     west, 2 m deep water east of it, a bank 0.75 m over the water on the
##     east (a push gets onto it), a bank 1.5 m over it on the north (none
##     does), the plain ground on the south, and on the south side of the
##     deep part a shelf 0.75 m under the water;
##   * a lava pit the world names "pond" (a lava pool of the water model has
##     a level too: it is never swum in);
##   * a lake of the generator's deep-water cells, its lids along its edges
##     (PhysicsLayers.DEEP_WATER: the player swims in, a mob stays out).
## The water's surface lies at the ground's level; the stage answers the
## water level and a water gait over both. Nothing is streamed or random;
## the bootstrap floor goes.

const SEED := 1
const CHUNKS := 4
const CELLS := CHUNKS*8
const REVISION := 1
## The dug basin in columns: its west column, the ramp's length (one step
## deeper per column), the deep part's length, its rows (z) and depth.
const BASIN_X := 40
const RAMP := 8
const DEEP := 12
const BASIN_Z := Vector2i(40,51)
const BASIN_DEPTH := 8
## The banks: east of the deep part (columns, height in steps) and north of
## it (rows, height in steps).
const EAST_BANK := 4
const EAST_HEIGHT := 3
const NORTH_BANK := 4
const NORTH_HEIGHT := 6
## The submerged shelf: its first column after the ramp, its length, its
## rows from the south edge, its depth in steps.
const SHELF_FROM := 4
const SHELF_LENGTH := 4
const SHELF_ROWS := 2
const SHELF_DEPTH := 3
## The lava pit in columns (x, z, size) and its depth in steps.
const LAVA := Rect2i(80,40,8,8)
const LAVA_DEPTH := 6
const LAVA_GAIT := "pond"
## The deep-water lake in cells (2 m): its first cell, its size, its bed.
const LAKE := Rect2i(4,10,2,2)
const LAKE_LEVEL := -8
const WATER_GAIT := "wade"
const LAKE_GAIT := "swim"
const BOUNDS_MARGIN := 0.5

var edits := TerrainEdits.new()
## A strip a test dries in its water (x, z in metres; empty: none): no
## water is over it, as over a dry terrain column between two waters.
var dry := Rect2()

func spawn_point() -> Vector3:
	return Vector3(4.0,0.0,4.0)

func play_bounds() -> Vector4:
	var size := float(CELLS)*TerrainPresenter.CELL_METRES
	return Vector4(BOUNDS_MARGIN,size-BOUNDS_MARGIN,BOUNDS_MARGIN,size-BOUNDS_MARGIN)

## The dug basin's water, in metres (x, z).
static func basin_rect() -> Rect2:
	var from := Vector2(BASIN_X,BASIN_Z.x)*TerrainEdits.COLUMN_METRES
	return Rect2(from,Vector2(RAMP+DEEP,BASIN_Z.y-BASIN_Z.x+1)*TerrainEdits.COLUMN_METRES)

## The lava pit, in metres (x, z).
static func lava_rect() -> Rect2:
	return Rect2(Vector2(LAVA.position)*TerrainEdits.COLUMN_METRES,Vector2(LAVA.size)*TerrainEdits.COLUMN_METRES)

## The shelf, in metres (x, z).
static func shelf_rect() -> Rect2:
	var from := Vector2(BASIN_X+RAMP+SHELF_FROM,BASIN_Z.y-SHELF_ROWS+1)*TerrainEdits.COLUMN_METRES
	return Rect2(from,Vector2(SHELF_LENGTH,SHELF_ROWS)*TerrainEdits.COLUMN_METRES)

## The deep-water lake, in metres (x, z).
static func lake_rect() -> Rect2:
	return Rect2(Vector2(LAKE.position)*TerrainPresenter.CELL_METRES,Vector2(LAKE.size)*TerrainPresenter.CELL_METRES)

func gait_at(position: Vector3) -> String:
	var at := Vector2(position.x,position.z)
	if lake_rect().has_point(at): return LAKE_GAIT
	if lava_rect().has_point(at): return LAVA_GAIT
	return WATER_GAIT if basin_rect().has_point(at) else ""

func water_level_at(position: Vector3) -> float:
	var at := Vector2(position.x,position.z)
	if dry.has_point(at): return NAN
	return 0.0 if basin_rect().has_point(at) or lake_rect().has_point(at) or lava_rect().has_point(at) else NAN

func _ready() -> void:
	super()
	var bootstrap := get_node_or_null("BootstrapSurface")
	if bootstrap!=null:
		remove_child(bootstrap)
		bootstrap.free()
	_dig()
	var cells := {}
	for y in range(-1,CELLS+1):
		for x in range(-1,CELLS+1):
			cells[Vector2i(x,y)] = {"level":0,"kind":"ground","biome":"grass"}
	for y in range(LAKE.position.y,LAKE.end.y):
		for x in range(LAKE.position.x,LAKE.end.x):
			cells[Vector2i(x,y)] = {"level":LAKE_LEVEL,"kind":"water_deep","biome":"grass","water":0}
	for cy in range(CHUNKS):
		for cx in range(CHUNKS):
			var data := TerrainContourMesher.mesh(cells,cx*8,cy*8,SEED,edits.window(Vector2i(cx,cy),ChunkRuntimeCoordinator.EDIT_MARGIN))
			add_child(_chunk(data,cells,Vector2i(cx,cy)))

func _dig() -> void:
	for z in range(BASIN_Z.x,BASIN_Z.y+1):
		for k in range(RAMP+DEEP):
			_dig_column(Vector2i(BASIN_X+k,z),-mini(k+1,BASIN_DEPTH))
		for k in range(EAST_BANK):
			_dig_column(Vector2i(BASIN_X+RAMP+DEEP+k,z),EAST_HEIGHT)
	for z in range(BASIN_Z.x-NORTH_BANK,BASIN_Z.x):
		for k in range(DEEP):
			_dig_column(Vector2i(BASIN_X+RAMP+k,z),NORTH_HEIGHT)
	for z in range(BASIN_Z.y-SHELF_ROWS+1,BASIN_Z.y+1):
		for k in range(SHELF_LENGTH):
			_dig_column(Vector2i(BASIN_X+RAMP+SHELF_FROM+k,z),-SHELF_DEPTH)
	for z in range(LAVA.position.y,LAVA.end.y):
		for x in range(LAVA.position.x,LAVA.end.x):
			_dig_column(Vector2i(x,z),-LAVA_DEPTH)

func _dig_column(column: Vector2i, level_steps: int) -> void:
	edits.set_column(column,Vector3i(level_steps,TerrainEdits.HARD,TerrainEdits.NO_WATER),REVISION)

## A chunk's body as the streaming world builds it.
func _chunk(data: Dictionary, cells: Dictionary, at: Vector2i) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Chunk_%d_%d" % [at.x,at.y]
	body.collision_layer = PhysicsLayers.GROUND
	body.collision_mask = 0
	body.set_meta("mesh_data",data)
	body.set_meta("cells",cells)
	body.set_meta("chunk_key","overworld/%d,%d" % [at.x,at.y])
	for part in range(TerrainPresenter.FLOOR_PARTS): TerrainPresenter.attach_floor(body,part)
	TerrainPresenter.attach_sides(body)
	return body
