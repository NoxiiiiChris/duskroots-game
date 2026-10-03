extends SceneTree
## Grove check without a game start (forest composition, 2026-10-03): runs
## WorldPropScatter's real placement for a strip of chunks per biome (the
## biome given, no terrain, groves on whatever the world format) and writes
## the candidates as JSON for an overview picture
## (tools/blender_pixel/props/grove_overview.py renders them with the sprites).
## Usage: Godot --headless --path game --script res://tests/export_grove_scatter.gd -- [biome,biome,...] [--seed=<digits>]
## Writes artifacts/forest-composition/scatter_<biome>.json.

const DEFAULT_BIOMES := ["forest","grass"]
const DEFAULT_SEED := "4242"
## Chunks across and away per biome strip (16 m each).
const CHUNKS := Vector2i(5,3)
## The spawn clearing lies far away: none in the strip.
const NO_CLEARING := Vector3(-100000.0,0.0,-100000.0)

func _init() -> void:
	var biomes := PackedStringArray(DEFAULT_BIOMES)
	var seed_text := DEFAULT_SEED
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="): seed_text = arg.trim_prefix("--seed=")
		elif not arg.begins_with("--"): biomes = arg.split(",")
	var seed := WorldSeed.create(seed_text)
	var catalog := WorldPropCatalog.load_default()
	var directory := ProjectSettings.globalize_path("res://").path_join("../artifacts/forest-composition")
	DirAccess.make_dir_recursive_absolute(directory)
	for biome: String in biomes:
		var rows: Array[Dictionary] = []
		var counts := {}
		var at := func(_x: float, _z: float) -> String: return biome
		for cy in range(CHUNKS.y):
			for cx in range(CHUNKS.x):
				for candidate: Dictionary in WorldPropScatter.candidates(seed,catalog,ChunkCoord.create(cx,cy),NO_CLEARING,0.0,at,at,true):
					var layer := str(candidate.key).get_slice(":",0)
					rows.append({"id":candidate.prop.id,"x":candidate.x,"z":candidate.z,"flip":candidate.flip,"layer":layer,
						"category":candidate.prop.category})
					var count_key: String = layer+"/"+str(candidate.prop.category)
					counts[count_key] = int(counts.get(count_key,0))+1
		var file := FileAccess.open(directory.path_join("scatter_%s.json" % biome),FileAccess.WRITE)
		file.store_string(JSON.stringify({"biome":biome,"seed":seed_text,"metres":[CHUNKS.x*WorldPropScatter.CHUNK_METRES,CHUNKS.y*WorldPropScatter.CHUNK_METRES],"props":rows},"\t"))
		file.close()
		print("GROVES %s: %d props %s" % [biome,rows.size(),JSON.stringify(counts)])
	quit()
