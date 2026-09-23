class_name MobDirector
extends Node3D
## Spawns, sleeps and resolves combat for wild mobs on resident chunks.
## Spawn identity is deterministic (seed + chunk); unloaded mobs are removed
## and reconstruct on revisit; defeated spawns wait for their cooldown.

const SLIME_CHANCE := 0.3
const START_CLEARING := 14.0
const RESPAWN_SECONDS := 120.0
const PUNCH_DAMAGE := 22.0
const PUNCH_REACH := 1.5
const PUNCH_HIT_DELAY := 0.18
const MOOSLING_CHANCE := 0.12
## A calm Moosling always lives close to the start so the first loop has one.
const STARTER_MOOSLING := Vector3(7.0,0.0,-3.0)

var world: GeneratedWorld
var player: CharacterBody3D
var authority: DuskrootWorld
var brains: Dictionary = {}      # spawn_id -> SlimeBrain
var chunk_spawns: Dictionary = {} # chunk key -> Array[spawn_id]
var defeated_until: Dictionary = {} # spawn_id -> msec
var spawn_generation: Dictionary = {} # spawn_id -> int (new entity id per respawn)
var mooslings: Dictionary = {}   # spawn_id -> Moosling (wild)
var companion: Moosling

func configure(generated: GeneratedWorld, local_player: CharacterBody3D, world_authority: DuskrootWorld) -> void:
	world = generated
	world.prop_clearings.append([starter_position(),3.5])
	player = local_player
	authority = world_authority
	world.chunk_resident.connect(_on_chunk_resident)
	world.chunk_evicted.connect(_on_chunk_evicted)
	world.fallback_activated.connect(clear)
	player.attack_started.connect(_on_player_attack)

static func spawn_for(seed: WorldSeed, coord: ChunkCoord) -> Dictionary:
	var digest := seed.domain_hash("mobs",coord.key())
	if digest.substr(0,7).hex_to_int()/float(0x10000000)>=SLIME_CHANCE: return {}
	var x := coord.x*16.0+2.0+digest.substr(7,7).hex_to_int()/float(0x10000000)*12.0
	var z := coord.y*16.0+2.0+digest.substr(14,7).hex_to_int()/float(0x10000000)*12.0
	var element_roll := digest.substr(21,4).hex_to_int()%100
	# Special elements are rare (6 %); the six base elements share the rest.
	var element: String = Entity.SPECIAL_ELEMENTS[element_roll%3] if element_roll<6 else Entity.BASE_ELEMENTS[element_roll%6]
	var size_roll := digest.substr(25,2).hex_to_int()%10
	var size := "small" if size_roll<3 else ("large" if size_roll>=8 else "normal")
	var distance_band := int(Vector2(x,z).length()/64.0)
	var level := 1+distance_band+digest.substr(27,1).hex_to_int()%3
	return {"spawn_id":"slime@"+coord.key(),"x":x,"z":z,"element":element,"size":size,"level":level,
		"rng":digest.substr(28,8).hex_to_int()|1}

## Starter Moosling stands on open ground near the (terrain-aware) spawn.
func starter_position() -> Vector3:
	if world==null or world.runtime==null or world.runtime.generator==null: return STARTER_MOOSLING
	return world.runtime.generator.open_point_near(world.spawn_anchor+STARTER_MOOSLING-WorldRoot.SPAWN,12)

static func moosling_for(seed: WorldSeed, coord: ChunkCoord, starter_at: Vector3 = STARTER_MOOSLING) -> Dictionary:
	var starter_coord := ChunkRuntimeCoordinator.coord_for_position(starter_at)
	var digest := seed.domain_hash("companions",coord.key())
	var starter := coord.key()==starter_coord.key()
	if not starter and digest.substr(0,7).hex_to_int()/float(0x10000000)>=MOOSLING_CHANCE: return {}
	var x := starter_at.x if starter else coord.x*16.0+2.0+digest.substr(7,7).hex_to_int()/float(0x10000000)*12.0
	var z := starter_at.z if starter else coord.y*16.0+2.0+digest.substr(14,7).hex_to_int()/float(0x10000000)*12.0
	var roll := digest.substr(21,4).hex_to_int()%100
	# Usually nature; rare moon/star variants carry only a subtle aura later.
	var element := "moon" if roll<3 else ("star" if roll<5 else "nature")
	return {"spawn_id":"moosling@"+coord.key(),"x":x,"z":z,"element":element,"rng":digest.substr(28,8).hex_to_int()|1}

func _on_chunk_resident(key: String, coord: ChunkCoord) -> void:
	_spawn_moosling(key,coord)
	_spawn_slime(key,coord)

func _spawn_moosling(key: String, coord: ChunkCoord) -> void:
	var spawn := moosling_for(world.runtime.seed,coord,starter_position())
	if spawn.is_empty() or mooslings.has(spawn.spawn_id): return
	var spot := world.open_spot_near(spawn.x,spawn.z)
	if spot.is_empty(): return
	spawn.x = spot.x
	spawn.z = spot.z
	if companion!=null and is_instance_valid(companion) and companion.entity.entity_id==spawn.spawn_id: return
	var hit := world.terrain_ray(spawn.x,spawn.z)
	if hit.is_empty(): return
	var moosling := Moosling.new()
	moosling.name = "Moosling_"+coord.key().replace(",","_").replace("-","n")
	add_child(moosling)
	moosling.global_position = hit.position
	moosling.configure(Entity.create(spawn.spawn_id,"moosling",1,spawn.element,"wild",40.0),player,world.terrain_ray,spawn.rng)
	moosling.tamed.connect(_on_moosling_tamed.bind(spawn.spawn_id))
	mooslings[spawn.spawn_id] = moosling
	chunk_spawns[key] = chunk_spawns.get(key,[])+[spawn.spawn_id]

func _on_moosling_tamed(moosling: Moosling, spawn_id: String) -> void:
	# The active companion leaves chunk ownership and travels with the player.
	mooslings.erase(spawn_id)
	companion = moosling

func interact() -> bool:
	if companion!=null and is_instance_valid(companion): return false
	for moosling: Moosling in mooslings.values():
		if is_instance_valid(moosling) and moosling.tame(): return true
	return false

func _spawn_slime(key: String, coord: ChunkCoord) -> void:
	var spawn := spawn_for(world.runtime.seed,coord)
	if spawn.is_empty(): return
	if Vector2(spawn.x-world.spawn_anchor.x,spawn.z-world.spawn_anchor.z).length()<START_CLEARING: return
	# Terraces: shift onto the nearest open cell instead of dropping the spawn.
	var spot := world.open_spot_near(spawn.x,spawn.z)
	if spot.is_empty(): return
	spawn.x = spot.x
	spawn.z = spot.z
	if brains.has(spawn.spawn_id): return
	if Time.get_ticks_msec()<int(defeated_until.get(spawn.spawn_id,0)): return
	var hit := world.terrain_ray(spawn.x,spawn.z)
	if hit.is_empty(): return
	var generation: int = spawn_generation.get(spawn.spawn_id,0)
	var entity := Entity.create(spawn.spawn_id+"#"+str(generation),"slime",spawn.level,spawn.element,"hostile",
		SlimeBrain.BASE_HEALTH*float(SlimeBrain.SIZES[spawn.size].health)*(1.0+0.1*(spawn.level-1)))
	var slime := SlimeMotion.new()
	slime.name = "Slime_"+coord.key().replace(",","_").replace("-","n")
	slime.collision_layer = PhysicsLayers.MOBS
	slime.collision_mask = PhysicsLayers.CLIFFS|PhysicsLayers.SOLID_PROPS|PhysicsLayers.PLAYER
	add_child(slime)
	slime.global_position = hit.position
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	brain.configure(slime,entity,spawn.size,player,world.terrain_ray,spawn.rng)
	brain.defeated.connect(_on_defeated.bind(spawn.spawn_id))
	slime.contact_hit.connect(_on_slime_contact.bind(brain))
	brains[spawn.spawn_id] = brain
	chunk_spawns[key] = chunk_spawns.get(key,[])+[spawn.spawn_id]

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
	chunk_spawns.erase(key)

func _on_defeated(_brain: SlimeBrain, spawn_id: String) -> void:
	brains.erase(spawn_id)
	defeated_until[spawn_id] = Time.get_ticks_msec()+int(RESPAWN_SECONDS*1000.0)
	spawn_generation[spawn_id] = int(spawn_generation.get(spawn_id,0))+1

func _on_slime_contact(target: Node3D, brain: SlimeBrain) -> void:
	if target==player and brain.state!=SlimeBrain.State.DEAD:
		if authority.damage_player("local",SlimeBrain.CONTACT_DAMAGE*brain.reach()) and player.has_method("show_hurt"):
			player.show_hurt(brain.motion.global_position)

func _on_player_attack(_hand: String, direction: String) -> void:
	await get_tree().create_timer(PUNCH_HIT_DELAY).timeout
	if not is_instance_valid(player): return
	var forward: Vector3 = player.movement_vector(CardinalFacing.screen_vector(direction),false).normalized()
	for brain: SlimeBrain in brains.values():
		if not is_instance_valid(brain) or brain.state==SlimeBrain.State.DEAD: continue
		var offset := brain.motion.global_position-player.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance<=PUNCH_REACH*brain.reach() and (distance<0.3 or offset.normalized().dot(forward)>0.3):
			brain.take_hit(PUNCH_DAMAGE,player.global_position)

func clear() -> void:
	for brain: SlimeBrain in brains.values():
		if is_instance_valid(brain): brain.motion.queue_free()
	brains.clear()
	for moosling: Moosling in mooslings.values():
		if is_instance_valid(moosling): moosling.queue_free()
	mooslings.clear()
	chunk_spawns.clear()
