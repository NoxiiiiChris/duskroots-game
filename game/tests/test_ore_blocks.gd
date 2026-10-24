extends SceneTree
## The ore blocks (A4.8 part 8, build-rework.md §2.13, package 7), headless:
##   * the copper, iron and silver block and the Dämmerstein are appended to
##     the materials (their indices follow every older one), buildable and
##     named in both languages;
##   * each comes from one recipe, 2 -> 1 (two of its ore; Dämmererz and
##     crystal stone), and no two recipes share a pair;
##   * a block of each is built for its two steps of matter and broken for
##     them back (the round trip);
##   * looks: four colours each; the Dämmerstein's veins glow (its mask lights
##     its accent pixels only), its structure materials take the glow, and
##     StructureLooks.pulse steps it (user 2026-10-23); no other block glows;
##   * one real light per cluster of touching Dämmerstein blocks, over its
##     top in its accent colour, pulsing with the glow; a copper block beside
##     it neither joins nor lights;
##   * each such cluster is a light island like a lamp (user 2026-10-24:
##     hostile mobs keep 4 m away, the cold does not reach it): one per
##     cluster, gone with its blocks, one again when two clusters join; the
##     light-casting materials are the glowing ones;
##   * the home's cut (Codex 2026-10-24): a block lights over the steps the
##     cut leaves drawn, so a stair step cut through stays dark, a block cut
##     through lights at the cut and blocks whose drawn steps part light
##     apart, while the light islands keep the whole blocks;
##   * a large cluster grows a few blocks per item of the build's step
##     (performance rule 7, Codex 2026-10-24) and still lights once;
##   * a cluster across a chunk border is lit and shelters once per chunk
##     part (user 2026-10-24, on Codex's finding).

## Each ore block and the pair it is fused from.
const ORE_BLOCKS := {"copper_block":["copper","copper"],"iron_block":["iron","iron"],"silver_block":["silver","silver"],"dusk_stone":["dusk_ore","crystal_stone"]}
## The material appended last before the ore blocks.
const BEFORE := "whirl_core_star"
const SEED := "1"
const ACTOR := "tester"
## A block is a plate two steps thick (build-rework.md §2.3).
const BLOCK := 2
## A column for the round trip, a column apart per block.
const SITE := Vector2i(2,2)
const TICK := 100
const STRINGS := "res://data/localization/ui.json"
const GLOWING := "dusk_stone"
## The level (steps) the lit blocks stand on, and the share of the glow's
## pulse the lights are read at.
const LIGHT_LEVEL := 40
const SHARE := 0.5
## The home's cut over a room from CUT_LOW to CUT_HIGH (columns), its
## ceiling CUT_CEILING steps over its floor; the floor lies so that the cut
## leaves the room's columns drawn up to LIGHT_LEVEL.
const CUT_LOW := Vector2i(2,2)
const CUT_HIGH := Vector2i(4,4)
const CUT_CEILING := 40
## A wall of Dämmerstein: its length (columns, one chunk row), its courses
## (blocks stacked) and the row it stands on.
const WALL_LENGTH := 32
const WALL_COURSES := 2
const WALL_ROW := 8

var checks := 0
var failures := 0
var _clock := 0
var _ids := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func run() -> void:
	_materials()
	_recipes()
	_round_trip()
	_looks()
	_lights()
	_islands()
	_cut_lights()
	_big_cluster()
	_border()
	print("ORE BLOCK TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _tick() -> int:
	_clock += TICK
	return _clock

func _materials() -> void:
	var first := MaterialRegistry.index_of(BEFORE)+1
	var strings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(STRINGS))
	var order := 0
	for id: String in ORE_BLOCKS:
		check(MaterialRegistry.index_of(id)==first+order,"%s is appended after every older material (index %d)" % [id,MaterialRegistry.index_of(id)])
		check(MaterialRegistry.buildable(id) and MaterialRegistry.COLOURS.has(id),"%s is buildable and has its colour" % id)
		var name: Dictionary = strings.get("MAT_"+id.to_upper(),{})
		check(not str(name.get("en","")).is_empty() and not str(name.get("de","")).is_empty(),"%s is named in English and German" % id)
		order += 1
	check(MaterialRegistry.IDS.size()==first+ORE_BLOCKS.size(),"they are the last materials")

func _recipes() -> void:
	for id: String in ORE_BLOCKS:
		var made: Array[String] = []
		for recipe: String in MaterialRegistry.RECIPES:
			if MaterialRegistry.result_of(recipe)==id: made.append(recipe)
		var pair: Array = ORE_BLOCKS[id]
		var entry: Dictionary = MaterialRegistry.RECIPES.get(made[0],{}) if made.size()==1 else {}
		var amount := 0
		for part: String in entry.get("amounts",{}): amount += int(entry.amounts[part])
		check(made.size()==1 and MaterialRegistry.recipe_for(pair[0],pair[1])==made[0],"%s comes from one recipe of %s" % [id,pair])
		check(amount==2 and int(entry.get("yield",1))==1 and not bool(entry.get("element",true)),"%s is fused 2 -> 1 without an element" % id)
	var pairs := {}
	for recipe: String in MaterialRegistry.RECIPES:
		var pair: Array = MaterialRegistry.RECIPES[recipe].pair.duplicate()
		pair.sort()
		pairs[str(pair)] = true
	check(pairs.size()==MaterialRegistry.RECIPES.size(),"no two recipes share a pair")

func _round_trip() -> void:
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	authority.actor_position = func(_actor: String) -> Variant: return Vector3.ZERO
	authority.gate.clock = _tick
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	builds.gate.clock = _tick
	var store := {}
	builds.amount_of = func(_actor: String, id: String) -> int: return int(store.get(id,0))
	builds.charge = func(_actor: String, costs: Dictionary) -> bool:
		for id: String in costs: store[id] = int(store.get(id,0))-int(costs[id])
		return true
	builds.credit = func(_actor: String, gains: Dictionary) -> void:
		for id: String in gains: store[id] = int(store.get(id,0))+int(gains[id])
	var order := 0
	for id: String in ORE_BLOCKS:
		var column := SITE+Vector2i(order*2,0)
		var ground := authority.height(column)
		store[id] = BLOCK
		var built := _intent(builds,"plates",{"cells":[[column.x,column.y,ground,BLOCK]],"material":id})
		var value := builds.layer.plate(column,ground)
		check(built.ok and MaterialRegistry.id_of(value.x)==id and value.y==BLOCK and int(store[id])==0,"a block of %s is built for two steps of it: %s" % [id,built.reason])
		var broken := _intent(builds,"cut",{"cells":[[column.x,column.y,ground,ground+BLOCK]]})
		check(broken.ok and int((broken.refund as Dictionary).get(id,0))==BLOCK and int(store[id])==BLOCK and not builds.layer.has_plate(column,ground),
			"and broken for them back: %s" % [broken.reason])
		order += 1
	builds.release()

func _intent(builds: StructureAuthority, op: String, fields: Dictionary) -> Dictionary:
	_ids += 1
	var intent := {"intent_id":"o%d" % _ids,"actor":ACTOR,"op":op,"base_revision":builds.revision()}
	intent.merge(fields)
	return builds.submit(intent)

func _looks() -> void:
	for id: String in ORE_BLOCKS:
		check((MaterialLooks.PALETTES.get(id,[]) as Array).size()==4,"%s has its palette with an accent" % id)
		check((MaterialLooks.glow_mask(id,"top")!=null)==(id==GLOWING),"only the Dämmerstein has a glow mask: %s" % id)
	var accent: Color = MaterialLooks.PALETTES[GLOWING][3]
	for face: String in ["top","side"]:
		var pattern := MaterialLooks.pattern(GLOWING,face).get_image()
		var mask := MaterialLooks.glow_mask(GLOWING,face).get_image()
		var lit := 0
		var agrees := true
		for y in range(MaterialLooks.PATTERN_PX):
			for x in range(MaterialLooks.PATTERN_PX):
				var vein := pattern.get_pixel(x,y).is_equal_approx(accent)
				var glows := mask.get_pixel(x,y).r>0.5
				if glows: lit += 1
				if vein!=glows: agrees = false
		check(lit>0 and agrees,"the Dämmerstein's %s mask lights its veins and nothing else (%d px)" % [face,lit])
	var top := StructureLooks.material("top:"+GLOWING) as ShaderMaterial
	var plain := StructureLooks.material("top:copper_block") as ShaderMaterial
	var strength := float(MaterialLooks.GLOWS[GLOWING])
	var share := StructureLooks.pulse(0.0)
	check(is_equal_approx(float(top.get_shader_parameter(&"glow")),strength*share) and top.get_shader_parameter(&"glow_mask")!=null,"its structure material glows at the pulse's step")
	check(plain.get_shader_parameter(&"glow")==null or is_zero_approx(float(plain.get_shader_parameter(&"glow"))),"a copper block does not glow")
	var later := StructureLooks.pulse(float(StructureLooks.GLOW_PULSE.size()/2)/StructureLooks.GLOW_PULSE_FPS)
	check(not is_equal_approx(later,share) and is_equal_approx(float(top.get_shader_parameter(&"glow")),strength*later),"the pulse steps it: %f -> %f" % [share,later])

## A world whose structures the presenter builds, its chunk 0, 0 resident.
func _stage() -> GeneratedWorld:
	var world := GeneratedWorld.new()
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(world.edits,TerrainNaturalField.create(generator))
	world.authority = authority
	world.builds = StructureAuthority.create(world.structures,authority)
	var view := StructurePresenter.new()
	root.add_child(view)
	view.configure(world)
	view.slice_usec = 0
	world.structure_view = view
	world.terrain[_key()] = true
	return world

static func _key() -> String:
	return ChunkRuntimeCoordinator.key_for(ChunkCoord.create(0,0))

## The lights of chunk 0, 0 once the world's jobs have built it.
func _built_lights(world: GeneratedWorld) -> Array[Node]:
	world.structure_view.admit(Vector2i.ZERO,_key())
	while not world.jobs.waiting.is_empty():
		var entry: Dictionary = world.jobs.waiting.pop_front()
		(entry.job as Callable).call()
	var chunk: Node3D = world.structure_view._chunks.get(_key())
	var none: Array[Node] = []
	return chunk.find_children("*","OmniLight3D",true,false) if chunk!=null else none

func _drop(world: GeneratedWorld) -> void:
	world.jobs.clear()
	world.structure_view.free()
	world.builds.release()
	world.free()

func _lights() -> void:
	var world := _stage()
	var view := world.structure_view
	var dusk := MaterialRegistry.index_of(GLOWING)
	# A cluster of three (two side by side, one stacked), one block alone, and
	# a copper block touching the cluster.
	for cell: Vector3i in [Vector3i(4,LIGHT_LEVEL,4),Vector3i(5,LIGHT_LEVEL,4),Vector3i(5,LIGHT_LEVEL+BLOCK,4),Vector3i(9,LIGHT_LEVEL,4)]:
		world.structures.put_plate(Vector2i(cell.x,cell.z),cell.y,StructureLayer.make_plate(dusk,BLOCK,0),1)
	world.structures.put_plate(Vector2i(6,4),LIGHT_LEVEL,StructureLayer.make_plate(MaterialRegistry.index_of("copper_block"),BLOCK,0),1)
	var lights := _built_lights(world)
	check(lights.size()==2,"one light per cluster of Dämmerstein, none for copper: %d" % lights.size())
	var accent: Color = MaterialLooks.PALETTES[GLOWING][3]
	var over := float(LIGHT_LEVEL+BLOCK*2)*TerrainEdits.STEP_METRES+StructureChunkBuild.GLOW_LIGHT_LIFT
	var lit := lights.filter(func(node: Node) -> bool: return node.has_meta(StructurePieces.PULSE_META) and (node as OmniLight3D).light_color.is_equal_approx(accent))
	check(lit.size()==2,"they pulse in the veins' colour")
	check(lights.any(func(node: Node) -> bool: return is_equal_approx((node as OmniLight3D).position.y,over)),"the cluster's light stands over its top")
	view.piece_view.update_lights(0.0,SHARE)
	var strength := lerpf(0.15,1.4,clampf(world.night_factor,0.0,1.0))
	check(lights.all(func(node: Node) -> bool: return is_equal_approx((node as OmniLight3D).light_energy,strength*SHARE)),"their strength follows the glow's step")
	check(world.builds.light_islands().size()==lights.size(),"a light island stands where each light does: %d" % world.builds.light_islands().size())
	_drop(world)

func _islands() -> void:
	for id: String in MaterialRegistry.LIGHT_CASTING:
		check(MaterialLooks.GLOWS.has(id) and (MaterialLooks.PALETTES.get(id,[]) as Array).size()==4,"%s casts light, glows and has the accent its light takes" % id)
	check(MaterialLooks.GLOWS.size()==MaterialRegistry.LIGHT_CASTING.size(),"every glowing material casts light")
	var generator := TerracedWorldGenerator.create(WorldSeed.create(SEED),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE),ChunkRuntimeCoordinator.WORLD)
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),TerrainNaturalField.create(generator))
	var builds := StructureAuthority.create(StructureLayer.new(),authority)
	var layer := builds.layer
	var dusk := StructureLayer.make_plate(MaterialRegistry.index_of(GLOWING),BLOCK,0)
	# The cluster of three as in _lights, a copper block beside it and one
	# Dämmerstein block alone beyond the copper.
	var cluster: Array[Vector3i] = [Vector3i(4,LIGHT_LEVEL,4),Vector3i(5,LIGHT_LEVEL,4),Vector3i(5,LIGHT_LEVEL+BLOCK,4)]
	for cell: Vector3i in cluster: layer.put_plate(Vector2i(cell.x,cell.z),cell.y,dusk,1)
	layer.put_plate(Vector2i(6,4),LIGHT_LEVEL,StructureLayer.make_plate(MaterialRegistry.index_of("copper_block"),BLOCK,0),1)
	var alone := Vector3i(7,LIGHT_LEVEL,4)
	layer.put_plate(Vector2i(alone.x,alone.z),alone.y,dusk,1)
	check(builds.light_islands().size()==2,"one light island per cluster, none for copper: %d" % builds.light_islands().size())
	var middle := (Vector2(4.5,4.5)+Vector2(5.5,4.5)*2.0)/3.0*TerrainEdits.COLUMN_METRES
	var centre := Vector3(middle.x,0.0,middle.y)
	check(builds.near_light(centre) and builds.near_light(centre+Vector3(0.0,0.0,StructureAuthority.LIGHT_RADIUS*0.9)),"hostile mobs keep away from it as from a lamp")
	check(not builds.near_light(centre+Vector3(0.0,0.0,StructureAuthority.LIGHT_RADIUS*1.1)),"beyond a lamp's reach it shelters nothing")
	# The copper block goes and a Dämmerstein block takes its place: the two
	# clusters join into one.
	layer.remove_plate(Vector2i(6,4),LIGHT_LEVEL,2)
	layer.put_plate(Vector2i(6,4),LIGHT_LEVEL,dusk,2)
	check(builds.light_islands().size()==1,"two clusters joined are one light island: %d" % builds.light_islands().size())
	for cell: Vector3i in cluster+[Vector3i(6,LIGHT_LEVEL,4),alone]: layer.remove_plate(Vector2i(cell.x,cell.z),cell.y,3)
	check(builds.light_islands().is_empty() and not builds.near_light(centre),"broken, its blocks leave no light island")
	builds.release()

func _cut_lights() -> void:
	var world := _stage()
	var cut := LIGHT_LEVEL
	var room_floor := cut-StructureCutaway.CUT_STEPS
	world.structure_view.cutaway.cut = {"low":CUT_LOW,"high":CUT_HIGH,"floor":room_floor,"ceiling":room_floor+CUT_CEILING,"reach":0}
	var dusk := MaterialRegistry.index_of(GLOWING)
	var plain := StructureLayer.make_plate(dusk,BLOCK,0)
	# In the room: a stair step and a block beside it, each a step through the
	# cut; on its camera-side wall a block a step through it, beside one
	# outside the cut a step higher (their whole steps overlap, the drawn ones
	# do not).
	var stair := Vector3i(3,cut-1,3)
	var cut_through := Vector3i(3,cut-1,4)
	var edge := Vector3i(CUT_HIGH.x+1,cut-1,CUT_LOW.y)
	var outside := Vector3i(CUT_HIGH.x+2,cut,CUT_LOW.y)
	world.structures.put_plate(Vector2i(stair.x,stair.z),stair.y,StructureLayer.make_plate(dusk,BLOCK,0,false,StructureLayer.SHAPE_STAIR,0),1)
	for cell: Vector3i in [cut_through,edge,outside]: world.structures.put_plate(Vector2i(cell.x,cell.z),cell.y,plain,1)
	check(world.structure_view.cutaway.cut_top(Vector2i(stair.x,stair.z))==cut and world.structure_view.cutaway.cut_top(Vector2i(outside.x,outside.z))>cut+BLOCK,"the cut leaves the room drawn up to its height, the column outside whole")
	var lights := _built_lights(world)
	check(lights.size()==3,"a stair step cut through stays dark, blocks whose drawn steps part light apart: %d" % lights.size())
	var lift := StructureChunkBuild.GLOW_LIGHT_LIFT
	var over_cut := Vector3((cut_through.x+0.5)*TerrainEdits.COLUMN_METRES,float(cut)*TerrainEdits.STEP_METRES+lift,(cut_through.z+0.5)*TerrainEdits.COLUMN_METRES)
	check(lights.any(func(node: Node) -> bool: return (node as OmniLight3D).position.is_equal_approx(over_cut)),"a block cut through lights over the cut, not over its hidden top")
	check(world.builds.light_islands().size()==2,"the light islands keep the whole blocks, a view changes no gameplay: %d" % world.builds.light_islands().size())
	_drop(world)

func _big_cluster() -> void:
	var world := _stage()
	var dusk := StructureLayer.make_plate(MaterialRegistry.index_of(GLOWING),BLOCK,0)
	for x in range(WALL_LENGTH):
		for course in range(WALL_COURSES): world.structures.put_plate(Vector2i(x,WALL_ROW),LIGHT_LEVEL+course*BLOCK,dusk,1)
	var build := StructureChunkBuild.create(world.structure_view,Vector2i.ZERO,_key(),null)
	var items := 0
	# One item a step: a slice of none still builds one.
	while not build.step(0):
		if build._stage==StructureChunkBuild.Stage.LIGHTS: items += 1
	var blocks := WALL_LENGTH*WALL_COURSES
	check(items>=ceili(float(blocks)/float(GlowClusters.GROW_BLOCKS)),"a wall of %d blocks grows over %d items, not in one" % [blocks,items])
	var lights := build.root.find_children("*","OmniLight3D",true,false)
	check(lights.size()==1,"and lights once: %d" % lights.size())
	build.root.free()
	_drop(world)

func _border() -> void:
	var world := _stage()
	var dusk := StructureLayer.make_plate(MaterialRegistry.index_of(GLOWING),BLOCK,0)
	var last := TerrainEdits.CHUNK_COLUMNS-1
	for x: int in [last,last+1]: world.structures.put_plate(Vector2i(x,WALL_ROW),LIGHT_LEVEL,dusk,1)
	var next := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(1,0))
	world.terrain[next] = true
	world.structure_view.admit(Vector2i(1,0),next)
	var lights := _built_lights(world)
	var other: Node3D = world.structure_view._chunks.get(next)
	var beyond: Array[Node] = other.find_children("*","OmniLight3D",true,false) if other!=null else lights.slice(0,0)
	check(lights.size()==1 and beyond.size()==1,"two blocks touching across a chunk border light once per chunk: %d and %d" % [lights.size(),beyond.size()])
	check(world.builds.light_islands().size()==2,"and are a light island per chunk: %d" % world.builds.light_islands().size())
	_drop(world)
