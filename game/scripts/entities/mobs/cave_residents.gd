class_name CaveResidents
extends Node3D
## What a cave's director spawns beside the fragment spawner's kinds (A4.8,
## user 2026-10-16): the slime groups of its plan (CaveSpawns.SLIME) and the
## warden of its chamber (CaveChamber). Lives under a cave's MobDirector
## only; the overworld has neither.
##
## Slimes take the form of the rift's element; their level is the one a slime
## would have at the rift outside plus the cave's tier; under the earth there
## is no time of day, so they are always there and never rest.
## The warden is the elemental of the rift's element (ElementalActor; only the
## built ones, ElementalActor.VERSIONS): a heap at its chamber's centre that
## wakes when the player enters the hall (a boss hall: crosses its seal, and
## it keeps to the hall, ElementalWay.hall). Its fight is a WardenEncounter
## (who takes part, its health by the players in the hall, the rewards).
## Calmed (A4.8 boss rooms, user 2026-10-24), its heap lies cold for
## CALM_MINUTES, saved by its chamber key in the world's list of defeated
## spawns (MobDirector.record_defeat); it is back on the first visit after
## that, as every cave creature (never on the visit it was calmed on). The
## boss room's seal and shrine show its state (ChamberProps.show).
## Every cave creature (the fragment spawner's kinds too) spawns only once
## the libraries of the cave's plan are loaded (`loaded`): a chunk resident
## before that waits, so nothing is built on the main thread.

const Clock = preload("res://scripts/gameplay/time_system.gd")
## A cave slime's clock: none (SlimeHabitat.present and rests read below 0
## as "always there, never resting").
const NO_CLOCK := -1
## A calmed warden's heap lies cold this long (user 2026-10-24: 3 game days).
const CALM_MINUTES := 3*Clock.END_OF_DAY
## Beside the key of a warden slain under the old rule (for good, in its
## chamber chunk's removed set): this mark with the game minute it returns,
## set when that key was first read. The minute rides in the mark itself, so
## no save order can keep the mark and lose the calm (Codex 2026-10-25: a
## cave's edits are saved before the world's state).
const READ_KEY := "warden-read@%s:"

var director: MobDirector
## CaveChamber.of for the director's cave ({} without one).
var chamber: Dictionary = {}
var warden: ElementalActor
## The libraries of the plan are loaded, the slime forms' too (ask's `then`).
var loaded := false
## Chunks resident before `loaded`: key -> ChunkCoord.
var _waiting: Dictionary = {}

## The room of the warden's chamber (-1: none).
func chamber_room() -> int:
	return int(chamber.get("room",-1))

func configure(owner_director: MobDirector) -> void:
	director = owner_director
	var world := director.world
	chamber = CaveChamber.of(world.runtime.seed,world.finds) if world.cave!=null else {}

## The libraries a cave's plan and chamber need before the player is let in,
## first round: the fragment spawner's kinds, the plain slime's and the
## warden's. A slime form's library is named by the plain one's data
## (SlimeForm.root), so the forms come in a second round (form_roots).
static func roots(plan: Array[Dictionary], layout: CaveLayout, of_chamber: Dictionary) -> Array[String]:
	var needed := FragmentSpawner.plan_roots(plan)
	if not slime_elements(plan,layout).is_empty() and not needed.has(SlimeMotion.DATA_ROOT): needed.append(SlimeMotion.DATA_ROOT)
	var root := warden_root(layout,of_chamber)
	if not root.is_empty(): needed.append(root)
	return needed

## The second round, once the plain slime's library is loaded: the forms of
## the plan's slime groups and the lump they spit.
static func form_roots(plan: Array[Dictionary], layout: CaveLayout) -> Array[String]:
	var elements := slime_elements(plan,layout)
	var none: Array[String] = []
	return none if elements.is_empty() else MobDirector.slime_roots(elements)

## The elements of the plan's slime groups.
static func slime_elements(plan: Array[Dictionary], layout: CaveLayout) -> Array[String]:
	var elements: Array[String] = []
	for spawn: Dictionary in plan:
		if str(spawn.kind)!=CaveSpawns.SLIME: continue
		var group := slime_group(spawn,layout)
		if not group.is_empty() and not elements.has(str(group[0].element)): elements.append(str(group[0].element))
	return elements

## The library of the warden a chamber holds ("" without a chamber or while
## its element's elemental is not built).
static func warden_root(layout: CaveLayout, of_chamber: Dictionary) -> String:
	if of_chamber.is_empty() or layout==null: return ""
	return ElementalActor.data_root(layout.element)

## Asks `loader` for the libraries of a cave's plan and chamber in both
## rounds (the warden's through the one builder like every creature's), kept
## by `owner` under `role`; `then` once all are loaded.
static func ask(loader: CreatureFrameLoader, plan: Array[Dictionary], layout: CaveLayout, of_chamber: Dictionary, owner: Object, role: String, then: Callable = func() -> void: pass) -> void:
	loader.request(roots(plan,layout,of_chamber),func() -> void:
		if not is_instance_valid(owner) or not is_instance_valid(loader): return
		var forms: Array[String] = []
		if not slime_elements(plan,layout).is_empty():
			# Let go meanwhile (the cave left or the world closed): no second round.
			if not CreatureLibraries.owned_by(SlimeMotion.DATA_ROOT,owner,role): return
			if not CreatureFrameLoader.failed_roots.has(SlimeMotion.DATA_ROOT): forms = form_roots(plan,layout)
		loader.request(forms,then,owner,role),owner,role)

## The plan's libraries are loaded: the chunks that waited spawn now.
func on_loaded() -> void:
	loaded = true
	for key: String in _waiting.keys():
		var coord: ChunkCoord = _waiting[key]
		_waiting.erase(key)
		if director.world.terrain.has(key): _spawn_chunk(key,coord)

## The slimes of a planned slime group: SlimeHabitat's group rolled from the
## spawn's digest at the rift's place outside (its level), in the rift's
## element (alone for a celestial one), the level raised by the cave's tier,
## standing round the spawn's site. Ids `slime@<rift id>:<index>[:<n>]`.
static func slime_group(spawn: Dictionary, layout: CaveLayout) -> Array[Dictionary]:
	var origin := layout.origin if layout!=null else Vector2.ZERO
	var key := str(spawn.spawn_id).get_slice("@",1)
	var members := SlimeHabitat.group({"key":key,"digest":str(spawn.digest),"x":origin.x,"z":origin.y},CaveLayout.BIOME)
	if members.is_empty(): return members
	var element := layout.element if layout!=null and layout.element in Entity.BASE_ELEMENTS+Entity.SPECIAL_ELEMENTS else str(members[0].element)
	if SlimeHabitat.TIMES.has(element): members.resize(1)
	for member: Dictionary in members:
		member.element = element
		member.level = int(member.level)+(layout.tier if layout!=null else 0)
		member.x = float(member.x)-origin.x+float(spawn.x)
		member.z = float(member.z)-origin.y+float(spawn.z)
	return members

## A resident cave chunk: the fragment spawner's planned creatures, its
## slime groups and, on the chamber's chunk, the warden; once the libraries
## are loaded.
func on_resident(key: String, coord: ChunkCoord) -> void:
	if not loaded:
		_waiting[key] = coord
		return
	_spawn_chunk(key,coord)

func _spawn_chunk(key: String, coord: ChunkCoord) -> void:
	director.fragments.on_cave_resident(key,coord)
	var at := Vector2i(coord.x,coord.y)
	for spawn: Dictionary in director.cave_plan:
		if str(spawn.kind)==CaveSpawns.SLIME and CaveSpawns.chunk_of(spawn)==at: _spawn_slimes(key,spawn)
	if not chamber.is_empty() and Vector2i(chamber.chunk)==at: _spawn_warden()

func _spawn_slimes(key: String, spawn: Dictionary) -> void:
	var group := slime_group(spawn,director.world.cave)
	if group.is_empty() or CreatureFrameLoader.failed_roots.has(SlimeMotion.DATA_ROOT): return
	var elements: Array[String] = [str(group[0].element)]
	if MobDirector.slime_roots(elements).any(func(root: String) -> bool: return CreatureFrameLoader.failed_roots.has(root)): return
	var pack: Array[SlimeBrain] = []
	var stood: Array[Vector2] = []
	for member: Dictionary in group:
		var id := str(member.spawn_id)
		var brain: SlimeBrain = director.brains.get(id)
		if brain==null and not director.visit_defeated.has(id):
			brain = director._spawn_slime(key,member,stood)
			if brain!=null:
				brain.clock = func() -> int: return NO_CLOCK
				brain.avoid = func(point: Vector3) -> bool:
					return director.on_plot(point) or director.world.near_built_light(point) or CaveSpawns.in_shelter(director.world.cave,point)
		if brain==null: continue
		pack.append(brain)
		stood.append(Vector2(brain.home.x,brain.home.z))
	for brain: SlimeBrain in pack:
		brain.mates.assign(pack.filter(func(other: SlimeBrain) -> bool: return other!=brain))

## The warden on its chamber's centre: resting as a heap, or its heap lying
## cold while it is calm. Fails closed (no warden) while its element's
## elemental is not built or its library failed.
func _spawn_warden() -> void:
	if is_instance_valid(warden): return
	var world := director.world
	var root := warden_root(world.cave,chamber)
	if root.is_empty() or CreatureFrameLoader.failed_roots.has(root): return
	var app := director.get_parent()
	if app==null or not "world_root" in app or not "player" in app: return
	var centre: Vector2 = chamber.centre
	var floor := float(chamber.level)*CaveLayout.STEP
	var tier := str(CaveChamber.TIER_NAMES.get(world.cave.tier,"medium"))
	warden = ElementalActor.spawn(app,world.cave.element,Vector3(centre.x,floor,centre.y),"south",tier,str(chamber.key))
	if warden==null: return
	warden.chamber_m = float(chamber.radius)
	# The players who may fight it: the local one until A5.
	var players := func() -> Array: return [app.player] if is_instance_valid(app.player) else []
	# A boss hall's warden keeps to its hall and wakes when a player crosses
	# the seal (A4.8 boss rooms).
	var layout := world.cave
	if layout.boss==int(chamber.room):
		warden.way.hall = func(point: Vector2, inset: float) -> bool: return layout.in_boss(point,inset)
		warden.way.bodies = players
	warden.encounter = WardenEncounter.create(layout.element,tier,director.authority,players)
	_read_old_rule()
	if calm():
		warden.restore({"state":"dead"})
		_show_room(BossRoomLook.CALM)
		return
	_show_room(BossRoomLook.READY)
	warden.state_changed.connect(_on_warden_state.bind(warden))
	warden.defeated.connect(_on_warden_calmed)

## Whether the warden is calm: calmed on this visit, or its return still to
## come on the world's clock.
func calm() -> bool:
	var key := str(chamber.key)
	if director.visit_defeated.has(key): return true
	return director.authority!=null and director.authority.total_minutes()<int(director.defeated_until.get(key,0))

## A warden slain under the old rule (its key in the chamber chunk's removed
## set) counts as calmed from the first load with this version (user
## 2026-10-24): for CALM_MINUTES from then on, the minute it returns kept in a
## READ_KEY mark beside the old key (the old entry stays as it is). Every
## later load reads its return from that mark.
func _read_old_rule() -> void:
	var world := director.world
	var key := str(chamber.key)
	if world.authority==null or director.authority==null or not world.edits.is_removed(chamber.chunk,key): return
	var back := old_return()
	if back<0:
		back = director.authority.total_minutes()+CALM_MINUTES
		if not world.authority.retire(chamber.chunk,READ_KEY % world.cave.id+str(back)): return
		director.visit_defeated[key] = true
	director.defeated_until[key] = maxi(int(director.defeated_until.get(key,0)),back)

## The game minute a warden read under the old rule returns (the latest of its
## READ_KEY marks), -1 before it was read.
func old_return() -> int:
	var prefix := READ_KEY % director.world.cave.id
	var back := -1
	for mark: Variant in director.world.edits.removed(chamber.chunk):
		var minute := str(mark).trim_prefix(prefix)
		if str(mark).begins_with(prefix) and minute.is_valid_int(): back = maxi(back,int(minute))
	return back

## Calmed (its health at zero, the encounter's rewards given): its heap lies
## cold for CALM_MINUTES. A full list of defeated spawns gives up its soonest
## return for it (DuskrootWorld.mark_defeated); only a world without its
## state keeps none.
func _on_warden_calmed(_actor: ElementalActor, _drops: Dictionary) -> void:
	var key := str(chamber.key)
	director.record_defeat(key,CALM_MINUTES)
	if director.authority!=null and director.authority.defeated_entry(key).is_empty():
		push_warning("CaveResidents: the warden's calm is not saved; it holds for this visit only")

## The room shows the warden's state; resting again, its fight is forgotten.
func _on_warden_state(next: String, actor: ElementalActor) -> void:
	if next=="rest" and actor.encounter!=null: actor.encounter.reset()
	_show_room(room_state_of(next))

## The state a boss room shows for its warden's (BossRoomLook.READY, FIGHT, CALM).
static func room_state_of(warden_state: String) -> String:
	if warden_state=="rest": return BossRoomLook.READY
	return BossRoomLook.CALM if warden_state in ["death","dead"] else BossRoomLook.FIGHT

func _show_room(state: String) -> void:
	var field := director.world.prop_field
	if field.chamber_props.room_state!=state: field.chamber_props.show(field,state)

func on_evicted(key: String) -> void:
	_waiting.erase(key)
	if chamber.is_empty() or not is_instance_valid(warden): return
	if ChunkRuntimeCoordinator.key_for(ChunkCoord.create(int(chamber.chunk.x),int(chamber.chunk.y)))!=key: return
	# A heap comes back whole with its chunk (the brief: as a heap it is whole again).
	warden.queue_free()
	warden = null

func clear() -> void:
	_waiting.clear()
	if is_instance_valid(warden): warden.queue_free()
	warden = null
