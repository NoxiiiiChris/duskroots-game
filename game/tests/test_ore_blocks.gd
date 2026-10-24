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
##     it neither joins nor lights.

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

func _lights() -> void:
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
	var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(0,0))
	world.terrain[key] = true
	var dusk := MaterialRegistry.index_of(GLOWING)
	# A cluster of three (two side by side, one stacked), one block alone, and
	# a copper block touching the cluster.
	for cell: Vector3i in [Vector3i(4,LIGHT_LEVEL,4),Vector3i(5,LIGHT_LEVEL,4),Vector3i(5,LIGHT_LEVEL+BLOCK,4),Vector3i(9,LIGHT_LEVEL,4)]:
		world.structures.put_plate(Vector2i(cell.x,cell.z),cell.y,StructureLayer.make_plate(dusk,BLOCK,0),1)
	world.structures.put_plate(Vector2i(6,4),LIGHT_LEVEL,StructureLayer.make_plate(MaterialRegistry.index_of("copper_block"),BLOCK,0),1)
	view.admit(Vector2i.ZERO,key)
	while not world.jobs.waiting.is_empty():
		var entry: Dictionary = world.jobs.waiting.pop_front()
		(entry.job as Callable).call()
	var chunk: Node3D = view._chunks.get(key)
	var lights: Array[Node] = chunk.find_children("*","OmniLight3D",true,false) if chunk!=null else []
	check(lights.size()==2,"one light per cluster of Dämmerstein, none for copper: %d" % lights.size())
	var accent: Color = MaterialLooks.PALETTES[GLOWING][3]
	var over := float(LIGHT_LEVEL+BLOCK*2)*TerrainEdits.STEP_METRES+StructureChunkBuild.GLOW_LIGHT_LIFT
	var lit := lights.filter(func(node: Node) -> bool: return node.has_meta(StructurePieces.PULSE_META) and (node as OmniLight3D).light_color.is_equal_approx(accent))
	check(lit.size()==2,"they pulse in the veins' colour")
	check(lights.any(func(node: Node) -> bool: return is_equal_approx((node as OmniLight3D).position.y,over)),"the cluster's light stands over its top")
	view.piece_view.update_lights(0.0,SHARE)
	var strength := lerpf(0.15,1.4,clampf(world.night_factor,0.0,1.0))
	check(lights.all(func(node: Node) -> bool: return is_equal_approx((node as OmniLight3D).light_energy,strength*SHARE)),"their strength follows the glow's step")
	world.jobs.clear()
	view.free()
	world.builds.release()
	world.free()
