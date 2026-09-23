class_name WorldGenerationResultBatch
extends RefCounted
## Internal local factory output. Not a wire format or historical authority.

const CONTRACT := "world-generation-result-batch-v1"
const MAX_BYTES := 8388608
var _data: Dictionary = {}
var _seal := ""
var generation_calls := 0

static func create(envelope: Variant, version: Variant = 1) -> WorldGenerationResultBatch:
	if typeof(version)!=TYPE_INT or version!=1 or not (envelope is ChunkGenerationRequestEnvelope): return null
	if not envelope.valid(): return null
	var source: Dictionary = envelope.as_data()
	var settings := WorldGenerationConfig.from_data(source.generator.config)
	# This executable adapter has a deliberately smaller scope than frozen APIs.
	if settings==null or settings.get_value("chunk_cells")!=8 or source.requests.size()>1: return null
	var generator := HierarchicalWorldGenerator.create(WorldSeed.create(source.generator.seed),settings,source.generator.world_id,1)
	if generator==null or generator.identity()!=source.generator.generation_identity: return null
	var batch := WorldGenerationResultBatch.new()
	var rows: Array = []
	for request: Dictionary in source.requests:
		var coord := ChunkCoord.from_strings(request.chunk_coord.x,request.chunk_coord.y)
		batch.generation_calls += 1
		var chunk := generator.generate(coord)
		if chunk==null: return null
		var borders := {}
		for side: String in ["west","east","north","south"]:
			borders[side] = generator.border(coord,side)
		rows.append({"request":request.duplicate(true),"chunk":snapshot(chunk,settings),
			"borders":borders,"chunk_hash":chunk.base_hash(settings)})
	batch._data = {"contract":CONTRACT,"version":1,"source":source,"results":rows,"batch_key":""}
	batch._data.batch_key = batch._key()
	batch._seal = JSON.stringify(batch._data).sha256_text()
	return batch if batch.valid(envelope) else null

static func exact(actual: Variant, expected: Variant) -> bool:
	if typeof(actual)!=typeof(expected): return false
	if typeof(actual)==TYPE_DICTIONARY:
		if not WorldContract.exact_keys(actual,expected.keys()): return false
		for key: Variant in expected:
			if not exact(actual[key],expected[key]): return false
		return true
	if typeof(actual)==TYPE_ARRAY:
		if actual.size()!=expected.size(): return false
		for i in range(expected.size()):
			if not exact(actual[i],expected[i]): return false
		return true
	return actual==expected

static func snapshot(chunk: WorldChunkState, settings: WorldGenerationConfig) -> Dictionary:
	var surfaces: Array = []
	var tiles: Array = []
	for s in chunk.surfaces: surfaces.append(s.as_data(settings))
	for t in chunk.tiles: tiles.append(t.as_data(settings))
	return {"world_id":chunk.world_id,"coord":{"x":str(chunk.coord.x),"y":str(chunk.coord.y)},
		"generator_version":chunk.generator_version,"generation_identity":chunk.generation_identity,
		"surfaces":surfaces,"tiles":tiles,"connectors":[]}

static func _restore(data: Variant, settings: WorldGenerationConfig) -> WorldChunkState:
	if not WorldContract.exact_keys(data,["world_id","coord","generator_version","generation_identity","surfaces","tiles","connectors"]): return null
	if typeof(data.world_id)!=TYPE_STRING or typeof(data.generation_identity)!=TYPE_STRING or typeof(data.generator_version)!=TYPE_INT: return null
	if not WorldContract.exact_keys(data.coord,["x","y"]): return null
	if typeof(data.surfaces)!=TYPE_ARRAY or typeof(data.tiles)!=TYPE_ARRAY or typeof(data.connectors)!=TYPE_ARRAY: return null
	if data.surfaces.size()!=64 or data.tiles.size()!=64 or not data.connectors.is_empty(): return null
	var chunk := WorldChunkState.new()
	chunk.world_id = data.world_id
	chunk.coord = ChunkCoord.from_strings(data.coord.x,data.coord.y)
	chunk.generator_version = data.generator_version
	chunk.generation_identity = data.generation_identity
	for row: Variant in data.surfaces:
		if not WorldContract.exact_keys(row,["address","width","depth","elevation_mm","clearance_mm","traversable","material_id","owner_id"]): return null
		for key: String in ["width","depth","elevation_mm","clearance_mm"]:
			if typeof(row[key])!=TYPE_INT: return null
		if typeof(row.traversable)!=TYPE_BOOL or row.traversable or row.width!=1 or row.depth!=1: return null
		if typeof(row.material_id)!=TYPE_STRING or typeof(row.owner_id)!=TYPE_STRING: return null
		var s := Surface.new()
		s.address = WorldAddress.from_data(row.address,settings)
		s.width = row.width
		s.depth = row.depth
		s.elevation_mm = row.elevation_mm
		s.clearance_mm = row.clearance_mm
		s.traversable = row.traversable
		s.material_id = row.material_id
		s.owner_id = row.owner_id
		chunk.surfaces.append(s)
	for row: Variant in data.tiles:
		if not WorldContract.exact_keys(row,["address","terrain_id","contour_id","material_id","variant"]): return null
		for key: String in ["terrain_id","contour_id","material_id"]:
			if typeof(row[key])!=TYPE_STRING: return null
		if typeof(row.variant)!=TYPE_INT: return null
		var t := TileDescriptor.new()
		t.address = WorldAddress.from_data(row.address,settings)
		t.terrain_id = row.terrain_id
		t.contour_id = row.contour_id
		t.material_id = row.material_id
		t.variant = row.variant
		chunk.tiles.append(t)
	if not chunk.valid(settings): return null
	return chunk if exact(data,snapshot(chunk,settings)) else null

func _key() -> String:
	var rows: Array = []
	for row: Dictionary in _data.results:
		var encoded: Array = [row.request.request_key,row.chunk_hash]
		for side: String in ["west","north","east","south"]:
			var edge: Array = []
			for point: Dictionary in row.borders[side]:
				edge.append([point.x,point.y,point.macro,point.region,point.height_mm,point.terrain])
			encoded.append(edge)
		rows.append(encoded)
	return JSON.stringify([CONTRACT,1,_data.source.ledger.ledger_key,_data.source.generator.generation_identity,rows]).sha256_text()

func valid(expected_envelope: Variant) -> bool:
	if not (expected_envelope is ChunkGenerationRequestEnvelope) or not expected_envelope.valid(): return false
	if not WorldContract.exact_keys(_data,["contract","version","source","results","batch_key"]): return false
	# A local integrity seal, not a signature: private coherent tampering is out of scope.
	var encoded := JSON.stringify(_data)
	if encoded.to_utf8_buffer().size()>MAX_BYTES or encoded.sha256_text()!=_seal: return false
	if _data.contract!=CONTRACT or typeof(_data.version)!=TYPE_INT or _data.version!=1: return false
	var source: Dictionary = expected_envelope.as_data()
	if not exact(_data.source,source) or typeof(_data.results)!=TYPE_ARRAY or _data.results.size()!=source.requests.size(): return false
	var settings := WorldGenerationConfig.from_data(source.generator.config)
	for i in range(_data.results.size()):
		var row: Variant = _data.results[i]
		if not WorldContract.exact_keys(row,["request","chunk","borders","chunk_hash"]) or not exact(row.request,source.requests[i]): return false
		var chunk := _restore(row.chunk,settings)
		if chunk==null or chunk.world_id!=source.generator.world_id or chunk.generation_identity!=source.generator.generation_identity: return false
		if chunk.coord.key()!=source.requests[i].chunk_coord.x+","+source.requests[i].chunk_coord.y or chunk.base_hash(settings)!=row.chunk_hash: return false
		if not WorldContract.exact_keys(row.borders,["west","east","north","south"]): return false
		for side: String in ["west","east","north","south"]:
			var edge: Variant = row.borders[side]
			if typeof(edge)!=TYPE_ARRAY or edge.size()!=9: return false
			for j in range(9):
				var p: Variant = edge[j]
				if not WorldContract.exact_keys(p,["x","y","macro","region","height_mm","terrain"]): return false
				if typeof(p.height_mm)!=TYPE_INT: return false
				var x: int = chunk.coord.x*8+(8 if side=="east" else 0 if side=="west" else j)
				var y: int = chunk.coord.y*8+(8 if side=="south" else 0 if side=="north" else j)
				if p.x!=str(x) or p.y!=str(y): return false
		return _data.batch_key==_key()
	return _data.batch_key==_key()

func as_data(expected_envelope: Variant) -> Dictionary:
	return _data.duplicate(true) if valid(expected_envelope) else {}

func chunk_at(index: int, expected_envelope: Variant) -> WorldChunkState:
	if not valid(expected_envelope) or index<0 or index>=_data.results.size(): return null
	return _restore(_data.results[index].chunk,WorldGenerationConfig.from_data(_data.source.generator.config))
