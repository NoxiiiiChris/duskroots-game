class_name WorldCoordinates
extends RefCounted
## Domain X/Y horizontal, Z up -> Godot X/Z horizontal, Y up.

static func to_local(address: WorldAddress, origin: WorldAddress, elevation_mm: int, config: WorldGenerationConfig) -> Variant:
	if address==null or origin==null or not address.valid(config) or not origin.valid(config): return null
	if address.world_id!=origin.world_id or elevation_mm< -1000000 or elevation_mm>1000000: return null
	var a: Array[int] = address.global_cells(config)
	var b: Array[int] = origin.global_cells(config)
	var dx: int = a[0]-b[0]
	var dy: int = a[1]-b[1]
	var limit: int = config.get_value("local_cell_limit")
	if dx< -limit or dx>limit or dy< -limit or dy>limit: return null
	var metres: float = config.get_value("cell_metres")
	return Vector3(float(dx)*metres,float(elevation_mm)/1000.0,float(dy)*metres)

static func from_local(point: Vector3, origin: WorldAddress, surface_id: String, config: WorldGenerationConfig) -> WorldAddress:
	if not point.is_finite() or origin==null or not origin.valid(config): return null
	var metres: float = config.get_value("cell_metres")
	var limit: int = config.get_value("local_cell_limit")
	if absf(point.x/metres)>limit or absf(point.z/metres)>limit: return null
	var cells: Array[int] = origin.global_cells(config)
	return WorldAddress.from_cells(origin.world_id,cells[0]+floori(point.x/metres),cells[1]+floori(point.z/metres),surface_id,config)
