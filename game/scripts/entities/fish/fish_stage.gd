class_name FishStage
extends Node
## The fish's review stage (fish F7, user 2026-10-27): every form of every
## kind (30) swims in a real lake of the world. The world of seed 1 starts on
## the shore of the lake with a deep part nearest to its spawn (find_lake);
## the mobs and the wild fish stay off; each form comes as a group of its
## kind's natural size (a school as a school, the rare ones alone) in the
## part of the lake nearest the start, the deep kinds in the deep part. Its predators are
## fed: they never hunt here, so every form stays to be seen. A group comes
## once its anchor's chunk is resident and comes back when it is again.
## Never part of a saved world. Opened by `--stage=fish --play` (the stage
## alone only names it; `--play` opens the unsaved developer world), or by a
## script that sets `app.developer_stage = FishStage.ID` before
## `app.open_world(null)`.

const ID := "fish"
const SEED := "1"
## The lake searched for: within SEARCH_RINGS chunk rings of the spawn, at
## least LAKE_CELLS cells (2 m) of still water, DEEP_CELLS of them deep, and
## fewer than MAX_CELLS (more is the sea: its flood fill stops there and it is
## passed).
const SEARCH_RINGS := 24
const LAKE_CELLS := 60
const DEEP_CELLS := 8
const MAX_CELLS := 900
const NEIGHBOURS: Array[Vector2i] = [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
## The start: dry, flat, level ground of any climate, CLEAR cells round it
## (TerrainSpots), nearest the lake's deep cell nearest the world's spawn,
## within SHORE_RINGS cells. The groups come within REACH_M of it: the
## chunks round a player there hold them (ChunkRuntimeCoordinator: 5 x 5 of
## 16 m round the player's chunk, so at least 32 m every way).
const CLEAR := 0
const SHORE_RINGS := 40
const REACH_M := 30.0
## Groups keep at least this far apart where the lake has room (m).
const GROUP_GAP_M := 4.0
## Its groups are looked after this often (s).
const LOOK_S := 1.0
## Its groups' ids and rolls, the role its libraries are owned under
## (CreatureLibraries), and the world's meta the lake found for the start
## is kept in (read once: its search takes seconds).
const GROUP_ID := "fish@stage:%s:%s"
const ROLL_KEY := "stage/%s/%s"
const ROLE := "fish_stage"
const LAKE_META := "fish_stage_lake"

var app: Node
var spawner: FishSpawner
## The lake (cell -> deep) and the groups on it (FishHabitat's shape, each
## with the key of its anchor's chunk).
var lake: Dictionary = {}
var groups: Array[Dictionary] = []
var _loaded := false
var _look := 0.0

static func configure(world: GeneratedWorld) -> void:
	world.seed_text = SEED
	world.spawn_pick = _start.bind(world)

## The world's start: the lake's shore (shore), the lake kept on the world.
static func _start(generator: TerracedWorldGenerator, world: GeneratedWorld) -> Vector3:
	var found := find_lake(generator,TerracedWorldGenerator.SPAWN)
	world.set_meta(LAKE_META,found)
	return shore(generator,found)

## The shore of the lake `found` (find_lake's) from the world's spawn: open
## ground beside its deep cell nearest the spawn, so the deep kinds swim in
## sight too; the normal developer spawn without a lake.
static func shore(generator: TerracedWorldGenerator, found: Dictionary) -> Vector3:
	if found.is_empty(): return TerrainSpots.near(generator,TerracedWorldGenerator.SPAWN)
	var metres := generator.cell_metres()
	var from := Vector2(TerracedWorldGenerator.SPAWN.x,TerracedWorldGenerator.SPAWN.z)
	var nearest := Vector2.ZERO
	for cell: Vector2i in found:
		if not bool(found[cell]): continue
		var at := (Vector2(cell)+Vector2(0.5,0.5))*metres
		if nearest==Vector2.ZERO or at.distance_to(from)<nearest.distance_to(from): nearest = at
	return TerrainSpots.near(generator,Vector3(nearest.x,0.0,nearest.y),SHORE_RINGS,CLEAR,Vector3.ZERO,0.0,TerracedWorldGenerator.ANY_LEVEL,"")

## The nearest lake to `around` (FishHabitat's still water) with at least
## LAKE_CELLS cells, DEEP_CELLS of them deep, and fewer than MAX_CELLS,
## searched chunk ring by ring: its cells (Vector2i -> deep), {} without one.
static func find_lake(generator: TerracedWorldGenerator, around: Vector3) -> Dictionary:
	var field := TerracedWorldGenerator.Field.new(generator)
	var cells := generator.chunk_cells()
	var centre := ChunkRuntimeCoordinator.coord_for_position(around)
	var seen := {}
	for ring in range(SEARCH_RINGS):
		for dy in range(-ring,ring+1):
			for dx in range(-ring,ring+1):
				if maxi(absi(dx),absi(dy))!=ring: continue
				for gy in range((centre.y+dy)*cells,(centre.y+dy+1)*cells):
					for gx in range((centre.x+dx)*cells,(centre.x+dx+1)*cells):
						if seen.has(Vector2i(gx,gy)): continue
						var water := FishHabitat.water_of(field,gx,gy)
						if water.is_empty() or str(water.water)!=FishHabitat.LAKE or not bool(water.deep): continue
						var found := _flood(field,Vector2i(gx,gy),seen)
						if found.size()>=LAKE_CELLS and found.size()<MAX_CELLS and found.values().count(true)>=DEEP_CELLS: return found
	return {}

## The still water joined to `from` (cell -> deep), at most MAX_CELLS; every
## cell asked is marked in `seen`.
static func _flood(field: TerracedWorldGenerator.Field, from: Vector2i, seen: Dictionary) -> Dictionary:
	var found := {}
	var open: Array[Vector2i] = [from]
	seen[from] = true
	while not open.is_empty() and found.size()<MAX_CELLS:
		var cell: Vector2i = open.pop_back()
		var water := FishHabitat.water_of(field,cell.x,cell.y)
		if water.is_empty() or str(water.water)!=FishHabitat.LAKE: continue
		found[cell] = bool(water.deep)
		for step: Vector2i in NEIGHBOURS:
			if not seen.has(cell+step):
				seen[cell+step] = true
				open.append(cell+step)
	return found

## The stage's groups on the lake `found`: every form of every kind, each of
## its kind's natural size (the middle of its range) round an anchor cell,
## the deep kinds on deep cells, the anchors within REACH_M of `start` (the
## ground plane), nearest it first and GROUP_GAP_M apart where the lake has
## room, the members within the lake's bounds.
static func plan(generator: TerracedWorldGenerator, found: Dictionary, start: Vector2) -> Array[Dictionary]:
	var planned: Array[Dictionary] = []
	if found.is_empty(): return planned
	var metres := generator.cell_metres()
	var low := Vector2(INF,INF)
	var high := -Vector2(INF,INF)
	for cell: Vector2i in found:
		low = low.min(Vector2(cell)*metres)
		high = high.max((Vector2(cell)+Vector2.ONE)*metres)
	# The cells within reach, nearest the start first, so the groups come in its chunks.
	var order: Array = found.keys().filter(func(cell: Vector2i) -> bool: return ((Vector2(cell)+Vector2(0.5,0.5))*metres).distance_to(start)<=REACH_M)
	var away := func(cell: Vector2i) -> float: return ((Vector2(cell)+Vector2(0.5,0.5))*metres).distance_squared_to(start)
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return float(away.call(a))<float(away.call(b)) or (float(away.call(a))==float(away.call(b)) and (a.x<b.x or (a.x==b.x and a.y<b.y))))
	var taken: Array[Vector2] = []
	for kind: String in Fish.kinds():
		var traits := Fish.traits_of(kind)
		for form: Variant in traits.get("forms",[]):
			var anchor := _anchor(order,found,bool(traits.get("deep",false)),taken,metres)
			taken.append(anchor)
			var span: Array = traits.group
			var number := floori((int(span[0])+int(span[1]))*0.5)
			var id := GROUP_ID % [kind,form]
			planned.append({"id":id,"kind":kind,"form":str(form),"water":FishHabitat.LAKE,
				"key":ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(Vector3(anchor.x,0.0,anchor.y))),
				"members":FishHabitat.members_round(generator,id,ROLL_KEY % [kind,form],anchor,number,bool(traits.school),low,high)})
	return planned

## The middle of the first cell in `order` (deep where `deep`) that lies
## GROUP_GAP_M from every anchor `taken`, else of the one farthest from them.
static func _anchor(order: Array, found: Dictionary, deep: bool, taken: Array[Vector2], metres: float) -> Vector2:
	var best := Vector2.ZERO
	var best_gap := -1.0
	for cell: Vector2i in order:
		if deep and not bool(found[cell]): continue
		var at := (Vector2(cell)+Vector2(0.5,0.5))*metres
		var gap := INF
		for other: Vector2 in taken: gap = minf(gap,at.distance_to(other))
		if gap>=GROUP_GAP_M: return at
		if gap>best_gap:
			best_gap = gap
			best = at
	return best

## The stage on an opened stage world: the mobs (and with them the wild
## fish) stay off, and no chunk brings any (MobDirector.stand_down).
static func attach(owner_app: Node) -> FishStage:
	owner_app.mobs.stand_down()
	owner_app.mobs.process_mode = Node.PROCESS_MODE_DISABLED
	owner_app.mobs.visible = false
	var stage := FishStage.new()
	stage.app = owner_app
	stage.name = "FishStage"
	owner_app.add_child(stage)
	return stage

func _process(delta: float) -> void:
	if app==null or not app.world_ready or not app.started: return
	if spawner==null: _begin()
	if not _loaded: return
	_look -= delta
	if _look>0.0: return
	_look = LOOK_S
	var world: GeneratedWorld = app.world_root
	for group: Dictionary in groups:
		if not world.terrain.has(str(group.key)): continue
		for came: Variant in spawner.spawn_group(str(group.key),group):
			var body := FishSpawner.body_of(came)
			if body.mind!=null and body.mind.predator(): body.mind.hunger_s = INF

## The lake and its groups once the world plays; their libraries are asked
## for, the groups come when they are loaded.
func _begin() -> void:
	var world: GeneratedWorld = app.world_root
	lake = world.get_meta(LAKE_META,{})
	if lake.is_empty():
		push_warning("FishStage: no lake within %d chunk rings of the spawn; no fish" % SEARCH_RINGS)
		set_process(false)
		return
	groups = plan(world.runtime.generator,lake,Vector2(world.spawn_anchor.x,world.spawn_anchor.z))
	spawner = FishSpawner.new()
	spawner.name = "StageFish"
	spawner.configure(app.mobs)
	world.add_child(spawner)
	world.chunk_evicted.connect(spawner.on_evicted)
	var roots: Array[String] = []
	for group: Dictionary in groups:
		var root := Fish.root_of(str(group.kind),str(group.form))
		if not roots.has(root): roots.append(root)
	CreatureFrameLoader.of(self).request(roots,func() -> void: _loaded = true,self,ROLE)
