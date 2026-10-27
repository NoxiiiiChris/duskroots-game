extends SceneTree
## The fish's review stage (fish F7, FishStage; user 2026-10-27). On data,
## seed 1: the nearest lake with a deep part is found within the search,
## big and deep enough; its shore is dry ground beside it; the plan holds
## every form of every kind once, each group of its kind's natural size,
## the deep kinds on deep cells, every member within the lake's bounds;
## the plan is the same twice. Then the real app opened as `--stage=fish`
## headless: the player starts on that shore, the mobs are off and no chunk
## brings any mob or wild fish, and the stage's fish come (every form among
## them once their chunks are resident), its predators fed. The world's own plan (FishHabitat) is checked
## unchanged by test_fish_habitat.gd.

const SEED := "1"
## Every form of every kind (the export's 30 morphs).
const FORMS := 30
## How far the start may lie from the lake's nearest cell (m).
const SHORE_M := 12.0
const WAIT_MSEC := 180000
## Seconds given to the stage to bring its fish once play started.
const FISH_MSEC := 60000
const QUIET_FRAMES := 30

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
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var started := Time.get_ticks_msec()
	var lake := FishStage.find_lake(generator,TerracedWorldGenerator.SPAWN)
	var searched := Time.get_ticks_msec()-started
	print("FISH STAGE: a lake of %d cells, %d deep, found in %d ms" % [lake.size(),lake.values().count(true),searched])
	check(lake.size()>=FishStage.LAKE_CELLS and lake.size()<FishStage.MAX_CELLS and lake.values().count(true)>=FishStage.DEEP_CELLS,"a lake of %d cells, %d deep, is found (in %d ms)" % [lake.size(),lake.values().count(true),searched])
	var shore := FishStage.shore(generator,lake)
	var nearest := INF
	for cell: Vector2i in lake: nearest = minf(nearest,((Vector2(cell)+Vector2(0.5,0.5))*generator.cell_metres()).distance_to(Vector2(shore.x,shore.z)))
	check(nearest<=SHORE_M and not lake.has(Vector2i(floori(shore.x/generator.cell_metres()),floori(shore.z/generator.cell_metres()))),"the start is dry ground %.1f m from the lake" % nearest)
	var start := Vector2(shore.x,shore.z)
	var planned := FishStage.plan(generator,lake,start)
	_check_plan(generator,lake,planned)
	check(str(FishStage.plan(generator,lake,start))==str(planned),"the plan is the same twice")
	await _check_stage(shore,planned)
	for frame in range(QUIET_FRAMES): await process_frame
	print("FISH STAGE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _check_plan(generator: TerracedWorldGenerator, lake: Dictionary, planned: Array[Dictionary]) -> void:
	var forms := {}
	var sized := true
	var deep_ok := true
	var inside := true
	var metres := generator.cell_metres()
	for group: Dictionary in planned:
		forms["%s/%s" % [group.kind,group.form]] = true
		var traits := Fish.traits_of(str(group.kind))
		var span: Array = traits.group
		sized = sized and (group.members as Array).size()==floori((int(span[0])+int(span[1]))*0.5)
		var first: Dictionary = (group.members as Array)[0]
		var cell := Vector2i(floori(float(first.x)/metres),floori(float(first.z)/metres))
		if bool(traits.get("deep",false)) and (group.members as Array).size()==1: deep_ok = deep_ok and bool(lake.get(cell,false))
		for member: Dictionary in group.members:
			inside = inside and _beside(lake,Vector2(float(member.x),float(member.z)),metres)
	check(planned.size()==FORMS and forms.size()==FORMS,"every form of every kind comes once (%d groups, %d forms)" % [planned.size(),forms.size()])
	check(sized,"each group has its kind's natural size")
	check(deep_ok,"the deep kinds start on deep cells")
	check(inside,"every member starts in the lake")

## Whether a spot lies in the lake or within one cell of it (a member's
## spread may reach past a cell's edge into the shallows round it).
static func _beside(lake: Dictionary, at: Vector2, metres: float) -> bool:
	var cell := Vector2i(floori(at.x/metres),floori(at.y/metres))
	for dy in range(-1,2):
		for dx in range(-1,2):
			if lake.has(cell+Vector2i(dx,dy)): return true
	return false

## The real app as `--stage=fish`: the start, the mobs off, the fish.
func _check_stage(shore: Vector3, planned: Array[Dictionary]) -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.developer_stage = FishStage.ID
	app.open_world(null)
	var waited := Time.get_ticks_msec()
	while not app.world_ready and Time.get_ticks_msec()-waited<WAIT_MSEC: await process_frame
	check(app.world_ready,"the stage world gets ready")
	if not app.world_ready:
		app.queue_free()
		return
	app.begin()
	while not app.started and Time.get_ticks_msec()-waited<WAIT_MSEC: await process_frame
	var world: GeneratedWorld = app.world_root
	check(Vector2(world.spawn_anchor.x,world.spawn_anchor.z).distance_to(Vector2(shore.x,shore.z))<0.01,"the player starts on the lake's shore")
	check(app.fish_stage!=null and app.mobs.process_mode==Node.PROCESS_MODE_DISABLED,"the stage is attached and the mobs are off")
	var stage: FishStage = app.fish_stage
	var waited_fish := Time.get_ticks_msec()
	var forms := {}
	while Time.get_ticks_msec()-waited_fish<FISH_MSEC:
		await process_frame
		forms.clear()
		if stage==null or stage.spawner==null: continue
		for fish: Variant in stage.spawner.fishes.values():
			if FishSpawner.alive(fish): forms["%s/%s" % [(fish as Fish).kind,(fish as Fish).form]] = true
		if forms.size()==planned.size(): break
	var state := "no stage" if stage==null else "lake %d cells, %d groups, loaded %s, %d fish, %d group chunks resident" % [stage.lake.size(),stage.groups.size(),stage._loaded,
		stage.spawner.fishes.size() if stage.spawner!=null else -1,stage.groups.filter(func(group: Dictionary) -> bool: return world.terrain.has(str(group.key))).size()]
	check(forms.size()==planned.size(),"the stage's fish come, every form among them (%d of %d; %s)" % [forms.size(),planned.size(),state])
	var fed := true
	var predators := 0
	if stage!=null and stage.spawner!=null:
		for fish: Variant in stage.spawner.fishes.values():
			if not FishSpawner.alive(fish) or not (fish as Fish).mind.predator(): continue
			predators += 1
			fed = fed and is_inf((fish as Fish).mind.hunger_s)
	check(predators>0 and fed,"its predators are fed (%d)" % predators)
	var actors := get_nodes_in_group(ActorContact.GROUP).filter(func(node: Node) -> bool: return node!=app.player)
	check(actors.is_empty() and app.mobs.fishes.fishes.is_empty(),"no mob and no wild fish comes on the stage (%d world actors, %d wild fish)" % [actors.size(),app.mobs.fishes.fishes.size()])
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
