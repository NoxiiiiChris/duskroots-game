extends SceneTree
## Water plant overview without a game start (water plants, 2026-10-08): runs
## WorldWaterPlants' real placement on the generator's natural terrain and
## writes the plants of an area with a raster of its ground and water as
## JSON (tools/blender_pixel/props/water_overview.py draws it with the
## sprites, for the user's density review).
## Usage: Godot --headless --path game --script res://tests/export_water_plants.gd -- [--seed=<digits>] [--at=<x>,<z>] [--size=<w>,<d>] [--tag=<name>] [--scan=<chunks>]
## --at: the area's low corner (m), --size: its width and depth (m).
## --scan: instead of an area, prints the wet chunks within that many chunks
## of the origin with their plants per kind of water (to choose a place).
## Writes artifacts/water-plants/plants_<tag>.json.

const DEFAULT_SEED := "1"
const DEFAULT_SIZE := Vector2(64.0,40.0)
## Raster flags of a column.
const FROZEN := 1
const BROOK := 2
const POND := 4
const SPECIAL := 8

func _init() -> void:
	var seed_text := DEFAULT_SEED
	var at := Vector2.ZERO
	var size := DEFAULT_SIZE
	var tag := ""
	var scan := 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="): seed_text = arg.trim_prefix("--seed=")
		elif arg.begins_with("--at="): at = _pair(arg.trim_prefix("--at="))
		elif arg.begins_with("--size="): size = _pair(arg.trim_prefix("--size="))
		elif arg.begins_with("--tag="): tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--scan="): scan = int(arg.trim_prefix("--scan="))
	var generator := TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var field := TerracedWorldGenerator.Field.new(generator)
	var plants := WorldWaterPlants.create(WorldSeed.create(seed_text),WorldPropCatalog.load_default(),field,TerrainNaturalField.create(generator))
	if plants==null:
		push_error("no water plants in the catalogue")
		quit(1)
		return
	if scan>0: _scan(plants,scan)
	else: _export(plants,seed_text,at,size,tag if not tag.is_empty() else "%s_%d_%d" % [seed_text,roundi(at.x),roundi(at.y)])
	quit()

static func _pair(text: String) -> Vector2:
	var parts := text.split(",")
	return Vector2(float(parts[0]),float(parts[1])) if parts.size()==2 else Vector2.ZERO

func _scan(plants: WorldWaterPlants, radius: int) -> void:
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var coord := ChunkCoord.create(x,y)
			var found := plants.candidates(coord)
			if found.is_empty(): continue
			var kinds := {}
			for candidate: Dictionary in found:
				var kind: String = str(candidate.water.kind)+("*" if candidate.water.special else "")+("/ice" if candidate.water.frozen else "")
				kinds[kind] = int(kinds.get(kind,0))+1
			print("WET %d,%d (%d m, %d m) %s: %d %s" % [x,y,x*16,y*16,candidates_biome(found),found.size(),JSON.stringify(kinds)])

static func candidates_biome(found: Array[Dictionary]) -> String:
	return str(found[0].biome)

func _export(plants: WorldWaterPlants, seed_text: String, at: Vector2, size: Vector2, tag: String) -> void:
	var rows: Array[Dictionary] = []
	var low := ChunkCoord.create(floori(at.x/WorldPropScatter.CHUNK_METRES),floori(at.y/WorldPropScatter.CHUNK_METRES))
	var high := ChunkCoord.create(floori((at.x+size.x)/WorldPropScatter.CHUNK_METRES),floori((at.y+size.y)/WorldPropScatter.CHUNK_METRES))
	var ponds: Array[Dictionary] = []
	for cy in range(low.y,high.y+1):
		for cx in range(low.x,high.x+1):
			var coord := ChunkCoord.create(cx,cy)
			ponds.append_array(plants.ponds_of(coord))
			for candidate: Dictionary in plants.candidates(coord):
				if not Rect2(at,size).has_point(Vector2(candidate.x,candidate.z)): continue
				rows.append({"id":candidate.prop.id,"x":candidate.x-at.x,"z":candidate.z-at.y,"habitat":candidate.habitat,
					"kind":candidate.water.kind,"depth":candidate.water.depth})
	# The ground: per 0.5 m column [level (steps), water level (steps) or null, flags, climate].
	var columns := []
	var metres := TerrainEdits.COLUMN_METRES
	for row in range(roundi(size.y/metres)):
		var line := []
		for index in range(roundi(size.x/metres)):
			var point := at+(Vector2(index,row)+Vector2(0.5,0.5))*metres
			var column := TerrainEdits.column_at(point.x,point.y)
			var natural := plants.natural.column(column)
			var water := plants.spot(point.x,point.y,ponds)
			var cell := Vector2i(floori(point.x/plants.field.metres),floori(point.y/plants.field.metres))
			var flags := 0
			if not water.is_empty():
				if water.frozen: flags |= FROZEN
				if water.kind=="brook": flags |= BROOK
				if water.kind=="pond": flags |= POND
				if water.special: flags |= SPECIAL
			line.append([natural.x,natural.y if natural.y!=TerrainEdits.NO_WATER else null,flags,plants.field.climate(cell.x,cell.y)])
		columns.append(line)
	var directory := ProjectSettings.globalize_path("res://").path_join("../artifacts/water-plants")
	DirAccess.make_dir_recursive_absolute(directory)
	var file := FileAccess.open(directory.path_join("plants_%s.json" % tag),FileAccess.WRITE)
	file.store_string(JSON.stringify({"seed":seed_text,"at":[at.x,at.y],"metres":[size.x,size.y],"column_m":metres,"step_m":TerrainEdits.STEP_METRES,
		"columns":columns,"plants":rows}))
	file.close()
	var counts := {}
	for row: Dictionary in rows: counts[row.habitat] = int(counts.get(row.habitat,0))+1
	print("WATER PLANTS %s: %d plants %s" % [tag,rows.size(),JSON.stringify(counts)])
