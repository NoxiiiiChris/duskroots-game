class_name WaterFillQueue
extends RefCounted
## The water an edit brought and took, waiting per chunk for the rebuild
## that shows it (A4.8 fill and drain animation, WaterFill). A change of the
## water model counts once: `note` reads what the last update changed and
## clears it; the rebuild launched next for a chunk takes that chunk's share
## with it (`take`), so a later edit's water waits for its own rebuild.

## chunk key -> {column: WaterFill.plan entry} and {column: WaterFill.drained
## entry}.
var _fills := {}
var _drains := {}

## Hands the water the model's last update brought and took to the chunks of
## `resident` (chunk key -> anything) that own its columns.
func note(water: TerrainWater, resident: Dictionary) -> void:
	_hand(_fills,WaterFill.plan(water),resident)
	_hand(_drains,WaterFill.drained(water),resident)
	water.before.clear()
	water.dry_before.clear()
	water.below_before.clear()

## The chunk's waiting water as {fill, drain}; it waits no longer.
func take(key: String) -> Dictionary:
	var result := {"fill":_fills.get(key,{}),"drain":_drains.get(key,{})}
	forget(key)
	return result

func forget(key: String) -> void:
	_fills.erase(key)
	_drains.erase(key)

func clear() -> void:
	_fills.clear()
	_drains.clear()

static func _hand(into: Dictionary, plan: Dictionary, resident: Dictionary) -> void:
	for column: Vector2i in plan:
		var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(floori(float(column.x)/TerrainEdits.CHUNK_COLUMNS),floori(float(column.y)/TerrainEdits.CHUNK_COLUMNS)))
		if not resident.has(key): continue
		if not into.has(key): into[key] = {}
		into[key][column] = plan[column]
