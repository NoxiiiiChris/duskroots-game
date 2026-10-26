class_name FishSpawner
extends Node3D
## Brings the fish FishHabitat plans into a resident chunk for MobDirector
## (fish F3): each group once its form's library is loaded (the director's
## chunk plan, so the ring ahead loads it too, KindsAhead), each fish placed
## at its spot and settled into its band before its first tick; a fish
## whose spot the water no longer takes (dug out, drained, too shallow)
## stays away. An evicted chunk's fish are freed and come back from the
## seed on the next visit (wild fish are not saved).

## The director whose world's generator the plan reads, and the player its
## fish keep clear of.
var director: MobDirector
var player: Node3D
var fishes: Dictionary = {}       # spawn_id -> Fish
var chunk_spawns: Dictionary = {} # chunk key -> Array[spawn_id]

func configure(owner_director: MobDirector) -> void:
	director = owner_director
	player = director.player

## The chunk's entries of MobDirector.chunk_plan: a group each, the library
## of its form and its spawn.
func entries(key: String, coord: ChunkCoord) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var world := director.world if director!=null else null
	if world==null or world.runtime==null: return found
	for group: Dictionary in FishHabitat.plan(world.runtime.generator,coord):
		found.append({"roots":[Fish.root_of(str(group.kind),str(group.form))] as Array[String],"spawn":spawn_group.bind(key,group)})
	return found

## Asks for the libraries of the fish a cave's waters hold under `role`
## when the cave is mounted; returns them (the director lets the player in
## once they are loaded, MobDirector.creatures_loaded).
func ask_cave(role: String) -> Array[String]:
	var world := director.world if director!=null else null
	var roots := FishHabitat.cave_roots(world.runtime.generator if world!=null and world.runtime!=null else null)
	if not roots.is_empty(): director.frame_loader.request(roots,func() -> void: pass,director,role)
	return roots

## Brings a planned group (FishHabitat.plan's) into chunk `key`; returns the
## fish that came.
func spawn_group(key: String, group: Dictionary) -> Array[Fish]:
	var came: Array[Fish] = []
	var world := WorldRoot.of(self)
	if world==null: return came
	for member: Dictionary in group.members:
		var id := str(member.spawn_id)
		if fishes.has(id) and is_instance_valid(fishes[id]): continue
		var surface := world.water_level_at(Vector3(float(member.x),0.0,float(member.z)))
		if is_nan(surface) or world.lava_at(Vector3(float(member.x),surface,float(member.z))): continue
		var fish := Fish.new()
		fish.name = "Fish_"+id.get_slice("@",1).replace(",","_").replace("-","n").replace(":","_")
		fish.configure(str(group.kind),str(group.form),player,float(member.size))
		ActorContact.enter(self,fish,Vector3(float(member.x),surface,float(member.z)))
		if fish.swim==null or not fish.swim.settle():
			fish.queue_free()
			continue
		fishes[id] = fish
		chunk_spawns[key] = chunk_spawns.get(key,[])+[id]
		came.append(fish)
	return came

func on_evicted(key: String) -> void:
	for id: String in chunk_spawns.get(key,[]):
		# Untyped: a fish freed meanwhile is no Fish to assign.
		var fish: Variant = fishes.get(id)
		if is_instance_valid(fish): (fish as Node).queue_free()
		fishes.erase(id)
	chunk_spawns.erase(key)

func clear() -> void:
	for fish: Variant in fishes.values():
		if is_instance_valid(fish): (fish as Node).queue_free()
	fishes.clear()
	chunk_spawns.clear()
