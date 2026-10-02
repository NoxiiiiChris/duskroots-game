extends SceneTree
## Every main prop that spawns in a group of biomes stands in their standing
## cover (user 2026-09-28): real app, noon, the world started right on open
## ground of the first biome (App.developer_spawn_biome; a biome the world
## does not generate yet is shown on the spawn's ground). Each prop
## is placed on one open spot, the chunk's cover is rebuilt round it, and the
## renders measure it pixel-exactly (sun shadows off):
##   ground  - no prop, no cover
##   bare    - prop, no cover   (prop mask = bare vs ground)
##   covered - prop and cover
##   flagged - every tuft flat magenta
##   heights - the prop's pixels by the true height of their 3D point
##             (world_prop_wind.gdshader debug_ground, twice)
## foot: share of the lowest FOOT_METRES (or the short cover's mean height,
## if lower: stone's pebbles) of every mask column standing on
## the ground (true point at most GroundCoverProps.RIM_FLOAT high) that grass
## covers; through: share of the prop's pixels higher than the tallest tuft
## plus THROUGH_MARGIN (so no tuft can be in front of them) that the cover
## covers (cover growing through the prop).
## Ruins (RuinSites: placed by biome cap, not by scatter weights) are tested
## with their first turn in the first biome; paving (a flat prop: the ruin
## plaza) only for cover growing through it. COVER_ONLY tests exactly the
## given ids (any layer).
## Usage: [COVER_BIOMES=swamp] [COVER_ONLY=id,id]
##   Godot --path game --script res://tests/capture_cover_props.gd
## Writes artifacts/cover-props/<first biome>/<id>.png and report.json; exit
## 1 on a FAIL.

const CoverSpot := preload("res://tests/cover_spot.gd")
const DEFAULT_BIOMES := "grass,grove,forest"
const FOOT_METRES := 0.15
const THROUGH_MARGIN := 0.075
const MIN_FOOT := 0.5
const MAX_THROUGH := 0.08
const FRAMES := 12
## Channel limits of a debug render's flat marker colours.
const FLAG_HIGH := 0.7
const FLAG_LOW := 0.3
## Besides the ruins' first turns a default run tests this turned piece.
const TURNED_RUIN := "ruin_arch_r1_"
## A prop's screen rectangle is taken this much wider (px).
const RECT_PAD_PX := 2.0

var app: Node
var world: GeneratedWorld
var directory := ""
var biomes: PackedStringArray
var texture_set := ""
var through_metres := 0.0
var foot_metres := FOOT_METRES

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280,720)
	# A background window stops drawing on macOS: keep this one on top.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	var wanted := OS.get_environment("COVER_BIOMES")
	biomes = (DEFAULT_BIOMES if wanted.is_empty() else wanted).split(",")
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	# The world starts right in the biome (no hop across the world).
	if not await CoverSpot.start_in(self,app,biomes[0]):
		push_error("The world did not get ready")
		quit(1)
		return
	world = app.world_root
	texture_set = GroundCover.cover_id(biomes[0])
	# Above the cover's highest point nothing of it can stand in front.
	through_metres = GroundCover.cover_height(texture_set)+THROUGH_MARGIN
	if GroundCover.has_tufts(texture_set):
		var short_px: Array = GroundCover.style_of(texture_set).short.px
		foot_metres = minf(FOOT_METRES,float(short_px.reduce(func(sum: int, px: int) -> int: return sum+px,0))/short_px.size()/GroundCover.PX_PER_METRE)
	directory = ProjectSettings.globalize_path("res://../artifacts/cover-props/"+biomes[0])
	DirAccess.make_dir_recursive_absolute(directory)
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	app.player.controls_enabled = false
	# Hidden and still: the camera follows the player, so the player marks
	# the view (and never pushes the grass).
	app.player.visible = false
	app.player.set_physics_process(false)
	for light: Node in root.find_children("*","DirectionalLight3D",true,false):
		(light as DirectionalLight3D).shadow_enabled = false
	# Nothing else may change between the three renders: no HUD, no other
	# creatures, no wind (prop sway, grass sway).
	for layer: Node in root.find_children("*","CanvasLayer",true,false): (layer as CanvasLayer).visible = false
	set_cover_parameter("wind_px",0.0)
	if world.cover.cover_set(app.player.position)!=texture_set:
		# Not generated (magic): a review stage on the spawn's ground shown
		# as the tested set.
		var own := world.cover.cover_set(app.player.position)
		print("No %s ground generated: review stage on %s" % [biomes[0],own])
		CoverSpot.show_as(root,own,texture_set)
	var spot := open_spot()
	if spot==Vector3.INF:
		push_error("No open %s spot" % biomes[0])
		quit(1)
		return
	var key := ChunkRuntimeCoordinator.key_for(ChunkRuntimeCoordinator.coord_for_position(spot))
	var body: StaticBody3D = world.terrain[key]
	var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
	var report: Array = []
	var failures := 0
	var catalog := WorldPropCatalog.load_default()
	var only := OS.get_environment("COVER_ONLY")
	for prop: Dictionary in catalog.props:
		if not tested(prop,only): continue
		for actor: Node in get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
			if actor!=app.player:
				(actor as Node3D).visible = false
				actor.process_mode = Node.PROCESS_MODE_DISABLED
		var node := WorldPropScatter.build({"prop":prop,"x":spot.x,"z":spot.z,"flip":false,"biome":biomes[0],"key":"cover_check"},spot.y)
		var flat: bool = prop.get("flat",false)
		var sprite := node.get_node("Ground" if flat else "Sprite") as MeshInstance3D
		var still: ShaderMaterial = null
		if not flat:
			still = (sprite.material_override as ShaderMaterial).duplicate() as ShaderMaterial
			still.set_shader_parameter("sway",0.0)
			sprite.material_override = still
		for contact: ContactShadow in GroundCoverProps.contact_shadows(node): contact.visible = false
		body.add_child(node)
		world.cover.queue(body,coord)
		world.cover.queue_neighbours(coord)
		while not world.jobs_idle(): await process_frame

		var height: float = WorldPropScatter.row_metres(prop)*float((prop.texture as Texture2D).get_height())
		var size := clampf((float((prop.texture as Texture2D).get_width())*float(prop.pixel_size) if flat else height)*2.2,5.0,16.0)
		app.player.position = spot+Vector3(0.0,height*0.3,1.0)
		app.player.velocity = Vector3.ZERO
		app.focus = app.player.position+Vector3(0.0,0.0,-1.0)
		app.zoom_target = size
		app.camera.size = size
		node.visible = false
		show_cover(false)
		var ground := await render()
		node.visible = true
		var bare := await render()
		show_cover(true)
		var covered := await render()
		set_cover_parameter("debug_flat",true)
		var flagged := await render()
		set_cover_parameter("debug_flat",false)
		var row: Dictionary
		if flat:
			row = measure_paving(ground,bare,flagged,size,ground_rect(sprite,bare.get_size()))
		else:
			# Which prop pixels stand on the ground (true depth): only those are
			# its foot; fronds and crowns hanging above the grass are not.
			show_cover(false)
			still.set_shader_parameter("debug_ground",GroundCoverProps.RIM_FLOAT)
			var on_ground := await render()
			still.set_shader_parameter("debug_ground",through_metres)
			var below_top := await render()
			still.set_shader_parameter("debug_ground",-1.0)
			row = measure(ground,bare,flagged,on_ground,below_top,size,sprite_rect(sprite,bare.get_size()))
		row["id"] = prop.id
		# The whole prop must be on screen, or the measure is void.
		var box: Rect2i = row.box
		row["framed"] = box.position.x>0 and box.position.y>0 and box.end.x<ground.get_width()-1 and box.end.y<ground.get_height()-1
		row["pass"] = row.framed and row.foot>=MIN_FOOT and row.through<=MAX_THROUGH
		if not row.pass: failures += 1
		report.append(row)
		print("%-18s foot %3d%%  through %3d%%  %s%s" % [prop.id,roundi(row.foot*100.0),roundi(row.through*100.0),"PASS" if row.pass else "FAIL"," (not framed)" if not row.framed else ""])
		crop(covered,row).save_png(directory+"/"+str(prop.id)+".png")
		if not only.is_empty():
			crop(flagged,row).save_png(directory+"/"+str(prop.id)+"_tufts.png")
			crop(bare,row).save_png(directory+"/"+str(prop.id)+"_bare.png")
		body.remove_child(node)
		node.free()
	world.cover.queue(body,coord)
	var file := FileAccess.open(directory+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("COVER PROPS (%s): %d props, %d failures" % [",".join(biomes),report.size(),failures])
	quit(1 if failures>0 else 0)

func in_biomes(prop: Dictionary) -> bool:
	for biome: String in biomes:
		if prop.biomes.has(WorldPropCatalog.ANY) or prop.biomes.has(biome): return true
	return false

## The props a run tests: exactly `only` (ids, comma-separated) if given,
## else the main props of the biomes and the ruins' first turns.
func tested(prop: Dictionary, only: String) -> bool:
	if not only.is_empty(): return str(prop.id) in only.split(",")
	return prop.layer=="main" and (in_biomes(prop) or first_turn_ruin(prop))

## True for a pixel of the flagged render (every tuft flat magenta).
func is_flagged(colour: Color) -> bool:
	return colour.r>FLAG_HIGH and colour.g<FLAG_LOW and colour.b>FLAG_HIGH

## A ruin's first turn (or its only sprite) with the first biome's cap, and
## TURNED_RUIN (a piece whose colliders are turned and off its anchor).
func first_turn_ruin(prop: Dictionary) -> bool:
	var id := str(prop.id)
	return prop.category==RuinSites.CATEGORY and id.ends_with("_"+world.props.ruin_cap(biomes[0])) and (id.contains("_r0_") or id.begins_with(TURNED_RUIN) or prop.get("flat",false))

## Paving: its pixels (bare vs ground) inside `limit` and the share of them
## the cover hides (through); it has no foot to stand in the cover. A tuft
## rooted in front of the paving rises over its near edge without growing
## through it: per column, the pixels within the tallest tuft's screen height
## of the paving's lowest pixel do not count.
func measure_paving(ground: Image, bare: Image, flagged: Image, size: float, limit: Rect2i) -> Dictionary:
	var pixels := 0
	var hidden := 0
	var box := Rect2i()
	var area := limit.intersection(Rect2i(Vector2i.ZERO,bare.get_size()))
	var rim_px := ceili(through_metres*bare.get_height()/size*CardinalFacing.VIEW_COS)
	for x in range(area.position.x,area.end.x):
		var lowest := -1
		for y in range(area.end.y-1,area.position.y-1,-1):
			if not differs(ground.get_pixel(x,y),bare.get_pixel(x,y)): continue
			box = box.expand(Vector2i(x,y)) if box.size!=Vector2i.ZERO else Rect2i(x,y,1,1)
			if lowest<0: lowest = y
			if lowest-y<rim_px: continue
			pixels += 1
			if is_flagged(flagged.get_pixel(x,y)): hidden += 1
	return {"foot":1.0,"through":float(hidden)/maxf(1.0,pixels),"box":box}

## Nearest spot on open ground of the tested set at least 6 m from the
## player with no prop within 5 m.
func open_spot() -> Vector3:
	var from: Vector3 = app.player.position
	for radius in range(6,40):
		for i in range(radius*6):
			var angle := TAU*i/(radius*6)
			var x := from.x+cos(angle)*radius
			var z := from.z+sin(angle)*radius
			if not world.is_open_ground(x,z) or prop_near(x,z,5.0): continue
			var hit := world.terrain_ray(x,z)
			if not hit.is_empty() and world.cover.cover_set(hit.position)==texture_set: return hit.position
	return Vector3.INF

func prop_near(x: float, z: float, radius: float) -> bool:
	for body: Node in world.terrain.values():
		for child: Node in body.get_children():
			if child.has_meta("prop_id") and Vector2((child as Node3D).global_position.x-x,(child as Node3D).global_position.z-z).length()<radius: return true
	return false

## Nothing may move between renders: particles (ambient, leaves, blade
## bits, weather) are hidden.
func still() -> void:
	for node: Node in root.find_children("*","CPUParticles3D",true,false): (node as Node3D).visible = false
	for node: Node in root.find_children("*","GPUParticles3D",true,false): (node as Node3D).visible = false

func show_cover(shown: bool) -> void:
	for node: Node in world.terrain.values():
		for child: Node in node.get_children():
			if child.name.begins_with(GroundCover.NAME): (child as Node3D).visible = shown

func render() -> Image:
	for i in range(FRAMES): await process_frame
	while not world.jobs_idle(): await process_frame
	still()
	for i in range(2): await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

## foot/through shares and the mask's bounding box. Only columns whose
## bottom stands on the ground count for the foot (`on_ground` red: its true
## point at most GroundCoverProps.RIM_FLOAT high; crowns and fronds float); only
## pixels higher than the tallest tuft (`below_top` blue) for the through.
func measure(ground: Image, bare: Image, flagged: Image, on_ground: Image, below_top: Image, size: float, limit: Rect2i) -> Dictionary:
	var w := bare.get_width()
	var h := bare.get_height()
	var per_metre := h/size*0.8165
	var foot_px := maxi(2,roundi(foot_metres*per_metre))
	var lowest_of := PackedInt32Array()
	lowest_of.resize(w)
	for x in range(w):
		lowest_of[x] = -1
		if x<limit.position.x or x>=limit.end.x: continue
		for y in range(mini(h,limit.end.y)-1,maxi(0,limit.position.y)-1,-1):
			if differs(ground.get_pixel(x,y),bare.get_pixel(x,y)):
				lowest_of[x] = y
				break
	var feet := 0
	var feet_covered := 0
	var upper := 0
	var upper_covered := 0
	var box := Rect2i()
	for x in range(w):
		var lowest := lowest_of[x]
		if lowest<0: continue
		var contact := on_ground.get_pixel(x,lowest)
		var standing := contact.r>0.7 and contact.b<0.3
		for y in range(lowest,maxi(0,limit.position.y)-1,-1):
			if not differs(ground.get_pixel(x,y),bare.get_pixel(x,y)): continue
			box = box.expand(Vector2i(x,y)) if box.size!=Vector2i.ZERO else Rect2i(x,y,1,1)
			var hidden := is_flagged(flagged.get_pixel(x,y))
			if lowest-y<foot_px:
				if standing:
					feet += 1
					if hidden: feet_covered += 1
			elif below_top.get_pixel(x,y).b>0.7 and below_top.get_pixel(x,y).r<0.3:
				upper += 1
				if hidden: upper_covered += 1
	return {"foot":float(feet_covered)/maxf(1.0,feet),"through":float(upper_covered)/maxf(1.0,upper),"box":box}

## The sprite quad's screen rectangle in image pixels (the prop shader faces
## it to the screen: right axis at SCREEN_YAW, up): only the prop's own
## pixels count, whatever else moves on screen.
func sprite_rect(sprite: MeshInstance3D, image_size: Vector2i) -> Rect2i:
	var box := sprite.mesh.get_aabb()
	var right := Vector3(cos(CardinalFacing.SCREEN_YAW),0.0,-sin(CardinalFacing.SCREEN_YAW))
	var corners: Array[Vector3] = []
	for corner: Vector2 in [Vector2(box.position.x,box.position.y),Vector2(box.end.x,box.position.y),Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.end.y)]:
		corners.append(sprite.global_position+right*corner.x+Vector3.UP*corner.y)
	return screen_rect(corners,image_size)

## A paving quad's screen rectangle in image pixels (it lies on the ground
## as its mesh is).
func ground_rect(quad: MeshInstance3D, image_size: Vector2i) -> Rect2i:
	var box := quad.mesh.get_aabb()
	var corners: Array[Vector3] = []
	for index in range(8): corners.append(quad.global_transform*box.get_endpoint(index))
	return screen_rect(corners,image_size)

## The screen rectangle round world points, in image pixels.
func screen_rect(points: Array[Vector3], image_size: Vector2i) -> Rect2i:
	var scale := Vector2(image_size)/root.get_visible_rect().size
	var rect := Rect2(app.camera.unproject_position(points[0])*scale,Vector2.ZERO)
	for point: Vector3 in points: rect = rect.expand(app.camera.unproject_position(point)*scale)
	return Rect2i(rect.grow(RECT_PAD_PX))

func differs(a: Color, b: Color) -> bool:
	return absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>0.06

func crop(image: Image, row: Dictionary) -> Image:
	var box: Rect2i = row.box
	box = box.grow(24).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	return image.get_region(box)

## Sets a uniform on the tested set's cover materials (tufts and layer).
func set_cover_parameter(name: String, value: Variant) -> void:
	for material: ShaderMaterial in GroundCover.materials_of(texture_set): material.set_shader_parameter(name,value)
