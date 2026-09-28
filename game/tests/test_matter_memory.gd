extends SceneTree
## Phase A3 matter memory + discovery (alpha-plan §5.1): material registry and
## yields, column layers and removed props in region files (v2, v1 still
## loads), authority matter sums (built/dissolved/water/props, partial build),
## the per-player MatterMemory (credit, discovery XP, fusion 2 -> 1, save
## schema 7 and the schema 6 upgrade), material looks in the mesher, and the
## real app path (dissolve credits, build costs, shape discovery, fusion
## panel, edit latency). Uses its own catalogue; never the player's worlds.

const Schema = preload("res://scripts/gameplay/save_schema.gd")
const CATALOGUE := "user://duskroot_test_runs/matter_worlds"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func frames(count: int) -> void:
	for i in range(count): await physics_frame

func run() -> void:
	_wipe_catalogue()
	registry_checks()
	store_checks()
	authority_checks()
	memory_checks()
	mesher_checks()
	await app_checks()
	_wipe_catalogue()
	print("MATTER MEMORY TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func _wipe(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+file)
	DirAccess.remove_absolute(folder)

func _wipe_catalogue() -> void:
	if not DirAccess.dir_exists_absolute(CATALOGUE): return
	for world: String in DirAccess.get_directories_at(CATALOGUE):
		_wipe(CATALOGUE+"/"+world+"/edits")
		_wipe(CATALOGUE+"/"+world)
	DirAccess.remove_absolute(CATALOGUE)

static func generator() -> TerracedWorldGenerator:
	return TerracedWorldGenerator.create(WorldSeed.create("1"),WorldGenerationConfig.from_data(ChunkRuntimeCoordinator.PROFILE))

func registry_checks() -> void:
	check(MaterialRegistry.IDS[0]=="" and MaterialRegistry.index_of("stone")==2 and MaterialRegistry.id_of(10)=="brick","Material indices are stable")
	check(not MaterialRegistry.buildable("water") and MaterialRegistry.buildable("glass"),"Water is an ingredient, refined materials are buildable")
	check(MaterialRegistry.natural("grass",10,10)=="earth" and MaterialRegistry.natural("grass",10,7)=="earth" and MaterialRegistry.natural("grass",10,6)=="stone","Natural ground: biome material 1 m deep, stone below")
	check(MaterialRegistry.natural("desert",0,0)=="sand" and MaterialRegistry.natural("snow",0,0)=="snow" and MaterialRegistry.natural("stone",0,0)=="stone","Biomes yield sand, snow and stone")
	check(MaterialRegistry.prop_yield({"category":"tree"})=={"wood":12} and MaterialRegistry.prop_yield({"category":"bush"})=={"wood":3} and MaterialRegistry.prop_yield({"category":"plant"}).is_empty(),"Trees and bushes yield wood, cover plants nothing")
	var small := int(MaterialRegistry.prop_yield({"category":"rock","footprint":Vector2(0.4,0.3)}).stone)
	var big := int(MaterialRegistry.prop_yield({"category":"rock","footprint":Vector2(2.2,1.3)}).stone)
	check(small>=4 and big<=16 and big>small,"Rocks yield 4-16 stone by size")
	check(MaterialRegistry.recipe_for("element:flame","sand")=="glass" and MaterialRegistry.recipe_for("flame","sand").is_empty() and MaterialRegistry.recipe_for("water","earth")=="clay" and MaterialRegistry.recipe_for("stone","sand")=="sandstone" and MaterialRegistry.recipe_for("wood","sand").is_empty(),"Recipes match pairs in any order")

func store_checks() -> void:
	var edits := TerrainEdits.new()
	var column := Vector2i(3,4)
	edits.set_column(column,Vector3i(12,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
	edits.set_layers(column,PackedByteArray([1,4,2,2]),1)
	edits.remove(Vector2i(0,0),"main:0,0/1,2",2)
	edits.remove(Vector2i(1,0),"rift:1,0",3)
	check(edits.top_material(column)==2 and edits.is_removed(Vector2i(0,0),"main:0,0/1,2"),"Layers and removed props are stored")
	var owned := {Vector2i(0,0):edits.chunks[Vector2i(0,0)],Vector2i(1,0):edits.chunks[Vector2i(1,0)]}
	var decoded := TerrainEdits.decode(TerrainEdits.encode(Vector2i(0,0),owned))
	check(not decoded.is_empty() and decoded.chunks[Vector2i(0,0)].layers[column]==PackedByteArray([1,4,2,2]),"Layers round-trip through region bytes (v2)")
	check(decoded.chunks[Vector2i(1,0)].removed.has("rift:1,0") and decoded.chunks[Vector2i(1,0)].columns.is_empty(),"A chunk with only a removed remnant round-trips")
	check(TerrainEdits.decode(_v1_bytes()).chunks[Vector2i(0,0)].columns[Vector2i(1,1)]==Vector3i(5,0,TerrainEdits.NO_WATER),"Version 1 region files still load")
	var window := edits.window(Vector2i(0,0),8)
	var packed: int = window[column].y>>TerrainContourMesher.LAYER_SHIFT
	check(window[column].y&TerrainContourMesher.STYLE_MASK==TerrainEdits.HARD and packed&TerrainContourMesher.MATERIAL_MASK==2 and (packed>>TerrainContourMesher.COUNT_SHIFT)&255==2 and (packed>>TerrainContourMesher.SECOND_SHIFT)&TerrainContourMesher.MATERIAL_MASK==1 and (packed>>TerrainContourMesher.SECOND_COUNT_SHIFT)&255==4,"Mesh windows carry the top two layers")
	var folder := "user://duskroot_test_runs/matter_edits"
	_wipe(folder)
	check(edits.flush(folder).ok,"Layered regions write atomically")
	var loaded := TerrainEdits.new()
	check(loaded.load_folder(folder).ok and loaded.layers(column)==PackedByteArray([1,4,2,2]) and loaded.is_removed(Vector2i(1,0),"rift:1,0"),"Layers and removals survive a reload")
	_wipe(folder)

## A version 1 region (one column, no layers) written like A1 did.
static func _v1_bytes() -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = false
	buffer.put_data("DKED".to_ascii_buffer())
	buffer.put_u16(1)
	buffer.put_32(0)
	buffer.put_32(0)
	buffer.put_u16(1)
	buffer.put_32(0)
	buffer.put_32(0)
	buffer.put_u32(1)
	buffer.put_u16(1)
	buffer.put_u16(1*32+1)
	buffer.put_16(5)
	buffer.put_u8(0)
	buffer.put_16(TerrainEdits.NO_WATER)
	var payload := buffer.data_array
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(payload)
	payload.append_array(hashing.finish())
	return payload

var _serial := 0
func set_intent(authority: TerrainEditAuthority, fit: String, targets: Array, extra: Dictionary = {}) -> Dictionary:
	_serial += 1
	var first: Array = targets[0]
	var result := {"intent_id":"matter:%d" % _serial,"actor":"local","op":"set","center":[first[0],first[1]],"size":1,"style":"hard",
		"base_revision":authority.revision(),"targets":targets,"fit":fit}
	result.merge(extra,true)
	return result

func authority_checks() -> void:
	var natural_field := TerrainNaturalField.create(generator())
	var authority := TerrainEditAuthority.create(TerrainEdits.new(),natural_field)
	authority.actor_position = func(_actor: String) -> Variant: return Vector3(1,0,1)
	var sums := []
	authority.cost_check = func(_intent: Dictionary, _planned: Dictionary, matter: Dictionary) -> String:
		sums.append(matter)
		return ""
	var column := Vector2i(2,2)
	var ground := authority.height(column)
	var biome: String = MaterialRegistry.BIOME_MATERIAL.get(natural_field.biome(column),"earth")
	check(not authority.submit(set_intent(authority,"fill",[[2,2,ground+3]],{"material":"water"})).ok,"Water cannot be built")
	var built := authority.submit(set_intent(authority,"fill",[[2,2,ground+3]],{"material":"stone"}))
	check(built.ok and sums[-1].built=={"stone":3} and authority.edits.layers(column)==PackedByteArray([2,3]),"Building stores a stone layer and sums its cost")
	authority.submit(set_intent(authority,"fill",[[2,2,ground+5]],{"material":"glass"}))
	check(authority.edits.layers(column)==PackedByteArray([2,3,7,2]),"A different material stacks as a new layer")
	var dug := authority.submit(set_intent(authority,"cut",[[2,2,ground-2]]))
	check(dug.ok and sums[-1].dissolved=={"glass":2,"stone":3,biome:2} and authority.edits.layers(column).is_empty(),"Dissolving returns exactly what was built, then natural ground")
	authority.submit(set_intent(authority,"cut",[[2,2,ground-6]]))
	check(sums[-1].dissolved.get("stone",0)==2 and sums[-1].dissolved.get(biome,0)==2,"Deeper than 1 m the ground yields stone")
	# Partial build: the hook trims `planned` in stroke order.
	authority.cost_check = func(intent: Dictionary, planned: Dictionary, _matter: Dictionary) -> String:
		var left := 3
		for at: Vector2i in planned.keys():
			var take := mini(int(planned[at])-authority.height(at),left)
			left -= take
			if take<=0: planned.erase(at)
			else: planned[at] = authority.height(at)+take
		return ""
	var a := authority.height(Vector2i(0,0))
	var b := authority.height(Vector2i(1,0))
	var partial := authority.submit(set_intent(authority,"fill",[[0,0,a+2],[1,0,b+2]],{"material":"earth"}))
	check(partial.ok and authority.height(Vector2i(0,0))==a+2 and authority.height(Vector2i(1,0))==b+1 and partial.matter.built=={"earth":3},"Not enough material builds as much as possible in stroke order")
	# Props: a dissolved prop frees its columns and is recorded as removed.
	authority.cost_check = func(_intent: Dictionary, _planned: Dictionary, _matter: Dictionary) -> String: return ""
	var prop_column := Vector2i(4,1)
	authority.blocked = func(at: Vector2i) -> bool: return at==prop_column
	authority.prop_keys = func(at: Vector2i) -> Array: return ["main:0,0/1,0"] if at==prop_column else []
	authority.prop_info = func(key: String) -> Dictionary:
		if key!="main:0,0/1,0" or authority.edits.is_removed(Vector2i(0,0),key): return {}
		return {"key":key,"chunk":Vector2i(0,0),"position":Vector3(2.25,0,0.75),"columns":[prop_column],"yield":{"wood":12},"find":{}}
	var depth := authority.height(prop_column)-1
	check(authority.submit(set_intent(authority,"cut",[[4,1,depth]])).reason=="blocked_prop","A prop blocks digging under it")
	var removed := authority.submit(set_intent(authority,"cut",[[4,1,depth]],{"props":["main:0,0/1,0"]}))
	check(removed.ok and removed.removed_props==["main:0,0/1,0"] and removed.matter.dissolved.get("wood",0)==12 and authority.height(prop_column)==depth,"Dissolving a prop yields wood and digs under it in the same stroke")
	check(authority.edits.is_removed(Vector2i(0,0),"main:0,0/1,0"),"The removed prop is stored with the edits")
	# The ground a dissolved prop stood on lies bare (user 2026-09-28).
	var rock_columns := [Vector2i(8,1),Vector2i(9,1)]
	authority.blocked = func(at: Vector2i) -> bool: return at in rock_columns
	authority.prop_keys = func(at: Vector2i) -> Array: return ["main:0,0/2,0"] if at in rock_columns else []
	authority.prop_info = func(key: String) -> Dictionary:
		if key!="main:0,0/2,0" or authority.edits.is_removed(Vector2i(0,0),key): return {}
		return {"key":key,"chunk":Vector2i(0,0),"position":Vector3(4.5,0,0.75),"columns":rock_columns,"yield":{"stone":4},"find":{}}
	var rock_top := authority.height(Vector2i(8,1))
	var bared := authority.submit(set_intent(authority,"cut",[[8,1,rock_top]],{"props":["main:0,0/2,0"]}))
	var bare_material := MaterialRegistry.natural(natural_field.biome(Vector2i(8,1)),natural_field.column(Vector2i(8,1)).x,rock_top)
	check(bared.ok and authority.height(Vector2i(8,1))==rock_top and MaterialRegistry.id_of(authority.edits.top_material(Vector2i(8,1)))==bare_material and Vector2i(9,1) in bared.changed,"A dissolved prop leaves its ground bare (the biome's material, same height)")
	check(not authority.submit(set_intent(authority,"cut",[[4,1,depth-1]],{"props":[5]})).ok,"Malformed prop keys are refused")
	# Water: a Dissolve stroke over lake water scoops it; the bed stays.
	var lake := _lake_column(natural_field)
	if lake.x!=999999:
		authority.actor_position = func(_actor: String) -> Variant: return Vector3(lake.x*0.5,0,lake.y*0.5)
		var bed := authority.height(lake)
		var scoop := authority.submit(set_intent(authority,"cut",[[lake.x,lake.y,bed-4]]))
		check(scoop.ok and scoop.matter.dissolved.get("water",0)>0 and authority.height(lake)==bed,"Dissolving lake water scoops water and keeps the lake")
	else:
		check(false,"Fixture: a lake near the origin")
	# prop_info captures the authority itself: break the cycle or it leaks at exit.
	authority.prop_info = Callable()

static func _lake_column(field: TerrainNaturalField) -> Vector2i:
	for radius in range(4,400,4):
		for x in range(-radius,radius+1,2):
			for at: Vector2i in [Vector2i(x,-radius),Vector2i(x,radius),Vector2i(-radius,x),Vector2i(radius,x)]:
				var here := field.column(at)
				if here.y!=TerrainEdits.NO_WATER and here.y>=here.x: return at
	return Vector2i(999999,0)

## Total XP earned so far (levels included).
static func progress(world: DuskrootWorld) -> int:
	var entity := world.player_entity("local")
	var total := entity.xp
	for level in range(1,entity.level): total += Entity.xp_to_next(level)
	return total

func memory_checks() -> void:
	var world := DuskrootWorld.new(42)
	var memory := world.player_matter("local")
	check(memory!=null and memory.shapes==["free","level"] and memory.known.is_empty(),"A new player knows Free and Level, no materials")
	var xp := progress(world)
	var credited := world.credit_matter("local",{"sand":5,"stone":2})
	check(credited.learned.size()==2 and memory.amount("sand")==5 and progress(world)==xp+50,"First dissolves teach materials (+25 XP each)")
	world.credit_matter("local",{"sand":3})
	check(memory.amount("sand")==8 and progress(world)==xp+50,"Known materials only add up")
	check(not world.spend_matter("local",{"sand":9}) and memory.amount("sand")==8 and world.spend_matter("local",{"sand":2}) and memory.amount("sand")==6,"Building costs material all or nothing")
	check(world.fuse("local","sand","sand").reason=="nothing" and memory.amount("sand")==6,"A wrong pair costs nothing")
	check(world.fuse("local","sand","wood").reason=="unknown" and world.fuse("local","sand","element:gold").reason=="unknown","Unknown ingredients cannot be used")
	check(MaterialRegistry.elements().size()==Entity.BASE_ELEMENTS.size() and not MaterialRegistry.is_element("water") and MaterialRegistry.is_element("element:frost"),"Element ingredients are namespaced apart from materials")
	var energy := world.player_vitals("local").rift_energy
	xp = progress(world)
	var fused := world.fuse("local","element:flame","sand")
	check(fused.ok and fused.discovered and memory.amount("glass")==1 and memory.amount("sand")==4 and memory.has_recipe("glass"),"Sand + flame fuses 2 -> 1 glass and discovers the recipe")
	check(is_equal_approx(energy-world.player_vitals("local").rift_energy,world.player_vitals("local").rift_energy_max/75.0),"Element ingredients cost 1/75 of the pool per result")
	check(MaterialRegistry.recipe_for("element:earth","sand")=="stone_pressed" and MaterialRegistry.result_of("clay_wet")=="clay" and MaterialRegistry.recipe_for("snow","element:water")=="ice_frozen","Earth and water elements have their recipes")
	check(progress(world)==xp+60+25,"Recipe (+60) and new material (+25) XP")
	check(not world.fuse("local","sand","element:flame").discovered,"Known recipes are not rediscovered")
	check(world.learn_shape("local","wall") and not world.learn_shape("local","wall") and not world.learn_shape("local","dome"),"Shapes are learned once")
	var state := world.state.duplicate(true)
	check(Schema.validate(state),"Schema 7 saves validate with the matter memory")
	var broken := state.duplicate(true)
	broken.players.local.matter.amounts["gold"] = 3
	check(not Schema.validate(broken),"Unknown materials are refused")
	var restored := DuskrootWorld.new(42)
	restored.state = state
	restored.reset_runtime()
	check(restored.player_matter("local").amount("glass")==memory.amount("glass") and restored.player_matter("local").has_shape("wall"),"The memory reloads per player")
	var old := state.duplicate(true)
	old.schema = 6
	old.players.local.erase("matter")
	var migrated := Schema.migrate(old)
	check(migrated.ok and migrated.migrated and Schema.validate(migrated.state) and migrated.state.players.local.matter.shapes==["free","level"],"Schema 6 saves gain an empty matter memory")
	check(world.state.players.local.size()==4 and not world.state.players.local.has("inventory"),"The player record holds no inventory")
	# Ancient teaser: signatures by biome, three tier-1 lines per Ancient.
	check(WorldRemnants.ancient_for("forest")=="sylvaroth" and WorldRemnants.ancient_for("stone")=="gaiathyr" and WorldRemnants.ancient_for("beach")=="nerevyth"
		and WorldRemnants.ancient_for("desert")=="pyrathos" and WorldRemnants.ancient_for("snow")=="iskariel","Remnants carry the terrestrial Ancient of their biome")
	check(world.learn_lore("local","gaiathyr")==1 and world.learn_lore("local","gaiathyr")==2 and world.learn_lore("local","gaiathyr")==3 and world.learn_lore("local","gaiathyr")==0,"Each Ancient reveals its three lines in order")
	check(world.learn_lore("local","nobody")==0 and Schema.validate(world.state),"Unknown Ancients teach nothing; lore saves validate")
	for id: String in ["sylvaroth","gaiathyr","nerevyth","pyrathos","iskariel"]:
		for line in range(1,4): check(DuskrootLocale.t("ANCIENT_%s_LINE_%d" % [id.to_upper(),line])!="ANCIENT_%s_LINE_%d" % [id.to_upper(),line],"Line text exists: %s %d" % [id,line])
	var older: Dictionary = world.state.players.local.matter.duplicate(true)
	older.erase("lore")
	check(MatterMemory.valid_data(older) and MatterMemory.from_data(older).lore.is_empty(),"Records written before the teaser load with no lines seen")
	var traces := 0
	var seed := WorldSeed.create("7")
	for cy in range(-12,12):
		for cx in range(-12,12):
			var trace := WorldRemnants.trace_candidate(seed,ChunkCoord.create(cx,cy),func(_x: float, _z: float) -> String: return "snow")
			if not trace.is_empty():
				traces += 1
				check(trace.kind in ["frozen","meteor"] and trace.prop_id=="trace_"+trace.kind,"Trace sites follow the biome's Ancient")
	check(traces>0 and traces<30,"Trace sites are rare: %d in 576 chunks" % traces)

func mesher_checks() -> void:
	var gen := generator()
	var cells := gen.cells_around(ChunkCoord.create(0,0),3)
	var column := Vector2i(9,9)
	var top := TerrainNaturalField.create(gen).column(column).x+4
	var edits := TerrainEdits.new()
	for y in range(8,11):
		for x in range(8,11):
			edits.set_column(Vector2i(x,y),Vector3i(top,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
			edits.set_layers(Vector2i(x,y),PackedByteArray([1,2,2,2]),1)
	var mesh := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),edits.window(Vector2i(0,0),ChunkRuntimeCoordinator.EDIT_MARGIN))
	check(mesh.surfaces.has("mtop:stone"),"Built tops show their material")
	check(mesh.surfaces.has("mside:stone") and mesh.surfaces.has("mside:earth"),"Walls are split per layer")
	check(TerrainPresenter.material("mtop:brick") is ShaderMaterial and TerrainPresenter.material("mside:wood") is ShaderMaterial,"Every material has a top and a wall look")
	# Dug ground shows the biome's own material at that depth, never its top
	# look again (user 2026-09-28: no grass under dug-out grass).
	var dug := TerrainEdits.new()
	var natural := TerrainNaturalField.create(gen)
	var expected := {}
	for y in range(8,11):
		for x in range(8,11):
			var surface := natural.column(Vector2i(x,y)).x
			dug.set_column(Vector2i(x,y),Vector3i(surface-2,TerrainEdits.HARD,TerrainEdits.NO_WATER),1)
			var biome := str(gen.cell(floori(x*TerrainEdits.COLUMN_METRES/2.0),floori(y*TerrainEdits.COLUMN_METRES/2.0)).get("biome","grass"))
			expected["mtop:"+MaterialRegistry.natural(biome,surface,surface-2)] = true
	var dug_mesh := TerrainContourMesher.mesh(cells,0,0,gen.edge_seed(),dug.window(Vector2i(0,0),ChunkRuntimeCoordinator.EDIT_MARGIN))
	var shows := false
	for key: String in expected: shows = shows or dug_mesh.surfaces.has(key)
	check(shows,"Dug ground shows the biome's material underneath")

func app_checks() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	app.catalogue_root = CATALOGUE
	root.add_child(app)
	await frames(2)
	var created: Dictionary = app.catalogue.create("Matter World","42")
	check(created.ok,"Fixture: a catalogue world")
	if not created.ok: return
	app.open_world(created.descriptor,"flame")
	for i in range(900):
		await physics_frame
		if app.world_ready: break
	check(app.world_ready and app.tool!=null and app.fusion!=null,"The world opens with tool and fusion panel")
	if not app.world_ready: return
	app.session.time_frozen = true
	var world: GeneratedWorld = app.world_root
	var tool: RiftTool = app.tool
	var memory: MatterMemory = app.session.world.player_matter("local")
	await frames(10)
	var feet: Vector3 = app.player.global_position
	var start := TerrainEdits.column_at(feet.x+2.0,feet.z)
	# Dissolve a 3-cell line: the removed steps enter the memory.
	tool.set_mode(1)
	tool.steps = 2
	tool.path.assign([start,start+Vector2i(0,1),start+Vector2i(0,2)])
	tool.base_level = world.authority.height(start)
	tool.using = true
	var before := {}
	for id: String in MaterialRegistry.IDS: before[id] = memory.amount(id)
	tool._end()
	var gained := 0
	for id: String in MaterialRegistry.IDS: gained += memory.amount(id)-int(before[id])
	check(tool.last_result.get("ok",false) and gained>=4 and not memory.known.is_empty(),"Dissolving credits matter to the memory: %s" % [tool.last_result.get("matter",{})])
	await frames(2)
	check(memory.knows(tool.material),"The first learned material becomes the building material")
	# Build it back with less than needed: partial build, material spent.
	tool.set_mode(0)
	var id: String = tool.material
	app.session.world.spend_matter("local",{id:memory.amount(id)})
	app.session.world.credit_matter("local",{id:3})
	tool.steps = 4
	tool.path.assign([start,start+Vector2i(0,1),start+Vector2i(0,2)])
	tool.base_level = world.authority.height(start)
	tool.using = true
	var edit_started := Time.get_ticks_msec()
	tool._end()
	check(tool.last_result.get("ok",false) and memory.amount(id)==0 and int(tool.last_result.matter.built.get(id,0))==3,"Shape builds only what the memory holds")
	var layers := world.edits.layers(start)
	check(layers.size()==2 and MaterialRegistry.id_of(layers[0])==id,"Built columns store their material layer")
	for i in range(120):
		await process_frame
		if world.edits_settled(): break
	print("METRIC A3 edit latency %.1f ms (wall %d ms)" % [world.last_edit_latency_ms,Time.get_ticks_msec()-edit_started])
	check(world.last_edit_latency_ms<=150.0,"Built material stays instant: %.1f ms" % world.last_edit_latency_ms)
	# Shape discovery: a free open line >= 6 cells, >= 4 steps high -> wall.
	app.session.world.credit_matter("local",{id:200})
	tool.set_template(0)
	check(tool.current_template()=="free","Fixture: free template")
	tool.set_template(RiftTool.TEMPLATES.find("wall"))
	check(tool.current_template()=="free","Undiscovered templates cannot be picked")
	var line_start := start+Vector2i(3,-2)
	tool.steps = 4
	tool.path.clear()
	for k in range(7): tool.path.append(line_start+Vector2i(0,k))
	tool.base_level = world.authority.height(line_start)
	tool.using = true
	tool._end()
	check(memory.has_shape("wall"),"Drawing a long thin free line discovers the wall: %s" % [tool.last_result.get("reason","")])
	tool.set_template(RiftTool.TEMPLATES.find("wall"))
	check(tool.current_template()=="wall","A discovered template can be picked")
	# Fusion panel: F opens it; the tool rests while it is open.
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.keycode = KEY_F
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	check(app.fusion.is_open() and not tool._active(),"F opens the fusion panel and pauses the tool")
	app.fusion.slots.assign(["stone","wood"])
	app.session.world.credit_matter("local",{"stone":2,"wood":2})
	check(app.fusion.fuse_once().ok and memory.amount("brick")==1,"The panel fuses stone + wood into brick")
	app.fusion.close()
	check(not app.fusion.is_open() and app.player.controls_enabled,"Closing the panel gives the controls back")
	# Save + reopen: memory and layers persist.
	check(app.session.save_session(),"The world saves")
	var bricks := memory.amount("brick")
	app.close_world(false)
	await frames(5)
	app.open_world(created.descriptor)
	for i in range(900):
		await physics_frame
		if app.world_ready: break
	var reopened: MatterMemory = app.session.world.player_matter("local")
	check(reopened!=null and reopened.amount("brick")==bricks and reopened.has_shape("wall") and (app.world_root as GeneratedWorld).edits.layers(start).size()==2,"Memory and material layers survive save and reopen")
	app.close_world(false)
	await frames(3)
	app.queue_free()
	await frames(2)
