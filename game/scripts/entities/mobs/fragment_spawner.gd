class_name FragmentSpawner
extends Node3D
## Spawns and resolves the fragment creatures for MobDirector (user decisions
## 2026-09-29, fragment-mobs-brief.md): Glutkaefer in the ash fields (60 % of
## the ash chunks, groups of 2-3), Eisschnepfe over snow (10 % of the snow
## chunks, one or a pair), Kiesel-Molch on stone (15 % of the stone chunks,
## alone). Spawn identity is deterministic (seed + chunk + index); defeated
## individuals wait for the same cooldown as slimes (MobDirector.record_defeat).
## Slag puddles and drops go through the DuskrootWorld authority (the
## creatures' strikes through WorldImpacts).
## A kind without its runtime export (library.json) does not spawn.
## The cave creatures (Erzknacker, Hohlspinne, Glimmfalter; user 2026-10-10)
## have no biome: they stand only where a cave's plan names them (CaveSpawns),
## the Erzknacker at its vein, the Hohlspinne at its wall or thread spot, the
## Glimmfalter as a swarm of moths at a find. In a cave (user 2026-10-16) a
## Hohlspinne's site in a built light stays empty while the light stands, an
## Erzknacker whose vein was mined moves to another (CaveSpawns.settle), and
## the arrival hall is a shelter every cave creature keeps out of (`avoid`).

## kind -> spawn rule: the chunk biome at the spawn point, chance per chunk,
## group size range, the Entity faction and health, what it leaves and where
## its runtime export lives; `flings`: the export of what it flings
## (MobProjectile), loaded with its own; `bar`: false shows no health bar,
## only its damage numbers (the Glimmfalter, user 2026-10-14).
const KINDS := {
	"glutkaefer": {"biome":"ash","chance":0.6,"group":[2,3],"faction":"hostile","health":Glutkaefer.MAX_HEALTH,
		"matter":"basalt","ingredient":"glimmer_shard","root":Glutkaefer.DATA_ROOT},
	"eisschnepfe": {"biome":"snow","chance":0.1,"group":[1,2],"faction":"hostile","health":Eisschnepfe.MAX_HEALTH,
		"matter":"ice","ingredient":"frost_down","root":Eisschnepfe.DATA_ROOT,"flings":IceShard.DATA_ROOT},
	"kieselmolch": {"biome":"stone","chance":0.15,"group":[1,1],"faction":"wild","health":Kieselmolch.MAX_HEALTH,
		"matter":"stone","ingredient":"sediment_core","root":Kieselmolch.DATA_ROOT},
	# Cave only (no biome, no chance). The Erzknacker leaves the ore on its back
	# (its spawn's `ore`), a moth one glow dust.
	Erzknacker.KIND: {"biome":"","faction":"wild","health":Erzknacker.MAX_HEALTH,"matter":"","ingredient":"","root":Erzknacker.DATA_ROOT,"flings":RockSplinter.DATA_ROOT},
	Hohlspinne.KIND: {"biome":"","faction":"hostile","health":Hohlspinne.MAX_HEALTH,"matter":"fibre","ingredient":"spider_silk","root":Hohlspinne.DATA_ROOT,"flings":WebLump.DATA_ROOT},
	Glimmfalter.KIND: {"biome":"","faction":"wild","health":Glimmfalter.MAX_HEALTH,"matter":"glow_dust","amount":[1,1],"ingredient":"","root":Glimmfalter.DATA_ROOT,"bar":false},
}
## A moth of a swarm: its spawn id is its swarm's with its number.
const MOTH_ID := "%s/%d"
## A swarm rests this far before a find, on the open floor (m).
const SWARM_BEFORE := 1.0
## Each member of a group rolls from its group's number plus this step times its index.
const RNG_STEP := 7919
## Group members stand this far apart around the group centre (m).
const GROUP_SPREAD := 2.2
## The group centre lies this far inside its chunk, within SPAWN_SPAN (m).
const SPAWN_MARGIN := 3.0
const SPAWN_SPAN := 10.0
## The Eisschnepfe hears smashed ice, snow and crystal; the Glutkaefer any mining.
const FROST_NOISES := ["ice","snow","crystal_stone","crystal_grass","glass"]

var director: MobDirector
var mobs: Dictionary = {}        # spawn_id -> FragmentMob
var chunk_spawns: Dictionary = {} # chunk key -> Array[spawn_id]
var swarms: Dictionary = {}       # swarm spawn_id -> GlimmfalterSwarm

func configure(owner_director: MobDirector) -> void:
	director = owner_director

## Deterministic spawn plan of one chunk and kind: [] or a group of
## {spawn_id, x, z, rng}.
static func plan(seed: WorldSeed, coord: ChunkCoord, kind: String) -> Array:
	var rule: Dictionary = KINDS[kind]
	var digest := seed.domain_hash(kind,coord.key())
	if digest.substr(0,7).hex_to_int()/float(0x10000000)>=float(rule.chance): return []
	var chunk := ChunkRuntimeCoordinator.CHUNK_METRES
	var centre_x := coord.x*chunk+SPAWN_MARGIN+digest.substr(7,7).hex_to_int()/float(0x10000000)*SPAWN_SPAN
	var centre_z := coord.y*chunk+SPAWN_MARGIN+digest.substr(14,7).hex_to_int()/float(0x10000000)*SPAWN_SPAN
	var low := int(rule.group[0])
	var count := low+digest.substr(21,4).hex_to_int()%(int(rule.group[1])-low+1)
	var group := []
	for i in range(count):
		var angle := TAU*float(i)/float(count)+float(digest.substr(25,3).hex_to_int())/4096.0*TAU
		var spread := GROUP_SPREAD if count>1 else 0.0
		group.append({"spawn_id":"%s@%s:%d" % [kind,coord.key(),i],"x":centre_x+cos(angle)*spread,
			"z":centre_z+sin(angle)*spread,"rng":(digest.substr(28,8).hex_to_int()+i*RNG_STEP)|1})
	return group

## True when the chunk plans creatures of `kind` and their export exists. A
## cave's kinds have no biome: they come from its plan (on_cave_resident).
## The libraries a creature of `kind` needs before it spawns: its own and
## that of what it flings. A projectile's library was built in the tick of
## its first launch (22 to 24 ms of one frame, read on 2026-10-13).
static func roots(kind: String) -> Array[String]:
	var needed: Array[String] = [str(KINDS[kind].root)]
	if KINDS[kind].has("flings"): needed.append(str(KINDS[kind].flings))
	return needed

## Whether a library a creature of `kind` needs failed to load: it stays away,
## checked before anything reads its library (CreatureFrameLoader.failed_roots).
static func failed(kind: String) -> bool:
	return roots(kind).any(func(root: String) -> bool: return CreatureFrameLoader.failed_roots.has(root))

func plans(coord: ChunkCoord, kind: String) -> bool:
	if str(KINDS[kind].biome).is_empty(): return false
	return FragmentMob.library_exists(str(KINDS[kind].root)) and not plan(director.world.runtime.seed,coord,kind).is_empty()

## Spawns the chunk's creatures of one kind.
func spawn_kind(key: String, coord: ChunkCoord, kind: String) -> void:
	if not FragmentMob.library_exists(str(KINDS[kind].root)): return
	for spawn: Dictionary in plan(director.world.runtime.seed,coord,kind):
		_spawn(key,kind,spawn)

## The libraries a cave's plan needs: each kind's and that of what it
## flings. A cave's creatures spawn in the tick their chunk is resident (one
## that came later would miss what happens to its find or its place
## meanwhile), so MobDirector asks for these when the cave is mounted and
## WorldSpaces lets the player in once they are loaded.
static func plan_roots(plan: Array[Dictionary]) -> Array[String]:
	var needed: Array[String] = []
	for spawn: Dictionary in plan:
		var kind := str(spawn.kind)
		if not KINDS.has(kind): continue
		for root: String in roots(kind):
			if not needed.has(root): needed.append(root)
	return needed

## A cave chunk's planned creatures (CaveSpawns), as the cave stands now.
func on_cave_resident(key: String, coord: ChunkCoord) -> void:
	var world := director.world
	if not world.find_mined.is_connected(_on_find_mined): world.find_mined.connect(_on_find_mined)
	var impacts := WorldImpacts.of(self)
	if impacts!=null and not impacts.landed.is_connected(_on_blow_landed): impacts.landed.connect(_on_blow_landed)
	for spawn: Dictionary in CaveSpawns.settle(director.cave_plan,world.finds_left(),director.residents.chamber_room() if director.residents!=null else -1):
		var kind := str(spawn.kind)
		if not KINDS.has(kind) or CaveSpawns.chunk_of(spawn)!=Vector2i(coord.x,coord.y): continue
		if not FragmentMob.library_exists(str(KINDS[kind].root)) or failed(kind): continue
		if kind==Glimmfalter.KIND: _spawn_swarm(key,spawn)
		else: _spawn(key,kind,spawn)

## A swarm's moths, each a figure of its own with its own spawn id; a fallen
## moth stays away like any defeated creature, the others still fly.
func _spawn_swarm(key: String, spawn: Dictionary) -> void:
	# Its library is read below: a failed one stays unread (no build on the main thread).
	if failed(Glimmfalter.KIND): return
	var id: String = spawn.spawn_id
	var library: Dictionary = FragmentMob._library(Glimmfalter.DATA_ROOT).data
	var swarm: GlimmfalterSwarm = swarms.get(id)
	if swarm==null:
		swarm = GlimmfalterSwarm.new(_swarm_route(spawn),int(spawn.rng),float(library.get("runtime",{}).get("pace_mps",{}).get(Glimmfalter.FLUTTER,0.0)))
		swarms[id] = swarm
	for index in range(int(spawn.count)):
		var place := swarm.place(index,int(spawn.count))
		var moth := _spawn(key,Glimmfalter.KIND,{"spawn_id":MOTH_ID % [id,index],"x":place.x,"z":place.z,"rng":int(spawn.rng)+index*RNG_STEP,"swarm":swarm,"index":index})
		if moth!=null: swarm.join(moth as Glimmfalter)

## The finds a swarm visits in turn: those of its storey that still stand,
## from the one it starts at, each time on to the nearest not yet visited.
func _swarm_route(spawn: Dictionary) -> Array[Vector3]:
	var world := director.world
	# Wild creatures do not wander into the arrival hall (the shelter), and a
	# swarm never rests in the warden's chamber (it may fly through it).
	var chamber := director.residents.chamber_room() if director.residents!=null else -1
	var left: Array = world.finds_left().filter(func(find: Dictionary) -> bool:
		return int(find.storey)==int(spawn.storey) and int(find.room)!=CaveSpawns.ARRIVAL_ROOM and int(find.room)!=chamber)
	var route: Array[Vector3] = []
	var at := Vector2(spawn.x,spawn.z)
	# On the arrival's storey no leg the swarm flies leads through the arrival
	# hall (the shelter): each is checked from the stop it flies from.
	var sheltered := int(spawn.storey)==int(world.cave.rooms[CaveSpawns.ARRIVAL_ROOM].storey) if world.cave!=null else false
	var flown := at
	while not left.is_empty():
		var order := range(left.size())
		order.sort_custom(func(a: int, b: int) -> bool: return at.distance_to(Vector2(left[a].x,left[a].z))<at.distance_to(Vector2(left[b].x,left[b].z)))
		var taken := -1
		var stop := Vector3.ZERO
		var lost: Array[int] = []
		for index: int in order:
			var find: Dictionary = left[index]
			# A find stands on its wall: the swarm rests on the open floor before it.
			var before := Vector2(find.x,find.z)+(find.normal as Vector2)*SWARM_BEFORE
			var hit := world.terrain_ray(before.x,before.y)
			if hit.is_empty():
				lost.append(index)
				continue
			if sheltered and CaveSpawns.through_arrival(world.cave,flown,Vector2(hit.position.x,hit.position.z)): continue
			taken = index
			stop = hit.position
			break
		if taken<0: break
		at = Vector2(left[taken].x,left[taken].z)
		flown = Vector2(stop.x,stop.z)
		route.append(stop)
		# A find with no ground before it never becomes a stop.
		lost.append(taken)
		lost.sort()
		lost.reverse()
		for index: int in lost: left.remove_at(index)
	# The swarm goes round its stops: a way back from the last to the first
	# through the shelter turns into the same legs flown backwards.
	if sheltered and route.size()>2 and CaveSpawns.through_arrival(world.cave,Vector2(route[-1].x,route[-1].z),Vector2(route[0].x,route[0].z)):
		var back := route.slice(1,route.size()-1)
		back.reverse()
		route.append_array(back)
	if route.is_empty():
		var home := world.terrain_ray(spawn.x,spawn.z)
		route.append(home.position if not home.is_empty() else Vector3(spawn.x,0.0,spawn.z))
	return route

func _spawn(key: String, kind: String, spawn: Dictionary) -> FragmentMob:
	var world := director.world
	var id: String = spawn.spawn_id
	if mobs.has(id) or director.visit_defeated.has(id): return null
	# A kind whose library failed to load stays away (no build on the main thread).
	if failed(kind): return null
	# A cave's plan keeps its arrival hall free itself and knows no biomes.
	var planned := world.cave!=null
	if not planned and Vector2(spawn.x-world.spawn_anchor.x,spawn.z-world.spawn_anchor.z).length()<MobDirector.START_CLEARING: return null
	var authority := director.authority
	if authority!=null and authority.total_minutes()<int(director.defeated_until.get(id,0)): return null
	var spot := world.open_spot_near(spawn.x,spawn.z)
	if spot.is_empty() or director.on_plot(Vector3(spot.x,0,spot.z)): return null
	if not planned and str(world.cell_at(spot.x,spot.z).get("biome",""))!=str(KINDS[kind].biome): return null
	var hit := world.terrain_ray(spot.x,spot.z)
	if hit.is_empty(): return null
	# A Hohlspinne's dark site lit by a built light stays empty while it stands
	# (its planned site: the plan keeps it out of the cave's own lights).
	if planned and kind==Hohlspinne.KIND and world.builds.near_light(Vector3(spawn.x,hit.position.y,spawn.z)): return null
	var mob: FragmentMob
	match kind:
		"glutkaefer":
			mob = Glutkaefer.new()
			(mob as Glutkaefer).spat.connect(_on_spat)
		"eisschnepfe":
			mob = Eisschnepfe.new()
			(mob as Eisschnepfe).shards_flung.connect(_on_shards_flung)
		Erzknacker.KIND:
			var beetle := Erzknacker.new()
			beetle.ore = str(spawn.get("ore",""))
			# Its vein, while it still stands (a mined one is gone for good).
			var vein: Dictionary = world.finds.by_key(str(spawn.get("find",""))) if world.finds!=null else {}
			if not vein.is_empty() and world.finds_left().has(vein):
				beetle.vein = str(vein.key)
				beetle.vein_at = Vector3(vein.x,hit.position.y,vein.z)
			beetle.splinters_flung.connect(_on_splinters_flung)
			mob = beetle
		Hohlspinne.KIND:
			var spider := Hohlspinne.new()
			var wall: Dictionary = spawn.get("wall",{})
			if not wall.is_empty():
				spider.lurk = Hohlspinne.LURK_WALL
				spider.wall_normal = Vector3((wall.normal as Vector2).x,0.0,(wall.normal as Vector2).y)
			elif not (spawn.get("thread",{}) as Dictionary).is_empty():
				spider.lurk = Hohlspinne.LURK_THREAD
			spider.lump_thrown.connect(_on_lump_thrown)
			mob = spider
		Glimmfalter.KIND:
			var moth := Glimmfalter.new()
			moth.swarm = spawn.swarm
			moth.index = int(spawn.index)
			mob = moth
		_: mob = Kieselmolch.new()
	var generation: int = director.spawn_generation.get(id,0)
	var rule: Dictionary = KINDS[kind]
	# Fragments carry their Ancient's force (AncientRegistry.fragment_element);
	# each individual its own size, and the health grows with it.
	var entity_id := id+"#"+str(generation)
	var size := FragmentMob.individual_size(entity_id)
	var record := Entity.create(entity_id,kind,1,_element(kind),str(rule.faction),
		float(rule.health)*pow(size,FragmentMob.HEALTH_EXPONENT))
	mob.name = kind.capitalize()+"_"+id.get_slice("@",1).replace(",","_").replace("-","n").replace(":","_")
	mob.configure(record,director.player,director.ground,int(spawn.rng),hit.position,size)
	if str(rule.faction)=="hostile":
		mob.avoid = func(point: Vector3) -> bool: return director.on_plot(point) or world.builds.near_light(point) or CaveSpawns.in_arrival(world.cave,point)
	elif planned: mob.avoid = func(point: Vector3) -> bool: return CaveSpawns.in_arrival(world.cave,point)
	# Placed before it comes into the world (ActorContact.enter): its first
	# state reads its place, and its physics body is registered there.
	ActorContact.enter(self,mob,hit.position)
	mob.defeated.connect(_on_defeated.bind(id,kind))
	MobBars.show_creature(record,mob,mob.body_height,mob.fights_player,false,bool(rule.get("bar",true)))
	mobs[id] = mob
	chunk_spawns[key] = chunk_spawns.get(key,[])+[id]
	return mob

## A creature's element: a fragment carries its Ancient's force, the
## Hohlspinne and the Glimmfalter their cave's rift's, the Erzknacker earth.
func _element(kind: String) -> String:
	var cave := director.world.cave
	match kind:
		Erzknacker.KIND: return Erzknacker.ELEMENT
		Hohlspinne.KIND, Glimmfalter.KIND: return str(cave.element) if cave!=null else ""
	return AncientRegistry.fragment_element(kind)


func on_evicted(key: String) -> void:
	for id: String in chunk_spawns.get(key,[]):
		var mob: FragmentMob = mobs.get(id)
		# Unchanged mobs sleep by removal and reconstruct from the seed; a
		# corpse finishes its cooldown bookkeeping first.
		if mob!=null and mob.alive():
			mob.queue_free()
			mobs.erase(id)
	chunk_spawns.erase(key)

func clear() -> void:
	for mob: FragmentMob in mobs.values():
		if is_instance_valid(mob): mob.queue_free()
	mobs.clear()
	chunk_spawns.clear()
	swarms.clear()
	for child: Node in get_children():
		if child is SlagPuddle or child is MobProjectile: child.queue_free()

## Mining noise at `at` (the dissolved materials): beetles hear any mining,
## the Eisschnepfe smashed ice, snow and crystal.
func noise(at: Vector3, materials: Array) -> void:
	var frosty := materials.any(func(id: Variant) -> bool: return str(id) in FROST_NOISES)
	for mob: FragmentMob in mobs.values():
		if not is_instance_valid(mob): continue
		if mob is Glutkaefer: (mob as Glutkaefer).hear_noise(at)
		elif mob is Erzknacker: (mob as Erzknacker).disturb(at)
		elif mob is Eisschnepfe and frosty: (mob as Eisschnepfe).hear_noise(at)

func _on_spat(mob: Glutkaefer, at: Vector3) -> void:
	var puddle := SlagPuddle.new()
	add_child(puddle)
	var hit := director.world.terrain_ray(at.x,at.z,RID(),at.y+MobFooting.HEADROOM)
	puddle.global_position = hit.position if not hit.is_empty() else at
	# It goes whole with the cave view and the Riss-Sog (CutawayPieces).
	CutawayPieces.follow(puddle)
	puddle.configure(director.player,director.authority)
	# The slag splats on the ground (the puddle itself burns who stands in it).
	var impacts := WorldImpacts.of(self)
	if impacts!=null: impacts.strike({"at":puddle.global_position,"reach":SlagPuddle.RADIUS,"source":mob,"player":false,"mobs":false,
		"element":"flame","weight":SlagPuddle.SPLAT_WEIGHT,"ground":true})

## The Eisschnepfe's salvo: each shard flies to its spot on the ground.
func _on_shards_flung(mob: Eisschnepfe, from: Vector3, targets: Array[Vector3]) -> void:
	for target: Vector3 in targets:
		var hit := director.world.terrain_ray(target.x,target.z,RID(),target.y+MobFooting.HEADROOM)
		var shard := IceShard.new()
		add_child(shard)
		# It goes with the cave view and the Riss-Sog by its thrower's ground (CutawayPieces).
		CutawayPieces.follow(shard,mob)
		shard.launch(mob,from,hit.position if not hit.is_empty() else target,Eisschnepfe.SHARD_DAMAGE*mob.size_factor,
			[{"id":"chilled","duration":Eisschnepfe.SHARD_CHILL_SECONDS,"magnitude":Eisschnepfe.CHILL_SLOW}],str(mob.entity.archetype_id),mob.size_factor)

## The Erzknacker's ground slam: its splinters fly out, each to its spot.
func _on_splinters_flung(mob: Erzknacker, from: Vector3, targets: Array[Vector3]) -> void:
	if not RockSplinter.available(): return
	for index in range(targets.size()):
		var hit := director.world.terrain_ray(targets[index].x,targets[index].z)
		var splinter := RockSplinter.new()
		splinter.form(index)
		add_child(splinter)
		# It goes with the cave view and the Riss-Sog by its thrower's ground (CutawayPieces).
		CutawayPieces.follow(splinter,mob)
		splinter.launch(mob,from,hit.position if not hit.is_empty() else targets[index],Erzknacker.SPLINTER_DAMAGE*mob.size_factor,[],
			str(mob.entity.archetype_id),mob.size_factor)

## The Hohlspinne's web lump flies to where the player stood.
func _on_lump_thrown(mob: Hohlspinne, from: Vector3, target: Vector3) -> void:
	if not WebLump.available(): return
	var hit := director.world.terrain_ray(target.x,target.z)
	var lump := WebLump.new()
	add_child(lump)
	# It goes with the cave view and the Riss-Sog by its thrower's ground (CutawayPieces).
	CutawayPieces.follow(lump,mob)
	lump.launch(mob,from,hit.position if not hit.is_empty() else target,WebLump.DAMAGE*mob.size_factor,WebLump.caught(),
		str(mob.entity.archetype_id),mob.size_factor)

## A vein was mined: the Erzknacker that lives at it turns on the player and
## has no vein any more.
func _on_find_mined(find: Dictionary, _actor: String) -> void:
	for mob: FragmentMob in mobs.values():
		var beetle := mob as Erzknacker
		if not is_instance_valid(beetle) or beetle.vein!=str(find.key): continue
		beetle.disturb(beetle.vein_at)
		beetle.lose_vein()

## The flash of a blow the player dealt: a Hohlspinne near it flinches.
func _on_blow_landed(blow: Dictionary, _report: Dictionary) -> void:
	if blow.get("source")!=director.player or not blow.has("at"): return
	for mob: FragmentMob in mobs.values():
		if is_instance_valid(mob) and mob is Hohlspinne: (mob as Hohlspinne).flash(blow.at)

func _on_defeated(mob: FragmentMob, id: String, kind: String) -> void:
	if mobs.get(id)!=mob: return
	mobs.erase(id)
	# The individual that fell (generation before the defeat) sets the drop.
	var roll_seed := hash(mob.entity.entity_id)
	director.record_defeat(id)
	if director.authority!=null:
		var gains := drops(kind,roll_seed,mob.size_factor,(mob as Erzknacker).ore if mob is Erzknacker else "")
		director.authority.credit_matter(director.credited_actor(),gains)
		var audio := AudioDirector.of(self)
		if audio!=null and not str(KINDS[kind].ingredient).is_empty() and gains.has(str(KINDS[kind].ingredient)): audio.play(&"sfx_cr_drop_ingredient",mob.global_position)
	mob.queue_free()

## Scarce drops (user 2026-09-29): 2-5 of the matter, an 8 % chance of one
## element ingredient, both growing with the individual's `size`; `roll_seed`
## (the entity id) makes it deterministic per individual, on any host.
## `matter` names what an individual leaves in place of its kind's (the
## Erzknacker: the ore on its back); a kind may set its own `amount` range and
## have no ingredient.
static func drops(kind: String, roll_seed: int, size: float = 1.0, matter: String = "") -> Dictionary:
	var rule: Dictionary = KINDS[kind]
	var random := RandomNumberGenerator.new()
	random.seed = roll_seed
	var span: Array = rule.get("amount",MaterialRegistry.DROP_AMOUNT)
	var amount := random.randi_range(int(span[0]),int(span[1]))
	var left := matter if not matter.is_empty() else str(rule.matter)
	var gains := {}
	if not left.is_empty(): gains[left] = maxi(1,roundi(float(amount)*size))
	if random.randf()<MaterialRegistry.DROP_INGREDIENT_CHANCE*size and not str(rule.ingredient).is_empty(): gains[str(rule.ingredient)] = 1
	return gains
