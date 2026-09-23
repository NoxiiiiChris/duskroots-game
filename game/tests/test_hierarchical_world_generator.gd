extends SceneTree

const Generator = preload("res://scripts/world/hierarchical_world_generator.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
	else: print("PASS: "+message)

func run() -> void:
	var config := WorldGenerationConfig.from_data({"chunk_cells":8})
	var seed := WorldSeed.create("18446744073709551615")
	var generator := Generator.create(seed,config)
	check(generator!=null and generator.identity().length()==64,"Versioned generator accepts exact uint64 seed")
	check(generator.identity()=="9bf65f6b6cc430616f66cb05a7d6f3c5fbe9e6ffa710cc76144e716182fb8efb","Independent frozen v1 identity")
	check(generator.generate(ChunkCoord.create(0,0)).base_hash(config)=="c1d67ff757b4a4a31cd28b4e11c035218410fb321ab3fcebd72683f5efc93bbd","Independent frozen canonical chunk hash")
	var legacy := WorldChunkState.new()
	legacy.coord = ChunkCoord.create(0,0)
	check(not legacy.canonical_data(config).has("generation_identity"),"Legacy diagnostic canonical format preserved")
	check(Generator.new().generate(ChunkCoord.create(0,0))==null,"Unconfigured generator fails closed")
	check(Generator.create(null,config)==null and Generator.create(seed,null)==null,"Missing input fails closed")
	check(Generator.create(seed,config,"bad/world")==null and Generator.create(seed,config,"overworld",2)==null,"Unknown world/version fails closed")
	check(generator.generate(null)==null and generator.border(null,"east").is_empty(),"Missing chunk rejected")
	var invalid := ChunkCoord.new()
	invalid.x = ChunkCoord.LIMIT+1
	check(generator.generate(invalid)==null and generator.border(invalid,"east").is_empty(),"Mutated out-of-range chunk rejected")
	check(generator.border(ChunkCoord.create(0,0),"wrong").is_empty(),"Unknown border rejected")
	check(generator.sample(null).is_empty(),"Missing address rejected")
	for world in ["another","overworld"]:
		var address := WorldAddress.from_cells(world,0,0,"bridge",config)
		check(generator.sample(address).is_empty(),"Non-ground/wrong-world samples rejected")
	check(generator.sample(WorldAddress.from_cells("another",0,0,"ground",config)).is_empty(),"Foreign ground address rejected")
	var malformed := WorldAddress.from_cells("overworld",0,0,"ground",config)
	malformed.cell_x = 8
	check(generator.sample(malformed).is_empty(),"Mutated local coordinate rejected")
	var invalid_seed := WorldSeed.new()
	invalid_seed.value = "01"
	check(Generator.create(invalid_seed,config)==null,"Mutated seed rejected")
	var invalid_config := WorldGenerationConfig.new()
	invalid_config._data.chunk_cells = 3
	check(Generator.create(seed,invalid_config)==null,"Mutated config rejected")
	var golden_config := WorldGenerationConfig.new()
	var golden := Generator.create(seed,golden_config)
	# Independently calculated with Python SHA-256 and unbounded integer floor.
	for row in [[0,0,-2050],[-1,-1,-2024],[-65,63,-1203],[64,64,-1069],[255,256,1936],[35184372088800,-35184372088800,-400]]:
		var point := golden.sample(WorldAddress.from_cells("overworld",row[0],row[1],"ground",golden_config))
		check(point.height_mm==row[2],"Independent v1 golden height "+str(row))
	var negative := generator.sample(WorldAddress.from_cells("overworld",-1,-65,"ground",config))
	check(negative.macro=="-1,-1" and negative.region=="-1,-2","Negative macro/region uses floor division")
	var coordinates: Array[ChunkCoord] = []
	for pair in [[0,0],[-1,-1],[7,8],[-32,31],[ChunkCoord.LIMIT,ChunkCoord.LIMIT],[-ChunkCoord.LIMIT,-ChunkCoord.LIMIT]]:
		coordinates.append(ChunkCoord.create(pair[0],pair[1]))
	var hashes := {}
	for coord in coordinates:
		var chunk := generator.generate(coord)
		check(chunk!=null and chunk.valid(config) and chunk.surfaces.size()==64 and chunk.tiles.size()==64,"Complete owned chunk "+coord.key())
		hashes[coord.key()] = chunk.base_hash(config)
		check(chunk.generation_identity==generator.identity() and chunk.connectors.is_empty(),"Provenance and single-surface boundary "+coord.key())
		var seen := {}
		var coherent := true
		for surface in chunk.surfaces:
			var key := surface.address.key(config)
			coherent = coherent and not seen.has(key) and not surface.traversable \
				and generator.sample(surface.address).height_mm==surface.elevation_mm
			seen[key] = true
		check(coherent,"Unique address ownership and exact sample elevations "+coord.key())
	coordinates.reverse()
	for coord in coordinates:
		check(Generator.create(seed,config).generate(coord).base_hash(config)==hashes[coord.key()],"Reverse order / fresh generator "+coord.key())
	var before := generator.generate(coordinates[0]).base_hash(config)
	for i in range(100):
		seed.domain_hash("visual",str(i))
		seed.domain_hash("resources",str(i))
		randf()
	check(generator.generate(coordinates[0]).base_hash(config)==before,"External random domains/global RNG cannot perturb terrain")
	seed.value = "2"
	config._data.chunk_cells = 16
	check(generator.generate(coordinates[0]).base_hash(WorldGenerationConfig.from_data({"chunk_cells":8}))==before,"Caller seed/config mutations cannot alter snapshot")
	config = WorldGenerationConfig.from_data({"chunk_cells":8})
	seed = WorldSeed.create("18446744073709551615")
	var mutable := generator.generate(coordinates[0])
	mutable.surfaces[0].elevation_mm += 1
	mutable.tiles.clear()
	check(generator.generate(coordinates[0]).base_hash(config)==before,"Returned output mutation cannot poison future generation")
	mutable.generation_identity = "z".repeat(64)
	check(not mutable.valid(config),"Malformed generation identity rejected")
	mutable.generation_identity = "0"
	check(not mutable.valid(config),"Wrong-length generation identity rejected")
	var different := Generator.create(WorldSeed.create("1"),config)
	check(different.sample(WorldAddress.from_cells("overworld",0,0,"ground",config))!=generator.sample(WorldAddress.from_cells("overworld",0,0,"ground",config)),"Seed changes actual terrain")
	check(different.identity()!=generator.identity(),"Seed changes contract identity")
	check(Generator.create(seed,config,"other").identity()!=generator.identity(),"World changes contract identity")
	check(Generator.create(seed,WorldGenerationConfig.new()).identity()!=generator.identity(),"Config changes contract identity")
	for size in [8,16,32,64]:
		var cfg := WorldGenerationConfig.from_data({"chunk_cells":size})
		var gen := Generator.create(seed,cfg)
		for pair in [[-1,-1],[0,0],[-5,3],[31,-32],[ChunkCoord.LIMIT-1,-ChunkCoord.LIMIT]]:
			var coord := ChunkCoord.create(pair[0],pair[1])
			check(gen.border(coord,"east")==gen.border(ChunkCoord.create(coord.x+1,coord.y),"west"),"Shared E/W vertices size %d at %s"%[size,coord.key()])
			check(gen.border(coord,"south")==gen.border(ChunkCoord.create(coord.x,coord.y+1),"north"),"Shared S/N vertices size %d at %s"%[size,coord.key()])
		var border := gen.border(ChunkCoord.create(-1,-1),"east")
		check(border.size()==size+1 and border[0].x=="0" and border[size].y=="0","Closed border includes shared corner %d"%size)
		var matches := true
		for point in border:
			matches = matches and point==gen.sample(WorldAddress.from_cells("overworld",point.x.to_int(),point.y.to_int(),"ground",cfg))
		check(matches,"Border samples are the same authoritative addressed samples %d"%size)
		check(gen.sample(WorldAddress.from_cells("overworld",-65,63,"ground",cfg)).height_mm== -1203,"Partition size does not alter global terrain %d"%size)
		check(gen.generate(ChunkCoord.create(-1,0)).surfaces.size()==size*size,"Supported chunk dimensions %d"%size)
	# Stateless data generation can be called independently by two test threads.
	var workers: Array[Thread] = []
	for coord in coordinates.slice(0,2):
		var worker := Thread.new()
		var task := func() -> String: return generator.generate(coord).base_hash(config)
		var error := worker.start(task)
		check(error==OK,"Test worker starts")
		if error==OK: workers.append(worker)
	for i in range(workers.size()):
		check(workers[i].wait_to_finish()==hashes[coordinates[i].key()],"Independent worker output matches serial base")
	print("HIERARCHICAL WORLD GENERATOR: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
