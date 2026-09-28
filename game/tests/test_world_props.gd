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
	check(cover_body.collision_layer==0 and cover_body.get_node("Sprite").cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"Ground cover has no collision and casts the sun shadow like every prop")
	cover_body.free()
	var real := WorldPropCatalog.load_default()
	check(real.errors.is_empty() and real.props.size()>=100 and not real.layer_empty("main","grass"),"Shipped biome manifest loads cleanly: "+str(real.errors))
	var pack_free := true
	for entry: Dictionary in real.props:
		if entry.id.begins_with("pack_") or "/world/pack/" in entry.texture.resource_path: pack_free = false
	check(pack_free and real.layer_empty("cover","grass"),"No 2D pack props ship (user 2026-09-27); the cover layer stays empty")
	check(real.biomes.has("snow") and not real.particles.is_empty() and real.pick(12345,"main","snow").biomes.has("snow"),"Biome weights pick biome props; particle groups load")
	check(real.layer_empty("main","magic")==false and not "magic" in TerracedWorldGenerator.BIOMES,"Magic biome is built but not generated")
	# Crystal rocks (Blender props): a mask of the sprite's size, one element
	# per biome, and a tinted material only for a known element.
	var crystal_prop: Dictionary = {}
	for entry: Dictionary in real.props:
		if entry.get("crystal_mask")!=null:
			crystal_prop = entry
			break
	check(not crystal_prop.is_empty() and crystal_prop.crystal_mask.get_size()==crystal_prop.texture.get_size() and not crystal_prop.crystal_elements.is_empty(),"Crystal rocks load a sprite-sized mask and their biome elements")
	if not crystal_prop.is_empty():
		var element: String = crystal_prop.crystal_elements.values()[0]
		var tinted := WorldPropScatter.wind_material(crystal_prop,false,element)
		var plain := WorldPropScatter.wind_material(crystal_prop,false,"no_such_element")
		check(tinted!=plain and tinted.get_shader_parameter("has_crystal")==true and tinted.get_shader_parameter("crystal_tint")==Entity.ELEMENT_TINTS[element] and plain.get_shader_parameter("has_crystal")!=true,"Crystal material tints with the biome element; an unknown element keeps the plain sprite")
	# Schema 3: collision follows the sprite footprint; volume maps for solids.
	var footprints_ok := true
	var depth_ok := true
	var flat_ok := true
	var tree_prop: Dictionary = {}
	var rock_prop: Dictionary = {}
	var alpha_checked := false
	for entry: Dictionary in real.props:
		var solid: bool = entry.collision_radius>0.0
		if solid and (entry.footprint.x<=0.0 or entry.footprint.y<=0.0): footprints_ok = false
		if entry.depth_strength>0.0:
			var normal: Texture2D = entry.normal_texture
			if normal==null or normal.get_size()!=entry.texture.get_size(): depth_ok = false
			elif entry.category=="rock" and not alpha_checked:
				alpha_checked = true
				var sprite_image: Image = entry.texture.get_image()
				var normal_image: Image = normal.get_image()
				for y in range(0,sprite_image.get_height(),3):
					for x in range(0,sprite_image.get_width(),3):
						if (sprite_image.get_pixel(x,y).a>0.5)!=(normal_image.get_pixel(x,y).a>0.0): depth_ok = false
		if entry.layer=="cover" and (entry.depth_strength>0.0 or entry.collision_radius>0.0): flat_ok = false
		if entry.category=="tree" and entry.footprint!=Vector2.ZERO and tree_prop.is_empty(): tree_prop = entry
		if entry.category=="rock" and entry.footprint!=Vector2.ZERO and rock_prop.is_empty(): rock_prop = entry
	check(footprints_ok,"Every solid shipped prop has a positive ground footprint")
	check(depth_ok,"Depth maps match their sprite size and are transparent exactly where the sprite is")
	check(flat_ok,"Ground cover and pebbles stay flat and walk-through")
	var rock_shape := WorldPropScatter.collision_shape(rock_prop,false)
	var rock_mirror := WorldPropScatter.collision_shape(rock_prop,true)
	check(rock_shape.shape is BoxShape3D and is_equal_approx(rock_shape.shape.size.x,rock_prop.footprint.x) and is_equal_approx(rock_shape.shape.size.z,rock_prop.footprint.y),"Rock collision box has the measured footprint width and depth")
	var local_rock: Vector3 = rock_shape.position.rotated(Vector3.UP,-CardinalFacing.SCREEN_YAW)
	var local_mirror: Vector3 = rock_mirror.position.rotated(Vector3.UP,-CardinalFacing.SCREEN_YAW)
	check(is_equal_approx(local_mirror.x,-local_rock.x) and is_equal_approx(local_mirror.z,local_rock.z),"Mirrored sprites mirror the footprint")
	var tree_shape := WorldPropScatter.collision_shape(tree_prop,false)
	check(tree_shape.shape is CylinderShape3D and is_equal_approx(tree_shape.shape.radius,tree_prop.footprint.x/2.0) and tree_prop.footprint.x<tree_prop.texture.get_width()*tree_prop.pixel_size*0.5,"Tree collision is its trunk, not its crown")
	rock_shape.free()
	rock_mirror.free()
	tree_shape.free()
	# Ground contact (user 2026-09-27): main props stand in a ground decal of
	# their biome's texture set and tint, on top of a darker contact shadow.
	var grounded := WorldPropScatter.build({"prop":rock_prop,"x":0.0,"z":0.0,"flip":false,"biome":"stone","key":"decal_test"},0.0)
	var decal: MeshInstance3D = grounded.get_node_or_null("GroundDecal")
	var decal_material: StandardMaterial3D = decal.material_override if decal!=null else null
	check(decal_material!=null and decal_material.albedo_texture.resource_path.ends_with("ground_decals_stone.png") and decal_material.albedo_color==TerrainPresenter.SURFACES.stone[1] and decal.mesh.size.x>=1.0,"Main props stand in a ground decal of their biome (set and tint like the terrain)")
	# Standing cover (user 2026-09-28): on grass the prop stands in the grass
	# itself, no flat decal or nest on top of it (no double overlay).
	var in_grass := WorldPropScatter.build({"prop":rock_prop,"x":0.0,"z":0.0,"flip":false,"biome":"forest","key":"decal_test"},0.0)
	check(GroundCover.covers("grass") and in_grass.get_node_or_null("GroundDecal")==null and in_grass.get_node_or_null("GroundNest")==null,"Props on standing grass get no decal or nest")
	in_grass.free()
	var tufts := GroundCover.atlas()
	var opaque_rows := 0
	for y in range(GroundCover.CELL.y):
		if tufts.get_pixel(GroundCover.CELL.x*(GroundCover.SHORT_VARIANTS+GroundCover.TALL_VARIANTS-1)+GroundCover.CELL.x/2,y).a>0.5: opaque_rows += 1
	check(tufts.get_size()==Vector2i(GroundCover.CELL.x*(GroundCover.SHORT_VARIANTS+GroundCover.TALL_VARIANTS),GroundCover.CELL.y) and opaque_rows>=10,"Tall grass tufts stand over 0.4 m (cover feet and bases)")
	var flat := PackedFloat32Array([0.0,0.1,0.0,0.1])
	var steep := PackedFloat32Array([0.0,0.1,0.0,0.6])
	check(is_equal_approx(GroundCover._height_at(flat,2,0.5,0.5),0.05) and is_nan(GroundCover._height_at(steep,2,0.5,0.5)),"Tufts follow the ground and skip terrace edges")
	# Grass grows right up to a trunk: only its own collision shape stays free.
	var cover_chunk := StaticBody3D.new()
	root.add_child(cover_chunk)
	var tree_node := WorldPropScatter.build({"prop":tree_prop,"x":2.0,"z":3.0,"flip":false,"biome":"grass","key":"cover_test"},0.0)
	cover_chunk.add_child(tree_node)
	var trunk: CylinderShape3D = tree_node.get_node("Footprint").shape
	var solids := GroundCover._solids([tree_node],cover_chunk,real)
	var trunk_centre: Vector3 = tree_node.position+tree_node.get_node("Footprint").position*Vector3(1,0,1)
	var core := trunk.radius*GroundCover.TRUNK_CORE
	check(solids.size()==1 and GroundCover.inside_solid(solids,trunk_centre) and not GroundCover.inside_solid(solids,trunk_centre+Vector3(core+0.05,0,0)),"Tufts skip only a trunk's core (grass grows between roots)")
	var stands := GroundCover._stand_zones([tree_node],cover_chunk,real)
	var toward := Vector3(0,0,1).rotated(Vector3.UP,CardinalFacing.SCREEN_YAW)
	var contacts := GroundCover._contacts([tree_node],cover_chunk)
	var contact_centre: Vector3 = (tree_node.get_node("ContactShadow") as Node3D).position+tree_node.position
	check(contacts.size()==1 and GroundCover._contact_shade(contacts,contact_centre)<=0.5 and is_equal_approx(GroundCover._contact_shade(contacts,contact_centre+Vector3(6,0,0)),1.0),"Contact shadows fall on the grass a prop stands in")
	var rim: PackedVector2Array = (stands[0][1] as Dictionary).rim if stands.size()==1 else PackedVector2Array()
	var rim_ok := rim.size()>=4
	var reach: float = (tree_prop.footprint as Vector2).y
	for point: Vector2 in rim: rim_ok = rim_ok and absf(point.y)<=reach+GroundCover.RIM_SECOND
	check(rim_ok,"A rim of tufts roots along the prop's own bottom contour, on the ground of its stand")
	# True depth (world_props.py depth_fields): the lowest texel of every
	# main prop lies on the ground by its own depth map.
	var grounded_ok := true
	for probe: Dictionary in [tree_prop,rock_prop]:
		var sprite: Image = (probe.texture as Texture2D).get_image()
		var depth_map: Image = (probe.normal_texture as Texture2D).get_image()
		var lowest := Vector2i(-1,-1)
		for y in range(sprite.get_height()):
			for x in range(sprite.get_width()):
				if depth_map.get_pixel(x,y).a>0.0: lowest = Vector2i(x,y)
		var point := GroundCover.true_point(probe,depth_map.get_pixel(lowest.x,lowest.y).a,(float(probe.anchor.y)-lowest.y-1.0)*float(probe.pixel_size))
		grounded_ok = grounded_ok and float(probe.depth_metres)>0.0 and absf(point.y)<0.12
	check(grounded_ok,"Main props carry their true depth: the lowest pixel stands on the ground")
	check(not GroundCover.in_low_stand(stands,tree_node.position+toward*0.3),"Grass round a tall prop may grow tall")
	cover_chunk.free()
	var nest: MeshInstance3D = grounded.get_node_or_null("GroundNest")
	check(nest!=null and nest.mesh.get_aabb().size.y>0.1 and nest.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL][0].dot(Vector3.UP)>0.99,"Main props sit in a ground nest, lit like the ground")
	# The stand comes from each sprite (no per-prop values): front on the
	# lowest row, as wide as the base.
	var disc := Image.create(24,48,false,Image.FORMAT_RGBA8)
	for y in range(48):
		for x in range(24):
			if Vector2(x+0.5,y+0.5).distance_to(Vector2(12,36))<12.0: disc.set_pixel(x,y,Color.WHITE)
	var boulder := {"id":"nest_disc","category":"rock","texture":ImageTexture.create_from_image(disc),"anchor":Vector2(12,40),
		"pixel_size":1.0/24.0,"footprint":Vector2.ZERO,"footprint_offset":Vector2.ZERO}
	var ellipse := PropGroundNest.stand(disc,boulder,false,1.0)
	check(is_equal_approx(ellipse.cy+ellipse.b,48.0) and ellipse.a>=3.0 and ellipse.a<12.0 and is_equal_approx(ellipse.cx,12.0),"The nest's stand sits on the sprite's lowest row and spans its base")
	check(grounded.get_node("ContactShadow").material_override==ContactShadow.material(true) and ContactShadow.material(true)!=ContactShadow.material(),"Props take the stronger contact shadow, actors keep theirs")
	grounded.free()
	var leaves := TreeLeafEmitter.create(tree_prop,real,"grass",3.0,4.0)
	check(leaves!=null and not leaves.local_coords and leaves.position.y>tree_prop.texture.get_height()*tree_prop.pixel_size*0.5,"Trees shed world-space leaves from their crown")
	check(TreeLeafEmitter.create(rock_prop,real,"grass",3.0,4.0)==null and TreeLeafEmitter.create(tree_prop,real,"snow",3.0,4.0)==null,"Rocks and leafless biomes have no leaf emitter")
	if leaves!=null: leaves.free()
	var ambient := WindParticles.new()
	ambient.configure(null,real)
	var leaf_free := true
	for biome: String in real.biomes:
		for group: String in ambient.groups_for(biome):
			if group in TreeLeafEmitter.LEAF_GROUPS: leaf_free = false
	check(leaf_free,"Ambient wind particles carry no leaves")
	ambient.free()
	var empty := WorldPropCatalog.new()
	empty.parse({"schema":4},"res://art/")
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
	# No piles: main props keep their spacing, cover keeps clear of them.
	var spaced := true
	var cover_clear := true
	for chunk_x in range(-2,3):
		var dense := WorldPropScatter.candidates(seed,real,ChunkCoord.create(chunk_x,1),Vector3.ZERO,0.0,func(_x: float, _z: float) -> String: return "forest")
		var mains := dense.filter(func(c: Dictionary) -> bool: return c.prop.layer=="main")
		for a: Dictionary in mains:
			for b: Dictionary in mains:
				if a.key!=b.key and Vector2(a.x-b.x,a.z-b.z).length()<WorldPropScatter.MAIN_SPACING: spaced = false
			for c: Dictionary in dense:
				if c.prop.layer=="cover" and Vector2(a.x-c.x,a.z-c.z).length()<WorldPropScatter.COVER_CLEARANCE: cover_clear = false
	check(spaced,"Main props (trees, rocks, bushes) keep a minimum spacing: no piles")
	check(cover_clear,"Ground cover keeps clear of main props")
	var other := WorldPropScatter.candidates(WorldSeed.create("2"),catalog,coord,Vector3.ZERO,0.0)
	check(other.size()!=first.size() or other.is_empty() or other[0].x!=first[0].x,"Different seed changes placement")
	var cleared := WorldPropScatter.candidates(seed,catalog,coord,Vector3(40,0,-40),100.0)
	check(cleared.is_empty(),"Spawn clearing removes nearby candidates")
	var body := WorldPropScatter.build(first[0],1.5)
	check(body.position.y==1.5 and body.collision_layer==2 and body.get_node("Sprite").material_override is ShaderMaterial,"Built prop is a solid layer-2 wind-shader sprite on the ground")
	check(body.get_node("Sprite").cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and not body.has_node("BlobShadow"),"Props cast the real sun shadow, no blob")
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
