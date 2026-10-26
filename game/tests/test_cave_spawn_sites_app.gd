extends SceneTree
## Where creatures spawn in a cave (A4.8, user 2026-10-16), headless in the
## real app: through a rift opened as a medium cave of earth and then of
## frost,
##   * the chamber's pillars stand on its floor, solid, and block the columns
##     under them for edits; an element without a built warden leaves them
##     standing in an empty chamber; a boss room's pieces all stand and the
##     columns under each solid piece's collision are blocked; its lights
##     stay within its most, a blow breaks what breaks for the visit (its
##     columns given back) and a cover pillar stands one;
##   * the earth warden rests as a heap on the chamber's centre, its chamber
##     the hall, named by its chamber, woken only by a player on its level
##     (in a boss hall: past the seal, not in the anteroom; that player its
##     target);
##     its room shows it ready, then the fight once it wakes (an encounter:
##     one player in its hall, its own health); calmed, its return lies three
##     game days ahead in the world's list of defeated spawns (never in the
##     removed set), its heap lies cold and its room calm for the rest of the
##     visit, and on a later visit after the calm it rests again; a key of the
##     old rule (slain for good) reads as calmed once, from the first load,
##     its return kept in a mark beside it (enough on its own); a full list of
##     defeated spawns gives up a creature's soonest return for a calm and
##     never a calm for a creature, a list full of calms its soonest calm; a
##     failed library leaves the chamber empty;
##   * the cave's slimes stand in the rift's element with no time of day, and
##     every cave creature keeps out of the arrival hall (the shelter);
##   * a Hohlspinne's site in a light island stays empty, a dark one does not;
##   * every body entered the world at its place and every library was asked
##     for ahead (no main-thread build in play).
## The script names no creature class: holding their scripts here would keep
## their assets until the engine exits (test_cave_travel.gd).

const SEED := "1"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
## Frames the chamber's chunk and its prop jobs may take after the arrival.
const SETTLE_FRAMES := 600
const QUIET_FRAMES := 30
const NEAR := 0.3
## A visited floor: the player is set this far over it (m).
const VISIT_LIFT := 0.2
## A collision footprint is probed at its middle and FOOT_SAMPLES points
## round its edge, FOOT_INSET of the way out; the seal's frame has two posts.
const FOOT_SAMPLES := 8
const FOOT_INSET := 0.98
const GATE_POSTS := 2
## A step (m) past the seal into the boss hall.
const SEAL_STEP := 1.0
## A calm's last game minutes, shorter than any creature's cooldown.
const CALM_LEFT := 10
const TEST_SPIDER := "hohlspinne@test:9"
## The tier of a medium cave.
const MEDIUM := 1
## The blows that miss a piece: they land BREAK_BESIDE (m) past its edge, a
## swing facing away within an arc of BREAK_ARC_COS (cosine), a line of
## BREAK_WIDTH running BREAK_LINE (m) past it.
const BREAK_BESIDE := 0.6
const BREAK_ARC_COS := 0.5
const BREAK_WIDTH := 0.4
const BREAK_LINE := 6.0

var checks := 0
var failures := 0
var app: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	var created: Dictionary = app.catalogue.create("Cave Sites Test %d" % Time.get_ticks_msec(),SEED)
	check(created.ok,"the test world is created")
	var descriptor: WorldDescriptor = created.descriptor
	await _open(descriptor)
	var rift := _first_rift(app.world_root.runtime.generator)
	check(not rift.is_empty(),"the world holds a rift")
	if not rift.is_empty():
		await _earth(rift)
		await _frost(rift)
	check(app.close_world(false),"the world closes")
	for frame in range(4): await process_frame
	app.catalogue.delete(descriptor.world_id)
	await _end()

## A medium cave of earth: pillars, warden, slimes, shelter, light.
func _earth(rift: Dictionary) -> void:
	var through := rift.duplicate()
	through.tier = MEDIUM
	through.element = "earth"
	check(app.spaces.enter(through),"the player steps into a medium earth cave")
	await _travel()
	var cave: GeneratedWorld = app.world_root
	var residents: Node = app.mobs.residents
	check(residents!=null,"the cave's director has its residents")
	if residents==null: return
	var chamber: Dictionary = residents.chamber
	check(not chamber.is_empty(),"a medium cave holds a chamber")
	if chamber.is_empty(): return
	_check_lit(cave)
	var creatures := _check_shelter(cave)
	await _visit(chamber.centre,int(chamber.level))
	await _settled(func() -> bool: return is_instance_valid(residents.warden) and _placed(cave,chamber))
	_check_pillars(cave,chamber)
	_check_room(cave,chamber)
	await _check_breaks(cave,chamber)
	var warden: Node3D = residents.warden
	check(is_instance_valid(warden),"the warden stands in its chamber")
	if is_instance_valid(warden):
		var centre: Vector2 = chamber.centre
		check(Vector2(warden.global_position.x,warden.global_position.z).distance_to(centre)<NEAR and absf(warden.global_position.y-float(chamber.level)*CaveLayout.STEP)<NEAR,"on its centre's floor (%s)" % str(warden.global_position))
		check(str(warden.get("element"))=="earth" and str(warden.get("state"))!="dead" and is_equal_approx(float(warden.get("chamber_m")),float(chamber.radius)),"a whole earth warden whose chamber is the hall (%s; the player beside it wakes it)" % warden.get("state"))
		check(str(warden.get("tier"))=="medium","of its cave's tier")
		check(str(warden.get("entity").entity_id)==str(chamber.key),"named by its chamber, the same on every host")
		# Only a player on its level is in its chamber, never one on a storey above.
		var stood: Vector3 = app.player.global_position
		var home: Vector3 = warden.get("home")
		app.player.global_position = home+Vector3(1.0,0.0,0.0)
		check(bool((warden.get("way") as ElementalWay).player_inside(false)),"a player beside it on its floor is in its chamber")
		app.player.global_position = home+Vector3(1.0,CaveLayout.STEP*float(CaveLayout.WALL_STEPS)*4.0,0.0)
		check(not bool((warden.get("way") as ElementalWay).player_inside(false)),"a player on a storey above is not")
		# A boss hall's warden wakes when the seal is crossed (A4.8 boss rooms).
		var layout: CaveLayout = cave.cave
		if layout.boss>=0:
			var ante: Dictionary = layout.rooms[layout.ante]
			app.player.global_position = Vector3(ante.centre.x,home.y,ante.centre.y)
			check(not bool((warden.get("way") as ElementalWay).player_inside(false)),"a player in the anteroom has not crossed the seal")
			var past := layout.seal_centre+layout.seal_inward*SEAL_STEP
			app.player.global_position = Vector3(past.x,home.y,past.y)
			check(bool((warden.get("way") as ElementalWay).player_inside(false)) and warden.get("player")==app.player,"a player past the seal is in its hall and its target")
		app.player.global_position = stood
	creatures += _check_shelter(cave)
	await _check_slimes(cave)
	creatures += _check_shelter(cave)
	check(creatures>0,"the cave's creatures stand")
	await _check_dark(cave)
	check(ActorContact.placed_late.is_empty(),"every cave body entered the world at its place (%s)" % ", ".join(ActorContact.placed_late))
	check(CreatureFrameLoader.unannounced.is_empty() and CreatureFrameLoader.late.is_empty(),"every library was asked for ahead (%s / %s)" % [", ".join(CreatureFrameLoader.unannounced),", ".join(CreatureFrameLoader.late)])
	# A failed library: the chamber stays empty.
	var root: String = residents.call("warden_root",cave.cave,chamber)
	residents.call("clear")
	CreatureFrameLoader.failed_roots.append(root)
	residents.call("_spawn_warden")
	check(not is_instance_valid(residents.warden),"a warden whose library failed stays away")
	CreatureFrameLoader.failed_roots.remove_at(CreatureFrameLoader.failed_roots.find(root))
	residents.call("_spawn_warden")
	warden = residents.warden
	check(is_instance_valid(warden) and str(warden.get("state"))=="rest","and comes back as a heap with it")
	if is_instance_valid(warden): await _check_calm(cave,residents,chamber)
	check(app.spaces.leave(),"the player steps back")
	await _travel()

## A medium cave of frost: its chamber has pillars and no warden.
func _frost(rift: Dictionary) -> void:
	var through := rift.duplicate()
	through.id = "r.%d.%d" % [9,9]
	through.tier = MEDIUM
	through.element = "frost"
	check(app.spaces.enter(through),"the player steps into a medium frost cave")
	await _travel()
	var cave: GeneratedWorld = app.world_root
	var residents: Node = app.mobs.residents
	var chamber: Dictionary = residents.chamber if residents!=null else {}
	check(not chamber.is_empty(),"its chamber is planned")
	if chamber.is_empty(): return
	await _visit(chamber.centre,int(chamber.level))
	await _settled(func() -> bool: return _placed(cave,chamber))
	_check_pillars(cave,chamber)
	_check_room(cave,chamber)
	await _check_breaks(cave,chamber)
	check(not is_instance_valid(residents.warden),"no warden while frost's is not built: an empty chamber")
	check(app.spaces.leave(),"the player steps back")
	await _travel()

## Calm and return (A4.8 boss rooms, user 2026-10-24/25), from a resting
## warden with the player back beside it. The director's and the world's
## records are set as a later visit or an old save would find them.
func _check_calm(cave: GeneratedWorld, residents: Node, chamber: Dictionary) -> void:
	await _visit(chamber.centre,int(chamber.level))
	await _settled(func() -> bool: return _placed(cave,chamber))
	await _respawn(residents)
	var key := str(chamber.key)
	var props: Object = cave.prop_field.chamber_props
	var constants: Dictionary = residents.get_script().get_script_constant_map()
	var calm_minutes := int(constants.CALM_MINUTES)
	# Untyped: the world is asked by name only.
	var world: Object = app.mobs.authority
	var boss := chamber.has("props")
	check(not boss or (_room_lights(cave,BossRoomLook.SEAL_GROUP).size()>0 and _room_lights(cave,BossRoomLook.SHRINE_GROUP).size()>0),"a boss room has its seal and its shrine")
	check(str(props.get("room_state"))==BossRoomLook.READY and _room_shows(cave,BossRoomLook.READY),"a resting warden's room shows it ready (the shrine lit, the seal not)")
	var warden: Node3D = residents.warden
	for frame in range(SETTLE_FRAMES):
		if str(warden.get("state"))!="rest": break
		await physics_frame
	check(str(props.get("room_state"))==BossRoomLook.FIGHT and _room_shows(cave,BossRoomLook.FIGHT),"woken by the player beside it, its room shows the fight (the seal lit; %s)" % warden.get("state"))
	# Its fight is an encounter: one player in its hall, its own health.
	var encounter: Object = warden.get("encounter")
	var base := float((warden.get_script().get_script_constant_map().MAX_HEALTH as Dictionary)[str(warden.get("element"))])
	check(encounter!=null and is_equal_approx(float(encounter.get("scale")),1.0) and is_equal_approx(float(warden.get("entity").health_max),base),"its fight is an encounter: one player in its hall, its own health")
	residents.call("_on_warden_calmed",warden,{})
	var entry: Dictionary = world.call("defeated_entry",key)
	check(int(entry.get("respawn_at",-1))==int(world.call("total_minutes"))+calm_minutes,"calmed, its return lies three game days ahead in the world's list (%s)" % str(entry))
	check(not cave.edits.is_removed(chamber.chunk,key),"its key stays out of the removed set: it comes back")
	await _respawn(residents)
	check(is_instance_valid(residents.warden) and str(residents.warden.get("state"))=="dead","its heap lies cold for the rest of the visit")
	check(str(props.get("room_state"))==BossRoomLook.CALM and _room_shows(cave,BossRoomLook.CALM),"and its room shows it calm (the seal and the shrine dark)")
	# A later visit after the calm.
	app.mobs.visit_defeated.erase(key)
	app.mobs.defeated_until[key] = int(world.call("total_minutes"))
	await _respawn(residents)
	check(is_instance_valid(residents.warden) and str(residents.warden.get("state"))=="rest" and str(props.get("room_state"))==BossRoomLook.READY,"after its calm it rests again on a later visit")
	# An old save: its key in the removed set, no calm in the world's list.
	(world.get("state").mobs.defeated as Dictionary).erase(key)
	app.mobs.defeated_until.erase(key)
	app.mobs.visit_defeated.erase(key)
	cave.authority.retire(chamber.chunk,key)
	await _respawn(residents)
	var now := int(world.call("total_minutes"))
	var mark := str(constants.READ_KEY) % cave.cave.id+str(now+calm_minutes)
	check(is_instance_valid(residents.warden) and str(residents.warden.get("state"))=="dead","a warden slain under the old rule lies calm from the first load")
	check(cave.edits.is_removed(chamber.chunk,mark) and cave.edits.is_removed(chamber.chunk,key),"a mark beside the old key holds its return three game days on; the old key stays")
	# Only the cave's edits saved (they go first, Codex 2026-10-25): the mark
	# alone keeps the calm, and it is read once.
	app.mobs.defeated_until.erase(key)
	app.mobs.visit_defeated.erase(key)
	await _respawn(residents)
	check(is_instance_valid(residents.warden) and str(residents.warden.get("state"))=="dead" and _marks(cave,chamber,constants)==1,"a load that finds the mark alone keeps it calm")
	# Its return come: the mark set to now.
	(cave.edits.removed(chamber.chunk) as Dictionary).erase(mark)
	cave.authority.retire(chamber.chunk,str(constants.READ_KEY) % cave.cave.id+str(now))
	app.mobs.defeated_until.erase(key)
	await _respawn(residents)
	check(is_instance_valid(residents.warden) and str(residents.warden.get("state"))=="rest" and _marks(cave,chamber,constants)==1,"after that calm it rests again, its old key read once")
	# A full list of defeated spawns gives up its soonest return for a calm
	# (Codex 2026-10-25: a full list once lost it).
	var defeated: Dictionary = world.get("state").mobs.defeated
	var most := int(world.get_script().get_script_constant_map().MAX_DEFEATED)
	now = int(world.call("total_minutes"))
	defeated.clear()
	for index in range(most): defeated["filler:%d" % index] = {"respawn_at":now+1+index,"generation":1}
	residents.call("_on_warden_calmed",residents.warden,{})
	check(int(world.call("defeated_entry",key).get("respawn_at",-1))==now+calm_minutes and defeated.size()==most and not defeated.has("filler:0"),"a full list gives up its soonest return for the calm")
	check(not bool(world.call("mark_defeated","early",now+1,1)) and defeated.size()==most and not defeated.has("early"),"and refuses one that would come back before all the others")
	# Creatures' cooldowns after it never give the calm up, not even one that
	# returns before them all (Codex 2026-10-25).
	defeated[key].respawn_at = now+CALM_LEFT
	for index in range(most): world.call("mark_defeated","later:%d" % index,now+CaveSpawns.RESPAWN_MINUTES,1)
	check(int(world.call("defeated_entry",key).get("respawn_at",-1))==now+CALM_LEFT and defeated.size()==most,"creatures' cooldowns after it never give the calm up, not even its last minutes")
	# A list full of calms gives up the one that returns soonest (user
	# 2026-10-25: the bound of 256 calms at once stays).
	defeated.clear()
	for index in range(most): defeated[CaveChamber.SLAIN_KEY % ("test.%d" % index)] = {"respawn_at":now+CALM_LEFT+index,"generation":1}
	residents.call("_on_warden_calmed",residents.warden,{})
	check(int(world.call("defeated_entry",key).get("respawn_at",-1))==now+calm_minutes and defeated.size()==most and not defeated.has(CaveChamber.SLAIN_KEY % "test.0"),"a list full of calms gives up the one that returns soonest")
	defeated.clear()
	# Left calm (calmed on this visit): no fight while the player steps back.
	await _respawn(residents)
## How many READ_KEY marks lie in the chamber's chunk.
func _marks(cave: GeneratedWorld, chamber: Dictionary, constants: Dictionary) -> int:
	var prefix := str(constants.READ_KEY) % cave.cave.id
	return (cave.edits.removed(chamber.chunk) as Dictionary).keys().filter(func(mark: Variant) -> bool: return str(mark).begins_with(prefix)).size()

## The warden spawned anew, as on another visit.
func _respawn(residents: Node) -> void:
	residents.call("clear")
	await process_frame
	residents.call("_spawn_warden")

## The state lights of the cave's seals or shrines (BossRoomLook groups).
func _room_lights(cave: GeneratedWorld, group: StringName) -> Array[OmniLight3D]:
	var lights: Array[OmniLight3D] = []
	for node: Node in get_nodes_in_group(group):
		var glow := node.get_node_or_null(BossRoomLook.LIT_NAME) as OmniLight3D
		if cave.is_ancestor_of(node) and glow!=null: lights.append(glow)
	return lights

## Whether the room's seal and shrine show `state`: the seal lit in a fight
## only, the shrine unless its warden is calm (true without a boss room).
func _room_shows(cave: GeneratedWorld, state: String) -> bool:
	var seal_lit := state==BossRoomLook.FIGHT
	var shrine_lit := state!=BossRoomLook.CALM
	return _room_lights(cave,BossRoomLook.SEAL_GROUP).all(func(glow: OmniLight3D) -> bool: return glow.visible==seal_lit) \
		and _room_lights(cave,BossRoomLook.SHRINE_GROUP).all(func(glow: OmniLight3D) -> bool: return glow.visible==shrine_lit)

func _check_pillars(cave: GeneratedWorld, chamber: Dictionary) -> void:
	var pillars := _pillars(cave)
	check(pillars.size()==(chamber.pillars as Array).size() and pillars.size()>=1,"the chamber's pillars stand (%d of %d)" % [pillars.size(),(chamber.pillars as Array).size()])
	for pillar: StaticBody3D in pillars:
		var at := pillar.global_position
		check(pillar.collision_layer==PhysicsLayers.SOLID_PROPS,"a pillar is solid")
		check(absf(at.y-float(chamber.level)*CaveLayout.STEP)<NEAR,"a pillar stands on the chamber's floor")
		check(cave.prop_field.blocks(TerrainEdits.column_at(at.x,at.z)),"no edit under a pillar")
		check(cave.prop_field.props_on([TerrainEdits.column_at(at.x,at.z)]).is_empty(),"a pillar never dissolves")

func _check_slimes(cave: GeneratedWorld) -> bool:
	var groups: Array = app.mobs.cave_plan.filter(func(spawn: Dictionary) -> bool: return str(spawn.kind)==CaveSpawns.SLIME)
	if groups.is_empty(): return true
	var site: Dictionary = groups[0]
	await _visit(Vector2(site.x,site.z),int(cave.cave.rooms[int(site.room)].level))
	await _settled(func() -> bool: return not app.mobs.brains.is_empty())
	var seen := 0
	for brain: Node in app.mobs.brains.values():
		seen += 1
		check(int(brain.clock.call())<0,"a cave slime knows no time of day")
		check(str(brain.entity.primary_element)=="earth","a cave slime is of the rift's element (%s)" % brain.entity.primary_element)
		check(str(brain.name)=="Brain" and str(app.mobs.brains.find_key(brain)).contains("@"+cave.space+":"),"its id carries the cave")
	check(seen>=1,"a planned slime group stands (%d slimes)" % seen)
	return true

## Every cave creature standing now keeps out of the arrival hall; returns how many.
func _check_shelter(cave: GeneratedWorld) -> int:
	var hall: Dictionary = cave.cave.rooms[CaveSpawns.ARRIVAL_ROOM]
	var floor := float(hall.level)*CaveLayout.STEP
	var inside := Vector3((hall.centre as Vector2).x,floor,(hall.centre as Vector2).y)
	var creatures := 0
	for mob: Node in app.mobs.fragments.mobs.values():
		creatures += 1
		var avoid: Callable = mob.get("avoid")
		check(avoid.is_valid() and bool(avoid.call(inside)),"%s keeps out of the arrival hall" % mob.name)
	for brain: Node in app.mobs.brains.values():
		creatures += 1
		check(bool(brain.avoid.call(inside)),"a cave slime keeps out of the arrival hall")
	# No leg a swarm flies, round to its first stop, leads through the hall.
	for swarm: RefCounted in app.mobs.fragments.swarms.values():
		var stops: Array = swarm.get("stops")
		if stops.size()<2 or absf(float(stops[0].y)-floor)>CaveSpawns.SHELTER_RISE: continue
		for index in range(stops.size()):
			var from: Vector3 = stops[index]
			var to: Vector3 = stops[(index+1)%stops.size()]
			check(not CaveSpawns.through_arrival(cave.cave,Vector2(from.x,from.z),Vector2(to.x,to.z)),"a swarm's leg keeps out of the arrival hall")
	return creatures

## A Hohlspinne's site in the way back's light (from the arrival) stays empty.
func _check_lit(cave: GeneratedWorld) -> void:
	var gate := cave.cave.exit_centre
	var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(floori(gate.x/ChunkRuntimeCoordinator.CHUNK_METRES),floori(gate.y/ChunkRuntimeCoordinator.CHUNK_METRES)))
	check(cave.terrain.has(key) and cave.builds.near_light(Vector3(gate.x,0.0,gate.y)),"the way back's ground is there and lit")
	var lit: Variant = app.mobs.fragments.call("_spawn",key,"hohlspinne",{"spawn_id":TEST_SPIDER,"x":gate.x,"z":gate.y,"rng":1,"wall":{},"thread":{}})
	check(lit==null,"a Hohlspinne's site in a light island stays empty")

## A dark one does not.
func _check_dark(cave: GeneratedWorld) -> bool:
	var fragments: Node = app.mobs.fragments
	var dark: Array = app.mobs.cave_plan.filter(func(spawn: Dictionary) -> bool: return str(spawn.kind)==CaveSpawns.HOHLSPINNE)
	if dark.is_empty(): return true
	var site: Dictionary = dark[0].duplicate()
	site.spawn_id = TEST_SPIDER
	await _visit(Vector2(site.x,site.z),int(cave.cave.rooms[int(site.room)].level))
	var chunk := CaveSpawns.chunk_of(site)
	var spider: Variant = fragments.call("_spawn",ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y)),"hohlspinne",site)
	check(spider!=null,"a dark one does not")
	if spider!=null: fragments.mobs.erase(TEST_SPIDER)
	if spider!=null: (spider as Node).queue_free()
	return true

func _pillars(cave: GeneratedWorld) -> Array:
	return cave.find_children("ChamberPillar*","StaticBody3D",true,false)

## A boss room's pieces (BossRoomLook): the cover pillars and the others.
func _room_pieces(cave: GeneratedWorld) -> Array:
	return _pillars(cave)+cave.find_children("BossProp_*","Node3D",true,false)

## Whether every piece of the chamber stands (a boss room's all but those
## broken on this visit, else its pillars).
func _placed(cave: GeneratedWorld, chamber: Dictionary) -> bool:
	if chamber.has("props"): return _room_pieces(cave).size()+(cave.prop_field.chamber_props.get("broken") as Dictionary).size()==(chamber.props as Array).size()
	return _pillars(cave).size()==(chamber.pillars as Array).size()

## A boss room: every piece stands, and the columns under each solid piece's
## collision (the seal's two posts, a lying slab's corners too) are blocked
## for edits (Codex 2026-10-25: the claim once held the middle only).
func _check_room(cave: GeneratedWorld, chamber: Dictionary) -> void:
	if not chamber.has("props"): return
	var pieces := _room_pieces(cave)
	check(pieces.size()==(chamber.props as Array).size(),"the room's pieces stand (%d of %d)" % [pieces.size(),(chamber.props as Array).size()])
	var shapes := 0
	for piece: Node3D in pieces:
		if not piece is StaticBody3D: continue
		for shape: CollisionShape3D in piece.find_children("*","CollisionShape3D",false,false):
			shapes += 1
			var open := _footprint(shape).filter(func(point: Vector3) -> bool: return not cave.prop_field.blocks(TerrainEdits.column_at(point.x,point.z)))
			check(open.is_empty(),"no edit under %s (%d of its footprint's points open)" % [piece.name,open.size()])
	check(shapes>=(chamber.pillars as Array).size()+GATE_POSTS,"the room's solid pieces have their collision (%d shapes)" % shapes)

## A boss room's lights stay within its most; a blow breaks what breaks for
## the visit (user 2026-10-25) where its own area reaches (not behind its
## arc, not beside its line): the piece goes, each of its columns is given
## back once; a cover pillar in a blow stands.
func _check_breaks(cave: GeneratedWorld, chamber: Dictionary) -> void:
	if not chamber.has("props"): return
	var lights := get_nodes_in_group(BossRoomLook.LIGHT_GROUP).filter(func(light: Node) -> bool: return cave.is_ancestor_of(light))
	check(lights.size()>0 and lights.size()<=BossRoomKit.MAX_LIGHTS,"the room's lights stay within its most (%d)" % lights.size())
	var props: Object = cave.prop_field.chamber_props
	var breakables: Dictionary = props.get("_breakables")
	check(not breakables.is_empty(),"a boss room has pieces that break")
	if breakables.is_empty(): return
	var key: String = breakables.keys()[0]
	var node: Node3D = (breakables[key].node as WeakRef).get_ref()
	var columns: Array = breakables[key].columns
	var impacts := WorldImpacts.of(cave)
	# A swing that faces away and a line that passes beside it, both near
	# enough to reach it as a circle, leave it standing.
	var beside := float(breakables[key].reach)+BREAK_BESIDE
	var aside: Vector3 = node.global_position+Vector3(beside,0.0,0.0)
	impacts.strike({"at":aside,"reach":beside+BREAK_BESIDE,"forward":Vector3.RIGHT,"arc_cos":BREAK_ARC_COS,"damage":1.0,"player":false,"mobs":false,"name":"test"})
	impacts.strike({"at":aside,"line_to":aside+Vector3(0.0,0.0,BREAK_LINE),"width":BREAK_WIDTH,"reach":beside+BREAK_BESIDE,"damage":1.0,"player":false,"mobs":false,"name":"test"})
	await process_frame
	check(is_instance_valid(node) and not (props.get("broken") as Dictionary).has(key),"a swing facing away and a line beside it leave it standing (%s)" % key)
	if not is_instance_valid(node): return
	var counts: Dictionary = cave.prop_field.get("_prop_columns")
	var before := {}
	for column: Vector2i in columns: before[column] = int(counts.get(column,0))
	impacts.strike({"at":node.global_position,"reach":0.0,"damage":1.0,"player":false,"mobs":false,"name":"test"})
	await process_frame
	check(not is_instance_valid(node) and (props.get("broken") as Dictionary).has(key),"a blow breaks it for the visit (%s)" % key)
	var given := before.keys().all(func(column: Vector2i) -> bool: return int(counts.get(column,0))==int(before[column])-1)
	check(given,"each of its columns is given back once")
	var pillar: Node3D = _pillars(cave)[0]
	impacts.strike({"at":pillar.global_position,"reach":0.5,"damage":1.0,"player":false,"mobs":false,"name":"test"})
	await process_frame
	check(is_instance_valid(pillar),"a cover pillar stands a blow")

## Points of a collision shape's footprint (world, a little inside its edge):
## a cylinder's middle and rim, a box's middle and corners.
static func _footprint(shape: CollisionShape3D) -> Array[Vector3]:
	var points: Array[Vector3] = [shape.global_position]
	var form := shape.shape
	if form is CylinderShape3D:
		var radius := (form as CylinderShape3D).radius*FOOT_INSET
		for step in range(FOOT_SAMPLES): points.append(shape.global_transform*Vector3(cos(TAU*step/FOOT_SAMPLES)*radius,0.0,sin(TAU*step/FOOT_SAMPLES)*radius))
	elif form is BoxShape3D:
		var half := (form as BoxShape3D).size*0.5*FOOT_INSET
		for corner: Vector2 in [Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1)]: points.append(shape.global_transform*Vector3(half.x*corner.x,0.0,half.z*corner.y))
	return points

## Sets the player onto a floor (no hops: a cave's rooms lie far below each
## other) and waits for the ground round it to stream in.
func _visit(centre: Vector2, level: int) -> void:
	var target := Vector3(centre.x,float(level)*CaveLayout.STEP+VISIT_LIFT,centre.y)
	var world: GeneratedWorld = app.world_root
	var deadline := Time.get_ticks_msec()+WAIT_MSEC
	app.player.set_physics_process(false)
	while Time.get_ticks_msec()<deadline:
		app.player.position = target
		app.player.velocity = Vector3.ZERO
		app.last_safe_position = target
		world.set_focus(target)
		await physics_frame
		if world.runtime.settled() and world.jobs_idle() and world.edits_settled(): break
	app.player.fall_watch.forget()
	app.player.set_physics_process(true)

func _settled(done: Callable) -> void:
	for frame in range(SETTLE_FRAMES):
		if done.call(): return
		await physics_frame

func _end() -> void:
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(QUIET_FRAMES): await process_frame
	print("CAVE SPAWN SITE APP TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _open(descriptor: WorldDescriptor) -> void:
	check(app.open_world(descriptor,"flame"),"the world opens")
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		if app.world_root!=null: app.world_root.started_usec = Time.get_ticks_usec()
		await process_frame
		if app.world_ready or app.world_root==null or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started,"the world is ready")

func _travel() -> void:
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		if app.world_root is GeneratedWorld and app.world_root.status=="LOADING": app.world_root.started_usec = Time.get_ticks_usec()
		await physics_frame
		if not app.spaces.busy() or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(not app.spaces.busy(),"the player arrives")

func _first_rift(generator: TerracedWorldGenerator) -> Dictionary:
	for ry in range(0,2):
		for rx in range(0,2):
			var rift := generator.rift_sites().site(generator,Vector2i(rx,ry))
			if int(rift.kind)!=TerrainRifts.NONE: return rift
	return {}
