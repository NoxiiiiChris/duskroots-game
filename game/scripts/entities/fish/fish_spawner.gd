class_name FishSpawner
extends Node3D
## Brings the fish FishHabitat plans into a resident chunk for MobDirector
## (fish F3): each group once its form's library is loaded (the director's
## chunk plan, so the ring ahead loads it too, KindsAhead), each fish placed
## at its spot and settled into its band before its first tick, with its
## mind (FishBrain) and a school's its FishSchool (F4); a fish whose spot the
## water no longer takes (dug out, drained, too shallow) stays away. It is
## its fish's senses of the world: the clock and the rain, a blow into the
## water and digging near (they flee), the prey and the hunters round a
## fish; it takes a fish a predator ate, one a blow defeated (F6: its fall's
## drops credited, FishVitals) and one left stranded (a water drained under
## it vanishes after STRANDED_S). An evicted chunk's fish are freed and come
## back from the seed on the next visit, the eaten and defeated ones too
## (wild fish are not saved). At most `cap` fish swim at once (user
## 2026-10-27, after a world of many lakes held 486 round the player): a
## group comes only whole and only while it fits, else it waits; every
## BALANCE_S the nearest waiting group takes the place of the farthest group
## swimming when it lies SWAP_MARGIN_M nearer the player and fits then (the
## nearest groups first, as Minecraft's mob cap); free places go to the
## nearest waiting group that fits.
## Its fish are Fish nodes (its children) on the node path, FishBody objects
## its FishBodies child keeps and ticks on the data path (fish-manager.md
## package 3, behind DATA_SWITCH until its tests pass); `fishes` holds either.

## Someone was eaten at `at` (what is seen and heard follows it).
signal ate(at: Vector3)
## A fish was defeated at `at`; `gains` its fall left (material -> amount).
signal fell(at: Vector3, gains: Dictionary)

## A stranded fish is gone after this long (s).
const STRANDED_S := 1.0
## At most this many fish swim at once (user 2026-10-27: 120).
const MAX_FISH := 120
## How often the waiting groups are weighed against the swimming ones (s),
## and how much nearer the player a waiting group must lie to take a
## swimming group's place (m; no back and forth at the edge).
const BALANCE_S := 1.0
const SWAP_MARGIN_M := 16.0
## The developer switch that leaves the cap out (a reading's comparison).
const OFF_SWITCH := "--no-fish-cap"
## The switch for the data path: the fish are FishBody objects, not nodes.
const DATA_SWITCH := "--fish-data"

## The sound of a fall that left a scale (a fragment mob's ingredient drop's;
## user 2026-10-27: kept), and of a predator's snap that eats.
const SCALE_SOUND := &"sfx_cr_drop_ingredient"
const SNAP_SOUND := &"sfx_cr_fish_snap"

## The director whose world's generator the plan reads, and the player its
## fish keep clear of.
var director: MobDirector
var player: Node3D
var fishes: Dictionary = {}       # spawn_id -> Fish (node path) or FishBody (data path)
var chunk_spawns: Dictionary = {} # chunk key -> Array[spawn_id]
## A school lives while any member does (its members may roam into other
## chunks), and a group spawned again joins its school.
var schools: Dictionary = {}      # group id -> FishSchool
## Its predators' bodies (few): every other fish asks them, not each other,
## whether one hunts near (fish performance, user 2026-10-26).
var predators: Array = []
## The game's minute of the day (-1: none) and whether it rains: the
## director's (configure); a stage sets its own.
var clock: Callable = func() -> int: return -1
var rain: Callable = func() -> bool: return false
var _stranded: Dictionary = {}    # spawn_id -> seconds on dry ground
## Falls of each individual so far (its next fall rolls anew; not saved,
## like the fish).
var _falls: Dictionary = {}       # spawn_id -> count
## The cap and the swap's margin (MAX_FISH, SWAP_MARGIN_M; a stage or a test
## sets its own).
var cap := MAX_FISH
var swap_margin_m := SWAP_MARGIN_M
## Groups of resident chunks that did not fit under the cap, and the fish
## eaten, defeated or stranded since their chunk was planned (they stay
## gone when their group comes back under the cap).
var waiting: Dictionary = {}      # group id -> [chunk key, group]
var _gone: Dictionary = {}        # spawn_id -> chunk key
## The plan of every group that came (FishHabitat's) with its chunk, so one
## released for room waits with it (both go when the chunk leaves).
var _planned: Dictionary = {}     # group id -> [chunk key, group]
var _balance := 0.0
## The data path's keeper and ticker (made at the first body).
var _bodies: FishBodies
## The ring ahead's plans a worker makes (prepare): chunk key -> {task,
## generator, coord, out}.
var _making: Dictionary = {}

## Whether the cap holds at all (the developer switch).
static var capped := not (OFF_SWITCH in OS.get_cmdline_user_args())
## Whether new fish are bodies on the data path (the switch; a test sets it
## before the fish come).
static var data_path := DATA_SWITCH in OS.get_cmdline_user_args()

func configure(owner_director: MobDirector) -> void:
	director = owner_director
	player = director.player
	clock = director.minute_of_day
	rain = func() -> bool: return director.authority!=null and str(director.authority.state.get("weather",""))=="rain"

func minute() -> int:
	return int(clock.call())

func raining() -> bool:
	return bool(rain.call())

## The chunk's entries of MobDirector.chunk_plan: a group each, the library
## of its form and its spawn.
func entries(key: String, coord: ChunkCoord) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var world := director.world if director!=null else null
	if world==null or world.runtime==null: return found
	# A plan a worker still makes for the ring ahead is waited for (the same plan).
	if coord!=null and _making.has(coord.key()): _take(coord.key())
	for group: Dictionary in FishHabitat.plan(world.runtime.generator,coord):
		found.append({"roots":[Fish.root_of(str(group.kind),str(group.form))] as Array[String],"spawn":spawn_group.bind(key,group)})
	return found

## A chunk of the ring ahead (KindsAhead): its fish plan is made on a worker
## unless it is kept; true once it is kept, and the ring plans the chunk
## then without the water scan on the main thread (5 to 8 ms a chunk, one
## chunk a frame for about 7 frames after every chunk crossing, MEASURED
## 2026-10-29 in release play; FishHabitat.make_into, the same plan). Where
## nothing can be made (no world, no fish table) true: plan() answers as
## before.
func prepare(coord: ChunkCoord) -> bool:
	var world := director.world if director!=null else null
	if world==null or world.runtime==null or coord==null: return true
	var generator: TerracedWorldGenerator = world.runtime.generator
	var key := coord.key()
	if _making.has(key):
		var making: Dictionary = _making[key]
		if making.generator==generator and not WorkerThreadPool.is_task_completed(int(making.task)): return false
		_take(key)
	# fish.json is read here, on the main thread: the worker only reads the table.
	if FishHabitat.kept(generator,coord) or Fish.kinds().is_empty(): return true
	var out: Array[Dictionary] = []
	_making[key] = {"task":WorkerThreadPool.add_task(FishHabitat.make_into.bind(generator,coord,out)),"generator":generator,"coord":coord,"out":out}
	return false

## Keeps every plan a worker finished (the ring ahead, each frame it plans).
func collect() -> void:
	for key: String in _making.keys():
		if WorkerThreadPool.is_task_completed(int((_making[key] as Dictionary).task)): _take(key)

## Keeps chunk `key`'s plan a worker makes, waiting for it while it is made.
func _take(key: String) -> void:
	var making: Dictionary = _making[key]
	_making.erase(key)
	WorkerThreadPool.wait_for_task_completion(int(making.task))
	FishHabitat.keep(making.generator,making.coord,making.out)

## Waits for the plans workers still make and drops them (every task is
## waited for: a cleared or freed spawner leaves none behind).
func _drop_making() -> void:
	for making: Dictionary in _making.values(): WorkerThreadPool.wait_for_task_completion(int(making.task))
	_making.clear()

func _exit_tree() -> void:
	_drop_making()

func _notification(what: int) -> void:
	if what!=NOTIFICATION_PREDELETE: return
	# Written out: a spawner freed out of the tree (a test's) waits here.
	for making: Dictionary in _making.values(): WorkerThreadPool.wait_for_task_completion(int(making.task))
	_making.clear()

## Asks for the libraries of the fish a cave's waters hold under `role`
## when the cave is mounted; returns them (the director lets the player in
## once they are loaded, MobDirector.creatures_loaded).
func ask_cave(role: String) -> Array[String]:
	var world := director.world if director!=null else null
	var roots := FishHabitat.cave_roots(world.runtime.generator if world!=null and world.runtime!=null else null)
	if not roots.is_empty(): director.frame_loader.request(roots,func() -> void: pass,director,role)
	return roots

## Brings a planned group (FishHabitat.plan's) into chunk `key`; returns the
## fish that came (Fish nodes, or FishBody objects on the data path).
func spawn_group(key: String, group: Dictionary) -> Array:
	var came: Array = []
	var world := WorldRoot.of(self)
	if world==null: return came
	_listen()
	# Only whole and only while it fits; else it waits for room (_rebalance).
	var missing := _missing(group)
	if missing.is_empty():
		waiting.erase(str(group.id))
		return came
	if capped and fishes.size()+missing.size()>cap:
		waiting[str(group.id)] = [key,group]
		return came
	waiting.erase(str(group.id))
	_planned[str(group.id)] = [key,group]
	var school := _school_of(group)
	for member: Dictionary in group.members:
		var id := str(member.spawn_id)
		if not missing.has(id): continue
		var surface := world.water_level_at(Vector3(float(member.x),0.0,float(member.z)))
		if is_nan(surface) or world.lava_at(Vector3(float(member.x),surface,float(member.z))): continue
		var at := Vector3(float(member.x),surface,float(member.z))
		var made: Variant = _keeper().make(group,member,at) if data_path else _make_node(group,member,id,at)
		if made==null: continue
		var body := body_of(made)
		body.mind = FishBrain.new(body,self,school,id)
		# A blow finds a fish node by its group (WorldImpacts.QUARRY_GROUP) and its
		# radius meta, which give_vitals sets; blows find no data fish yet, so
		# its body is given its health and nothing more, and its `defeated`
		# is wired and silent until they do.
		var defeated: Signal
		if made is Fish:
			(made as Fish).give_vitals(id)
			defeated = (made as Fish).defeated
		else:
			body.give_vitals(id)
			defeated = body.defeated
		defeated.connect(_on_defeated.bind(id))
		if school!=null: school.members.append(body)
		if body.mind.predator(): predators.append(body)
		body.swim.stranded.connect(_on_stranded.bind(id))
		fishes[id] = made
		chunk_spawns[key] = chunk_spawns.get(key,[])+[id]
		came.append(made)
	return came

## The node path's fish of a group's member at `at` (world), in the world and
## settled in its band; null, freed, when its export is missing or the water
## there does not take it.
func _make_node(group: Dictionary, member: Dictionary, id: String, at: Vector3) -> Fish:
	var fish := Fish.new()
	fish.name = "Fish_"+id.get_slice("@",1).replace(",","_").replace("-","n").replace(":","_")
	fish.configure(str(group.kind),str(group.form),player,float(member.size))
	ActorContact.enter(self,fish,at)
	if fish.swim==null or not fish.settle():
		fish.queue_free()
		return null
	return fish

## The data path's keeper, made at the first body: the spawner's last child.
func _keeper() -> FishBodies:
	if not is_instance_valid(_bodies):
		_bodies = FishBodies.create(self)
		add_child(_bodies)
	return _bodies

## The ids of a group's members that are not swimming and not gone.
func _missing(group: Dictionary) -> Dictionary:
	var missing := {}
	for member: Dictionary in group.members:
		var id := str(member.spawn_id)
		if (fishes.has(id) and alive(fishes[id])) or _gone.has(id): continue
		missing[id] = true
	return missing

## A school group's school (made once, its id's, while a member lives),
## null for any other group.
func _school_of(group: Dictionary) -> FishSchool:
	if not bool(Fish.traits_of(str(group.kind)).get("school",false)): return null
	var id := str(group.id)
	if not schools.has(id): schools[id] = FishSchool.new(id)
	return schools[id]

# --- its fish's senses -------------------------------------------------------------

## Digging or a blow at `at`: the fish within FishBrain.HEAR_M hear it.
func noise(at: Vector3) -> void:
	for fish: Variant in fishes.values():
		var body := body_of(fish)
		if body!=null and body.mind!=null and place_of(fish).distance_to(at)<=FishBrain.HEAR_M: body.mind.hear(at)

func _listen() -> void:
	var impacts := WorldImpacts.of(self)
	if impacts!=null and not impacts.landed.is_connected(_on_blow_landed): impacts.landed.connect(_on_blow_landed)

## A blow into the water is heard (one on dry ground is not).
func _on_blow_landed(blow: Dictionary, _report: Dictionary) -> void:
	var at: Vector3 = blow.get("at",Vector3.ZERO)
	var world := WorldRoot.of(self)
	if world!=null and not is_nan(world.water_level_at(at)): noise(at)

## The nearest fish `hunter` may hunt: no predator, at most `share` of its
## length, within `sight` (its body; null for none).
func prey_near(hunter: FishBody, sight: float, share: float) -> FishBody:
	var best: FishBody = null
	var nearest := sight
	for other: Variant in fishes.values():
		if not alive(other): continue
		var prey := body_of(other)
		if prey==hunter: continue
		if bool(prey.traits.get("predator",false)) or prey.swim.length()>hunter.swim.length()*share: continue
		var far := prey.global_position.distance_to(hunter.global_position)
		if far<=nearest:
			nearest = far
			best = prey
	return best

## Where a hunting predator is within `radius` of `fish` (not finite: none).
func hunter_near(fish: FishBody, radius: float) -> Vector3:
	for other: Variant in predators:
		var hunter := other as FishBody
		if hunter==null or hunter==fish or not hunter.alive: continue
		if hunter.mind!=null and hunter.mind.state==FishBrain.Mind.HUNT and hunter.global_position.distance_to(fish.global_position)<=radius: return hunter.global_position
	return Vector3(NAN,NAN,NAN)

## A predator eats `prey` (its node or its body): it is gone until its chunk
## is planned again. False when it is no longer there to eat (another's bite
## took it first).
func eat(prey: Variant) -> bool:
	if not alive(prey): return false
	var eaten: Variant = held_of(prey)
	if not fishes.values().has(eaten): return false
	var at := place_of(eaten)
	_drop(eaten)
	_remove(eaten)
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(SNAP_SOUND,at)
	ate.emit(at)
	return true

## A blow defeated `fish` (F6): it is gone until its chunk is planned again,
## as an eaten one, a water ring and bubbles where it was; its fall leaves
## fish bones and, by chance, its element's scale in the matter memory of
## the player the world credits (MobDirector.credited_actor, as a fragment
## mob's drops). The individual's id and its count of falls set the roll.
func _on_defeated(fish: Object, id: String) -> void:
	if not alive(fish) or fishes.get(id)!=fish: return
	var body := body_of(fish)
	_falls[id] = int(_falls.get(id,0))+1
	var at := place_of(fish)
	var element := str(body.data.get("element",""))
	var gains := FishVitals.drops(element,body.vitals.size_class,hash([id,_falls[id]]))
	_drop(fish)
	if body.look!=null: body.look.vanish()
	_remove(fish)
	var authority: DuskrootWorld = director.authority if director!=null else null
	if authority!=null:
		authority.credit_matter(director.credited_actor(),gains)
		var audio := AudioDirector.of(self)
		if audio!=null and gains.has(FishVitals.SCALE_PREFIX+element): audio.play(SCALE_SOUND,at)
	fell.emit(at,gains)

## Whether `fish` (a Fish node or its FishBody) is a fish still in the water
## (not freed, not going).
static func alive(fish: Variant) -> bool:
	if not is_instance_valid(fish): return false
	if fish is FishBody: return (fish as FishBody).is_alive()
	return not (fish as Node).is_queued_for_deletion()

## The Fish node of `fish` (a node or its body; null for a body without one,
## as every body of the data path).
static func node_of(fish: Variant) -> Fish:
	return (fish as FishBody).node as Fish if fish is FishBody else fish as Fish

## The body of `fish` (a Fish node or a FishBody; null for neither or one freed).
static func body_of(fish: Variant) -> FishBody:
	if not is_instance_valid(fish): return null
	if fish is FishBody: return fish
	return (fish as Fish).body if fish is Fish else null

## What `fishes` holds for `fish` (a node or its body): the Fish node on the node
## path, the body on the data path.
static func held_of(fish: Variant) -> Variant:
	var body := body_of(fish)
	if body==null: return null
	return body.node if body.node is Fish else body

## Where `fish` (a node or its body) is: a node's own place, a body's.
static func place_of(fish: Variant) -> Vector3:
	if fish is Node3D: return (fish as Node3D).global_position
	var body := body_of(fish)
	return body.global_position if body!=null else Vector3.ZERO

## `fish` (what `fishes` holds) leaves the water: a node is freed, a body
## retires (out of the ticker, the flock and the tiers, its mover, anchor and
## look let go).
func _remove(fish: Variant) -> void:
	if not is_instance_valid(fish): return
	if fish is FishBody: (fish as FishBody).retire()
	else: (fish as Node).queue_free()

## A fish left on dry ground (its water drained) is gone after STRANDED_S
## there; one that finds water again stays.
func _on_stranded(_at: Vector3, id: String) -> void:
	_stranded[id] = 0.0

func _physics_process(delta: float) -> void:
	_balance -= delta
	if _balance<=0.0:
		_balance = BALANCE_S
		_rebalance()
	for id: String in _stranded.keys():
		var fish: Variant = fishes.get(id)
		var body := body_of(fish)
		if body==null or body.swim==null or not body.swim.aground:
			_stranded.erase(id)
			continue
		_stranded[id] = float(_stranded[id])+delta
		if float(_stranded[id])>=STRANDED_S:
			_stranded.erase(id)
			_drop(fish)
			_remove(fish)

## The cap's turn (one group a turn): the nearest waiting group comes when
## it fits; else it takes the place of the farthest swimming group when it
## lies swap_margin_m nearer the player and fits once that group has left;
## else the nearest waiting group that fits takes the free places (user
## 2026-10-29: no group leaves for one that cannot come, and free places do
## not stay empty behind a group too big for them).
func _rebalance() -> void:
	if waiting.is_empty() or not is_instance_valid(player): return
	var at := Vector2(player.global_position.x,player.global_position.z)
	var order: Array = waiting.keys()
	var far_of := {}
	for id: String in order: far_of[id] = _middle(((waiting[id] as Array)[1] as Dictionary).members).distance_to(at)
	order.sort_custom(func(a: String, b: String) -> bool: return float(far_of[a])<float(far_of[b]))
	var nearest: Array = waiting[order[0]]
	var needed := _missing(nearest[1]).size()
	if fishes.size()+needed<=cap:
		spawn_group(str(nearest[0]),nearest[1])
		return
	var swimming := _groups_swimming()
	var farthest := ""
	var farthest_far := -INF
	for group_id: String in swimming:
		var far := _middle(swimming[group_id]).distance_to(at)
		if far>farthest_far:
			farthest_far = far
			farthest = group_id
	if not farthest.is_empty() and farthest_far-float(far_of[order[0]])>=swap_margin_m and fishes.size()-_entries_of(farthest)+needed<=cap:
		_release(farthest)
		spawn_group(str(nearest[0]),nearest[1])
		return
	for id: String in order.slice(1):
		var entry: Array = waiting[id]
		if fishes.size()+_missing(entry[1]).size()<=cap:
			spawn_group(str(entry[0]),entry[1])
			return

## How many of the fish a release of `group_id` takes (its entries).
func _entries_of(group_id: String) -> int:
	var count := 0
	for id: String in fishes:
		if group_of(id)==group_id: count += 1
	return count

## The groups with a fish swimming: group id -> its fish.
func _groups_swimming() -> Dictionary:
	var groups := {}
	for id: String in fishes:
		if not alive(fishes[id]): continue
		if not groups.has(group_of(id)): groups[group_of(id)] = []
		(groups[group_of(id)] as Array).append(fishes[id])
	return groups

## The group of a fish's spawn id (FishHabitat's and FishStage's ids end in
## ":<member>").
static func group_of(spawn_id: String) -> String:
	return spawn_id.substr(0,spawn_id.rfind(":"))

## The middle of a group on the ground plane: where its fish swim, or its
## planned members' spots (FishHabitat's dictionaries).
static func _middle(members: Array) -> Vector2:
	var sum := Vector2.ZERO
	for member: Variant in members:
		if member is Dictionary:
			sum += Vector2(float(member.x),float(member.z))
		else:
			var at := place_of(member)
			sum += Vector2(at.x,at.z)
	return sum/float(maxi(members.size(),1))

## A swimming group leaves for room under the cap: its fish are freed (not
## gone: it waits to come back at its planned spots, its school anew).
func _release(group_id: String) -> void:
	for id: String in fishes.keys():
		if group_of(id)!=group_id: continue
		var fish: Variant = fishes[id]
		for chunk: String in chunk_spawns: (chunk_spawns[chunk] as Array).erase(id)
		fishes.erase(id)
		_stranded.erase(id)
		_remove(fish)
	predators = predators.filter(func(fish: Variant) -> bool: return alive(fish))
	schools.erase(group_id)
	if _planned.has(group_id): waiting[group_id] = _planned[group_id]

## Takes `fish` out of the books (its id, its chunk's list); it stays gone
## until its chunk is planned again (a group coming back under the cap
## leaves it out).
func _drop(fish: Variant) -> void:
	for id: String in fishes.keys():
		if fishes[id]!=fish: continue
		fishes.erase(id)
		for key: String in chunk_spawns:
			if (chunk_spawns[key] as Array).has(id):
				(chunk_spawns[key] as Array).erase(id)
				_gone[id] = key
		return

## Chunk `key` leaves: the fish swimming in it now go (they roam freely, so
## not by the chunk they came in; one that swam on into a resident chunk
## stays, and its own chunk's next visit does not bring it twice).
func on_evicted(key: String) -> void:
	for id: String in fishes.keys():
		# Untyped: a fish freed meanwhile is no Fish to assign.
		var fish: Variant = fishes.get(id)
		if is_instance_valid(fish) and ChunkRuntimeCoordinator.key_at(place_of(fish).x,place_of(fish).z)!=key: continue
		_remove(fish)
		fishes.erase(id)
		_stranded.erase(id)
	chunk_spawns.erase(key)
	# Its groups' plans and its gone fish go with it (its next plan brings them anew).
	for id: String in _planned.keys():
		if str((_planned[id] as Array)[0])==key: _planned.erase(id)
	for id: String in waiting.keys():
		if str((waiting[id] as Array)[0])==key: waiting.erase(id)
	for id: String in _gone.keys():
		if str(_gone[id])==key: _gone.erase(id)
	predators = predators.filter(func(fish: Variant) -> bool: return alive(fish))
	for id: String in schools.keys():
		if not (schools[id] as FishSchool).members.any(func(member: Variant) -> bool: return alive(member)): schools.erase(id)

func clear() -> void:
	_drop_making()
	for fish: Variant in fishes.values(): _remove(fish)
	# Any body not in the books, and the exports' templates.
	if is_instance_valid(_bodies): _bodies.clear()
	fishes.clear()
	chunk_spawns.clear()
	schools.clear()
	predators.clear()
	_stranded.clear()
	_falls.clear()
	waiting.clear()
	_gone.clear()
	_planned.clear()
