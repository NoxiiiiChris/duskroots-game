class_name WorldAddress
extends RefCounted
## Stable cell/surface identity; continuous local position belongs to simulation.

var world_id := "overworld"
var chunk: ChunkCoord
var cell_x: int = 0
var cell_y: int = 0
var surface_id := "ground"

static func create(world: String, coord: ChunkCoord, x: int, y: int, surface: String, config: WorldGenerationConfig) -> WorldAddress:
	var address := WorldAddress.new()
	address.world_id = world
	address.chunk = ChunkCoord.create(coord.x,coord.y) if coord!=null else null
	address.cell_x = x
	address.cell_y = y
	address.surface_id = surface
	return address if address.valid(config) else null

static func from_cells(world: String, x: int, y: int, surface: String, config: WorldGenerationConfig) -> WorldAddress:
	if config==null or not config.valid(): return null
	var size: int = config.get_value("chunk_cells")
	# Bound before multiplication/conversion; headroom remains below int64 limits.
	if x< -ChunkCoord.LIMIT*size or x>= (ChunkCoord.LIMIT+1)*size or y< -ChunkCoord.LIMIT*size or y>= (ChunkCoord.LIMIT+1)*size: return null
	var coord := ChunkCoord.create(ChunkCoord.floor_div(x,size),ChunkCoord.floor_div(y,size))
	return create(world,coord,posmod(x,size),posmod(y,size),surface,config)

static func from_data(value: Variant, config: WorldGenerationConfig) -> WorldAddress:
	if not WorldContract.exact_keys(value,["world_id","chunk_x","chunk_y","cell_x","cell_y","surface_id"]): return null
	if not WorldContract.token(value.world_id) or not WorldContract.token(value.surface_id): return null
	if not WorldContract.integer(value.cell_x,0,63) or not WorldContract.integer(value.cell_y,0,63): return null
	return create(value.world_id,ChunkCoord.from_strings(value.chunk_x,value.chunk_y),value.cell_x,value.cell_y,value.surface_id,config)

func valid(config: WorldGenerationConfig) -> bool:
	if config==null or not config.valid() or chunk==null or not chunk.valid(): return false
	var size: int = config.get_value("chunk_cells")
	return WorldContract.token(world_id) and WorldContract.token(surface_id) \
		and cell_x>=0 and cell_x<size and cell_y>=0 and cell_y<size

func key(config: WorldGenerationConfig) -> String:
	if not valid(config): return ""
	return world_id+"/"+chunk.key()+"/"+str(cell_x)+","+str(cell_y)+"/"+surface_id

func global_cells(config: WorldGenerationConfig) -> Array[int]:
	if not valid(config): return []
	var size: int = config.get_value("chunk_cells")
	return [chunk.x*size+cell_x,chunk.y*size+cell_y]

func as_data(config: WorldGenerationConfig) -> Dictionary:
	if not valid(config): return {}
	return {"world_id":world_id,"chunk_x":str(chunk.x),"chunk_y":str(chunk.y),
		"cell_x":cell_x,"cell_y":cell_y,"surface_id":surface_id}
