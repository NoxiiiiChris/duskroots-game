extends SceneTree
## Terrain relief maps (review tool, not a test): the generator's cells as
## top-down relief maps. Headless, no world.
##   biome colour x hillshade, brighter with height; cliff edges dark
##   (>= 1.5 m drop to a neighbour), tall cliffs darker (>= 4 m); water blue,
##   streams light blue, lava orange.
## Modes:
##   area (default): one map per seed around --at, plus relief statistics.
##   --mode=massifs: per seed the mountain nearest the origin in each climate
##     (cold, mild forest, mild grass, desert, swamp), one map each.
##   --mode=forms: per seed the first depth forms (TerrainDepths) of each kind
##     and variant round the origin, one close map each; ground and beds
##     below the form's site darken with their depth.
## --relief colours the ground by its height instead of its biome.
## Usage: Godot --headless --path game --script res://tests/capture_terrain_overview.gd -- [seed,seed,...] [--mode=<mode>] [--relief] [--out=<name>] [--cells=<n>] [--at=<x>,<z>]
## Writes artifacts/terrain-overview/<out>/seed_<seed>[_<name>].png and, in
## the area mode, seed_<seed>.txt.

const DEFAULT_SEEDS := ["1","2","3"]
const DEFAULT_CELLS := 320
const PIXELS_PER_CELL := 2
const COLOURS := {"grass":Color("6f9a4a"),"grove":Color("a3a24c"),"forest":Color("3f6b3a"),"stone":Color("8a8580"),
	"snow":Color("e8eef0"),"desert":Color("d8c48a"),"swamp":Color("5f6e3e"),"beach":Color("e2d3a0"),
	"water":Color("3c7fb0"),"ice":Color("b9dcea"),"ash":Color("4a3f3d")}
## --relief: the ground's colour from the lakes' level up to RELIEF_TOP (m).
const RELIEF_RAMP := [Color("5f8f4f"),Color("a8b070"),Color("b89a6a"),Color("8f7a6a"),Color("b8b4b0"),Color("f4f4f4")]
const RELIEF_TOP := 36.0
const DEEP_WATER := Color("27587e")
const STREAM := Color("6fb4dc")
const LAVA := Color("f08a2a")
const CLIFF := Color("2a2622")
const TALL_CLIFF := Color("120e0c")
## Level drops (0.25 m steps) that count as a cliff and a tall cliff.
const CLIFF_STEPS := 6
const TALL_STEPS := 16
## Hillshade per step of slope toward the light (north-west), its limits, and
## the brightness from the lowest to the highest ground of the edit range.
const SHADE_PER_STEP := 0.045
const SHADE_RANGE := Vector2(0.55,1.35)
const HEIGHT_TINT := Vector2(0.82,1.2)
## Massif maps: cells per side and pixels per cell; mountain sites are the
## peaks of the mountain mask's noise on a grid of STRIDE cells (the highest
## within PEAK_WINDOW grid points) within REACH grid points of the origin, at
## least MASK_PEAK high and SPACING cells apart.
const MASSIF_CELLS := 384
const MASSIF_PIXELS := 2
const STRIDE := 24
const REACH := 110
const MASK_PEAK := 0.4
const PEAK_WINDOW := 4
const SPACING := 400
const CLIMATES := ["cold","forest","grass","desert","swamp"]
## Climates of a mountain site (temperature and moisture noise at it).
const HOT := 0.22
const DRY := -0.05
const WET := 0.3
const COLD := -0.3
const DAMP := 0.08
## Form maps: regions round the origin's, maps per kind and style, and cells
## per side and pixels per cell for gorges and for round forms.
const FORM_REGIONS := 6
const FORMS_EACH := 3
const GORGE_MAP := Vector2i(80,4)
const ROUND_MAP := Vector2i(40,8)
## Form maps: the colour of the deepest ground (TerrainDepths.MAX_DEPTH_STEPS
## below the site) and how far the ground turns to it.
const DEPTH_COLOUR := Color("1c1410")
const DEPTH_TINT := 0.8
## _map without a site level to tint depths from.
const NO_DATUM := 2147483647

var _relief := false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seeds: Array = DEFAULT_SEEDS
	var cells := DEFAULT_CELLS
	var centre := Vector2i.ZERO
	var mode := "area"
	var out := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--cells="): cells = int(argument.get_slice("=",1))
		elif argument.begins_with("--mode="): mode = argument.get_slice("=",1)
		elif argument=="--relief": _relief = true
		elif argument.begins_with("--out="): out = "/"+argument.get_slice("=",1)
		elif argument.begins_with("--at="):
			var parts := argument.get_slice("=",1).split(",")
			centre = Vector2i(floori(float(parts[0])/TerrainPresenter.CELL_METRES),floori(float(parts[1])/TerrainPresenter.CELL_METRES))
		elif not argument.begins_with("--"): seeds = argument.split(",")
	var directory := ProjectSettings.globalize_path("res://../artifacts/terrain-overview"+out)
	DirAccess.make_dir_recursive_absolute(directory)
	var config := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)
	for seed_text: String in seeds:
		var generator := TerracedWorldGenerator.create(WorldSeed.create(seed_text),config,ChunkRuntimeCoordinator.WORLD)
		var base: String = directory+"/seed_"+seed_text
		match mode:
			"massifs": _massifs(generator,base)
			"forms": _forms(generator,base)
			_: _area(generator,seed_text,centre,cells,base)
	quit(0)

func _area(generator: TerracedWorldGenerator, seed_text: String, centre: Vector2i, cells: int, base: String) -> void:
	var stats := {}
	_map(generator,centre,cells,PIXELS_PER_CELL,stats,NO_DATUM).save_png(base+".png")
	var total := float(cells*cells)
	var lines := ["Terrain overview seed %s: %d x %d cells (%d m) around cell %s" % [seed_text,cells,cells,cells*2,centre],
		"highest %.2f m; cliff edge cells %.1f %% (tall >= 4 m %.1f %%)" % [int(stats.top)*TerracedWorldGenerator.STEP_METRES,
			100.0*int(stats.cliffs)/total,100.0*int(stats.tall)/total]]
	var biomes: Array = (stats.biomes as Dictionary).keys()
	biomes.sort()
	for biome: String in biomes: lines.append("  %-7s %5.1f %%" % [biome,100.0*int(stats.biomes[biome])/total])
	var file := FileAccess.open(base+".txt",FileAccess.WRITE)
	file.store_string("\n".join(lines)+"\n")
	print("\n".join(lines))

## The mountain nearest the origin per climate.
func _massifs(generator: TerracedWorldGenerator, base: String) -> void:
	var field := TerracedWorldGenerator.Field.new(generator)
	var values := {}
	for gy in range(-REACH-PEAK_WINDOW,REACH+PEAK_WINDOW+1):
		for gx in range(-REACH-PEAK_WINDOW,REACH+PEAK_WINDOW+1):
			var at := TerrainRelief.point(field,gx*STRIDE,gy*STRIDE)
			values[Vector2i(gx,gy)] = field.mountain_mask.get_noise_2d(at.x,at.y)+field.continent.get_noise_2d(at.x,at.y)*TerrainRelief.MASK_CONTINENT
	var sites := {}
	for gy in range(-REACH,REACH+1):
		for gx in range(-REACH,REACH+1):
			var key := Vector2i(gx,gy)
			var own: float = values[key]
			if own<MASK_PEAK: continue
			var peak := true
			for dy in range(-PEAK_WINDOW,PEAK_WINDOW+1):
				for dx in range(-PEAK_WINDOW,PEAK_WINDOW+1):
					if float(values[key+Vector2i(dx,dy)])>own: peak = false
			if not peak: continue
			var at := TerrainRelief.point(field,gx*STRIDE,gy*STRIDE)
			var heat := field.temperature.get_noise_2d(at.x,at.y)
			var wet := field.moisture.get_noise_2d(at.x,at.y)
			var climate := "desert" if heat>HOT and wet<DRY else "swamp" if wet>WET else "cold" if heat<COLD else "forest" if wet>DAMP else "grass"
			if not sites.has(climate): sites[climate] = []
			(sites[climate] as Array).append(key*STRIDE)
	var taken: Array[Vector2i] = []
	for climate: String in CLIMATES:
		var found: Array = sites.get(climate,[])
		found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared()<b.length_squared())
		var centre := Vector2i.MAX
		for site: Vector2i in found:
			if taken.all(func(other: Vector2i) -> bool: return maxi(absi(other.x-site.x),absi(other.y-site.y))>=SPACING):
				centre = site
				break
		if centre==Vector2i.MAX: continue
		taken.append(centre)
		var stats := {}
		_map(generator,centre,MASSIF_CELLS,MASSIF_PIXELS,stats,NO_DATUM).save_png("%s_%s.png" % [base,climate])
		print("%s_%s: cell %s, highest %.1f m, cliff cells %.1f %% (tall %.1f %%)" % [base.get_file(),climate,centre,
			int(stats.top)*TerracedWorldGenerator.STEP_METRES,100.0*int(stats.cliffs)/(MASSIF_CELLS*MASSIF_CELLS),100.0*int(stats.tall)/(MASSIF_CELLS*MASSIF_CELLS)])

## The first depth forms of each kind and style round the origin.
func _forms(generator: TerracedWorldGenerator, base: String) -> void:
	var depths := generator.depth_sites()
	var counts := {}
	for ring in range(FORM_REGIONS+1):
		for ry in range(-ring,ring+1):
			for rx in range(-ring,ring+1):
				if maxi(absi(rx),absi(ry))!=ring: continue
				var form := depths.site(generator,Vector2i(rx,ry))
				if int(form.kind)==TerrainDepths.NONE: continue
				var name := TerrainDepths.name_of(form)
				var count := int(counts.get(name,0))
				counts[name] = count+1
				if count>=FORMS_EACH: continue
				var size := GORGE_MAP if int(form.kind)==TerrainDepths.GORGE else ROUND_MAP
				var centre: Vector2 = form.centre
				_map(generator,Vector2i(floori(centre.x/generator.cell_metres()),floori(centre.y/generator.cell_metres())),size.x,size.y,{},int(form.base)).save_png("%s_%s_%d.png" % [base,name,count])
	print("%s forms in %d regions: %s" % [base.get_file(),(FORM_REGIONS*2+1)*(FORM_REGIONS*2+1),counts])

## The map of `cells` x `cells` cells round `centre`; `stats` takes the
## highest level (top), the cliff and tall cliff cells and the cells per
## biome (biomes). Ground and beds below `datum` (steps; NO_DATUM: none)
## darken with their depth.
func _map(generator: TerracedWorldGenerator, centre: Vector2i, cells: int, pixels: int, stats: Dictionary, datum: int) -> Image:
	var field := TerracedWorldGenerator.Field.new(generator)
	var low := centre-Vector2i(cells/2,cells/2)
	var levels := {}
	var infos := {}
	for y in range(low.y-1,low.y+cells+1):
		for x in range(low.x-1,low.x+cells+1):
			var info := field.cell(x,y)
			infos[Vector2i(x,y)] = info
			levels[Vector2i(x,y)] = int(info.level)
	var image := Image.create(cells*pixels,cells*pixels,false,Image.FORMAT_RGB8)
	var counts := {}
	var cliff_cells := 0
	var tall_cells := 0
	var top := 0
	for y in range(cells):
		for x in range(cells):
			var at := low+Vector2i(x,y)
			var info: Dictionary = infos[at]
			var level: int = levels[at]
			top = maxi(top,level)
			counts[info.biome] = int(counts.get(info.biome,0))+1
			var colour: Color = DEEP_WATER if info.kind=="water_deep" else COLOURS.get(info.biome,Color.MAGENTA)
			if _relief and info.kind=="ground":
				var rung := clampf(level*TerracedWorldGenerator.STEP_METRES/RELIEF_TOP,0.0,1.0)*(RELIEF_RAMP.size()-1)
				colour = (RELIEF_RAMP[floori(rung)] as Color).lerp(RELIEF_RAMP[mini(floori(rung)+1,RELIEF_RAMP.size()-1)],rung-floorf(rung))
			if info.has("lava"): colour = LAVA
			elif info.has("stream") and info.kind=="ground": colour = STREAM
			var slope: int = int(levels[at+Vector2i(-1,0)])-int(levels[at+Vector2i(1,0)])+int(levels[at+Vector2i(0,-1)])-int(levels[at+Vector2i(0,1)])
			colour = colour*clampf(1.0-float(slope)*SHADE_PER_STEP,SHADE_RANGE.x,SHADE_RANGE.y)
			if datum!=NO_DATUM: colour = colour.lerp(DEPTH_COLOUR,sqrt(clampf(float(datum-level)/TerrainDepths.MAX_DEPTH_STEPS,0.0,1.0))*DEPTH_TINT)
			elif not _relief: colour = colour*lerpf(HEIGHT_TINT.x,HEIGHT_TINT.y,inverse_lerp(TerrainEdits.MIN_HEIGHT,TerrainEdits.MAX_HEIGHT,level))
			var drop := 0
			for side: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
				drop = maxi(drop,level-int(levels[at+side]))
			if drop>=TALL_STEPS:
				colour = TALL_CLIFF
				tall_cells += 1
			elif drop>=CLIFF_STEPS:
				colour = CLIFF
				cliff_cells += 1
			image.fill_rect(Rect2i(x*pixels,y*pixels,pixels,pixels),Color(colour,1.0))
	stats.top = top
	stats.cliffs = cliff_cells
	stats.tall = tall_cells
	stats.biomes = counts
	return image
