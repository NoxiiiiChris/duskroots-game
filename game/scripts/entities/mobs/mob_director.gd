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
const LAYER_MOBS := 4

var world: GeneratedWorld
var player: CharacterBody3D
var authority: DuskrootWorld
var brains: Dictionary = {}      # spawn_id -> SlimeBrain
var chunk_spawns: Dictionary = {} # chunk key -> Array[spawn_id]
var defeated_until: Dictionary = {} # spawn_id -> msec
var spawn_generation: Dictionary = {} # spawn_id -> int (new entity id per respawn)

func configure(generated: GeneratedWorld, local_player: CharacterBody3D, world_authority: DuskrootWorld) -> void:
	world = generated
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

func _on_chunk_resident(key: String, coord: ChunkCoord) -> void:
	var spawn := spawn_for(world.runtime.seed,coord)
	if spawn.is_empty(): return
	if Vector2(spawn.x-WorldRoot.SPAWN.x,spawn.z-WorldRoot.SPAWN.z).length()<START_CLEARING: return
	if brains.has(spawn.spawn_id): return
	if Time.get_ticks_msec()<int(defeated_until.get(spawn.spawn_id,0)): return
	var hit := world.terrain_ray(spawn.x,spawn.z)
	if hit.is_empty(): return
	var generation: int = spawn_generation.get(spawn.spawn_id,0)
	var entity := Entity.create(spawn.spawn_id+"#"+str(generation),"slime",spawn.level,spawn.element,"hostile",
		SlimeBrain.BASE_HEALTH*float(SlimeBrain.SIZES[spawn.size].health)*(1.0+0.1*(spawn.level-1)))
	var slime := SlimeMotion.new()
	slime.name = "Slime_"+coord.key().replace(",","_").replace("-","n")
	slime.collision_layer = LAYER_MOBS
	slime.collision_mask = 2
	add_child(slime)
	slime.global_position = hit.position
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	brain.configure(slime,entity,spawn.size,player,world.terrain_ray,spawn.rng)
	brain.defeated.connect(_on_defeated.bind(spawn.spawn_id))
	slime.contact_hit.connect(_on_slime_contact.bind(brain))
	brains[spawn.spawn_id] = brain
	chunk_spawns[key] = [spawn.spawn_id]

func _on_chunk_evicted(key: String) -> void:
	for spawn_id: String in chunk_spawns.get(key,[]):
		var brain: SlimeBrain = brains.get(spawn_id)
		# Unchanged wild mobs sleep by removal and reconstruct from seed.
		if brain!=null and brain.state!=SlimeBrain.State.DEAD:
			brain.motion.queue_free()
			brains.erase(spawn_id)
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
	chunk_spawns.clear()
