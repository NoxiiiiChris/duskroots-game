extends SceneTree
## Caves (A4.8, user 2026-10-09), headless:
##   * layouts: the same seed, rift and tier give the same cave; every carved
##     cell is walked to from the arrival; the arrival and the way back lie on
##     the arrival hall's floor; no floor below the depth limit or outside
##     the edit limits; tiers grow in size and depth (easy: one storey, hard:
##     four, close to the depth limit).
##   * rift sites: the same world gives the same rifts; nearly every region
##     holds one, on dry ground away from the spawn; a wall rift hangs on
##     rock that rises over open ground; rifts near the spawn are easy, hard
##     ones stand far out; ids find their rifts again; no rift changes the
##     terrain (the generator's identity stays).
##   * memory: the raster covers the cave; where the figure stood is seen,
##     further off not, a mark never fades; it survives its file and refuses
##     a damaged file or another cave's; world deletion takes it along.

const SEEDS := ["1","2","3"]
## Caves checked per seed and tier.
const CAVES := 12
## The hard tier's deepest floor lies at least this deep (m).
const HARD_DEPTH := 42.0

## Regions checked round the spawn (half side) and the share that must
## hold a rift.
const RIFT_REGIONS := 9
const RIFT_SHARE := 0.9
## Rifts within this distance (m) of the origin get their clearings checked.
const CLEARING_SEARCH := 900.0

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_layouts()
	_rifts()
	_memory()
	print("CAVE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _layouts() -> void:
	var cells := [0.0,0.0,0.0]
	var depths := [0.0,0.0,0.0]
	var fallbacks := 0
	for text: String in SEEDS:
		var seed := WorldSeed.create(text)
		for tier in range(CaveLayout.TIER_COUNT):
			for index in range(CAVES):
				var id := "r.%d.%d" % [index,-index]
				var cave := CaveLayout.create(seed,id,tier)
				var label := "seed %s cave %s tier %d" % [text,id,tier]
				check(cave!=null,label+": a layout")
				if cave==null: continue
				if cave.attempt==CaveLayout.ATTEMPTS: fallbacks += 1
				var again := CaveLayout.create(seed,id,tier)
				check(again._levels==cave._levels and again.arrival==cave.arrival and again.exit_centre==cave.exit_centre,label+": the same cave again")
				check(cave.connected(),label+": every cell walked to")
				var deepest := CaveLayout.ENTRANCE_STEPS
				var inside := true
				for cell: Vector2i in cave._levels:
					deepest = mini(deepest,int(cave._levels[cell]))
					inside = inside and cave.bounds.has_point(cell)
				check(inside,label+": bounds hold every cell")
				check(deepest>=CaveLayout.ENTRANCE_STEPS-CaveLayout.DEPTH_STEPS and deepest>=TerrainEdits.MIN_HEIGHT,label+": depth limit")
				check(CaveLayout.ROCK_STEPS<=TerrainEdits.MAX_HEIGHT,label+": rock under the edit limit")
				for point: Vector2 in [cave.arrival,cave.exit_centre]:
					var at := Vector2i(floori(point.x/CaveLayout.CELL),floori(point.y/CaveLayout.CELL))
					check(cave.level(at.x,at.y)==int(cave.rooms[0].level),label+": arrival and way back on the hall's floor")
				check(cave.arrival.distance_to(cave.exit_centre)>=1.5,label+": the body arrives beside the way back")
				cells[tier] += cave._levels.size()
				depths[tier] = maxf(float(depths[tier]),CaveLayout.depth_metres(deepest))
				if tier==0: check(cave.storey_of(deepest)==0,label+": one storey")
	check(fallbacks==0,"no cave fell back to the plain hall (%d did)" % fallbacks)
	check(cells[0]<cells[1] and cells[1]<cells[2],"tiers grow in size: %s" % str(cells))
	check(depths[0]<depths[1] and depths[1]<depths[2],"tiers grow in depth: %s" % str(depths))
	check(depths[2]>=HARD_DEPTH,"a hard cave reaches deep: %.1f m" % float(depths[2]))
	print("cave cells per tier (sum of %d): %s, deepest (m): %s" % [SEEDS.size()*CAVES,str(cells),str(depths)])

func _rifts() -> void:
	var config := WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE)
	for text: String in SEEDS:
		var generator := TerracedWorldGenerator.create(WorldSeed.create(text),config)
		var other := TerracedWorldGenerator.create(WorldSeed.create(text),config)
		var field := TerracedWorldGenerator.Field.new(generator)
		var identity := generator.identity()
		var rifts := generator.rift_sites()
		var found := 0
		var tiers := [0,0,0]
		var mounts := {}
		for ry in range(-RIFT_REGIONS,RIFT_REGIONS+1):
			for rx in range(-RIFT_REGIONS,RIFT_REGIONS+1):
				var region := Vector2i(rx,ry)
				var rift := rifts.site(generator,region)
				var label := "seed %s rift %s" % [text,str(region)]
				check(rift==other.rift_sites().site(other,region),label+": the same rift again")
				if int(rift.kind)==TerrainRifts.NONE: continue
				found += 1
				tiers[int(rift.tier)] += 1
				mounts[rift.mount] = int(mounts.get(rift.mount,0))+1
				var centre: Vector2 = rift.centre
				var cell: Vector2i = rift.cell
				check(rifts.by_id(generator,rift.id)==rift and rifts.region_of(cell.x,cell.y)==region,label+": its id finds it in its region")
				check(TerrainRifts._open(field,cell),label+": dry level ground at its foot")
				check(TerracedWorldGenerator.from_spawn(centre)>=TerrainRifts.SPAWN_KEEP,label+": away from the spawn")
				check(str(rift.element) in TerrainRifts.ELEMENTS and int(rift.tier)>=0 and int(rift.tier)<CaveLayout.TIER_COUNT,label+": element and tier")
				if TerracedWorldGenerator.from_spawn(centre)<TerrainRifts.NEAR: check(int(rift.tier)==0,label+": easy near the spawn")
				if rift.mount==TerrainRifts.WALL:
					var normal: Vector3 = rift.normal
					var rock := cell-Vector2i(roundi(normal.x),roundi(normal.z))*2
					check(field.level(rock.x,rock.y)-field.level(cell.x,cell.y)>=TerrainRifts.WALL_STEPS,label+": a wall behind it")
					check(absf((rift.along as Vector3).dot(normal))<0.001,label+": its tear lies in the wall")
					check(normal.x+normal.z>0.0,label+": its wall faces the view")
				check(rifts.within(generator,centre,1.0).has(rift),label+": found from the ground")
		_clearings(text,generator)
		var regions := (RIFT_REGIONS*2+1)*(RIFT_REGIONS*2+1)
		check(float(found)/regions>=RIFT_SHARE,"seed %s: %d of %d regions hold a rift" % [text,found,regions])
		check(tiers[0]>0 and tiers[1]>0 and tiers[2]>0,"seed %s: every tier stands (%s)" % [text,str(tiers)])
		check(generator.identity()==identity,"seed %s: rifts leave the generator's identity" % text)
		print("seed %s rifts: %d of %d regions, tiers %s, mounts %s" % [text,found,regions,str(tiers),str(mounts)])

func _memory() -> void:
	var seed := WorldSeed.create("1")
	var layout := CaveLayout.create(seed,"r.2.3",1)
	var memory := CaveMemory.create(layout)
	var arrival := layout.arrival
	var low := Vector2(layout.bounds.position)*CaveLayout.CELL
	var high := Vector2(layout.bounds.end)*CaveLayout.CELL
	check(memory.origin.x<=low.x and memory.origin.y<=low.y and memory.origin+Vector2(memory.size)*CaveMemory.TEXEL_METRES>=high,"memory: the raster covers the cave")
	check(memory.seen_at(arrival)==0.0 and not memory.unsaved,"memory: nothing seen at first")
	check(memory.visit(arrival),"memory: the first visit marks")
	check(not memory.visit(arrival+Vector2(0.1,0.0)),"memory: no new mark within a stride")
	check(memory.seen_at(arrival)==1.0,"memory: seen where the figure stood")
	check(memory.seen_at(arrival+Vector2(CaveMemory.CORE_METRES-1.0,0.0))==1.0,"memory: seen in the glow's core")
	var rim := memory.seen_at(arrival+Vector2((CaveMemory.CORE_METRES+CaveMemory.REACH_METRES)*0.5,0.0))
	check(rim>0.0 and rim<1.0,"memory: thinning out toward the glow's reach")
	check(memory.seen_at(arrival+Vector2(CaveMemory.REACH_METRES+1.5,0.0))==0.0,"memory: unseen beyond the reach")
	memory.visit(arrival+Vector2(CaveMemory.REACH_METRES,0.0))
	check(memory.seen_at(arrival)==1.0,"memory: a mark never fades")
	check(not memory.visit(Vector2(1.0e6,1.0e6)),"memory: nothing remembered beyond the raster")
	check(memory.texture().get_size()==Vector2(memory.size) and not memory.stale,"memory: its texture is the raster")
	# The file.
	var bytes := memory.encode()
	var again := CaveMemory.create(layout)
	check(again.adopt(bytes) and again.seen==memory.seen and not again.unsaved,"memory: read back from its bytes")
	var damaged := bytes.duplicate()
	damaged.resize(bytes.size()-3)
	var fresh := CaveMemory.create(layout)
	check(not fresh.adopt(damaged) and not fresh.adopt(PackedByteArray()) and not fresh.adopt("DKCMxxxxxxxxxxxxxxxxxxxxxxxx".to_ascii_buffer()),"memory: damaged bytes refused")
	check(fresh.seen_at(arrival)==0.0,"memory: a refused file changes nothing")
	var other := CaveMemory.create(CaveLayout.create(seed,"r.5.-1",2))
	check(not other.adopt(bytes),"memory: another cave's memory refused")
	var folder := "user://test_cave_memory_%d/caves/r.2.3" % Time.get_ticks_usec()
	var written := memory.flush(folder)
	check(bool(written.ok) and not memory.unsaved and FileAccess.file_exists(folder+"/"+CaveMemory.FILE) and not FileAccess.file_exists(folder+"/"+CaveMemory.FILE+".tmp"),"memory: written to its folder")
	var loaded := CaveMemory.create(layout)
	loaded.load_folder(folder)
	check(loaded.seen==memory.seen,"memory: loaded from its folder")
	check(WorldCatalogue._only_caves(folder.get_base_dir()),"memory: world deletion knows its file")
	DirAccess.remove_absolute(folder+"/"+CaveMemory.FILE)
	DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(folder.get_base_dir())
	DirAccess.remove_absolute(folder.get_base_dir().get_base_dir())

## Nothing grows or stands on a tear: every chunk a rift reaches carries its
## clearing, chunks away from it none.
func _clearings(text: String, generator: TerracedWorldGenerator) -> void:
	var rifts := generator.rift_sites()
	var metres := generator.cell_metres()*TerrainRifts.CHUNK_CELLS
	for rift: Dictionary in rifts.within(generator,Vector2.ZERO,CLEARING_SEARCH):
		var centre: Vector2 = rift.centre
		var label := "seed %s rift %s" % [text,rift.id]
		var half := float((rift.size as Vector2).x)
		check(half+TerrainRifts.CLEAR_MARGIN<=TerrainRifts.CLEAR_REACH,label+": its clearing within the reach looked up")
		var home := ChunkCoord.create(floori(centre.x/metres),floori(centre.y/metres))
		var cleared := rifts.clearings(generator,home)
		check(TerrainRifts.clears(cleared,centre.x,centre.y) and TerrainRifts.clears(cleared,centre.x+half,centre.y),label+": its chunk keeps the tear clear")
		check(not TerrainRifts.clears(cleared,centre.x+half+1.0,centre.y),label+": the ground beside it stays covered")
		# The chunk its tear's end reaches into knows it too.
		var end := centre+Vector2(half,0.0)
		var beside := ChunkCoord.create(floori(end.x/metres),floori(end.y/metres))
		check(TerrainRifts.clears(rifts.clearings(generator,beside),end.x-0.1,end.y),label+": the next chunk knows it")
		check(rifts.clearings(generator,ChunkCoord.create(home.x+3,home.y)).is_empty(),label+": chunks away from it carry none")
