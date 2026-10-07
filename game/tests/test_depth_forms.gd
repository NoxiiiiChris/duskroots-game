extends SceneTree
## Depth forms (A4.8 exit criterion, user 2026-09-30: "headless form
## tests"), on the generator's data only: a seed gives the same forms every
## time; they come about one per 150-250 m, in every climate that holds
## them; no form cuts deeper than 16 m; the spawn is clear of them; every
## gorge (its whole floor, a side arm too), every crater (through its
## gully) and every spiral sinkhole (down its ledge) is walked in and out;
## and every variant shows on the test seeds.

const SEEDS := ["1","2","3"]
## Regions judged per seed: a square of this radius round the spawn's.
const REGIONS := 6
## Mean distance (m) between forms: over all regions, and at most per
## climate (regions by the climate at their first site try; climates with
## fewer than CLIMATE_REGIONS regions on the seeds are not judged).
const SPACING := Vector2(150.0,250.0)
const CLIMATE_SPACING := 300.0
const CLIMATE_REGIONS := 20
## A step of at most CLIMB_STEPS between two cells is walked (a jump); a
## form's way out is searched this far (m) beyond its reach.
const CLIMB_STEPS := 4
const BEYOND := 8.0
## The forms the seeds must show (TerrainDepths.name_of).
const NAMES := ["gorge","canyon","lane","channel","crater_bowl","crater_terraced","crater_pan","sinkhole_shaft","sinkhole_spiral","lake_closed","lake_outflow"]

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
	var names := {}
	# climate -> Vector2i(regions, regions with a form)
	var climates := {}
	for seed_text: String in SEEDS:
		var generator := _generator(seed_text)
		var other := _generator(seed_text)
		var field := TerracedWorldGenerator.Field.new(generator)
		var depths := generator.depth_sites()
		var salt := generator.world_salt(TerrainDepths.SALT)
		var metres := generator.cell_metres()
		var home := depths.region_of(floori(TerracedWorldGenerator.SPAWN.x/metres),floori(TerracedWorldGenerator.SPAWN.z/metres))
		var forms := 0
		var regions := 0
		var differ := 0
		var deepest := 0
		var crowding := 0
		var stuck := []
		for ry in range(home.y-REGIONS,home.y+REGIONS+1):
			for rx in range(home.x-REGIONS,home.x+REGIONS+1):
				var region := Vector2i(rx,ry)
				var form := depths.site(generator,region)
				var twin := other.depth_sites().site(other,region)
				if int(form.kind)!=int(twin.kind) or (int(form.kind)!=TerrainDepths.NONE and (form.centre!=twin.centre or form.reach!=twin.reach)): differ += 1
				regions += 1
				var first := TerrainDepths.try_cell(region,0,salt)
				var climate := field.climate(first.x,first.y)
				var tally: Vector2i = climates.get(climate,Vector2i.ZERO)
				climates[climate] = tally+Vector2i(1,0 if int(form.kind)==TerrainDepths.NONE else 1)
				if int(form.kind)==TerrainDepths.NONE: continue
				forms += 1
				var name := TerrainDepths.name_of(form)
				names[name] = int(names.get(name,0))+1
				if TerracedWorldGenerator.from_spawn(form.centre)-float(form.reach)<TerrainSites.SPAWN_CLEAR: crowding += 1
				deepest = maxi(deepest,_deepest(field,form))
				if not _walked(field,form): stuck.append("%s at %s" % [name,form.centre])
		var spacing := TerrainDepths.REGION_CELLS*metres/sqrt(maxf(float(forms)/float(regions),0.001))
		check(differ==0,"Seed %s: a second generator gives the same forms (%d differ)" % [seed_text,differ])
		check(spacing>=SPACING.x and spacing<=SPACING.y,"Seed %s: a form about every %.0f-%.0f m (%d forms in %d regions: every %.0f m)" % [seed_text,SPACING.x,SPACING.y,forms,regions,spacing])
		check(deepest<=TerrainDepths.MAX_DEPTH_STEPS,"Seed %s: no form cuts deeper than %.0f m (deepest %.2f m)" % [seed_text,TerrainDepths.MAX_DEPTH_METRES,deepest*TerracedWorldGenerator.STEP_METRES])
		check(crowding==0,"Seed %s: the spawn is clear of forms (%d within %.0f m)" % [seed_text,crowding,TerrainSites.SPAWN_CLEAR])
		check(stuck.is_empty(),"Seed %s: every gorge, crater and spiral sinkhole is walked in and out (%d are not: %s)" % [seed_text,stuck.size(),", ".join(stuck.slice(0,4))])
	for climate: String in TerrainDepths.BIOME_FORMS:
		var tally: Vector2i = climates.get(climate,Vector2i.ZERO)
		if tally.x<CLIMATE_REGIONS: continue
		var spacing := TerrainDepths.REGION_CELLS*_generator(SEEDS[0]).cell_metres()/sqrt(maxf(float(tally.y)/float(tally.x),0.001))
		check(spacing<=CLIMATE_SPACING,"Climate %s: a form at most every %.0f m (%d forms in %d regions: every %.0f m)" % [climate,CLIMATE_SPACING,tally.y,tally.x,spacing])
	for name: String in NAMES: check(names.has(name),"The seeds show the form %s" % name)
	print("DEPTH FORMS: forms %s; regions and forms per climate %s" % [names,climates])
	print("DEPTH FORM TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _generator(seed_text: String) -> TerracedWorldGenerator:
	return TerracedWorldGenerator.create(WorldSeed.create(seed_text),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)

## The cells whose centre lies within `reach` m of a form's centre.
static func _cells(field: TerracedWorldGenerator.Field, form: Dictionary, reach: float) -> Array[Vector2i]:
	var centre: Vector2 = form.centre
	var result: Array[Vector2i] = []
	for y in range(floori((centre.y-reach)/field.metres),floori((centre.y+reach)/field.metres)+1):
		for x in range(floori((centre.x-reach)/field.metres),floori((centre.x+reach)/field.metres)+1):
			if ((Vector2(x,y)+Vector2(0.5,0.5))*field.metres).distance_to(centre)<=reach: result.append(Vector2i(x,y))
	return result

## The deepest cut (steps) of the forms within a form's reach.
static func _deepest(field: TerracedWorldGenerator.Field, form: Dictionary) -> int:
	var result := 0
	for cell: Vector2i in _cells(field,form,float(form.reach)): result = maxi(result,field.base_level(cell.x,cell.y)-field.terrain_level(cell.x,cell.y))
	return result

## The height (steps) a body moves at over a cell: its ground, or its
## water's surface.
static func _height(field: TerracedWorldGenerator.Field, cell: Vector2i) -> int:
	return field.water_table(cell.x,cell.y) if field.is_water(cell.x,cell.y) else field.terrain_level(cell.x,cell.y)

## Whether a form is walked in and out: from its floor (a gorge's middle, a
## round form's centre) a body reaches ground the forms left as it was, by
## steps of at most CLIMB_STEPS, and on the way every cell of a gorge's
## floor line (its side arm's too). Shaft sinkholes and mountain lakes are
## not judged.
static func _walked(field: TerracedWorldGenerator.Field, form: Dictionary) -> bool:
	var kind := int(form.kind)
	if kind==TerrainDepths.LAKE or (kind==TerrainDepths.SINKHOLE and (form.spiral as PackedFloat32Array).is_empty()): return true
	var metres := field.metres
	var centre: Vector2 = form.centre
	var floor: Array[Vector2i] = []
	if kind==TerrainDepths.GORGE:
		for arm: Dictionary in [form,form.branch]:
			if arm.is_empty(): continue
			var lengths: PackedFloat32Array = arm.lengths
			for k in range((arm.floors as PackedInt32Array).size()):
				var point := TerrainDepthGorge.along(arm.points,lengths,minf(float(k)*float(arm.sample),lengths[-1]))
				floor.append(Vector2i(floori(point.x/metres),floori(point.y/metres)))
	else: floor.append(Vector2i(floori(centre.x/metres),floori(centre.y/metres)))
	var area := {}
	for cell: Vector2i in _cells(field,form,float(form.reach)+BEYOND): area[cell] = true
	var start: Vector2i = floor[floor.size()/2] if kind==TerrainDepths.GORGE else floor[0]
	var seen := {start:true}
	var queue: Array[Vector2i] = [start]
	var out := false
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		var own := _height(field,at)
		if not field.is_water(at.x,at.y) and field.terrain_level(at.x,at.y)==field.base_level(at.x,at.y): out = true
		for dir: Vector2i in TerracedWorldGenerator.DIRS.values():
			var next := at+dir
			if seen.has(next) or not area.has(next) or absi(_height(field,next)-own)>CLIMB_STEPS: continue
			seen[next] = true
			queue.append(next)
	for cell: Vector2i in floor:
		if not seen.has(cell): return false
	return out
