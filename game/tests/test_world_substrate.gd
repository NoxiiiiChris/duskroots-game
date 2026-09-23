extends SceneTree

var checks := 0
var failures := 0
var config := WorldGenerationConfig.new()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
	else: print("PASS: "+message)

func surface(x: int, y: int, level: String, height: int) -> Surface:
	var value := Surface.new()
	value.address = WorldAddress.from_cells("overworld",x,y,level,config)
	value.elevation_mm = height
	return value

func run() -> void:
	check(config.valid(),"Default world config is valid")
	for invalid: Variant in [null,[],{"unexpected":1},{"version":2},{"chunk_cells":0},{"chunk_cells":12},{"chunk_cells":128},{"cell_metres":NAN},{"cell_metres":INF},{"cell_metres":true},{"cell_metres":0.3},{"active_radius":5},{"unload_radius":2},{"max_live_chunks":24},{"jobs_per_frame":0},{"max_surfaces":9},{"local_cell_limit":9000}]:
		check(WorldGenerationConfig.from_data(invalid)==null,"Config rejects invalid input: "+str(invalid))
	var copy := config.as_data()
	copy.chunk_cells = 64
	check(config.get_value("chunk_cells")==32,"Config output is an independent copy")
	check(WorldGenerationConfig.from_data(config.as_data()).identity()==config.identity(),"Config roundtrip keeps identity")
	for invalid: Variant in [null,0,true,"","-1","01","1.0","18446744073709551616","é","１"]:
		check(WorldSeed.create(invalid)==null,"Canonical seed rejects coercion/overflow: "+str(invalid))
	var seed := WorldSeed.create("18446744073709551615")
	check(seed!=null,"Unsigned 64-bit maximum seed remains an exact string")
	check(seed.domain_hash("terrain","-1,0")==WorldSeed.create(seed.value).domain_hash("terrain","-1,0"),"Stable seed-domain hash")
	check(seed.domain_hash("terrain","-1,0")!=seed.domain_hash("routes","-1,0"),"Independent random domains")
	check(seed.domain_hash("bad/domain","0")=="","Invalid domain fails closed")
	for size in [8,16,32,64]:
		var cfg := WorldGenerationConfig.from_data({"chunk_cells":size})
		for x: int in [-65,-64,-33,-32,-31,-1,0,1,31,32,33,64,65]:
			var address := WorldAddress.from_cells("overworld",x,-x,"ground",cfg)
			check(address!=null and address.global_cells(cfg)==[x,-x] and address.cell_x>=0 and address.cell_x<size,"GEN-02 negative/positive integer roundtrip %d / %d"%[x,size])
	check(ChunkCoord.floor_div(-1,32)==-1 and ChunkCoord.floor_div(-32,32)==-1 and ChunkCoord.floor_div(-33,32)==-2,"Negative division is floor, not truncation")
	check(ChunkCoord.create(ChunkCoord.LIMIT+1,0)==null and ChunkCoord.create(1.0,0)==null,"Chunk bounds and types fail closed")
	var origin := WorldAddress.create("overworld",ChunkCoord.create(ChunkCoord.LIMIT-1,-ChunkCoord.LIMIT+1),0,0,"ground",config)
	var global: Array[int] = origin.global_cells(config)
	var distant := WorldAddress.from_cells("overworld",global[0]+7,global[1]-3,"bridge",config)
	check(WorldCoordinates.to_local(distant,origin,2500,config)==Vector3(7,2.5,-3),"Huge signed coordinates subtract as integers before local float conversion")
	check(WorldCoordinates.from_local(Vector3(7,2.5,-3),origin,"bridge",config).key(config)==distant.key(config),"Local conversion roundtrip preserves addressed surface")
	check(WorldAddress.from_data(distant.as_data(config),config).key(config)==distant.key(config),"Exact string-coordinate serialization roundtrip")
	for wrong: Variant in ["01","-0","+1","1.0","1099511627776",true,1.0,"é"]:
		var encoded := distant.as_data(config)
		encoded.chunk_x = wrong
		check(WorldAddress.from_data(encoded,config)==null,"Address rejects noncanonical chunk value: "+str(wrong))
	check(WorldCoordinates.from_local(Vector3(-0.1,0,-0.1),origin,"ground",config).global_cells(config)==[global[0]-1,global[1]-1],"Negative fractional picking floors to preceding cells")
	check(WorldCoordinates.from_local(Vector3(INF,0,0),origin,"ground",config)==null,"Nonfinite local coordinates rejected")
	var far := WorldAddress.from_cells("overworld",0,0,"ground",config)
	check(WorldCoordinates.to_local(far,origin,0,config)==null,"Distant transforms rejected before float conversion")
	check(WorldAddress.create("../world",ChunkCoord.create(0,0),0,0,"ground",config)==null,"World ID cannot contain path syntax")
	var chunk := WorldChunkState.new()
	chunk.coord = ChunkCoord.create(0,0)
	var ground := surface(1,1,"ground",0)
	var bridge := surface(1,1,"bridge",3000)
	chunk.surfaces.assign([ground,bridge])
	var connector := SurfaceConnector.new()
	connector.source = ground.address
	connector.target = bridge.address
	chunk.connectors.append(connector)
	check(chunk.valid(config),"Two overlapping semantic levels have distinct identities and explicit connector")
	var first := chunk.base_hash(config)
	chunk.surfaces.reverse()
	check(chunk.base_hash(config)==first,"Canonical semantic hash ignores insertion order")
	chunk.surfaces.append(ground)
	check(not chunk.valid(config),"Duplicate surface identity rejected")
	chunk.surfaces.pop_back()
	connector.target = surface(2,2,"missing",0).address
	check(not chunk.valid(config),"In-chunk connector requires existing target surface")
	connector.target = bridge.address
	ground.width = 32
	check(not chunk.valid(config),"Surface footprint cannot exceed owning chunk")
	ground.width = 1
	var tile := TileDescriptor.new()
	tile.address = ground.address
	chunk.tiles.append(tile)
	check(chunk.valid(config),"Semantic tile resolves to an owned surface")
	tile.address = surface(9,9,"missing",0).address
	check(not chunk.valid(config),"Semantic tile cannot reference absent surface")
	tile.address = ground.address
	for i in range(3): chunk.surfaces.append(surface(1,1,"extra"+str(i),6000+i*3000))
	check(not chunk.valid(config),"Per-column multi-surface hard limit enforced")
	for i in range(3): chunk.surfaces.pop_back()
	var manager := ChunkManager.new(config)
	var token := manager.request(chunk.world_id,chunk.coord)
	var key := "overworld/0,0"
	check(token>0 and not manager.can_traverse(key),"Requested chunk is not traversable")
	check(not manager.mark_collision_ready(key,token),"Collision cannot be ready before data")
	check(manager.accept_data(chunk,token) and not manager.can_traverse(key),"Accepted data alone is not traversal readiness")
	check(manager.mark_collision_ready(key,token) and manager.can_traverse(key),"Only explicit collision-ready transition admits traversal")
	var replacement := manager.request(chunk.world_id,chunk.coord)
	check(replacement>token and not manager.accept_data(chunk,token) and not manager.cancel(key,token),"Stale generation/cancellation token cannot overwrite current request")
	check(manager.cancel(key,replacement) and not manager.can_traverse(key),"Cancel removes only matching lifecycle")
	for i in range(config.get_value("max_live_chunks")):
		check(manager.request("overworld",ChunkCoord.create(i,0))>0,"Bounded lifecycle admission "+str(i))
	check(manager.request("overworld",ChunkCoord.create(1000,0))==0,"Hard live-chunk capacity enforced")
	check(manager.live_count()==config.get_value("max_live_chunks"),"Capacity rejection does not grow state")
	var world := WorldRoot.new()
	root.add_child(world)
	check(not world.configure_substrate({"chunk_cells":0}) and world.generation_config.valid(),"Invalid config preserves explicit valid fallback")
	check(world.configure_substrate({"chunk_cells":16}) and world.get_child_count()==1,"Empty substrate configuration does not replace bootstrap visuals")
	world.chunk_manager.request("overworld",ChunkCoord.create(0,0))
	check(not world.configure_substrate({"chunk_cells":32}),"Live lifecycle cannot be silently reset by config replacement")
	world.queue_free()
	await process_frame
	print("WORLD SUBSTRATE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
