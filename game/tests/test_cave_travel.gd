extends SceneTree
## Stepping through a rift (A4.8 caves, WorldSpaces), headless in the real
## app on a test world:
##   * entering: the cave becomes the app's world, the overworld is parked
##     as it stands, the player stands on the arrival hall's floor beside the
##     way back, the rift tool and the base controller are the cave's;
##   * the cave is rock with the layout's floors, the overworld's props are
##     not in it;
##   * what the cave holds: its rift's element, its finds as props of their
##     chunks, its light islands in the structure authority's query, its walls
##     in the ground's, and mobs of its own with the Kiesel-Molch's planned
##     spawns; a mined vein yields its ore, tells who listens and is gone for
##     good (also after a save and a reopened world);
##   * no rift core can be placed underground;
##   * an edit in the cave is saved into the cave's own folder, never into
##     the overworld's edits, with the cave's layout version (CaveVersion),
##     and the reopened cave is built at that version;
##   * the cave view hides the rock over the player's floor, the cave is dark;
##   * leaving: the same overworld again, the player where they stepped in;
##   * a cave left with unsaved edits keeps them until the next save, and
##     "load last save" drops them;
##   * a reopened world reads the cave's saved edits again;
##   * what the figure's glow showed is remembered (CaveMemory), saved with
##     the cave and dropped like its edits;
##   * the tool keeps its selection through the rift; roof forms are not
##     built underground;
##   * deleting the world takes its caves along;
##   * the figure's way (RiftPassage): the rift draws the figure in before the
##     raster closes and throws it out after the raster has opened, the body
##     carried pose by pose; without the clips the raster alone is the way.

const SEED := "1"
const WAIT_FRAMES := 4000
const WAIT_MSEC := 90000
## The edited columns (from the arrival's column), their height and revision.
const EDIT_OFFSETS := [Vector2i(6,0),Vector2i(7,0)]
const EDIT_STEPS := 2
## Places marked in the cave's memory (from the arrival, m): one saved, one
## not; both beyond the glow's reach from the arrival.
const MEMORY_MARKS := [Vector2(-15.0,0.0),Vector2(15.0,0.0)]
## Frames the freed app takes to release what it held.
const QUIET_FRAMES := 30
## The figure's clips at a rift, and where the test's gate lies from the
## figure (m).
const RIFT_CLIPS := "rift_"
const PULL_CLIP := "rift_pull"
const TEST_GATE := Vector3(1.0,0.0,0.0)
const NEAR := 0.001
## Spawn ids of the creatures the test has the spawner put at a vein.
const GUARD_ID := "erzknacker@test:0"
const LURKER_ID := "hohlspinne@test:0"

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
	await _travels()
	# Nothing of the worlds is held here any more: the app goes, then the run.
	await _end()

func _travels() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	check(str(app.catalogue_root).begins_with("user://duskroot_test_runs"),"a test run never uses the player's worlds")
	var created: Dictionary = app.catalogue.create("Cave Test %d" % Time.get_ticks_msec(),SEED)
	check(created.ok,"the test world is created")
	var descriptor: WorldDescriptor = created.descriptor
	await _open(descriptor)
	var overworld: GeneratedWorld = app.world_root
	# Untyped on purpose: naming WorldSpaces here would make this script hold
	# its scripts and their preloaded creature assets until the engine exits.
	var spaces: Node = app.spaces
	var generator := overworld.runtime.generator
	var rift := _first_rift(generator)
	check(not rift.is_empty(),"the world holds a rift")
	check(spaces.gates!=null and not spaces.in_cave(),"the overworld shows its gates")
	var tool: Node = app.tool
	var stood: Vector3 = app.player.position
	tool.set_shape("stair")
	check(tool.dial.refusal().is_empty() and tool.entry=="shape:stair","a stair step is chosen on the band in the overworld")
	var overworld_mobs: Node = app.mobs
	check(spaces.enter(rift),"the player steps into the rift")
	check(spaces.get("_planning")!=null and spaces.get("_plan")==null,"the key's frame leaves the cave's plan to a worker (CavePlan.Job)")
	check(spaces.busy() and not app.player.controls_enabled,"the player is held between the spaces")
	check(app.player.scripted and str(app.player.visual.animation).begins_with(PULL_CLIP),"the rift draws the figure in first (%s)" % app.player.visual.animation)
	check(is_zero_approx(spaces.darkness()),"the raster waits for the figure")
	var way: Dictionary = await _travel()
	check(way.hidden,"the figure is gone while the raster closes and opens")
	check(app.player.visible and not app.player.scripted and not str(app.player.visual.animation).begins_with(RIFT_CLIPS),"the cave's rift threw the figure out (%s)" % app.player.visual.animation)
	var cave: GeneratedWorld = app.world_root
	check(cave!=overworld and cave.cave!=null and cave.space==str(rift.id) and cave.status=="READY","the cave is the app's world (%s)" % cave.status)
	check(not overworld.is_inside_tree() and overworld.status=="READY" and overworld.parked,"the overworld is parked as it stands")
	check(app.tool!=tool and app.tool.world==cave and app.base.world==cave,"tool and base are the cave's")
	var layout := cave.cave
	var feet: Vector3 = app.player.position
	var floor := float(layout.rooms[0].level)*CaveLayout.STEP
	check(absf(feet.y-floor)<0.3 and Vector2(feet.x,feet.z).distance_to(layout.arrival)<1.0,"the player stands on the arrival hall's floor (%s, floor %.2f)" % [str(feet),floor])
	check(app.player.controls_enabled and app.player.is_physics_processing(),"the player moves again")
	var way_back: Dictionary = spaces.gates.gate_at(Vector3(layout.exit_centre.x,floor,layout.exit_centre.y))
	check(not way_back.is_empty() and str(way_back.id)==str(rift.id),"the way back lies in the arrival hall")
	check(cave.prop_field.keys_on(TerrainEdits.column_at(feet.x,feet.z)).is_empty() and cave.terrain.size()>0,"rock without props")
	var cell: Dictionary = cave.cell_at(feet.x,feet.z)
	var view: DepthCutaway = cave.structure_view.depth_view
	check(view.view.has("cut") and view.hides(feet+Vector3.UP*(DepthCutaway.CAVE_CUT_METRES+0.5)) and not view.hides(feet+Vector3.UP*0.5),"the cave view hides the rock over the player's floor")
	# The view holds its world's authority: let go of it before the world goes.
	view = null
	check(is_equal_approx(app.spaces.darkness(),1.0) and app.environment_settings.ambient_light_energy<=AppAtmosphere.CAVE_AMBIENT_ENERGY+0.001,"the cave is dark")
	check(str(cell.get("biome",""))==CaveLayout.BIOME and int(cell.get("level",0))==int(layout.rooms[0].level),"the cells are the layout's")
	# The tool keeps what was chosen, the shape's material with it (A4.8 part 8).
	check(app.tool.entry=="shape:stair" and app.tool.material==tool.material and app.tool.wheel.mode_id()==ModeWheel.BUILD,"the cave's tool takes the selection over")
	app.tool.set_build("door")
	check(app.tool.dial.refusal().is_empty() and app.tool.build=="door","a piece is chosen underground (the authority refuses the core there)")
	# What the figure's glow showed is remembered.
	var saved_mark := layout.arrival+MEMORY_MARKS[0]
	var unsaved_mark := layout.arrival+MEMORY_MARKS[1]
	check(spaces.memory!=null and spaces.memory.seen_at(layout.arrival)==1.0 and spaces.memory.seen_at(saved_mark)==0.0,"the arrival is remembered, the cave beyond is not")
	spaces.memory.visit(saved_mark)
	var mined := await _holds(cave,rift,overworld_mobs)
	# Everything but a home: no rift core underground.
	var spot := TerrainEdits.column_at(feet.x,feet.z)+Vector2i(3,3)
	var core: Dictionary = cave.submit_structure({"intent_id":"local:test:1:1","actor":"local","op":"place","base_revision":cave.builds.revision(),"kind":"core","column":[spot.x,spot.y],"rot":0})
	check(not core.ok and str(core.reason)=="underground","no rift core underground (%s)" % str(core.reason))
	# An edit in the cave, saved.
	var home := TerrainEdits.column_at(feet.x,feet.z)
	cave.edits.set_column(home+EDIT_OFFSETS[0],Vector3i(int(layout.rooms[0].level)+EDIT_STEPS,TerrainEdits.HARD,TerrainEdits.NO_WATER),cave.edits.revision+1)
	check(app.session.save_session(),"the session saves in the cave")
	var folder: String = app.catalogue.folder_for(descriptor.world_id)
	var cave_folder := folder+"/"+WorldCatalogue.CAVES_FOLDER+"/"+str(rift.id)
	check(DirAccess.dir_exists_absolute(cave_folder) and _files(cave_folder,".dked")>=1,"the cave's edits and its mined vein lie in its own folder")
	check(_files(folder+"/"+WorldCatalogue.EDITS_FOLDER,".dked")==0,"the overworld's edits hold none of it")
	check(FileAccess.file_exists(cave_folder+"/"+CaveMemory.FILE),"the cave's memory lies with them")
	check(cave.cave.version==CaveLayout.VERSION and CaveVersion.of(cave_folder)==CaveLayout.VERSION and FileAccess.file_exists(cave_folder+"/"+CaveVersion.FILE),"a cave never saved is built at the newest layout and saves that version with it")
	spaces.memory.visit(unsaved_mark)
	# A second edit stays unsaved over the way out and back in.
	cave.edits.set_column(home+EDIT_OFFSETS[1],Vector3i(int(layout.rooms[0].level)+EDIT_STEPS,TerrainEdits.HARD,TerrainEdits.NO_WATER),cave.edits.revision+1)
	check(spaces.leave(),"the player steps back")
	await _travel()
	check(app.world_root==overworld and overworld.is_inside_tree() and not overworld.parked and not spaces.in_cave(),"the same overworld again")
	check(app.tool==tool and app.tool.world==overworld and app.mobs==overworld_mobs,"with its own tool and mobs")
	check(app.tool.build=="door" and app.tool.entry=="piece:door","which takes the cave's selection back")
	check(not overworld.structure_view.depth_view.view.has("cut") and is_zero_approx(app.spaces.darkness()),"the cave view and its dark are gone")
	check(app.player.position.distance_to(stood)<0.5 and app.player.controls_enabled,"the player stands where they stepped in")
	check(app.player.visible and not app.player.scripted and app.player.is_physics_processing(),"thrown out and the physics' again")
	_passage_poses()
	_drop_rift_clips()
	check(not is_instance_valid(cave) or cave.is_queued_for_deletion(),"the cave's world is gone")
	check(spaces.memory==null,"and its memory off the screen")
	check(spaces.enter(rift),"the player steps in again")
	check(not app.player.scripted and is_zero_approx(spaces.darkness()),"without the figure's clips the raster alone is the way")
	way = await _travel()
	check(not way.hidden and app.player.visible and app.player.controls_enabled,"and the figure is never hidden")
	cave = app.world_root
	var chunks := overworld.chunk_cache
	check(not ChunkCache.enabled or (chunks!=null and cave.chunk_cache==chunks and cave.runtime.cache==chunks and int(chunks.counts.get(ChunkCache.HIT,0))>0),"the cave shares the overworld's chunk cache and, entered again, takes chunks from it (%s)" % (chunks.report() if chunks!=null else "off"))
	check(cave.edits.has_column(home+EDIT_OFFSETS[0]) and cave.edits.has_column(home+EDIT_OFFSETS[1]),"the cave kept its saved and its unsaved edits")
	check(spaces.memory.seen_at(saved_mark)>0.0 and spaces.memory.seen_at(unsaved_mark)>0.0,"and what was seen of it")
	app.session.load_session()
	check(app.spaces.memory.seen_at(saved_mark)>0.0 and app.spaces.memory.seen_at(unsaved_mark)==0.0,"load last save forgets what was seen since")
	check(cave.edits.has_column(home+EDIT_OFFSETS[0]) and not cave.edits.has_column(home+EDIT_OFFSETS[1]),"load last save drops the unsaved edit")
	# A reopened world reads the cave again.
	check(app.close_world(false),"the world closes inside the cave")
	check(not is_instance_valid(overworld) or overworld.is_queued_for_deletion() or not overworld.is_inside_tree(),"the parked overworld is freed with it")
	await _open(descriptor)
	check(app.world_root.cave==null and not app.spaces.in_cave(),"a world opens in the overworld")
	check(app.spaces.enter(app.world_root.runtime.generator.rift_sites().by_id(app.world_root.runtime.generator,str(rift.id))),"its rift leads in again")
	await _travel()
	cave = app.world_root
	check(cave.edits.has_column(home+EDIT_OFFSETS[0]) and not cave.edits.has_column(home+EDIT_OFFSETS[1]),"the cave reads its saved edits")
	check(cave.cave.version==CaveVersion.of(cave_folder),"and is built at the layout version saved with it")
	check(mined.is_empty() or not cave.finds_left().any(func(find: Dictionary) -> bool: return str(find.key)==mined),"a mined vein stays gone in a reopened world")
	check(app.spaces.memory.seen_at(saved_mark)>0.0 and app.spaces.memory.seen_at(unsaved_mark)==0.0,"and what was seen of it")
	check(app.close_world(false),"the world closes")
	for frame in range(4): await process_frame
	var deleted: Dictionary = app.catalogue.delete(descriptor.world_id)
	check(deleted.ok and not DirAccess.dir_exists_absolute(folder),"deleting the world takes its caves along (%s)" % str(deleted.get("message","")))

## What the cave holds; mines its first vein in reach and returns its key
## ("" when the cave's veins all lie out of reach of a walk).
func _holds(cave: GeneratedWorld, rift: Dictionary, overworld_mobs: Node) -> String:
	var layout := cave.cave
	check(layout.element==str(rift.element) and cave.finds!=null and not cave.finds.finds.is_empty(),"the cave knows its rift's element and its finds")
	check(app.mobs!=null and app.mobs!=overworld_mobs and app.mobs.world==cave,"the cave has mobs of its own")
	var planned: Array = app.mobs.cave_plan.filter(func(spawn: Dictionary) -> bool: return str(spawn.kind)==CaveSpawns.KIESELMOLCH)
	check(not planned.is_empty() and str(planned[0].spawn_id).contains("@"+str(rift.id)+":"),"with the Kiesel-Molch's planned spawns, ids of this cave")
	check(app.mobs.respawn_minutes==CaveSpawns.RESPAWN_MINUTES and app.mobs.mooslings.is_empty() and app.mobs.brains.is_empty(),"and nothing of the overworld's")
	# The light islands answer the query hostile mobs already ask.
	var gate := Vector3(layout.exit_centre.x,0.0,layout.exit_centre.y)
	check(cave.builds.near_light(gate) and str(cave.builds.light_at(gate).source)==CaveFinds.GATE,"the way back is a light island")
	for find: Dictionary in cave.finds.finds:
		if float(find.light)>0.0: check(cave.builds.near_light(Vector3(find.x,0.0,find.z)),"a glowing find is a light island")
	# A wall, read from the columns as they stand.
	var spot: Dictionary = cave.finds.walls[0]
	var cell: Vector2i = spot.cell
	var before := Vector3((cell.x+0.5)*CaveLayout.CELL,float(int(spot.level))*CaveLayout.STEP,(cell.y+0.5)*CaveLayout.CELL)
	var normal: Vector2 = spot.normal
	var wall: Dictionary = cave.ground.wall_toward(before,Vector3(-normal.x,0.0,-normal.y),CaveLayout.CELL*2.0)
	check(not wall.is_empty() and Vector2(wall.normal.x,wall.normal.z).is_equal_approx(normal) and absf(float(wall.distance)-CaveLayout.CELL*0.5)<0.01,"the ground finds the wall before a wall spot (%s)" % str(wall))
	check(cave.ground.wall_toward(before,Vector3(normal.x,0.0,normal.y),CaveLayout.CELL*0.4).is_empty(),"and none within reach the other way")
	# A vein: walk the figure to it, mine it.
	var veins: Array = cave.finds.finds.filter(func(find: Dictionary) -> bool: return str(find.kind)==CaveFinds.ORE)
	check(not veins.is_empty(),"the cave holds ore")
	if veins.is_empty(): return ""
	var vein: Dictionary = veins[0]
	var column := TerrainEdits.column_at(vein.x,vein.z)
	var stand := Vector2(vein.x,vein.z)+(vein.normal as Vector2)*2.0
	app.player.position = Vector3(stand.x,float(int(vein.level))*CaveLayout.STEP+0.1,stand.y)
	cave.set_focus(app.player.position)
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await physics_frame
		if not cave.prop_field.keys_on(column).is_empty() or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	var key := str(vein.key)
	check(cave.prop_field.keys_on(column)==[key] and cave.prop_field.blocks(column),"the vein stands as a prop on its column")
	var info: Dictionary = cave.prop_field.prop_info(key)
	check(info.get("yield",{})=={str(vein.ore):int(vein.units)},"it yields its ore (%s)" % str(info.get("yield",{})))
	# A beetle at this vein and a spider beside it, put there by the spawner as the plan would.
	var fragments: Node = app.mobs.fragments
	var before_vein := Vector2(vein.x,vein.z)+(vein.normal as Vector2)*CaveSpawns.VEIN_OUT
	var guard := fragments.call("_spawn","test",CaveSpawns.ERZKNACKER,{"spawn_id":GUARD_ID,"x":before_vein.x,"z":before_vein.y,"rng":1,
		"find":key,"ore":str(vein.ore)}) as Erzknacker
	check(guard!=null and guard.vein==key and guard.ore==str(vein.ore) and not guard.angered,"the spawner gives an Erzknacker its vein and its ore")
	var lurker := fragments.call("_spawn","test",CaveSpawns.HOHLSPINNE,{"spawn_id":LURKER_ID,"x":stand.x+(vein.normal as Vector2).x*3.0,
		"z":stand.y+(vein.normal as Vector2).y*3.0,"rng":3,"thread":{"x":0.0}}) as Hohlspinne
	check(lurker!=null and lurker.lurk==Hohlspinne.LURK_THREAD and str(lurker.entity.primary_element)==layout.element and lurker.avoid.is_valid(),
		"and a Hohlspinne its thread, the rift's element and the light it keeps out of")
	var heard: Array = []
	cave.find_mined.connect(func(find: Dictionary, actor: String) -> void: heard.append([str(find.key),actor]))
	var memory: MatterMemory = app.session.world.player_matter("local")
	var held := memory.amount(str(vein.ore))
	var result: Dictionary = cave.submit_edit({"intent_id":app.tool.intent_id("tool"),"actor":"local","op":"set","fit":"cut","size":1,
		"style":str(TerrainEditAuthority.STYLES.keys()[0]),"base_revision":cave.authority.revision(),"center":[column.x,column.y],
		"targets":[[column.x,column.y,cave.authority.height(column)]],"props":[key]})
	check(result.ok and (result.removed_props as Array)==[key],"the vein is dissolved (%s)" % str(result.get("reason","")))
	check(heard==[[key,"local"]],"who listens hears of the mined vein (%s)" % str(heard))
	check(memory.amount(str(vein.ore))==held+int(vein.units) and memory.knows(str(vein.ore)),"its ore lies in the matter memory")
	check(cave.prop_field.keys_on(column).is_empty() and not cave.finds_left().has(vein) and cave.finds_left().size()==cave.finds.finds.size()-1,"the vein is gone from the cave")
	await _wired(fragments,guard,lurker,str(vein.ore),memory)
	# The Kiesel-Molch stands at its planned site once its chunk is resident.
	var molch: Dictionary = planned[0]
	var room: Dictionary = layout.rooms[int(molch.room)]
	app.player.position = Vector3(molch.x+2.0,float(int(room.level))*CaveLayout.STEP+0.1,molch.z)
	cave.set_focus(app.player.position)
	waited = Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		await physics_frame
		if app.mobs.fragments.mobs.has(molch.spawn_id) or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	var actor: Node3D = app.mobs.fragments.mobs.get(molch.spawn_id)
	check(actor is Kieselmolch and Vector2(actor.position.x-float(molch.x),actor.position.z-float(molch.z)).length()<CaveLayout.CELL*3.0,"a Kiesel-Molch lives at its planned site")
	if actor!=null:
		check(str(actor.entity.entity_id).begins_with(str(molch.spawn_id)+"#"),"as the entity of its spawn")
		app.mobs.record_defeat(str(molch.spawn_id))
		check(app.mobs.visit_defeated.has(molch.spawn_id) and int(app.mobs.defeated_until[molch.spawn_id])>=app.session.world.total_minutes()+CaveSpawns.RESPAWN_MINUTES,"a defeated one is gone for the visit and a game day")
	actor = null
	# The cave creatures stand at their planned sites too (whichever this cave's tier holds).
	for kind: String in [CaveSpawns.ERZKNACKER,CaveSpawns.HOHLSPINNE,CaveSpawns.GLIMMFALTER]:
		var site := {}
		for spawn: Dictionary in app.mobs.cave_plan:
			if site.is_empty() and str(spawn.kind)==kind: site = spawn
		check(not site.is_empty() or int(CaveSpawns.COUNTS[kind][layout.tier].x)==0,"the tier's %s is planned" % kind)
		if site.is_empty(): continue
		# A swarm's first moth (FragmentSpawner.MOTH_ID; naming that class here keeps the app's scripts alive at exit).
		var id := str(site.spawn_id)+("/0" if kind==CaveSpawns.GLIMMFALTER else "")
		app.player.position = Vector3(site.x+6.0,float(int(layout.rooms[int(site.room)].level))*CaveLayout.STEP+0.1,site.z)
		cave.set_focus(app.player.position)
		waited = Time.get_ticks_msec()
		for frame in range(WAIT_FRAMES):
			await physics_frame
			if app.mobs.fragments.mobs.has(id) or Time.get_ticks_msec()-waited>WAIT_MSEC: break
		var creature: FragmentMob = app.mobs.fragments.mobs.get(id)
		check(creature!=null and str(creature.entity.archetype_id)==kind
			and Vector2(creature.global_position.x-float(site.x),creature.global_position.z-float(site.z)).length()<CaveLayout.CELL*3.0,"a planned %s lives at its site" % kind)
		if creature is Erzknacker:
			var beetle := creature as Erzknacker
			check(beetle.ore==str(site.ore) and beetle.vein==("" if str(site.find)==key else str(site.find)),"the Erzknacker carries its vein's ore and knows whether it still stands (%s)" % beetle.ore)
		elif creature is Hohlspinne:
			var spider := creature as Hohlspinne
			check(str(spider.entity.primary_element)==layout.element and spider.lurk in [Hohlspinne.LURK_WALL,Hohlspinne.LURK_THREAD],"the Hohlspinne lurks in the rift's element (%s)" % spider.lurk)
		elif creature is Glimmfalter:
			var moth := creature as Glimmfalter
			var all_there := true
			for index in range(int(site.count)): all_there = all_there and app.mobs.fragments.mobs.has("%s/%d" % [site.spawn_id,index])
			check(all_there,"every moth of the swarm has its own spawn id")
			check(str(moth.entity.primary_element)==layout.element and moth.swarm!=null and moth.swarm.moths.size()==int(site.count) and not moth.swarm.stops.is_empty(),
				"the Glimmfalter swarm flies in the rift's element with all its moths (%d)" % (moth.swarm.moths.size() if moth.swarm!=null else 0))
	app.player.position = Vector3(layout.arrival.x,float(int(layout.rooms[0].level))*CaveLayout.STEP+0.1,layout.arrival.y)
	cave.set_focus(app.player.position)
	for frame in range(4): await physics_frame
	return key

## What the spawner wires for the cave creatures: the mined vein, the thrown
## splinters and lump, the flash of the player's blow, a defeat's drops.
func _wired(fragments: Node, guard: Erzknacker, lurker: Hohlspinne, ore: String, memory: MatterMemory) -> void:
	if guard==null or lurker==null: return
	check(guard.angered and guard.vein.is_empty(),"its vein mined, the Erzknacker has none any more and is angry")
	var children := fragments.get_child_count()
	var targets: Array[Vector3] = [guard.global_position+Vector3(2.5,0.0,0.0)]
	guard.fling(ProjectileLaunch.make(Erzknacker.SPLINTER_SPEC,guard,guard.global_position+Vector3.UP*Erzknacker.SPLINTER_LIFT,targets,Erzknacker.SPLINTER_DAMAGE,[],"erzknacker",1.0))
	var splinter := fragments.get_child(fragments.get_child_count()-1) as MobProjectile
	var stone := ProjectileSpec.of(Erzknacker.SPLINTER_SPEC)
	check(fragments.get_child_count()==children+1 and splinter!=null and splinter.visual!=null,"its slam's splinters fly")
	if splinter!=null:
		var ground: Color = Footfalls.of(splinter).ground_colours(splinter.origin)[0]
		var body := splinter.creature_look.passes[0]
		var tones: PackedVector3Array = body.get_shader_parameter("swap_to")
		check(int(body.get_shader_parameter("swap_count"))==KeyRamp.ramp(stone.ramp_creature).size()
			and tones[stone.ramp_face_tone].distance_to(Vector3(ground.r8,ground.g8,ground.b8))<1.1,"in the colour of the ground they left (%s)" % str(tones[stone.ramp_face_tone]))
		splinter.queue_free()
	var web := ProjectileSpec.of(Hohlspinne.LUMP_SPEC)
	var aimed: Array[Vector3] = [app.player.global_position]
	lurker.fling(ProjectileLaunch.make(Hohlspinne.LUMP_SPEC,lurker,lurker.global_position+Vector3.UP,aimed,web.damage,web.status.duplicate(true),"hohlspinne",1.0))
	var lump := fragments.get_child(fragments.get_child_count()-1) as MobProjectile
	check(lump!=null and not lump.effects.is_empty() and str(lump.effects[0].id)==str(web.status[0].id) and lump.damage>0.0,"the Hohlspinne's lump flies with its web")
	if lump!=null: lump.queue_free()
	# The flash of the player's blow reaches a hunting spider through the spawner.
	lurker.set_state("hunt")
	WorldImpacts.of(lurker).strike({"at":lurker.global_position+Vector3(1.0,0.0,0.0),"reach":0.1,"source":app.player,"player":false,"mobs":false})
	check(lurker.state=="flinch","the Hohlspinne flinches from the flash of the player's blow (%s)" % lurker.state)
	# A defeat: its ore lies in the matter memory, and it stays away.
	var held := memory.amount(ore)
	guard.take_hit(guard.entity.health_max*10.0,guard.global_position,"",0.0,app.player)
	for frame in range(int((FragmentMob.CORPSE_SECONDS+0.5)*Engine.physics_ticks_per_second)): await physics_frame
	var gained := memory.amount(ore)-held
	check(gained>=2 and gained<=7 and app.mobs.visit_defeated.has(GUARD_ID) and not fragments.get("mobs").has(GUARD_ID),"a fallen Erzknacker leaves its ore and stays away (%d)" % gained)
	fragments.get("mobs").erase(LURKER_ID)
	lurker.queue_free()

func _end() -> void:
	# A stream still playing when the process ends is held by the audio
	# server (test_load_job.gd): stop them and let the app go first.
	for player: Node in app.find_children("*","AudioStreamPlayer",true,false)+app.find_children("*","AudioStreamPlayer3D",true,false):
		player.call("stop")
	app.queue_free()
	for frame in range(QUIET_FRAMES): await process_frame
	print("CAVE TRAVEL TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _open(descriptor: WorldDescriptor) -> void:
	check(app.open_world(descriptor,"flame"),"the world opens")
	var waited := Time.get_ticks_msec()
	for frame in range(WAIT_FRAMES):
		if app.world_root!=null: app.world_root.started_usec = Time.get_ticks_usec()
		await process_frame
		if app.world_ready or app.world_root==null or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(app.world_ready and app.started,"the world is ready")

## Waits for the way through a rift; "hidden": the figure was gone on it.
func _travel() -> Dictionary:
	var waited := Time.get_ticks_msec()
	var seen := {"hidden":false}
	for frame in range(WAIT_FRAMES):
		if app.world_root is GeneratedWorld and app.world_root.status=="LOADING": app.world_root.started_usec = Time.get_ticks_usec()
		await physics_frame
		if not app.player.visible: seen.hidden = true
		if not app.spaces.busy() or Time.get_ticks_msec()-waited>WAIT_MSEC: break
	check(not app.spaces.busy(),"the player arrives")
	return seen

## The body is carried with the pose shown: led through the poses by hand.
func _passage_poses() -> void:
	var player: CharacterBody3D = app.player
	# Untyped like the spaces above.
	var passage: RefCounted = load("res://scripts/presentation/rift_passage.gd").new()
	var stood: Vector3 = player.position
	var gate := stood+TEST_GATE
	var shadow: float = player.contact_shadow.position.y
	check(passage.throw(player,gate,stood),"the throw begins")
	player.visual.speed_scale = 0.0
	check(player.position.distance_to(gate)<NEAR and player.scripted and not player.is_physics_processing(),"the figure rises in the rift, held")
	var air := 3
	var lift: float = passage.THROW_LIFT[air]
	player.visual.frame = air
	check(not passage.update() and lift>0.0,"the throw runs")
	check(player.position.distance_to(gate.lerp(stood,passage.THROW_WAY[air])+Vector3.UP*lift)<NEAR,"snapped free it flies in an arc (%s)" % str(player.position))
	check(absf(player.contact_shadow.position.y-(shadow-lift))<NEAR,"its shadow stays on the ground")
	player.visual.frame = passage.THROW_WAY.size()-1
	player.visual.pause()
	check(passage.update() and not passage.active(),"the throw ends with its last pose")
	check(player.position.distance_to(stood)<NEAR and not player.scripted and player.is_physics_processing(),"it stands where it landed, the physics' again")
	check(absf(player.contact_shadow.position.y-shadow)<NEAR,"with its shadow under it")
	check(passage.pull(player,gate),"the pull begins")
	player.visual.speed_scale = 0.0
	check(player.position.distance_to(stood)<NEAR,"caught where it stands")
	player.visual.frame = 2
	check(not passage.update() and player.position.distance_to(gate)<NEAR,"its tail stands in the rift")
	player.visual.pause()
	check(passage.update() and not player.visible,"gone with the last puff")
	passage.release(player,stood)
	check(player.visible and not player.scripted and player.position.distance_to(stood)<NEAR and player.is_physics_processing(),"a released figure stands as it was")

## The runtime loses the figure's clips at a rift: the way must fail closed.
func _drop_rift_clips() -> void:
	var frames: SpriteFrames = app.player.visual.sprite_frames
	var dropped := 0
	for clip: StringName in frames.get_animation_names():
		if str(clip).begins_with(RIFT_CLIPS):
			frames.remove_animation(clip)
			dropped += 1
	check(dropped>0,"the runtime held the figure's rift clips")

## The first rift of the regions round the spawn.
func _first_rift(generator: TerracedWorldGenerator) -> Dictionary:
	for ry in range(0,2):
		for rx in range(0,2):
			var rift := generator.rift_sites().site(generator,Vector2i(rx,ry))
			if int(rift.kind)!=TerrainRifts.NONE: return rift
	return {}

static func _files(folder: String, suffix: String) -> int:
	var count := 0
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder):
			if file.ends_with(suffix): count += 1
	return count
