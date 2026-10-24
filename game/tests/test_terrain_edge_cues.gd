extends SceneTree
## The edge cues (W3, the user's pick of 2026-10-23;
## terrain_edge_cues.gdshaderinc, TerrainEdgeHeights): the include's view
## and level constants match the camera and the presenter, the floors are
## rasterised with the highest level per texel, a real chunk's levels show
## its raised ground, and the wrapped map follows new, swapped and evicted
## chunks and the shown world (a parked world leaves it alone).

const INCLUDE := "res://scripts/world/terrain_edge_cues.gdshaderinc"
const LAYER := "res://scripts/world/cover/ground_layer.gdshader"
const SEED := 1
## A raised block of cells in the middle of chunk (0, 0), and its level.
const RAISED := Rect2i(3,3,2,2)
const RAISED_LEVEL := 6
## Worker rounds before a field must have its levels.
const ROUNDS := 400

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_constants()
	_rasterize()
	var raised := _chunk(true)
	var flat := _chunk(false)
	var levels := TerrainEdgeHeights.levels_of(raised.pieces,PackedVector3Array(),Vector2.ZERO)
	var middle := Vector2i(RAISED.get_center()*TerrainPresenter.CELL_METRES*TerrainEdgeHeights.TEXELS)
	check(levels[middle.y*TerrainEdgeHeights.CHUNK_TEXELS+middle.x]==RAISED_LEVEL+TerrainEdgeHeights.LEVEL_BIAS,"a real chunk's raised ground reads its level")
	check(levels[2*TerrainEdgeHeights.CHUNK_TEXELS+2]==TerrainEdgeHeights.LEVEL_BIAS,"its open ground reads level 0")
	check(not levels.has(0),"every texel of a chunk lies under a floor")
	_map(raised,flat,middle)
	print("TERRAIN EDGE CUES: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)

func _constants() -> void:
	var code := FileAccess.get_file_as_string(INCLUDE)
	var offset: Vector3 = load("res://scripts/presentation/app.gd").CAMERA_OFFSET
	# In doubles: a Vector2's length is single precision.
	var across := sqrt(float(offset.x)*offset.x+float(offset.z)*offset.z)
	check(code.contains("EDGE_CUE_VIEW_SLOPE = %.8f;" % (offset.y/across)),"the view's fall per metre is the camera's")
	check(is_equal_approx(offset.x,offset.z) and code.contains("EDGE_CUE_TOWARD_CAMERA = vec2(%.8f);" % (offset.x/across)),"the view looks along the camera's offset")
	check(code.contains("tint_camera_rise = %.1f;" % offset.y),"the tint's focus lies the camera's rise below it")
	check(code.contains("EDGE_CUE_LEVEL_BIAS = %.1f;" % TerrainPresenter.LEVEL_BIAS),"the map's level bias is the presenter's")
	check(code.contains("EDGE_CUE_STEP = %.2f;" % TerrainContourMesher.STEP),"a level is the mesher's step")
	# The map keeps the highest floor: a tunnel's roof over its opened window
	# would shade the whole floor under it (Codex, 2026-10-23). A headless run
	# draws nothing, so the guard reads the include.
	check(code.contains("!cutaway_discards(vec3(q.x, top, q.y), frag)"),"ground the cutaway hides casts no foot shadow")
	# The snow and sand layer reads the ground under it as it was before
	# prints and sinking actors lowered it, so a print changes neither the
	# shadow nor the tint (Codex, 2026-10-24).
	var layer := FileAccess.get_file_as_string(LAYER)
	var taken := layer.find("ground_y = world_pos.y - depth;")
	check(taken>=0 and taken<layer.find("world_pos.y -= dent + capped;"),"the layer takes its ground before a print lowers it")
	check(layer.contains("edge_cue_foot_shadow(ground, ground_y, FRAGCOORD.xy) * edge_cue_tint(ground_y,"),"the layer's cues read that ground")
	check(TerrainEdgeHeights.CHUNK_TEXELS==int(ChunkRuntimeCoordinator.CHUNK_METRES)*TerrainEdgeHeights.TEXELS,"a chunk's square spans its metres")
	check(TerrainEdgeHeights.CHUNK_CELLS==int(ChunkRuntimeCoordinator.STREAMING.chunk_cells),"a chunk's cells are the streaming's")
	check(TerrainEdgeHeights.SLOTS>int(ChunkRuntimeCoordinator.STREAMING.unload_radius)*2+1,"no two resident chunks share a square")
	check(TerrainEdgeHeights.square_of(Vector2i(-1,2))==Vector2i(TerrainEdgeHeights.SLOTS-1,2)*TerrainEdgeHeights.CHUNK_TEXELS,"squares wrap round negative chunks")

func _rasterize() -> void:
	var width := 32
	var heights := PackedByteArray()
	heights.resize(width*width)
	# A 2 m square at 1 m (level 4) from (1, 1) m; then a lower floor under it
	# and a higher one over half of it.
	TerrainEdgeHeights.rasterize(_square(Vector2(1,1),2.0,1.0),heights,width,Vector2.ZERO)
	var bias := TerrainEdgeHeights.LEVEL_BIAS
	check(heights[12*width+12]==4+bias and heights[8*width+8]==4+bias and heights[23*width+23]==4+bias,"a floor covers the texels whose centres it holds")
	check(heights[7*width+12]==0 and heights[24*width+12]==0 and heights[12*width+7]==0,"texels beside it stay empty")
	TerrainEdgeHeights.rasterize(_square(Vector2(1,1),2.0,-0.5),heights,width,Vector2.ZERO)
	check(heights[12*width+12]==4+bias,"a lower floor under it keeps the highest")
	TerrainEdgeHeights.rasterize(_square(Vector2(1,1),1.0,2.0),heights,width,Vector2.ZERO)
	check(heights[10*width+10]==8+bias and heights[20*width+20]==4+bias,"a higher floor over part of it wins there")

## Two triangles of a square floor at `y` from `corner` (m).
static func _square(corner: Vector2, side: float, y: float) -> PackedVector3Array:
	var a := Vector3(corner.x,y,corner.y)
	var b := Vector3(corner.x+side,y,corner.y)
	var c := Vector3(corner.x+side,y,corner.y+side)
	var d := Vector3(corner.x,y,corner.y+side)
	return PackedVector3Array([a,b,c,a,c,d])

## Chunk (0, 0) meshed by the real mesher, with or without the raised block.
func _chunk(raised: bool) -> Dictionary:
	var cells := {}
	for y in range(-3,11):
		for x in range(-3,11):
			var up := raised and RAISED.has_point(Vector2i(x,y))
			cells[Vector2i(x,y)] = {"level":RAISED_LEVEL if up else 0,"kind":"ground","biome":"grass"}
	return TerrainContourMesher.mesh(cells,0,0,SEED)

func _body(data: Dictionary) -> Node:
	var body := Node.new()
	body.set_meta("mesh_data",data)
	return body

## Steps `field` until it has no worker left.
func _settle(field: TerrainEdgeHeights, terrain: Dictionary, parked: bool) -> void:
	for attempt in range(ROUNDS):
		field.step(terrain,parked)
		if field._tasks.is_empty():
			field.step(terrain,parked)
			return
		OS.delay_msec(5)
	check(false,"a field's workers finish")

func _map(raised: Dictionary, flat: Dictionary, middle: Vector2i) -> void:
	var key := "overworld/0,0"
	var body := _body(raised)
	var terrain := {key:body}
	var field := TerrainEdgeHeights.new(null)
	_settle(field,terrain,false)
	var square := TerrainEdgeHeights.square_of(Vector2i.ZERO)
	var bias := TerrainEdgeHeights.LEVEL_BIAS
	var at := square+middle
	check(TerrainEdgeHeights.image().get_pixelv(at).r8==RAISED_LEVEL+bias,"a shown world paints its chunk's square")
	# An edit swaps the chunk's mesh data: its square follows.
	body.set_meta("mesh_data",flat)
	_settle(field,terrain,false)
	check(TerrainEdgeHeights.image().get_pixelv(at).r8==bias,"a swapped chunk repaints its square")
	body.set_meta("mesh_data",raised)
	_settle(field,terrain,false)
	# A cave's world, parked first: the map stays the overworld's.
	var cave := TerrainEdgeHeights.new(null)
	var cave_terrain := {"cave/0,0":_body(flat)}
	_settle(cave,cave_terrain,true)
	check(TerrainEdgeHeights.image().get_pixelv(at).r8==RAISED_LEVEL+bias,"a parked world leaves the map alone")
	_settle(cave,cave_terrain,false)
	check(TerrainEdgeHeights.image().get_pixelv(at).r8==bias,"the shown world paints its own chunks over the other's")
	cave.shut()
	_settle(field,terrain,false)
	check(TerrainEdgeHeights.image().get_pixelv(at).r8==RAISED_LEVEL+bias,"the overworld shown again repaints its chunks")
	# The chunk leaves: its square empties.
	terrain.erase(key)
	_settle(field,terrain,false)
	check(TerrainEdgeHeights.image().get_pixelv(at).r8==0,"an evicted chunk's square is cleared")
	field.shut()
	body.free()
	for node: Node in cave_terrain.values(): node.free()
