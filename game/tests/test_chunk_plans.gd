extends SceneTree
## What a chunk brings from its generation task (performance clean-up,
## 2026-10-11):
##   * the scatter's plan (WorldPropPlan): planning a chunk as if all its
##     ground were open and dropping what stands on closed ground afterwards
##     places the same props in the same order as planning it with the live
##     biome, for any pattern of open ground, with and without a clearing;
##     on a running world the planned chunks give exactly the props the old
##     way gives, and the plan really is the larger set; the plan carries the
##     ruin pieces and sites a search on the spot finds;
##   * the catalogue's kind pools are built when it is parsed (workers read
##     them): a pick equals the pick from a pool built on the spot, and a
##     kind nothing belongs to adds no pool;
##   * the shadow walls: a chunk admitted with the walls of another step
##     than the current one gets its own (TerrainShadowField.admitted).

const CaptureStart := preload("res://tests/capture_start.gd")
const SEED := "4242"
## The chunks compared on data alone, round the origin (16 m each).
const REACH := 3
const BIOMES := ["forest","grass","swamp"]
## Metres across of a stripe of the mixed-biome cases.
const STRIPE_METRES := 24.0
## A stripe of the spacing rule's water (no candidate there for a neighbour).
const WATER_METRES := 40.0
const WATER_SHARE := 0.2
## Share of the 2 m cells that are open ground in the made-up worlds.
const OPEN_SHARES := [0.0,0.35,0.8,1.0]
const CLEARINGS := [[Vector3(-100000.0,0.0,-100000.0),0.0],[Vector3(8.0,0.0,8.0),6.0],[Vector3(-20.0,0.0,30.0),9.0]]
const ROLLS := [0,1,7,1234,99991,268435455]
## Ruin centres are looked for this far round the origin (m), and at most
## this many are tried for a site that found its ground.
const RUIN_SEARCH := 1500.0
const RUIN_TRIES := 12
const IDLE_MSEC := 180000
const SETTLE_FRAMES := 30

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

## Whether two candidate lists are the same element for element, in order:
## every field to the last bit, and the very prop of the catalogue.
func _same(one: Array, other: Array) -> bool:
	if one.size()!=other.size(): return false
	for index in range(one.size()):
		var a: Dictionary = one[index]
		var b: Dictionary = other[index]
		if a.size()!=b.size() or not is_same(a.prop,b.prop): return false
		for field: String in a:
			if field=="prop": continue
			if not b.has(field) or typeof(a[field])!=typeof(b[field]) or a[field]!=b[field]: return false
	return true

## The ruins round a rolled ruin site of seed 1: the plan carries the pieces
## and sites a search on the spot finds (another field, the spots' cache
## emptied in between).
func _ruins_on_data() -> void:
	var seed := WorldSeed.create("1")
	var catalog := WorldPropCatalog.load_default()
	var generator := TerracedWorldGenerator.create(seed,WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var planner := WorldPropPlan.create(seed,catalog,generator)
	var field := TerracedWorldGenerator.Field.new(generator)
	var site := {}
	var tried := 0
	for centre: Vector2 in RuinSites._centres(generator,Rect2(-RUIN_SEARCH,-RUIN_SEARCH,2.0*RUIN_SEARCH,2.0*RUIN_SEARCH)):
		if tried>=RUIN_TRIES: break
		tried += 1
		site = RuinSites.site_at(seed,field,catalog,centre)
		if not site.is_empty(): break
	check(not site.is_empty(),"a ruin site stands within reach of the origin (%d centres tried)" % tried)
	if site.is_empty(): return
	var home := ChunkRuntimeCoordinator.coord_for_position(Vector3(site.at.x,0.0,site.at.y))
	var same := true
	var pieces := 0
	var sites := 0
	for dy in range(-1,2):
		for dx in range(-1,2):
			var coord := ChunkCoord.create(home.x+dx,home.y+dy)
			var plan := planner.plan(coord,generator.cells_around(coord,0))
			RuinSites._memo.clear()
			var other := TerracedWorldGenerator.Field.new(generator)
			var found := RuinSites.pieces(seed,other,catalog,coord,RuinSites.PIECE_CLEAR+RuinSites.TREE_CROWN)
			var centres := RuinSites.sites_near(seed,other,catalog,coord)
			same = same and _same(plan[WorldPropPlan.RUINS],found) and plan[WorldPropPlan.SITES]==centres
			pieces += found.size()
			sites += centres.size()
	check(same,"a chunk's plan carries the ruin pieces and sites a search on the spot finds")
	check(pieces>0 and sites>0,"ruins stand round the site (%d pieces, %d site entries)" % [pieces,sites])

## Whether the 2 m cell of (x, z) is open in a made-up world of `share`.
static func _open(x: float, z: float, share: float) -> bool:
	var cx := floori(x/2.0)
	var cz := floori(z/2.0)
	return float(posmod(cx*73856093^cz*19349663,1000))<share*1000.0

func _plans_on_data() -> void:
	var seed := WorldSeed.create(SEED)
	var catalog := WorldPropCatalog.load_default()
	var coords: Array[ChunkCoord] = []
	for cy in range(-REACH,REACH+1):
		for cx in range(-REACH,REACH+1):
			coords.append(ChunkCoord.create(cx,cy))
	var grounds := {}
	for biome: String in BIOMES:
		grounds[biome] = func(_x: float, _z: float) -> String: return biome
	grounds["striped"] = func(x: float, _z: float) -> String: return BIOMES[posmod(floori(x/STRIPE_METRES),BIOMES.size())]
	# The spacing rule reads another biome than the ground's: other stripes,
	# and none in its water.
	var spacing := func(x: float, z: float) -> String:
		if fposmod(z,WATER_METRES)<WATER_METRES*WATER_SHARE: return ""
		return BIOMES[posmod(floori((x+z)/STRIPE_METRES),BIOMES.size())]
	for ground: String in grounds:
		var generated: Callable = grounds[ground]
		var same := true
		var placed := 0
		var planned := 0
		var plans := {}
		for coord: ChunkCoord in coords:
			plans[coord.key()] = WorldPropScatter.candidates(seed,catalog,coord,Vector3.ZERO,0.0,generated,spacing,true,{})
		for share: float in OPEN_SHARES:
			for clearing: Array in CLEARINGS:
				var live := func(x: float, z: float) -> String: return str(generated.call(x,z)) if _open(x,z,share) else ""
				var memo := {}
				for coord: ChunkCoord in coords:
					var old := WorldPropScatter.candidates(seed,catalog,coord,clearing[0],clearing[1],live,spacing,true,memo)
					var plan: Array = plans[coord.key()]
					var standing := plan.filter(func(candidate: Dictionary) -> bool:
						return _open(candidate.x,candidate.z,share) and Vector2(candidate.x-clearing[0].x,candidate.z-clearing[0].z).length()>=float(clearing[1]))
					same = same and _same(old,standing)
					placed += old.size()
					planned += plan.size()
		check(same,ground+": the plan filtered afterwards places what the live biome places, in its order")
		check(placed>0 and planned>placed,ground+": props stand, and the plan held more than stood (%d of %d)" % [placed,planned])
	# The kind pools.
	var pools: int = catalog._kinds.size()
	var equal := true
	var picked := 0
	for biome: String in catalog.biomes.keys()+[WorldPropCatalog.ANY]:
		for category: String in ["tree","bush","rock","flower"]:
			var pool: Array = []
			var total := 0
			for prop: Dictionary in catalog.props:
				if prop.layer=="main" and prop.category==category and int(prop.biomes.get(biome,0))>0:
					pool.append([prop,int(prop.biomes[biome])])
					total += int(prop.biomes[biome])
			for roll: int in ROLLS:
				var expected := {}
				var target := roll%total if total>0 else 0
				for entry: Array in pool:
					target -= int(entry[1])
					if target<0:
						expected = entry[0]
						break
				var got := catalog.pick_kind(roll,category,"main",biome)
				equal = equal and got.get("id","")==expected.get("id","")
				if not got.is_empty(): picked += 1
	check(equal and picked>0,"a kind's pick equals the pick from a pool built on the spot (%d picks)" % picked)
	check(catalog.pick_kind(5,"tree","main","no_such_biome").is_empty() and catalog.pick_kind(5,"no_such_kind").is_empty() and catalog._kinds.size()==pools,
		"a kind nothing belongs to gives no prop and adds no pool")

func _idle(world: GeneratedWorld) -> void:
	var waited := Time.get_ticks_msec()
	while not world.jobs_idle() and Time.get_ticks_msec()-waited<IDLE_MSEC: await process_frame
	for frame in range(SETTLE_FRAMES): await process_frame

func run() -> void:
	_plans_on_data()
	_ruins_on_data()
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_seed = "1"
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		check(false,"the world is ready")
		print("CHUNK PLANS: %d checks, %d failures" % [checks,failures])
		quit(1)
		return
	app.begin()
	var world: GeneratedWorld = app.world_root
	await _idle(world)
	var field: WorldPropField = world.prop_field
	var with_plan := 0
	var ruins_same := true
	var same := true
	var placed := 0
	var planned := 0
	var chunks := 0
	for key: String in world.terrain:
		var body: StaticBody3D = world.terrain[key]
		if body.get_meta("staging",true): continue
		chunks += 1
		var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
		if body.has_meta(WorldPropPlan.META): with_plan += 1
		var old := WorldPropScatter.candidates(world.runtime.seed,world.props,coord,world.spawn_anchor,GeneratedWorld.SPAWN_CLEARING_METRES,field._prop_biome,field._spacing_biome,WorldGroves.enabled(),{})
		var now := field.scatter_candidates(body,coord)
		same = same and _same(old,now)
		placed += now.size()
		planned += ((body.get_meta(WorldPropPlan.META,{}) as Dictionary).get(WorldPropPlan.SCATTER,[]) as Array).size()
		var near := field.ruins_near(body,coord)
		ruins_same = ruins_same and _same(near[0],RuinSites.pieces(world.runtime.seed,field._field(),world.props,coord,RuinSites.PIECE_CLEAR+RuinSites.TREE_CROWN)) \
			and near[1]==RuinSites.sites_near(world.runtime.seed,field._field(),world.props,coord)
	check(chunks>0 and with_plan==chunks,"every chunk came with its plan (%d of %d)" % [with_plan,chunks])
	check(same,"the planned chunks place what the live scatter places, in its order")
	check(ruins_same,"and carry the ruins a search on the spot finds")
	check(placed>0 and planned>placed,"props stand round the spawn, and the plans held more than stood (%d of %d)" % [placed,planned])
	# A chunk admitted with the walls of another step gets its own.
	var key: String = ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(world.spawn_anchor))
	var body: StaticBody3D = world.terrain.get(key)
	var before := TerrainShadowMesh.mode
	check(body!=null and TerrainShadowMesh.fits(body.get_meta("mesh_data",{})),"the spawn's chunk fits the step it was built for")
	if body!=null:
		world.shadows.admitted(key)
		check(not world.shadows._tasks.has(key),"a chunk whose walls fit is left alone")
		TerrainShadowMesh.mode = TerrainShadowMesh.EFFICIENT if before==TerrainShadowMesh.FULL else TerrainShadowMesh.FULL
		check(TerrainShadowMesh.mode==TerrainShadowMesh.FULL or not TerrainShadowMesh.fits(body.get_meta("mesh_data",{})),"another step's walls do not fit")
		world.shadows.admitted(key)
		if TerrainShadowMesh.mode!=TerrainShadowMesh.FULL:
			check(world.shadows._tasks.has(key),"a chunk admitted with another step's walls asks for its own")
			var waited := Time.get_ticks_msec()
			while world.shadows._tasks.has(key) and Time.get_ticks_msec()-waited<IDLE_MSEC: await process_frame
			var walls := body.get_node_or_null(TerrainShadowMesh.NODE) as MeshInstance3D
			check(walls!=null and walls.visible and TerrainShadowMesh.fits(body.get_meta("mesh_data",{})),"and casts from them once they arrive")
		TerrainShadowMesh.mode = before
		world.shadows.refresh_all()
		await _idle(world)
	print("CHUNK PLANS: %d checks, %d failures" % [checks,failures])
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(SETTLE_FRAMES): await process_frame
	quit(1 if failures>0 else 0)
