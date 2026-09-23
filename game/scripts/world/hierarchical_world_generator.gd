class_name HierarchicalWorldGenerator
extends RefCounted
## Pure R4 data slice. No scene, asset, lifecycle, save or global RNG owner.

const VERSION := 1
const CONTRACT := "r4-hierarchy-v1"
const MACRO_CELLS := 256
const REGION_CELLS := 64
var _config: WorldGenerationConfig
var _seed: WorldSeed
var _world := ""

static func create(seed: WorldSeed, config: WorldGenerationConfig, world: String = "overworld", version: int = VERSION) -> HierarchicalWorldGenerator:
	if seed==null or WorldSeed.create(seed.value)==null or config==null or not config.valid(): return null
	if not WorldContract.token(world) or version!=VERSION: return null
	var generator := HierarchicalWorldGenerator.new()
	generator._config = WorldGenerationConfig.from_data(config.as_data())
	generator._seed = WorldSeed.create(seed.value)
	generator._world = world
	return generator

func valid() -> bool:
	return _config!=null and _config.valid() and _seed!=null \
		and WorldSeed.create(_seed.value)!=null and WorldContract.token(_world)

func identity() -> String:
	if not valid(): return ""
	return _seed.domain_hash("generator",CONTRACT+"|"+_world+"|"+_config.identity())

func _value(domain: String, x: int, y: int, count: int) -> int:
	# Seven hex digits fit exactly in a positive int; never seed an engine RNG.
	var digest := _seed.domain_hash(domain,CONTRACT+"|"+_world+"|"+str(x)+","+str(y))
	return digest.substr(0,7).hex_to_int()%count

func _macro_height(x: int, y: int) -> int:
	return _value("terrain-macro",x,y,17)*250-2000

static func _blend(a: int, b: int, c: int, d: int, x: int, y: int, size: int) -> int:
	# One floor at the end; all products are small signed integer millimetres.
	return ChunkCoord.floor_div(a*(size-x)*(size-y)+b*x*(size-y)+c*(size-x)*y+d*x*y,size*size)

func _region_height(x: int, y: int) -> int:
	var gx := x*REGION_CELLS
	var gy := y*REGION_CELLS
	var mx := ChunkCoord.floor_div(gx,MACRO_CELLS)
	var my := ChunkCoord.floor_div(gy,MACRO_CELLS)
	var base := _blend(_macro_height(mx,my),_macro_height(mx+1,my),
		_macro_height(mx,my+1),_macro_height(mx+1,my+1),posmod(gx,MACRO_CELLS),posmod(gy,MACRO_CELLS),MACRO_CELLS)
	return base+_value("terrain-region",x,y,9)*25-100

func _sample(x: int, y: int) -> Dictionary:
	var rx := ChunkCoord.floor_div(x,REGION_CELLS)
	var ry := ChunkCoord.floor_div(y,REGION_CELLS)
	var height := _blend(_region_height(rx,ry),_region_height(rx+1,ry),
		_region_height(rx,ry+1),_region_height(rx+1,ry+1),posmod(x,REGION_CELLS),posmod(y,REGION_CELLS),REGION_CELLS)
	var mx := ChunkCoord.floor_div(x,MACRO_CELLS)
	var my := ChunkCoord.floor_div(y,MACRO_CELLS)
	return {"x":str(x),"y":str(y),"macro":str(mx)+","+str(my),
		"region":str(rx)+","+str(ry),"height_mm":height,
		"terrain":"lowland" if height<0 else "upland"}

func sample(address: WorldAddress) -> Dictionary:
	if not valid() or address==null or not address.valid(_config): return {}
	if address.world_id!=_world or address.surface_id!="ground": return {}
	var cells := address.global_cells(_config)
	return _sample(cells[0],cells[1])

func border(coord: ChunkCoord, side: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not valid() or coord==null or not coord.valid() or side not in ["west","east","north","south"]: return result
	var size: int = _config.get_value("chunk_cells")
	for offset in range(size+1):
		var x := coord.x*size+(size if side=="east" else 0 if side=="west" else offset)
		var y := coord.y*size+(size if side=="south" else 0 if side=="north" else offset)
		# Vertices allow the closed outer edge, one beyond the last owned cell.
		result.append(_sample(x,y))
	return result

func generate(coord: ChunkCoord) -> WorldChunkState:
	if not valid() or coord==null or not coord.valid(): return null
	var chunk := WorldChunkState.new()
	chunk.world_id = _world
	chunk.coord = ChunkCoord.create(coord.x,coord.y)
	chunk.generation_identity = identity()
	var size: int = _config.get_value("chunk_cells")
	for y in range(size):
		for x in range(size):
			var address := WorldAddress.create(_world,coord,x,y,"ground",_config)
			var global := address.global_cells(_config)
			var point := _sample(global[0],global[1])
			var surface := Surface.new()
			surface.address = address
			surface.elevation_mm = point.height_mm
			# Height samples are not accepted physics slopes or traversal readiness.
			surface.traversable = false
			surface.material_id = "earth"
			chunk.surfaces.append(surface)
			var tile := TileDescriptor.new()
			tile.address = WorldAddress.create(_world,coord,x,y,"ground",_config)
			tile.terrain_id = point.terrain
			tile.material_id = "earth"
			tile.contour_id = "heightfield"
			chunk.tiles.append(tile)
	return chunk if chunk.valid(_config) else null
