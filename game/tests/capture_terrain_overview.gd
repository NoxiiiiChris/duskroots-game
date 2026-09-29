extends SceneTree
## Terrain overview maps (A4.7 spike review tool, not a test): the
## generator's cells around a point as a top-down relief map per seed, plus
## relief statistics. Headless, no world, a few seconds per seed.
##   biome colour x hillshade; cliff edges dark (>= 1.5 m drop to a
##   neighbour), tall cliffs darker (>= 4 m); ramp cells orange; water blue.
## Usage: Godot --headless --path game --script res://tests/capture_terrain_overview.gd -- [seed,seed,...] [--cells=<n>] [--at=<x>,<z>]
## Writes artifacts/terrain-overview/seed_<seed>.png (2 px per 2 m cell) and
## seed_<seed>.txt.

const DEFAULT_SEEDS := ["1","2","3"]
const DEFAULT_CELLS := 320
const PIXELS_PER_CELL := 2
const COLOURS := {"grass":Color("6f9a4a"),"grove":Color("a3a24c"),"forest":Color("3f6b3a"),"stone":Color("8a8580"),
	"snow":Color("e8eef0"),"desert":Color("d8c48a"),"swamp":Color("5f6e3e"),"beach":Color("e2d3a0"),
	"water":Color("3c7fb0"),"ice":Color("b9dcea")}
const DEEP_WATER := Color("27587e")
const RAMP := Color("e0873a")
const CLIFF := Color("2a2622")
const TALL_CLIFF := Color("120e0c")
## Level drops (0.25 m steps) that count as a cliff and a tall cliff.
const CLIFF_STEPS := 6
const TALL_STEPS := 16
## Hillshade per step of slope toward the light (north-west).
const SHADE_PER_STEP := 0.045

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	var cells := DEFAULT_CELLS
	var centre := Vector2i.ZERO
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--cells="): cells = int(argument.get_slice("=",1))
		elif argument.begins_with("--at="):
			var parts := argument.get_slice("=",1).split(",")
			centre = Vector2i(floori(float(parts[0])/TerrainPresenter.CELL_METRES),floori(float(parts[1])/TerrainPresenter.CELL_METRES))
		elif not argument.begins_with("--"): seeds = argument.split(",")
	var directory := ProjectSettings.globalize_path("res://../artifacts/terrain-overview")
	DirAccess.make_dir_recursive_absolute(directory)
	var config := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)
	for seed_text: String in seeds:
		var generator := TerracedWorldGenerator.create(WorldSeed.create(seed_text),config,ChunkRuntimeCoordinator.WORLD)
		var field := TerracedWorldGenerator.Field.new(generator)
		var low := centre-Vector2i(cells/2,cells/2)
		var levels := {}
		var infos := {}
		for y in range(low.y-1,low.y+cells+1):
			for x in range(low.x-1,low.x+cells+1):
				var info := field.cell(x,y)
				infos[Vector2i(x,y)] = info
				levels[Vector2i(x,y)] = int(info.level)
		var image := Image.create(cells*PIXELS_PER_CELL,cells*PIXELS_PER_CELL,false,Image.FORMAT_RGB8)
		var counts := {}
		var cliff_cells := 0
		var tall_cells := 0
		var ramp_cells := 0
		var top := 0
		for y in range(cells):
			for x in range(cells):
				var at := low+Vector2i(x,y)
				var info: Dictionary = infos[at]
				var level: int = levels[at]
				top = maxi(top,level)
				counts[info.biome] = int(counts.get(info.biome,0))+1
				var colour: Color = DEEP_WATER if info.kind=="water_deep" else COLOURS.get(info.biome,Color.MAGENTA)
				var slope: int = int(levels[at+Vector2i(-1,0)])-int(levels[at+Vector2i(1,0)])+int(levels[at+Vector2i(0,-1)])-int(levels[at+Vector2i(0,1)])
				colour = colour*clampf(1.0-float(slope)*SHADE_PER_STEP,0.55,1.35)
				var drop := 0
				for side: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
					drop = maxi(drop,level-int(levels[at+side]))
				if info.kind=="ramp":
					colour = RAMP
					ramp_cells += 1
				elif drop>=TALL_STEPS:
					colour = TALL_CLIFF
					tall_cells += 1
				elif drop>=CLIFF_STEPS:
					colour = CLIFF
					cliff_cells += 1
				image.fill_rect(Rect2i(x*PIXELS_PER_CELL,y*PIXELS_PER_CELL,PIXELS_PER_CELL,PIXELS_PER_CELL),Color(colour,1.0))
		var base: String = directory+"/seed_"+seed_text
		image.save_png(base+".png")
		var total := float(cells*cells)
		var lines := ["Terrain v6 overview seed %s: %d x %d cells (%d m) around cell %s" % [seed_text,cells,cells,cells*2,centre],
			"highest %.2f m; cliff edge cells %.1f %% (tall >= 4 m %.1f %%); ramp cells %.2f %%" % [top*TerracedWorldGenerator.STEP_METRES,
				100.0*cliff_cells/total,100.0*tall_cells/total,100.0*ramp_cells/total]]
		var biomes := counts.keys()
		biomes.sort()
		for biome: String in biomes: lines.append("  %-7s %5.1f %%" % [biome,100.0*int(counts[biome])/total])
		var file := FileAccess.open(base+".txt",FileAccess.WRITE)
		file.store_string("\n".join(lines)+"\n")
		print("\n".join(lines))
	quit(0)
