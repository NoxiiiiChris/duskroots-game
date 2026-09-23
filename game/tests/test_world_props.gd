extends SceneTree
## World-prop manifest validation, deterministic scatter and in-world placement.

const TEXTURE := "res://art/2d/ui/hq_v3/heart.png"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)

func manifest(entries: Array, density: float = 0.5) -> Dictionary:
	return {"schema":1,"density":density,"props":entries}

func prop(id: String, extra: Dictionary = {}) -> Dictionary:
	var entry := {"id":id,"category":"tree","status":"approved","texture":TEXTURE,
		"anchor_px":[5,10],"world_height_m":3.0,"collision_radius_m":0.4,"weight":1}
	entry.merge(extra,true)
	return entry

func run() -> void:
	var catalog := WorldPropCatalog.new()
	catalog.parse(manifest([prop("tree_a"),prop("tree_a"),prop("bad id"),prop("rock_x",{"texture":"res://../x.png"}),
		prop("draft",{"status":"staging"}),prop("huge",{"world_height_m":99.0}),prop("rock_b",{"category":"rock","weight":3})]),"res://art/")
	check(catalog.props.size()==2 and catalog.props[0].id=="tree_a" and catalog.props[1].id=="rock_b","Only valid, approved, unique props load")
	check(catalog.errors.size()>=3,"Invalid entries are reported")
	check(is_equal_approx(catalog.props[0].pixel_size,3.0/float(load(TEXTURE).get_height())),"Pixel size derives from world height")
	var layered := WorldPropCatalog.new()
	layered.parse({"schema":1,"density":0.3,"cover_density":1.0,"props":[prop("grass_x",{"category":"plant","layer":"cover","collision_radius_m":0.0}),
		prop("sign_x",{"category":"prop","weight":0}),prop("bad_layer",{"layer":"sky"})]},"res://art/")
	check(layered.props.size()==2 and layered.layer_empty("main") and not layered.layer_empty("cover"),"Layers load; weight-0 props never scatter; unknown layer rejected")
	var cover := WorldPropScatter.candidates(WorldSeed.create("1"),layered,ChunkCoord.create(0,0),Vector3(99,0,99),0.0)
	check(cover.size()==64 and cover[0].prop.id=="grass_x","Cover layer fills its dense 8x8 grid")
	var cover_body := WorldPropScatter.build(cover[0],0.0)
	check(cover_body.collision_layer==0 and cover_body.get_node("Sprite").cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Ground cover has no collision and casts no shadow")
	cover_body.free()
	var real := WorldPropCatalog.load_default()
	check(real.errors.is_empty() and real.props.size()>=100 and not real.layer_empty("main","grass") and not real.layer_empty("cover","grass"),"Shipped biome manifest loads cleanly: "+str(real.errors))
	check(real.biomes.has("snow") and not real.particles.is_empty() and real.pick(12345,"main","snow").biomes.has("snow"),"Biome weights pick biome props; particle groups load")
	check(real.layer_empty("main","magic")==false and not "magic" in TerracedWorldGenerator.BIOMES,"Magic biome is built but not generated")
	var empty := WorldPropCatalog.new()
	empty.parse({"schema":3},"res://art/")
	check(empty.is_empty() and not empty.errors.is_empty(),"Wrong schema yields an empty catalog")
	check(WorldPropCatalog.from_file("res://does/not/exist.json").is_empty(),"Missing manifest keeps the world playable")
	var seed := WorldSeed.create("1")
	var coord := ChunkCoord.create(2,-3)
	var first := WorldPropScatter.candidates(seed,catalog,coord,Vector3.ZERO,0.0)
	var second := WorldPropScatter.candidates(seed,catalog,coord,Vector3.ZERO,0.0)
	check(not first.is_empty() and first.size()<=16,"Scatter yields bounded candidates")
	var same := first.size()==second.size()
	for i in range(mini(first.size(),second.size())):
		same = same and first[i].x==second[i].x and first[i].z==second[i].z and first[i].prop.id==second[i].prop.id
	check(same,"Scatter is deterministic for seed and chunk")
	var inside := true
	for c: Dictionary in first:
		inside = inside and c.x>=32.0 and c.x<48.0 and c.z>=-48.0 and c.z<-32.0
	check(inside,"Candidates stay inside their chunk")
	var other := WorldPropScatter.candidates(WorldSeed.create("2"),catalog,coord,Vector3.ZERO,0.0)
	check(other.size()!=first.size() or other.is_empty() or other[0].x!=first[0].x,"Different seed changes placement")
	var cleared := WorldPropScatter.candidates(seed,catalog,coord,Vector3(40,0,-40),100.0)
	check(cleared.is_empty(),"Spawn clearing removes nearby candidates")
	var body := WorldPropScatter.build(first[0],1.5)
	check(body.position.y==1.5 and body.collision_layer==2 and body.get_node("Sprite").material_override is ShaderMaterial,"Built prop is a solid layer-2 wind-shader sprite on the ground")
	body.free()
	# In-world: props attach to their chunk body and leave with it.
	var world := GeneratedWorld.new()
	world.props = catalog
	root.add_child(world)
	world.set_focus(Vector3(0,0,5))
	var deadline := Time.get_ticks_msec()+8000
	while world.status=="LOADING" and Time.get_ticks_msec()<deadline: await physics_frame
	var placed := 0
	for chunk: StaticBody3D in world.terrain.values():
		for child in chunk.get_children():
			if child.has_meta("prop_id"): placed += 1
	check(world.status=="COLLISION_READY" and placed>0,"Props are placed on resident chunks: "+str(placed))
	var player := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	player.add_child(shape)
	world.add_child(player)
	check(world.prepare_spawn(player),"Spawn clearing keeps the spawn capsule unobstructed")
	world.queue_free()
	await process_frame
	print("WORLD PROPS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
