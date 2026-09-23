class_name WorldChunkState
extends RefCounted
## Canonical semantic base data. Runtime lifecycle never enters its base hash.

var world_id := "overworld"
var coord: ChunkCoord
var generator_version: int = 1
var generation_identity := ""
var surfaces: Array[Surface] = []
var connectors: Array[SurfaceConnector] = []
var tiles: Array[TileDescriptor] = []

func owns(address: WorldAddress, config: WorldGenerationConfig) -> bool:
	return coord!=null and address!=null and address.valid(config) \
		and address.world_id==world_id and address.chunk.key()==coord.key()

func valid(config: WorldGenerationConfig) -> bool:
	if config==null or not config.valid() or coord==null or not coord.valid() or not WorldContract.token(world_id): return false
	if generator_version!=WorldGenerationConfig.VERSION: return false
	if not generation_identity.is_empty():
		if generation_identity.length()!=64: return false
		for index in range(64):
			if generation_identity.substr(index,1) not in "0123456789abcdef": return false
	var maximum: int = config.get_value("chunk_cells")*config.get_value("chunk_cells")*config.get_value("max_surfaces")
	if surfaces.size()>maximum or tiles.size()>maximum or connectors.size()>maximum*4: return false
	var identities := {}
	var coverage := {}
	var columns := {}
	for surface in surfaces:
		if surface==null or not surface.valid(config) or not owns(surface.address,config): return false
		var id := surface.address.key(config)
		if identities.has(id): return false
		identities[id] = true
		for x in range(surface.address.cell_x,surface.address.cell_x+surface.width):
			for y in range(surface.address.cell_y,surface.address.cell_y+surface.depth):
				var column := str(x)+","+str(y)
				var covered := column+"/"+surface.address.surface_id
				if coverage.has(covered) or coverage.size()>=maximum: return false
				coverage[covered] = true
				columns[column] = columns.get(column,0)+1
				if columns[column]>config.get_value("max_surfaces"): return false
	var edges := {}
	for connector in connectors:
		if connector==null or not connector.valid(config) or not owns(connector.source,config): return false
		if not identities.has(connector.source.key(config)) or edges.has(connector.connector_id): return false
		# Cross-chunk targets resolve on readiness, never silently force traversal.
		if owns(connector.target,config) and not identities.has(connector.target.key(config)): return false
		edges[connector.connector_id] = true
	var cells := {}
	for tile in tiles:
		if tile==null or not tile.valid(config) or not owns(tile.address,config): return false
		var key := tile.address.key(config)
		var covered := str(tile.address.cell_x)+","+str(tile.address.cell_y)+"/"+tile.address.surface_id
		if cells.has(key) or not coverage.has(covered): return false
		cells[key] = true
	return true

func canonical_data(config: WorldGenerationConfig) -> Dictionary:
	if not valid(config): return {}
	var surface_rows: Array[String] = []
	var connector_rows: Array[String] = []
	var tile_rows: Array[String] = []
	for value in surfaces: surface_rows.append(JSON.stringify(value.as_data(config)))
	for value in connectors: connector_rows.append(JSON.stringify(value.as_data(config)))
	for value in tiles: tile_rows.append(JSON.stringify(value.as_data(config)))
	surface_rows.sort()
	connector_rows.sort()
	tile_rows.sort()
	var result := {"world_id":world_id,"coord":coord.key(),"version":generator_version,
		"surfaces":surface_rows,"connectors":connector_rows,"tiles":tile_rows}
	# Preserve the exact canonical format of pre-generator diagnostic fixtures.
	if not generation_identity.is_empty(): result["generation_identity"] = generation_identity
	return result

func base_hash(config: WorldGenerationConfig) -> String:
	var data := canonical_data(config)
	return JSON.stringify(data).sha256_text() if not data.is_empty() else ""
