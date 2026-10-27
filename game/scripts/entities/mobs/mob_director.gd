class_name MobDirector
extends Node3D
## Spawns, sleeps and resolves combat for wild mobs on resident chunks.
## Spawn identity is deterministic (seed + chunk); unloaded mobs are removed
## and reconstruct on revisit; defeated spawns wait for their cooldown.
## Cooldowns and the tamed companion persist through the DuskrootWorld
## authority (DuskrootWorld.state.mobs), measured in game minutes.

const Clock = preload("res://scripts/gameplay/time_system.gd")

const START_CLEARING := 14.0
## The name of a chunk's spawn jobs in the world's job queue.
const SPAWN_JOB := "spawn"
## The roles under which the director owns creature libraries
## (CreatureLibraries): a resident chunk's planned kinds (CHUNK_ROLE + its
## key, dropped at its eviction), and what the mounting asks for ahead.
const CHUNK_ROLE := "chunk:"
const AHEAD_ROLE := "ahead"
## The companion keeps its library itself, wherever it walks.
const COMPANION_ROLE := "companion"
## Two real minutes, whatever the day length.
const RESPAWN_REAL_SECONDS := 120.0
const RESPAWN_MINUTES := int(RESPAWN_REAL_SECONDS*Clock.MINUTES_PER_SECOND)
const MOOSLING_CHANCE := 0.12
## A calm Moosling always lives close to the start so the first loop has one.
const STARTER_MOOSLING := Vector3(7.0,0.0,-3.0)
const STARTER_SPACING := 4.0
## Metres round the starter kept free of props; its search's name in the
## world's spawn search (SpawnSearch.also).
const STARTER_CLEARING := 3.5
const STARTER_SEARCH := "starter"
## Rings (2 m cells) the starter search looks through.
const STARTER_RING := 12
## Fadenfuchs (user decision 2026-09-26): rare, element per individual like the
## Slime, 30 % juveniles. Wild only until the taming mechanic arrives.
const FADENFUCHS_CHANCE := 0.08
const FADENFUCHS_JUVENILE_CHANCE := 0.3
## The marker of a slime's lunge on which it lands (its hit window's end).
const SLIME_LANDING := "active_end"
## The embers a flame slime's lunge leaves there (a ground effect, game/data/effects).
const SLIME_EMBERS_EFFECT := "slime_embers"
## Two slimes of a group that were shifted onto one open cell stand this far
## apart in it (m).
const SLIME_APART := 0.8
## Resident chunks whose slimes come and go with the time of day are looked
## at every so many seconds.
const CELESTIAL_LOOK_S := 2.0

var world: GeneratedWorld
## The starter Moosling's spot (starter_position) and the world and spawn it was found for.
var _starter_world: GeneratedWorld
var _starter_anchor: Vector3
var _starter: Vector3
var player: CharacterBody3D
var authority: DuskrootWorld
var brains: Dictionary = {}      # spawn_id -> SlimeBrain
## Resident chunks of a celestial element's slimes (SlimeHabitat.TIMES):
## chunk key -> ChunkCoord; and the slimes defeated while their chunk has
## been resident (spawn_id -> true: they come back with the chunk alone, as
## every other slime does).
var celestial_chunks: Dictionary = {}
var fallen: Dictionary = {}
var _celestial_look := 0.0
var chunk_spawns: Dictionary = {} # chunk key -> Array[spawn_id]
var defeated_until: Dictionary = {} # spawn_id -> game minute (mirrors authority)
## A cave's director (A4.8, user 2026-10-10): its planned spawns
## (CaveSpawns.plan; empty in the overworld), how long a defeated spawn stays
## away (game minutes) and who fell on this visit (spawn_id -> true: gone
## until the cave is left, whatever the clock says).
var cave_plan: Array[Dictionary] = []
## The libraries asked for when the world was mounted (configure).
var _ahead: Array[String] = []
var respawn_minutes := RESPAWN_MINUTES
var visit_defeated: Dictionary = {}
var spawn_generation: Dictionary = {} # spawn_id -> int (new entity id per respawn)
var mooslings: Dictionary = {}   # spawn_id -> Moosling (wild)
var companion: Moosling
var foxes: Dictionary = {}       # spawn_id -> Fadenfuchs (wild)
## Glutkaefer, Eisschnepfe, Kiesel-Molch (fragment mobs, 2026-09-29).
var fragments := FragmentSpawner.new()
## The wild fish of the chunks' natural water (fish F3, FishHabitat).
var fishes := FishSpawner.new()
## A cave's slime groups and its chamber's warden (null in the overworld).
var residents: CaveResidents
## Loads a creature's frames on threads before its first spawn.
var frame_loader := CreatureFrameLoader.new()
## The kinds the chunks round the streaming centre plan, owned ahead of
## their residency (KindsAhead).
var ahead := KindsAhead.create(self)
## (x, z, from_y) -> Dictionary: MobFooting ground on terrain and plates.
var ground: Callable

## Who a defeated mob's drop goes to: the one player's actor ("" without a
## player). Attribution to the fighter comes with co-op (A5).
func credited_actor() -> String:
	return str(player.actor_id) if is_instance_valid(player) else ""

func configure(generated: GeneratedWorld, local_player: CharacterBody3D, world_authority: DuskrootWorld) -> void:
	world = generated
	if world.cave!=null:
		cave_plan = CaveSpawns.plan(world.runtime.seed,world.finds)
		respawn_minutes = CaveSpawns.RESPAWN_MINUTES
	# A world still searching its anchor searches the starter's spot on the
	# same worker; its clearing follows before the first chunk is planned.
	elif world.anchor_pending() and world.spawn_search.also(STARTER_SEARCH,_starter_near):
		world.spawn_anchor_found.connect(_on_spawn_anchor,CONNECT_ONE_SHOT)
	else: _clear_starter()
	player = local_player
	authority = world_authority
	fragments.name = "Fragments"
	fragments.configure(self)
	add_child(fragments)
	fishes.name = "Fishes"
	fishes.configure(self)
	add_child(fishes)
	if world.cave!=null:
		residents = CaveResidents.new()
		residents.name = "Residents"
		residents.configure(self)
		add_child(residents)
	frame_loader.name = "FrameLoader"
	# The Moosling's and the fox's libraries come through the one builder
	# (CreatureLibraryBuilder): checked before they are adopted, a failed one is FAILED.
	add_child(frame_loader)
	# What spawns in the tick it is called for is loaded from the mounting
	# on: a cave's whole plan and its waters' fish (WorldSpaces waits for them
	# before the player is let in) and a saved companion's Moosling.
	if world.cave!=null:
		_ahead = CaveResidents.roots(cave_plan,world.cave,residents.chamber)
		CaveResidents.ask(frame_loader,cave_plan,world.cave,residents.chamber,self,AHEAD_ROLE,residents.on_loaded)
		_ahead.append_array(fishes.ask_cave(AHEAD_ROLE))
	elif authority!=null and not authority.state.is_empty() and not authority.companion().is_empty(): _ahead = [Moosling.DATA_ROOT]
	if world.cave==null and not _ahead.is_empty(): frame_loader.request(_ahead,func() -> void: pass,self,AHEAD_ROLE)
	var exclude: Array[RID] = [world.get_node("BootstrapSurface").get_rid()]
	var space := world.get_world_3d()
	ground = func(x: float, z: float, from_y: float) -> Dictionary:
		return MobFooting.probe(space.direct_space_state,x,z,from_y,exclude)
	world.chunk_resident.connect(_on_chunk_resident)
	world.chunk_evicted.connect(_on_chunk_evicted)
	world.fallback_activated.connect(clear)
	# The companion stays with the parked overworld while its player is in a cave.
	if world.cave==null: world.chunk_resident.connect(func(_key: String, _coord: ChunkCoord) -> void: restore_companion(),CONNECT_ONE_SHOT)
	sync_from_authority()

## Rebuilds cooldown mirrors after a new or loaded session.
func sync_from_authority() -> void:
	defeated_until.clear()
	spawn_generation.clear()
	if authority==null or authority.state.is_empty(): return
	for spawn_id: String in authority.state.mobs.defeated:
		var entry: Dictionary = authority.state.mobs.defeated[spawn_id]
		defeated_until[spawn_id] = int(entry.respawn_at)
		spawn_generation[spawn_id] = int(entry.generation)

## A saved companion rejoins beside the player once ground is resident. Its
## library is asked for when the world is mounted (`_ahead`); the rejoining
## itself stays in this call, behind the loading screen or the menu's reload
## (one that came later could be tamed over: Codex's read, 2026-10-13).
func restore_companion() -> void:
	if authority==null: return
	var saved := authority.companion()
	if saved.is_empty() or (companion!=null and is_instance_valid(companion) and companion.entity.entity_id==saved.spawn_id): return
	# A companion whose library failed to load stays away this session (no
	# build on the main thread, Codex read m); its save is left as it is.
	if CreatureFrameLoader.failed_roots.has(Moosling.DATA_ROOT):
		push_warning("MobDirector: the companion's library failed to load; it does not rejoin")
		return
	if companion!=null and is_instance_valid(companion): companion.queue_free()
	var wild: Moosling = mooslings.get(saved.spawn_id)
	if wild!=null:
		mooslings.erase(saved.spawn_id)
		wild.queue_free()
	var moosling := Moosling.new()
	moosling.name = "Companion"
	ActorContact.enter(self,moosling,player.global_position+Vector3(-1.2,0,0.6))
	var entity := Entity.create(saved.spawn_id,"moosling",1,saved.element,"player_companion",40.0)
	moosling.configure(entity,player,ground,saved.spawn_id.hash()|1)
	moosling.follow()
	companion = moosling
	# It travels with the player: it keeps its library while it exists.
	CreatureLibraries.own(Moosling.DATA_ROOT,moosling,COMPANION_ROLE)

## Called after a session load replaced the authority state.
func reload_from_authority() -> void:
	clear()
	if companion!=null and is_instance_valid(companion): companion.queue_free()
	companion = null
	sync_from_authority()
	restore_companion()

## The starter's spot as the world's spawn search found it.
func _on_spawn_anchor() -> void:
	if world.spawn_found.has(STARTER_SEARCH):
		_starter_world = world
		_starter_anchor = world.spawn_anchor
		_starter = world.spawn_found[STARTER_SEARCH]
	_clear_starter()

## Keeps the props off the starter's spot.
func _clear_starter() -> void:
	world.prop_field.clearings.append([starter_position(),STARTER_CLEARING])

## Starter Moosling stands on open ground near the (terrain-aware) spawn.
func starter_position() -> Vector3:
	if world==null or world.runtime==null or world.runtime.generator==null: return STARTER_MOOSLING
	# The search reads the generator and the spawn alone: once per world.
	if _starter_world!=world or _starter_anchor!=world.spawn_anchor:
		_starter_world = world
		_starter_anchor = world.spawn_anchor
		_starter = _starter_near(world.runtime.generator,world.spawn_anchor)
	return _starter

## The starter's spot for a spawn anchor: a pure function of the generator
## (also asked on the spawn search's worker).
static func _starter_near(generator: TerracedWorldGenerator, anchor: Vector3) -> Vector3:
	# Never on the player's spawn (v5 has fewer wide flat meadows, so the
	# nearest open point was often the spawn itself), and on the spawn's own
	# terrace where one is near (v6 cliffs: user 2026-09-29), else anywhere.
	var near: Vector3 = anchor+STARTER_MOOSLING-WorldRoot.SPAWN
	var level := roundi(anchor.y/TerracedWorldGenerator.STEP_METRES)
	var found := TerrainSpots.near(generator,near,STARTER_RING,1,anchor,STARTER_SPACING,level)
	return found if found!=near else TerrainSpots.near(generator,near,STARTER_RING,1,anchor,STARTER_SPACING)

static func moosling_for(seed: WorldSeed, coord: ChunkCoord, starter_at: Vector3 = STARTER_MOOSLING) -> Dictionary:
	var starter_coord := ChunkRuntimeCoordinator.coord_for_position(starter_at)
	var digest := seed.domain_hash("companions",coord.key())
	var starter := coord.key()==starter_coord.key()
	if not starter and digest.substr(0,7).hex_to_int()/float(0x10000000)>=MOOSLING_CHANCE: return {}
	var x := starter_at.x if starter else coord.x*16.0+2.0+digest.substr(7,7).hex_to_int()/float(0x10000000)*12.0
	var z := starter_at.z if starter else coord.y*16.0+2.0+digest.substr(14,7).hex_to_int()/float(0x10000000)*12.0
	# Mooslings are fragments of Sylvaroth's essence (AncientRegistry), so
	# they always carry nature.
	var element: String = AncientRegistry.fragment_element("moosling")
	return {"spawn_id":"moosling@"+coord.key(),"x":x,"z":z,"element":element,"rng":digest.substr(28,8).hex_to_int()|1}

static func fadenfuchs_for(seed: WorldSeed, coord: ChunkCoord) -> Dictionary:
	var digest := seed.domain_hash("fadenfuchs",coord.key())
	if digest.substr(0,7).hex_to_int()/float(0x10000000)>=FADENFUCHS_CHANCE: return {}
	var x := coord.x*16.0+2.0+digest.substr(7,7).hex_to_int()/float(0x10000000)*12.0
	var z := coord.y*16.0+2.0+digest.substr(14,7).hex_to_int()/float(0x10000000)*12.0
	var element_roll := digest.substr(21,4).hex_to_int()%1000
	var element: String = Entity.SPECIAL_ELEMENTS[element_roll%3] if element_roll<9 else Entity.BASE_ELEMENTS[element_roll%Entity.BASE_ELEMENTS.size()]
	var juvenile := digest.substr(25,3).hex_to_int()%1000<int(FADENFUCHS_JUVENILE_CHANCE*1000.0)
	return {"spawn_id":"fadenfuchs@"+coord.key(),"x":x,"z":z,"element":element,"juvenile":juvenile,
		"rng":digest.substr(28,8).hex_to_int()|1}

## What a chunk of the overworld plans, one entry a kind: the libraries its
## creatures wait for (`roots`) and their spawn. A Slime site names the plain
## Slime's library and the `site`: its group's forms follow from that
## library's data and the biome the site lies in (group_roots). Its
## residency spawns by this plan and the ring ahead loads by it
## (KindsAhead), so a kind added here is loaded ahead too.
func chunk_plan(key: String, coord: ChunkCoord) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var seed := world.runtime.seed
	if not moosling_for(seed,coord,starter_position()).is_empty():
		plan.append({"roots":[Moosling.DATA_ROOT] as Array[String],"spawn":_spawn_moosling.bind(key,coord)})
	var fox := fadenfuchs_for(seed,coord)
	if not fox.is_empty():
		plan.append({"roots":[Fadenfuchs.JUVENILE_DATA_ROOT if fox.juvenile else Fadenfuchs.DATA_ROOT] as Array[String],"spawn":_spawn_fadenfuchs.bind(key,coord)})
	var site := SlimeHabitat.site(seed,coord)
	if not site.is_empty():
		plan.append({"roots":[SlimeMotion.DATA_ROOT] as Array[String],"site":site,"spawn":_spawn_slimes.bind(key,coord)})
	for kind: String in FragmentSpawner.KINDS:
		if fragments.plans(coord,kind): plan.append({"roots":FragmentSpawner.roots(kind),"spawn":fragments.spawn_kind.bind(key,coord,kind)})
	plan.append_array(fishes.entries(key,coord))
	return plan

## The spawns of a resident chunk run as jobs of the chunk, one per planned
## kind, inside the world's frame budget (evicting the chunk drops the
## waiting ones), each once its creature's frames are loaded (frame_loader;
## asked for a ring ahead, KindsAhead).
## A stage keeps the world's own mobs and wild fish off (FishStage): no chunk
## that becomes resident brings any. Switching the director off is not
## enough: the world's signal still reaches it (Codex 2026-10-27).
func stand_down() -> void:
	if world!=null and world.chunk_resident.is_connected(_on_chunk_resident): world.chunk_resident.disconnect(_on_chunk_resident)

func _on_chunk_resident(key: String, coord: ChunkCoord) -> void:
	# A cave holds what its plan names, nothing of the overworld's (its fish its waters').
	if world.cave!=null:
		residents.on_resident(key,coord)
		for entry: Dictionary in fishes.entries(key,coord): _spawn_loaded(key,entry.roots,entry.spawn)
		return
	# The ring ahead plans its chunks over frames: one about to be resident first.
	ahead.ensure(key)
	for entry: Dictionary in chunk_plan(key,coord):
		var spawn: Callable = entry.spawn
		if not entry.has("site"):
			_spawn_loaded(key,entry.roots,spawn)
			continue
		# A form's library is named by the plain one's data: the plain one
		# first, then the forms of the group that lives round the site.
		var site: Dictionary = entry.site
		_ask(key,entry.roots,func() -> void:
			if CreatureFrameLoader.failed_roots.has(SlimeMotion.DATA_ROOT) or world==null or not world.terrain.has(key): return
			_spawn_loaded(key,group_roots(site,biome_at(Vector3(site.x,0.0,site.z))),spawn))

## Asks the app's loader for the libraries of a cave's whole plan (CavePlan,
## made on a worker while the rift draws the player in) before the cave is
## mounted (WorldSpaces), so its director finds them held and lets the
## player in as soon as the cave is ready. `owner` keeps them under `role`
## until it drops it (the cave is left) or is freed.
static func ask_cave_libraries(owner_app: Node, plan: CavePlan, owner: Object, role: String) -> void:
	CaveResidents.ask(CreatureFrameLoader.of(owner_app),plan.spawns,plan.layout,plan.chamber,owner,role)

## The libraries a group of Slimes of these elements needs before it spawns
## (the plain Slime's is loaded): each form's, and that of the lump a Slime
## spits (FragmentSpawner.roots has the why).
## The projectile a Slime spits (game/data/projectiles).
const SPIT_SPEC := "gel_lump"

## Whether a Slime's spit can be made (its spec read and its export there).
static func can_spit() -> bool:
	var lump := ProjectileSpec.of(SPIT_SPEC)
	return lump!=null and lump.available()

static func slime_roots(elements: Array[String]) -> Array[String]:
	var roots: Array[String] = []
	for element: String in elements:
		var root := SlimeForm.root(SlimeMotion.DATA_ROOT,element)
		if not roots.has(root): roots.append(root)
	var lump := ProjectileSpec.of(SPIT_SPEC)
	if lump!=null: roots.append(lump.root)
	return roots

## slime_roots of the group of a Slime `site` whose spot lies in `biome`.
static func group_roots(site: Dictionary, biome: String) -> Array[String]:
	var elements: Array[String] = []
	for slime: Dictionary in SlimeHabitat.group(site,biome): elements.append(str(slime.element))
	return slime_roots(elements)

## Whether the libraries asked for at the mounting are loaded.
func creatures_loaded() -> bool:
	return _ahead.all(frame_loader.loaded) and (residents==null or residents.loaded)

## The world start's creature libraries as (done, total): a source of the
## load's warm-up phase (App adds the director), so the world is revealed
## only once the start area's and the ring's kinds (KindsAhead) and the
## mounting's (`_ahead`) are loaded. A world start has no deadline (the
## user, 2026-10-09); a library that failed counts as done. A director kept
## off (a stage: AncientStage, ElementalStage) spawns nothing and holds
## nothing.
func counters() -> Vector2i:
	if process_mode==Node.PROCESS_MODE_DISABLED: return Vector2i.ZERO
	var read := ahead.counters()
	for root: String in _ahead:
		read.y += 1
		if frame_loader.loaded(root): read.x += 1
	return read

## Queues `spawn` as a job of the chunk `key` once the libraries `roots` are
## loaded, if the chunk is still resident then. The chunk owns them while it
## is resident (CHUNK_ROLE, dropped at its eviction): a kind stays loaded
## while the player is near it. A library that failed to load spawns nothing.
func _spawn_loaded(key: String, roots: Array[String], spawn: Callable) -> void:
	_ask(key,roots,func() -> void:
		if roots.any(func(root: String) -> bool: return CreatureFrameLoader.failed_roots.has(root)): return
		if world!=null and world.terrain.has(key): world.queue_job(SPAWN_JOB,key,spawn))

## Asks for the libraries of a resident chunk's creatures under the chunk's
## role. Notes a root the ring ahead did not hold, and, in a run with loader
## threads, a request that had to wait for its libraries (KindsAhead).
func _ask(key: String, roots: Array[String], then: Callable) -> void:
	for root: String in roots:
		if not CreatureLibraries.owned_by(root,self,KindsAhead.ROLE): KindsAhead.unplanned.append(root+"@"+key)
	if roots.all(frame_loader.loaded):
		frame_loader.request(roots,then,self,CHUNK_ROLE+key)
		return
	var number := KindsAhead.waiting(",".join(roots)+"@"+key,Time.get_ticks_usec())
	frame_loader.request(roots,func() -> void:
		KindsAhead.answered(number)
		then.call(),self,CHUNK_ROLE+key)

## The surface biome at `point` before its chunk is resident: the
## generator's own (TerrainNaturalField), the one its resident cell carries
## too (biome_at).
func planned_biome(point: Vector3) -> String:
	if world==null or world.authority==null or world.authority.natural==null: return ""
	return world.authority.natural.biome(TerrainEdits.column_at(point.x,point.z))

## A4: no wild mob spawns on a rift-core plot, hostile ones keep out of it.
func on_plot(point: Vector3) -> bool:
	return world!=null and world.builds!=null and not world.builds.plot_at(TerrainEdits.column_at(point.x,point.z)).is_empty()

func _spawn_moosling(key: String, coord: ChunkCoord) -> void:
	var spawn := moosling_for(world.runtime.seed,coord,starter_position())
	if spawn.is_empty() or mooslings.has(spawn.spawn_id): return
	var spot := world.open_spot_near(spawn.x,spawn.z)
	if spot.is_empty() or on_plot(Vector3(spot.x,0,spot.z)): return
	spawn.x = spot.x
	spawn.z = spot.z
	if companion!=null and is_instance_valid(companion) and companion.entity.entity_id==spawn.spawn_id: return
	var hit := world.terrain_ray(spawn.x,spawn.z)
	if hit.is_empty(): return
	var moosling := Moosling.new()
	moosling.name = "Moosling_"+coord.key().replace(",","_").replace("-","n")
	ActorContact.enter(self,moosling,hit.position)
	moosling.configure(Entity.create(spawn.spawn_id,"moosling",1,spawn.element,"wild",40.0),player,ground,spawn.rng)
	moosling.tamed.connect(_on_moosling_tamed.bind(spawn.spawn_id))
	mooslings[spawn.spawn_id] = moosling
	chunk_spawns[key] = chunk_spawns.get(key,[])+[spawn.spawn_id]

func _spawn_fadenfuchs(key: String, coord: ChunkCoord) -> void:
	var spawn := fadenfuchs_for(world.runtime.seed,coord)
	if spawn.is_empty() or foxes.has(spawn.spawn_id): return
	if Vector2(spawn.x-world.spawn_anchor.x,spawn.z-world.spawn_anchor.z).length()<START_CLEARING: return
	var spot := world.open_spot_near(spawn.x,spawn.z)
	if spot.is_empty() or on_plot(Vector3(spot.x,0,spot.z)): return
	var hit := world.terrain_ray(spot.x,spot.z)
	if hit.is_empty(): return
	var fox := Fadenfuchs.new()
	fox.name = "Fadenfuchs_"+coord.key().replace(",","_").replace("-","n")
	fox.configure(Entity.create(spawn.spawn_id,"fadenfuchs",1,spawn.element,"wild",40.0),player,ground,spawn.rng,spawn.juvenile)
	ActorContact.enter(self,fox,hit.position)
	fox.home = hit.position
	foxes[spawn.spawn_id] = fox
	chunk_spawns[key] = chunk_spawns.get(key,[])+[spawn.spawn_id]

func _on_moosling_tamed(moosling: Moosling, spawn_id: String) -> void:
	# The active companion leaves chunk ownership and travels with the player.
	mooslings.erase(spawn_id)
	companion = moosling
	CreatureLibraries.own(Moosling.DATA_ROOT,moosling,COMPANION_ROLE)
	if authority!=null: authority.set_companion(spawn_id,moosling.entity.primary_element)

func interact() -> bool:
	if companion!=null and is_instance_valid(companion): return false
	for moosling: Moosling in mooslings.values():
		if is_instance_valid(moosling) and moosling.tame(): return true
	return false

## The minute of the day (below 0: no clock).
func minute_of_day() -> int:
	return int(authority.state.minute) if authority!=null and not authority.state.is_empty() else -1

## The surface biome at `point` ("": no resident ground).
func biome_at(point: Vector3) -> String:
	return str(world.cell_at(point.x,point.z).get("biome",""))

## The ring ahead follows the world's streaming centre (KindsAhead).
func _process(_delta: float) -> void:
	ahead.follow()

## A celestial element's slimes rise where their time of day begins.
func _physics_process(delta: float) -> void:
	_celestial_look -= delta
	if _celestial_look>0.0 or world==null or celestial_chunks.is_empty(): return
	_celestial_look = CELESTIAL_LOOK_S
	for key: String in celestial_chunks.keys(): _spawn_slimes(key,celestial_chunks[key])

## The slimes of a chunk (SlimeHabitat: a group of one element, by the biome
## at their planned spot). A celestial element's are there in their time of
## day alone: their chunk is looked at again while it is resident.
func _spawn_slimes(key: String, coord: ChunkCoord) -> void:
	var spot := SlimeHabitat.site(world.runtime.seed,coord)
	if spot.is_empty(): return
	if Vector2(spot.x-world.spawn_anchor.x,spot.z-world.spawn_anchor.z).length()<START_CLEARING: return
	var group := SlimeHabitat.group(spot,biome_at(Vector3(spot.x,0.0,spot.z)))
	var of_element: String = group[0].element
	if SlimeHabitat.TIMES.has(of_element): celestial_chunks[key] = coord
	if not SlimeHabitat.present(of_element,minute_of_day()): return
	var pack: Array[SlimeBrain] = []
	var stood: Array[Vector2] = []
	for spawn: Dictionary in group:
		var brain: SlimeBrain = brains.get(spawn.spawn_id)
		if brain==null: brain = _spawn_slime(key,spawn,stood)
		if brain==null: continue
		pack.append(brain)
		stood.append(Vector2(brain.home.x,brain.home.z))
	for brain: SlimeBrain in pack:
		brain.mates.assign(pack.filter(func(other: SlimeBrain) -> bool: return other!=brain))

## One slime of a group on the open ground nearest its planned place (null:
## none: no ground, a plot, its cooldown); `stood`: where its group stands.
func _spawn_slime(key: String, spawn: Dictionary, stood: Array[Vector2]) -> SlimeBrain:
	var id: String = spawn.spawn_id
	if fallen.has(id) or (authority!=null and authority.total_minutes()<int(defeated_until.get(id,0))): return null
	# Terraces: shift onto the nearest open cell instead of dropping the spawn.
	var spot := world.open_spot_near(spawn.x,spawn.z)
	if spot.is_empty(): return null
	var at := Vector2(spot.x,spot.z)
	for other: Vector2 in stood:
		if at.distance_to(other)>=SLIME_APART: continue
		var away := Vector2(spawn.x,spawn.z)-other
		at = other+(away.normalized() if not away.is_zero_approx() else Vector2.RIGHT)*SLIME_APART
	if on_plot(Vector3(at.x,0,at.y)) or not world.ground.is_open_ground(at.x,at.y): return null
	var hit := world.terrain_ray(at.x,at.y)
	if hit.is_empty(): return null
	var generation: int = spawn_generation.get(id,0)
	var entity := Entity.create(id+"#"+str(generation),"slime",spawn.level,spawn.element,"hostile",
		SlimeBrain.BASE_HEALTH*float(SlimeBrain.SIZES[spawn.size].health)*(1.0+0.1*(spawn.level-1)))
	var slime := SlimeMotion.new()
	slime.name = "Slime_"+id.get_slice("@",1).replace(",","_").replace("-","n").replace(":","_")
	slime.collision_layer = PhysicsLayers.MOBS
	slime.collision_mask = PhysicsLayers.MOB_MASK
	ActorContact.enter(self,slime,hit.position)
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	# A body that cannot be dressed is not started (fails closed).
	if not brain.configure(slime,entity,spawn.size,player,ground,spawn.rng):
		slime.queue_free()
		return null
	# It keeps to the biome it was born in and lives by the day's clock.
	brain.home_biome = biome_at(hit.position)
	brain.biome_at = biome_at
	brain.clock = minute_of_day
	# Hostile mobs keep out of plots and 4 m around lights (A4.5).
	brain.avoid = func(point: Vector3) -> bool: return on_plot(point) or world.near_built_light(point)
	brain.defeated.connect(_on_defeated.bind(id))
	brain.faded.connect(_on_faded.bind(id))
	MobBars.show_creature(entity,slime,SlimeMotion.BODY_HEIGHT*slime.body_scale,brain.fights_player)
	slime.contact_hit.connect(_on_slime_contact.bind(brain))
	slime.flung.connect(_on_slime_flung)
	slime.marker_reached.connect(_on_slime_marker.bind(brain))
	brains[id] = brain
	if not id in chunk_spawns.get(key,[]): chunk_spawns[key] = chunk_spawns.get(key,[])+[id]
	return brain

func _on_chunk_evicted(key: String) -> void:
	for spawn_id: String in chunk_spawns.get(key,[]):
		var brain: SlimeBrain = brains.get(spawn_id)
		# Unchanged wild mobs sleep by removal and reconstruct from seed.
		if brain!=null and brain.state!=SlimeBrain.State.DEAD:
			brain.motion.queue_free()
			brains.erase(spawn_id)
		var moosling: Moosling = mooslings.get(spawn_id)
		if moosling!=null:
			moosling.queue_free()
			mooslings.erase(spawn_id)
		var fox: Fadenfuchs = foxes.get(spawn_id)
		if fox!=null:
			fox.queue_free()
			foxes.erase(spawn_id)
		fallen.erase(spawn_id)
	chunk_spawns.erase(key)
	celestial_chunks.erase(key)
	fragments.on_evicted(key)
	fishes.on_evicted(key)
	if residents!=null: residents.on_evicted(key)
	# Its kinds are no longer kept for it; a kind no other chunk plans goes after the grace.
	CreatureLibraries.disown_role(self,CHUNK_ROLE+key)

## A slime's time of day is over and it has melted away: no defeat, no
## essence; its chunk's next look raises it again in its time.
func _on_faded(_brain: SlimeBrain, spawn_id: String) -> void:
	brains.erase(spawn_id)

func _on_defeated(_brain: SlimeBrain, spawn_id: String) -> void:
	brains.erase(spawn_id)
	# Only while its chunk is looked at again (a celestial slime's, still resident).
	if celestial_chunks.has(spawn_id.get_slice("@",1).get_slice(":",0)): fallen[spawn_id] = true
	record_defeat(spawn_id)
	if authority!=null:
		# A defeated Slime leaves a little rift essence (A4); the local player
		# is the only one who fights until co-op attribution (A5).
		authority.credit_matter(credited_actor(),{"essence":MaterialRegistry.ESSENCE_SLIME})

## Every defeated spawn (slimes, fragments) waits `respawn_minutes` (a cave's
## warden its calm, `minutes`) and comes back as a new entity (generation);
## the authority keeps both. Returns the new generation.
func record_defeat(spawn_id: String, minutes: int = -1) -> int:
	if world!=null and world.cave!=null: visit_defeated[spawn_id] = true
	defeated_until[spawn_id] = (authority.total_minutes() if authority!=null else 0)+(respawn_minutes if minutes<0 else minutes)
	spawn_generation[spawn_id] = int(spawn_generation.get(spawn_id,0))+1
	if authority!=null:
		authority.mark_defeated(spawn_id,defeated_until[spawn_id],spawn_generation[spawn_id])
	return spawn_generation[spawn_id]

## A slime's lunge touched the player: a blow at the slime (WorldImpacts)
## that also meets whatever creature stands right at it.
func _on_slime_contact(target: Node3D, brain: SlimeBrain) -> void:
	var impacts := WorldImpacts.dealing(self)
	if target!=player or brain.state==SlimeBrain.State.DEAD or impacts==null: return
	var slime := brain.motion
	impacts.strike({"at":slime.global_position,"reach":slime.body_radius+SlimeMotion.CONTACT_MARGIN,"sure":[player],
		"damage":SlimeBrain.CONTACT_DAMAGE*brain.reach(),"push":SlimeBrain.CONTACT_PUSH*brain.reach(),"element":brain.entity.primary_element,
		"effects":brain.touch_effects(),
		"source":slime,"name":"slime","weight":SlimeMotion.WEIGHT*slime.body_scale,"ground":false})

## A slime flung its spit (SlimeBrain._spit through Creature.fling): the lump
## flies through the one throw path (Flinging; the spec `gel_lump` hits only
## the player).
func _on_slime_flung(launch: ProjectileLaunch) -> void:
	Flinging.throw(self,world,launch)

## A flame slime's lunge landed (the marker its hit window ends on): it
## leaves embers there for a moment (the ground effect `slime_embers`, its
## reach by the slime's size).
func _on_slime_marker(label: String, brain: SlimeBrain) -> void:
	if label!=SLIME_LANDING or brain.state==SlimeBrain.State.DEAD or not brain.leaves_embers(): return
	var slime := brain.motion
	var hit := world.terrain_ray(slime.global_position.x,slime.global_position.z,RID(),slime.global_position.y+MobFooting.HEADROOM)
	GroundEffect.leave(slime,SLIME_EMBERS_EFFECT,hit.position if not hit.is_empty() else slime.global_position,{GroundEffect.SCALE:slime.body_scale})

## Mining noise (the rift tool dissolved `materials` at `at`).
func noise(at: Vector3, materials: Array) -> void:
	fragments.noise(at,materials)
	fishes.noise(at)
	for brain: SlimeBrain in brains.values():
		if is_instance_valid(brain): brain.hear(at)

func clear() -> void:
	ahead.clear()
	fragments.clear()
	fishes.clear()
	if residents!=null: residents.clear()
	for brain: SlimeBrain in brains.values():
		if is_instance_valid(brain): brain.motion.queue_free()
	brains.clear()
	for child: Node in get_children():
		if child is MobProjectile or child is GroundEffect: child.queue_free()
	for moosling: Moosling in mooslings.values():
		if is_instance_valid(moosling): moosling.queue_free()
	mooslings.clear()
	for fox: Fadenfuchs in foxes.values():
		if is_instance_valid(fox): fox.queue_free()
	foxes.clear()
	chunk_spawns.clear()
	celestial_chunks.clear()
	fallen.clear()
