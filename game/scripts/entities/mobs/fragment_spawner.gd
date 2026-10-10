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

## kind -> spawn rule: the chunk biome at the spawn point, chance per chunk,
## group size range, the Entity faction and health, what it leaves and where
## its runtime export lives.
const KINDS := {
	"glutkaefer": {"biome":"ash","chance":0.6,"group":[2,3],"faction":"hostile","health":Glutkaefer.MAX_HEALTH,
		"matter":"basalt","ingredient":"glimmer_shard","root":Glutkaefer.DATA_ROOT},
	"eisschnepfe": {"biome":"snow","chance":0.1,"group":[1,2],"faction":"hostile","health":Eisschnepfe.MAX_HEALTH,
		"matter":"ice","ingredient":"frost_down","root":Eisschnepfe.DATA_ROOT},
	"kieselmolch": {"biome":"stone","chance":0.15,"group":[1,1],"faction":"wild","health":Kieselmolch.MAX_HEALTH,
		"matter":"stone","ingredient":"sediment_core","root":Kieselmolch.DATA_ROOT},
}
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
			"z":centre_z+sin(angle)*spread,"rng":(digest.substr(28,8).hex_to_int()+i*7919)|1})
	return group

func on_resident(key: String, coord: ChunkCoord) -> void:
	var world := director.world
	for kind: String in KINDS:
		if not FragmentMob.library_exists(str(KINDS[kind].root)): continue
		for spawn: Dictionary in plan(world.runtime.seed,coord,kind):
			_spawn(key,kind,spawn)

## A cave chunk's planned fragment creatures (CaveSpawns: the Kiesel-Molch).
func on_cave_resident(key: String, coord: ChunkCoord) -> void:
	for spawn: Dictionary in director.cave_plan:
		var kind := str(spawn.kind)
		if not KINDS.has(kind) or CaveSpawns.chunk_of(spawn)!=Vector2i(coord.x,coord.y): continue
		if FragmentMob.library_exists(str(KINDS[kind].root)): _spawn(key,kind,spawn)

func _spawn(key: String, kind: String, spawn: Dictionary) -> void:
	var world := director.world
	var id: String = spawn.spawn_id
	if mobs.has(id) or director.visit_defeated.has(id): return
	# A cave's plan keeps its arrival hall free itself and knows no biomes.
	var planned := world.cave!=null
	if not planned and Vector2(spawn.x-world.spawn_anchor.x,spawn.z-world.spawn_anchor.z).length()<MobDirector.START_CLEARING: return
	var authority := director.authority
	if authority!=null and authority.total_minutes()<int(director.defeated_until.get(id,0)): return
	var spot := world.open_spot_near(spawn.x,spawn.z)
	if spot.is_empty() or director.on_plot(Vector3(spot.x,0,spot.z)): return
	if not planned and str(world.cell_at(spot.x,spot.z).get("biome",""))!=str(KINDS[kind].biome): return
	var hit := world.terrain_ray(spot.x,spot.z)
	if hit.is_empty(): return
	var mob: FragmentMob
	match kind:
		"glutkaefer":
			mob = Glutkaefer.new()
			(mob as Glutkaefer).spat.connect(_on_spat)
		"eisschnepfe":
			mob = Eisschnepfe.new()
			(mob as Eisschnepfe).shards_flung.connect(_on_shards_flung)
		_: mob = Kieselmolch.new()
	var generation: int = director.spawn_generation.get(id,0)
	var rule: Dictionary = KINDS[kind]
	# Fragments carry their Ancient's force (AncientRegistry.fragment_element);
	# each individual its own size, and the health grows with it.
	var entity_id := id+"#"+str(generation)
	var size := FragmentMob.individual_size(entity_id)
	var record := Entity.create(entity_id,kind,1,AncientRegistry.fragment_element(kind),str(rule.faction),
		float(rule.health)*pow(size,FragmentMob.HEALTH_EXPONENT))
	mob.name = kind.capitalize()+"_"+id.get_slice("@",1).replace(",","_").replace("-","n").replace(":","_")
	mob.configure(record,director.player,director.ground,int(spawn.rng),size)
	if str(rule.faction)=="hostile":
		mob.avoid = func(point: Vector3) -> bool: return director.on_plot(point) or world.builds.near_light(point)
	add_child(mob)
	mob.global_position = hit.position
	mob.home = hit.position
	mob.defeated.connect(_on_defeated.bind(id,kind))
	record.damaged.connect(DamageNumbers.on_creature.bind(mob,mob.body_height))
	mobs[id] = mob
	chunk_spawns[key] = chunk_spawns.get(key,[])+[id]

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
	for child: Node in get_children():
		if child is SlagPuddle or child is IceShard: child.queue_free()

## Mining noise at `at` (the dissolved materials): beetles hear any mining,
## the Eisschnepfe smashed ice, snow and crystal.
func noise(at: Vector3, materials: Array) -> void:
	var frosty := materials.any(func(id: Variant) -> bool: return str(id) in FROST_NOISES)
	for mob: FragmentMob in mobs.values():
		if not is_instance_valid(mob): continue
		if mob is Glutkaefer: (mob as Glutkaefer).hear_noise(at)
		elif mob is Eisschnepfe and frosty: (mob as Eisschnepfe).hear_noise(at)

func _on_spat(mob: Glutkaefer, at: Vector3) -> void:
	var puddle := SlagPuddle.new()
	add_child(puddle)
	var hit := director.world.terrain_ray(at.x,at.z)
	puddle.global_position = hit.position if not hit.is_empty() else at
	puddle.configure(director.player,director.authority)
	# The slag splats on the ground (the puddle itself burns who stands in it).
	var impacts := WorldImpacts.of(self)
	if impacts!=null: impacts.strike({"at":puddle.global_position,"reach":SlagPuddle.RADIUS,"source":mob,"player":false,"mobs":false,
		"element":"flame","weight":SlagPuddle.SPLAT_WEIGHT,"ground":true})

## The Eisschnepfe's salvo: each shard flies to its spot on the ground.
func _on_shards_flung(mob: Eisschnepfe, from: Vector3, targets: Array[Vector3]) -> void:
	for target: Vector3 in targets:
		var hit := director.world.terrain_ray(target.x,target.z)
		var shard := IceShard.new()
		add_child(shard)
		shard.launch(mob,from,hit.position if not hit.is_empty() else target,Eisschnepfe.SHARD_DAMAGE*mob.size_factor,
			[{"id":"chilled","duration":Eisschnepfe.SHARD_CHILL_SECONDS,"magnitude":Eisschnepfe.CHILL_SLOW}],str(mob.entity.archetype_id),mob.size_factor)

func _on_defeated(mob: FragmentMob, id: String, kind: String) -> void:
	if mobs.get(id)!=mob: return
	mobs.erase(id)
	# The individual that fell (generation before the defeat) sets the drop.
	var roll_seed := hash(mob.entity.entity_id)
	director.record_defeat(id)
	if director.authority!=null:
		var gains := drops(kind,roll_seed,mob.size_factor)
		director.authority.credit_matter(director.credited_actor(),gains)
		var audio := AudioDirector.of(self)
		if audio!=null and gains.has(str(KINDS[kind].ingredient)): audio.play(&"sfx_cr_drop_ingredient",mob.global_position)
	mob.queue_free()

## Scarce drops (user 2026-09-29): 2-5 of the matter, an 8 % chance of one
## element ingredient, both growing with the individual's `size`; `roll_seed`
## (the entity id) makes it deterministic per individual, on any host.
static func drops(kind: String, roll_seed: int, size: float = 1.0) -> Dictionary:
	var rule: Dictionary = KINDS[kind]
	var random := RandomNumberGenerator.new()
	random.seed = roll_seed
	var amount := random.randi_range(int(MaterialRegistry.DROP_AMOUNT[0]),int(MaterialRegistry.DROP_AMOUNT[1]))
	var gains := {str(rule.matter):maxi(1,roundi(float(amount)*size))}
	if random.randf()<MaterialRegistry.DROP_INGREDIENT_CHANCE*size: gains[str(rule.ingredient)] = 1
	return gains
