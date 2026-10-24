class_name StepStage
extends WorldRoot
## The stage of the step and stuck test (test_player_step_speed.gd): real
## terrain chunks from the contour mesher on level ground, with dug holes
## one column wide in rows and in a field, raised strips whose long edges
## are walked along, a wall and pits of several sizes. Nothing is streamed
## or random; the bootstrap floor goes, the chunks are the only ground.

const SEED := 1
## Chunks per side (16 m each); the stage spans x and z from 0 to 64 m.
const CHUNKS := 4
const CELLS := CHUNKS*8
const REVISION := 1
## Rows of single holes one column wide with one column of ground between
## them, crossed along +x: [first column, last column, z column, depth in
## steps].
const HOLE_ROWS: Array[Vector4i] = [Vector4i(16,80,20,4),Vector4i(16,80,28,2),Vector4i(16,80,36,1)]
## A field of single holes every HOLE_FIELD_EVERY columns, crossed at an
## angle: the field's columns and the holes' depth (steps).
const HOLE_FIELD := Rect2i(16,48,61,61)
const HOLE_FIELD_EVERY := 3
const HOLE_FIELD_DEPTH := 4
## Raised strips along +x whose south edge (low z) is walked along:
## [first column, last column, south z column, height in steps]; each is
## STRIP_DEPTH columns deep.
const STRIPS: Array[Vector4i] = [Vector4i(4,40,116,1),Vector4i(44,80,116,2),Vector4i(84,120,116,4)]
const STRIP_DEPTH := 8
## A wall too high to step or jump onto: its west face, rows and height.
const WALL := Vector4i(100,4,40,8)
const WALL_THICKNESS := 10
## Pits [x column, z column, size x, size z] with a depth in steps each.
const PITS: Array[Rect2i] = [Rect2i(88,60,1,1),Rect2i(96,60,1,1),Rect2i(104,60,2,2),Rect2i(112,60,1,3),Rect2i(88,76,2,2),Rect2i(96,76,1,1)]
const PIT_DEPTHS: Array[int] = [2,4,4,6,6,6]
## The pit a body is placed down into to be caught (narrower than the body,
## deeper than a jump).
const TRAP_PIT := 5
const BOUNDS_MARGIN := 0.5

var edits := TerrainEdits.new()

func spawn_point() -> Vector3:
	return Vector3(4.0,0.0,4.0)

func play_bounds() -> Vector4:
	var size := float(CELLS)*TerrainPresenter.CELL_METRES
	return Vector4(BOUNDS_MARGIN,size-BOUNDS_MARGIN,BOUNDS_MARGIN,size-BOUNDS_MARGIN)

## The middle of a column on the ground's level (m).
static func column_point(column: Vector2i, level_steps: int) -> Vector3:
	return Vector3((float(column.x)+0.5)*TerrainEdits.COLUMN_METRES,float(level_steps)*TerrainEdits.STEP_METRES,(float(column.y)+0.5)*TerrainEdits.COLUMN_METRES)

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
	for cy in range(CHUNKS):
		for cx in range(CHUNKS):
			var data := TerrainContourMesher.mesh(cells,cx*8,cy*8,SEED,edits.window(Vector2i(cx,cy),ChunkRuntimeCoordinator.EDIT_MARGIN))
			add_child(_chunk(data,cells,Vector2i(cx,cy)))

func _dig() -> void:
	for row: Vector4i in HOLE_ROWS:
		for x in range(row.x,row.y+1,2):
			_dig_column(Vector2i(x,row.z),-row.w)
	for z in range(HOLE_FIELD.position.y,HOLE_FIELD.end.y,HOLE_FIELD_EVERY):
		for x in range(HOLE_FIELD.position.x,HOLE_FIELD.end.x,HOLE_FIELD_EVERY):
			_dig_column(Vector2i(x,z),-HOLE_FIELD_DEPTH)
	for strip: Vector4i in STRIPS:
		for z in range(strip.z,strip.z+STRIP_DEPTH):
			for x in range(strip.x,strip.y+1):
				_dig_column(Vector2i(x,z),strip.w)
	for z in range(WALL.y,WALL.z+1):
		for x in range(WALL.x,WALL.x+WALL_THICKNESS):
			_dig_column(Vector2i(x,z),WALL.w)
	for index in range(PITS.size()):
		var pit := PITS[index]
		for z in range(pit.position.y,pit.end.y):
			for x in range(pit.position.x,pit.end.x):
				_dig_column(Vector2i(x,z),-PIT_DEPTHS[index])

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
