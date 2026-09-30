class_name MobDirector
extends Node3D
## Spawns, sleeps and resolves combat for wild mobs on resident chunks.
## Spawn identity is deterministic (seed + chunk); unloaded mobs are removed
## and reconstruct on revisit; defeated spawns wait for their cooldown.
## Cooldowns and the tamed companion persist through the DuskrootWorld
## authority (DuskrootWorld.state.mobs), measured in game minutes.

const Clock = preload("res://scripts/gameplay/time_system.gd")

const SLIME_CHANCE := 0.3
const START_CLEARING := 14.0
## Two real minutes, whatever the day length.
const RESPAWN_REAL_SECONDS := 120.0
const RESPAWN_MINUTES := int(RESPAWN_REAL_SECONDS*Clock.MINUTES_PER_SECOND)
const PUNCH_DAMAGE := 22.0
## Player attacks reach this far beyond a slime's body edge (user
## 2026-09-29: reach counts from the target's edge, so smaller slimes are hit
## from closer). 1.04 m keeps the old 1.5 m centre reach against a normal
## slime of the old 0.46 m body.
const PUNCH_REACH := 1.04
const PUNCH_HIT_DELAY := 0.18
const MOOSLING_CHANCE := 0.12
## A calm Moosling always lives close to the start so the first loop has one.
const STARTER_MOOSLING := Vector3(7.0,0.0,-3.0)
const STARTER_SPACING := 4.0
## Rings (2 m cells) the starter search looks through.
const STARTER_RING := 12
## Fadenfuchs (user decision 2026-09-26): rare, element per individual like the
## Slime, 30 % juveniles. Wild only until the taming mechanic arrives.
const FADENFUCHS_CHANCE := 0.08
const FADENFUCHS_JUVENILE_CHANCE := 0.3

var world: GeneratedWorld
var player: CharacterBody3D
var authority: DuskrootWorld
var brains: Dictionary = {}      # spawn_id -> SlimeBrain
var chunk_spawns: Dictionary = {} # chunk key -> Array[spawn_id]
var defeated_until: Dictionary = {} # spawn_id -> game minute (mirrors authority)
var spawn_generation: Dictionary = {} # spawn_id -> int (new entity id per respawn)
var mooslings: Dictionary = {}   # spawn_id -> Moosling (wild)
var companion: Moosling
var foxes: Dictionary = {}       # spawn_id -> Fadenfuchs (wild)
## Glutkaefer, Eisschnepfe, Kiesel-Molch (fragment mobs, 2026-09-29).
var fragments := FragmentSpawner.new()
## (x, z, from_y) -> Dictionary: MobFooting ground on terrain and plates.
var ground: Callable

func configure(generated: GeneratedWorld, local_player: CharacterBody3D, world_authority: DuskrootWorld) -> void:
	world = generated
	world.prop_field.clearings.append([starter_position(),3.5])
	player = local_player
	authority = world_authority
	fragments.name = "Fragments"
	fragments.configure(self)
	add_child(fragments)
	var exclude: Array[RID] = [world.get_node("BootstrapSurface").get_rid()]
	var space := world.get_world_3d()
	ground = func(x: float, z: float, from_y: float) -> Dictionary:
		return MobFooting.probe(space.direct_space_state,x,z,from_y,exclude)
	world.chunk_resident.connect(_on_chunk_resident)
	world.chunk_evicted.connect(_on_chunk_evicted)
	world.fallback_activated.connect(clear)
	player.attack_started.connect(_on_player_attack)
	world.chunk_resident.connect(func(_key: String, _coord: ChunkCoord) -> void: restore_companion(),CONNECT_ONE_SHOT)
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

## A saved companion rejoins beside the player once ground is resident.
func restore_companion() -> void:
	if authority==null: return
	var saved := authority.companion()
	if saved.is_empty() or (companion!=null and is_instance_valid(companion) and companion.entity.entity_id==saved.spawn_id): return
	if companion!=null and is_instance_valid(companion): companion.queue_free()
	var wild: Moosling = mooslings.get(saved.spawn_id)
	if wild!=null:
		mooslings.erase(saved.spawn_id)
		wild.queue_free()
	var moosling := Moosling.new()
	moosling.name = "Companion"
	add_child(moosling)
	moosling.global_position = player.global_position+Vector3(-1.2,0,0.6)
	var entity := Entity.create(saved.spawn_id,"moosling",1,saved.element,"player_companion",40.0)
	moosling.configure(entity,player,ground,saved.spawn_id.hash()|1)
	moosling.follow()
	companion = moosling

## Called after a session load replaced the authority state.
func reload_from_authority() -> void:
	clear()
	if companion!=null and is_instance_valid(companion): companion.queue_free()
	companion = null
	sync_from_authority()
	restore_companion()

static func spawn_for(seed: WorldSeed, coord: ChunkCoord) -> Dictionary:
	var digest := seed.domain_hash("mobs",coord.key())
	if digest.substr(0,7).hex_to_int()/float(0x10000000)>=SLIME_CHANCE: return {}
	var x := coord.x*16.0+2.0+digest.substr(7,7).hex_to_int()/float(0x10000000)*12.0
	var z := coord.y*16.0+2.0+digest.substr(14,7).hex_to_int()/float(0x10000000)*12.0
	var element_roll := digest.substr(21,4).hex_to_int()%1000
	# The celestial elements are extremely rare (0.9 %, user decision
	# 2026-09-26); the five terrestrial base elements share the rest.
	var element: String = Entity.SPECIAL_ELEMENTS[element_roll%3] if element_roll<9 else Entity.BASE_ELEMENTS[element_roll%Entity.BASE_ELEMENTS.size()]
	var size_roll := digest.substr(25,2).hex_to_int()%10
	var size := "small" if size_roll<3 else ("large" if size_roll>=8 else "normal")
	var distance_band := int(Vector2(x,z).length()/64.0)
	var level := 1+distance_band+digest.substr(27,1).hex_to_int()%3
	return {"spawn_id":"slime@"+coord.key(),"x":x,"z":z,"element":element,"size":size,"level":level,
		"rng":digest.substr(28,8).hex_to_int()|1}

## Starter Moosling stands on open ground near the (terrain-aware) spawn.
func starter_position() -> Vector3:
	if world==null or world.runtime==null or world.runtime.generator==null: return STARTER_MOOSLING
	# Never on the player's spawn (v5 has fewer wide flat meadows, so the
	# nearest open point was often the spawn itself), and on the spawn's own
	# terrace where one is near (v6 cliffs: user 2026-09-29), else anywhere.
	var generator: TerracedWorldGenerator = world.runtime.generator
	var near: Vector3 = world.spawn_anchor+STARTER_MOOSLING-WorldRoot.SPAWN
	var level := roundi(world.spawn_anchor.y/TerracedWorldGenerator.STEP_METRES)
	var found := TerrainSpots.near(generator,near,STARTER_RING,1,world.spawn_anchor,STARTER_SPACING,level)
	return found if found!=near else TerrainSpots.near(generator,near,STARTER_RING,1,world.spawn_anchor,STARTER_SPACING)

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

func _on_chunk_resident(key: String, coord: ChunkCoord) -> void:
	_spawn_moosling(key,coord)
	_spawn_fadenfuchs(key,coord)
	_spawn_slime(key,coord)
	fragments.on_resident(key,coord)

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
	add_child(moosling)
	moosling.global_position = hit.position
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
	add_child(fox)
	fox.global_position = hit.position
	fox.home = hit.position
	foxes[spawn.spawn_id] = fox
	chunk_spawns[key] = chunk_spawns.get(key,[])+[spawn.spawn_id]

func _on_moosling_tamed(moosling: Moosling, spawn_id: String) -> void:
	# The active companion leaves chunk ownership and travels with the player.
	mooslings.erase(spawn_id)
	companion = moosling
	if authority!=null: authority.set_companion(spawn_id,moosling.entity.primary_element)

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
	if spot.is_empty() or on_plot(Vector3(spot.x,0,spot.z)): return
	spawn.x = spot.x
	spawn.z = spot.z
	if brains.has(spawn.spawn_id): return
	if authority!=null and authority.total_minutes()<int(defeated_until.get(spawn.spawn_id,0)): return
	var hit := world.terrain_ray(spawn.x,spawn.z)
	if hit.is_empty(): return
	var generation: int = spawn_generation.get(spawn.spawn_id,0)
	var entity := Entity.create(spawn.spawn_id+"#"+str(generation),"slime",spawn.level,spawn.element,"hostile",
		SlimeBrain.BASE_HEALTH*float(SlimeBrain.SIZES[spawn.size].health)*(1.0+0.1*(spawn.level-1)))
	var slime := SlimeMotion.new()
	slime.name = "Slime_"+coord.key().replace(",","_").replace("-","n")
	slime.collision_layer = PhysicsLayers.MOBS
	slime.collision_mask = PhysicsLayers.MOB_MASK
	add_child(slime)
	slime.global_position = hit.position
	var brain := SlimeBrain.new()
	brain.name = "Brain"
	slime.add_child(brain)
	brain.configure(slime,entity,spawn.size,player,ground,spawn.rng)
	# Hostile mobs keep out of plots and 4 m around lights (A4.5).
	brain.avoid = func(point: Vector3) -> bool: return on_plot(point) or world.builds.near_light(point)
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
		var fox: Fadenfuchs = foxes.get(spawn_id)
		if fox!=null:
			fox.queue_free()
			foxes.erase(spawn_id)
	chunk_spawns.erase(key)
	fragments.on_evicted(key)

func _on_defeated(_brain: SlimeBrain, spawn_id: String) -> void:
	brains.erase(spawn_id)
	record_defeat(spawn_id)
	if authority!=null:
		# A defeated Slime leaves a little rift essence (A4); the local player
		# is the only one who fights until co-op attribution (A5).
		authority.credit_matter("local",{"essence":MaterialRegistry.ESSENCE_SLIME})

## Every defeated spawn (slimes, fragments) waits RESPAWN_MINUTES and comes
## back as a new entity (generation); the authority keeps both. Returns the
## new generation.
func record_defeat(spawn_id: String) -> int:
	defeated_until[spawn_id] = (authority.total_minutes() if authority!=null else 0)+RESPAWN_MINUTES
	spawn_generation[spawn_id] = int(spawn_generation.get(spawn_id,0))+1
	if authority!=null:
		authority.mark_defeated(spawn_id,defeated_until[spawn_id],spawn_generation[spawn_id])
	return spawn_generation[spawn_id]

## Whether a body at `offset` from the attacker (ground plane) is hit: its
## edge within `reach`, inside the arc around `forward` (cosine) or closer
## than `near` (any direction).
static func in_arc(offset: Vector3, body_radius: float, reach: float, forward: Vector3, arc_cos: float, near: float) -> bool:
	var flat := Vector3(offset.x,0.0,offset.z)
	var distance := flat.length()
	return distance<=reach+body_radius and (distance<near or flat.normalized().dot(forward)>=arc_cos)

func _on_slime_contact(target: Node3D, brain: SlimeBrain) -> void:
	if target==player and brain.state!=SlimeBrain.State.DEAD:
		if authority.damage_player("local",SlimeBrain.CONTACT_DAMAGE*brain.reach()) and player.has_method("show_hurt"):
			player.show_hurt(brain.motion.global_position)

## Punch arc and the distance inside which any direction hits (m).
const PUNCH_ARC_COS := 0.3
const PUNCH_NEAR := 0.3
const SLASH_NEAR := 0.4

func _on_player_attack(_hand: String, direction: String) -> void:
	await get_tree().create_timer(PUNCH_HIT_DELAY).timeout
	if not is_instance_valid(player): return
	# The player faces eight directions; OctantFacing also resolves the four cardinals.
	var forward: Vector3 = player.movement_vector(OctantFacing.screen_vector(direction),false).normalized()
	_hit_all(player.global_position,forward,PUNCH_REACH,PUNCH_ARC_COS,PUNCH_NEAR,PUNCH_DAMAGE)

## Rift-tool slash (A2): hits every live mob whose body edge lies within
## `reach` metres of `origin` inside the arc around `forward` (cosine of the
## half angle). Returns how many were hit.
func hit_arc(origin: Vector3, forward: Vector3, reach: float, half_angle_cos: float, damage: float) -> int:
	return _hit_all(origin,forward,reach,half_angle_cos,SLASH_NEAR,damage)

## Slimes and fragment creatures alike; the player's element meets the
## fragments' resistances (the Glutkaefer ignores flame).
func _hit_all(origin: Vector3, forward: Vector3, reach: float, arc_cos: float, near: float, damage: float) -> int:
	var hits := 0
	var flat := Vector3(forward.x,0.0,forward.z).normalized()
	for brain: SlimeBrain in brains.values():
		if not is_instance_valid(brain) or brain.state==SlimeBrain.State.DEAD: continue
		if in_arc(brain.motion.global_position-origin,brain.motion.body_radius,reach,flat,arc_cos,near):
			brain.take_hit(damage,origin)
			hits += 1
	var record: Entity = authority.player_entity("local") if authority!=null else null
	return hits+fragments.hit_arc(origin,flat,reach,arc_cos,near,damage,record.primary_element if record!=null else "")

## Mining noise (the rift tool dissolved `materials` at `at`).
func noise(at: Vector3, materials: Array) -> void:
	fragments.noise(at,materials)

func clear() -> void:
	fragments.clear()
	for brain: SlimeBrain in brains.values():
		if is_instance_valid(brain): brain.motion.queue_free()
	brains.clear()
	for moosling: Moosling in mooslings.values():
		if is_instance_valid(moosling): moosling.queue_free()
	mooslings.clear()
	for fox: Fadenfuchs in foxes.values():
		if is_instance_valid(fox): fox.queue_free()
	foxes.clear()
	chunk_spawns.clear()
