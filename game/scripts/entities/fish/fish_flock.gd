class_name FishFlock
extends Node3D
## The fish's picture by MultiMesh (Documentation/plan/fish-manager.md
## package 2; user 2026-10-29): every fish of one export (kind and form) is
## an instance of one MultiMesh drawn by its look's passes in their flock
## form (dr_fish_flock_crack_glow / dr_fish_flock_crack_halo: the crack glow
## and halo a fish sprite wears, their values per fish read from a data
## texture, dr_fish_flock.gdshaderinc), instead of a sprite with its own
## materials for each fish. Fed once a physics tick, after every fish
## ticked, with what its sprite would show (its place, its frame, its pivot,
## its pixel size, FishLook's water values, its depth radius), and drawn
## between ticks by the engine's interpolation of the MultiMesh as the
## fishes' bodies are; a middle fish (SimTiers) between where its last tick
## began and ended over its tiers' span, as SimTiers eases its sprite (two
## places a tick whose interpolation is that easing; Codex 2026-10-29). The
## fade of a picture's offset back to full rate is drawn through its places
## at the ticks. The fish's own sprite stays as the holder of its
## frame (FishSwim's beat shows poses on it), hidden; its looks are
## presented here each tick instead of each frame. One per world (App).
## It draws fish nodes (their sprite is the holder of the frame) and data fish
## (FishBody on the data path, FishSpawner.data_path; their FishPicture holds
## it): both are read under the sprite's names, a body by what it has instead of
## a node's (its place for the node's transform, its picture for the sprite).
## Fail-safe: a fish whose export has no sheet keeps its sprite, and with
## OFF_SWITCH every fish does (the node path, kept until the user's
## acceptance).

const NODE_NAME := "FishFlock"
const OFF_SWITCH := "--fish-sprites"
const BODY_SHADER := preload("res://art/shaders/character/dr_fish_flock_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_fish_flock_crack_halo.gdshader")
## After every creature ticked (SimTiers places them first, the fish tick at 0).
const PRIORITY := 1000
## The data texture's rows a fish (dr_fish_flock.gdshaderinc) and the floats
## of a texel and of a transform in a MultiMesh's buffer.
const DATA_ROWS := 4
const TEXEL := 4
const TRANSFORM := 12
## Room for this many fish of an export at first; doubled when full.
const FIRST_ROOM := 16
## A fish that moved this far within one tick was placed anew: it is drawn
## there at once, as a body whose interpolation was reset (m).
const PLACED_ANEW_M := 2.0
## The uniforms each fish carries itself (the data texture), not its export.
const OWN_UNIFORMS := [&"frame_reader",&"frame_page_origin",&"frame_cell",&"water_line",&"water_mix",&"depth_cut",&"depth_radius"]

## Whether fish are drawn by the flock (the switch).
static var enabled := not (OFF_SWITCH in OS.get_cmdline_user_args())

## One export's fish: its MultiMesh, its data and their last tick's places.
class Herd:
	var node: MultiMeshInstance3D
	var mesh: MultiMesh
	var image: Image
	var texture: ImageTexture
	## The fish drawn (Fish nodes and FishBodies), their bodies and what holds
	## each one's frame (a node's sprite, a body's picture), index for index.
	var fish: Array = []
	var bodies: Array[FishBody] = []
	var pictures: Array = []
	var depth_radius: PackedFloat32Array = PackedFloat32Array()
	var previous: PackedFloat32Array = PackedFloat32Array()
	var fresh: PackedByteArray = PackedByteArray()
	var room := 0
	## What the last tick handed the MultiMesh: the places of the fish drawn
	## at this tick and the last, and their count (read back by tests; the
	## dummy renderer keeps none).
	var current: PackedFloat32Array = PackedFloat32Array()
	var drawn_previous: PackedFloat32Array = PackedFloat32Array()
	var shown := 0

var _herds := {}

static func create() -> FishFlock:
	var flock := FishFlock.new()
	flock.name = NODE_NAME
	flock.top_level = true
	flock.process_physics_priority = PRIORITY
	return flock

## The flock of `node`'s world (null: none, or the switch keeps the sprites).
static func of(node: Node) -> FishFlock:
	if not enabled: return null
	var world := WorldRoot.of(node)
	return world.get_node_or_null(NODE_NAME) as FishFlock if world!=null else null

## Draws `drawn` (a Fish node or a FishBody) from now, its look bound: false
## when its export has no sheet (it keeps its sprite; a body has none and is
## not drawn). A node leaves with its tree exit, a body is removed by its
## retire (FishBodies).
func add(drawn: Variant) -> bool:
	var body := FishSpawner.body_of(drawn)
	var picture: Object = body.picture if body.picture!=null else (drawn as Fish).visual
	var first := _sheet_page(picture)
	if first==null or body.creature_look==null or body.creature_look.passes.is_empty(): return false
	var key := str(first.page.get_rid())
	var herd: Herd = _herds.get(key)
	if herd==null:
		herd = _herd(body,first)
		_herds[key] = herd
	if herd.fish.size()>=herd.room: _grow(herd)
	herd.fish.append(drawn)
	herd.bodies.append(body)
	herd.pictures.append(picture)
	# A body's depth radius is its own (its template's passes hold the first one's).
	herd.depth_radius.append(body.picture.depth_radius if body.picture!=null else float(body.creature_look.passes[0].get_shader_parameter(&"depth_radius")))
	herd.fresh.append(1)
	if body.picture==null:
		(drawn as Fish).visual.visible = false
		(drawn as Fish).tree_exiting.connect(remove.bind(drawn),CONNECT_ONE_SHOT)
	return true

## Draws `fish` (a Fish node or a FishBody) no more (it left the world).
func remove(fish: Variant) -> void:
	for herd: Herd in _herds.values():
		var index := herd.fish.find(fish)
		if index<0: continue
		var last := herd.fish.size()-1
		herd.fish[index] = herd.fish[last]
		herd.bodies[index] = herd.bodies[last]
		herd.pictures[index] = herd.pictures[last]
		herd.depth_radius[index] = herd.depth_radius[last]
		herd.fresh[index] = herd.fresh[last]
		for value in range(TRANSFORM): herd.previous[index*TRANSFORM+value] = herd.previous[last*TRANSFORM+value]
		herd.fish.resize(last)
		herd.bodies.resize(last)
		herd.pictures.resize(last)
		herd.depth_radius.resize(last)
		herd.fresh.resize(last)
		return

## Its exports' herds (diagnostics and tests).
func herds() -> Array:
	return _herds.values()

## How many fish it draws.
func drawn() -> int:
	var count := 0
	for herd: Herd in _herds.values(): count += herd.fish.size()
	return count

func _physics_process(delta: float) -> void:
	for herd: Herd in _herds.values(): _feed(herd,delta)

## A tick of one export's fish: their looks presented, then their places,
## frames and water values handed to the MultiMesh and its data texture.
func _feed(herd: Herd, delta: float) -> void:
	var current := PackedFloat32Array()
	current.resize(herd.room*TRANSFORM)
	var previous := PackedFloat32Array()
	previous.resize(herd.room*TRANSFORM)
	var data := PackedFloat32Array()
	data.resize(herd.room*DATA_ROWS*TEXEL)
	var shown := 0
	var low := Vector3.INF
	var high := -Vector3.INF
	var reach := 0.0
	for index in range(herd.fish.size()):
		# A Fish node or a FishBody: both have the place, the tier and the looks
		# under one name, the rest is read from the body and the picture.
		var fish: Variant = herd.fish[index]
		if not is_instance_valid(fish): continue
		var body: FishBody = herd.bodies[index]
		# Its looks as each frame on the node path, also while it is hidden (its sounds).
		if body.look!=null: body.look.present(delta)
		if not body.is_shown(): continue
		var visual: Object = herd.pictures[index]
		var frame := visual.sprite_frames.get_frame_texture(visual.animation,visual.frame) as SheetFrame
		if frame==null: continue
		var place: Transform3D = (Transform3D(Basis.IDENTITY,body.global_position) if body.picture!=null else (fish as Node3D).global_transform)*visual.transform
		var at := shown*TRANSFORM
		var from := index*TRANSFORM
		var placed: SimTiers.Placement = fish.sim_tier
		if placed!=null and placed.tier==SimTiers.Tier.MIDDLE:
			# Its picture from where its last tick began to where it stands,
			# over the ticks till its next: this tick's share and the next's.
			var local: Vector3 = visual.position
			if placed.based: local = Vector3(placed.base.x,local.y,placed.base.y)
			var since := float(Engine.get_physics_frames()-placed.ticked)
			var span := float(SimTiers.MIDDLE_EVERY)
			_write(current,at,Transform3D(place.basis,placed.from.lerp(fish.global_position,clampf((since+1.0)/span,0.0,1.0))+local))
			_write(previous,at,Transform3D(place.basis,placed.from.lerp(fish.global_position,clampf(since/span,0.0,1.0))+local))
			herd.fresh[index] = 0
			for value in range(TRANSFORM): herd.previous[from+value] = current[at+value]
		else:
			_write(current,at,place)
			# Drawn from where its last tick was, unless it came now or was placed anew.
			var anew: bool = herd.fresh[index]==1 or Vector3(herd.previous[from+3],herd.previous[from+7],herd.previous[from+11]).distance_to(place.origin)>PLACED_ANEW_M
			herd.fresh[index] = 0
			for value in range(TRANSFORM):
				previous[at+value] = current[at+value] if anew else herd.previous[from+value]
				herd.previous[from+value] = current[at+value]
		var water: Vector3 = body.look.shown if body.look!=null else Vector3(ActorWater.DRY_LINE,0.0,FishLook.FAR_BELOW)
		_texel(data,herd.room,0,shown,Vector4(frame.region.position.x-frame.at.x,frame.region.position.y-frame.at.y,frame.at.x,frame.at.y))
		_texel(data,herd.room,1,shown,Vector4(frame.region.size.x,frame.region.size.y,visual.offset.x,visual.offset.y))
		_texel(data,herd.room,2,shown,Vector4(visual.pixel_size,water.x,water.y,water.z))
		_texel(data,herd.room,3,shown,Vector4(herd.depth_radius[index],0.0,0.0,0.0))
		low = low.min(place.origin)
		high = high.max(place.origin)
		reach = maxf(reach,float(frame.canvas.x+frame.canvas.y)*visual.pixel_size*visual.scale.y)
		shown += 1
	herd.mesh.visible_instance_count = shown
	herd.mesh.set_buffer_interpolated(current,previous)
	herd.current = current
	herd.drawn_previous = previous
	herd.shown = shown
	herd.image.set_data(herd.room,DATA_ROWS,false,Image.FORMAT_RGBAF,data.to_byte_array())
	herd.texture.update(herd.image)
	if shown>0: herd.mesh.custom_aabb = AABB(low-Vector3.ONE*reach,high-low+Vector3.ONE*reach*2.0)

## Writes `place` into a MultiMesh buffer at `at` (its 3x4 rows).
static func _write(buffer: PackedFloat32Array, at: int, place: Transform3D) -> void:
	buffer[at] = place.basis.x.x
	buffer[at+1] = place.basis.y.x
	buffer[at+2] = place.basis.z.x
	buffer[at+3] = place.origin.x
	buffer[at+4] = place.basis.x.y
	buffer[at+5] = place.basis.y.y
	buffer[at+6] = place.basis.z.y
	buffer[at+7] = place.origin.y
	buffer[at+8] = place.basis.x.z
	buffer[at+9] = place.basis.y.z
	buffer[at+10] = place.basis.z.z
	buffer[at+11] = place.origin.z

## Writes `value` into `data` at `row` of the fish drawn at `column`.
static func _texel(data: PackedFloat32Array, room: int, row: int, column: int, value: Vector4) -> void:
	var at := (row*room+column)*TEXEL
	data[at] = value.x
	data[at+1] = value.y
	data[at+2] = value.z
	data[at+3] = value.w

## A new export's MultiMesh: the canvas quad, its passes in their flock
## form with the values its first fish's passes hold (they are the same for
## every fish of the export), its data texture.
func _herd(body: FishBody, first: SheetFrame) -> Herd:
	var herd := Herd.new()
	herd.mesh = MultiMesh.new()
	herd.mesh.transform_format = MultiMesh.TRANSFORM_3D
	herd.mesh.mesh = _quad(first.canvas)
	herd.mesh.physics_interpolation_quality = MultiMesh.INTERP_QUALITY_FAST
	herd.node = MultiMeshInstance3D.new()
	herd.node.name = "Herd_%d" % _herds.size()
	herd.node.multimesh = herd.mesh
	herd.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drawn between ticks as the fishes' bodies are (the app's branch is off).
	herd.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	herd.image = Image.create_empty(1,DATA_ROWS,false,Image.FORMAT_RGBAF)
	herd.texture = ImageTexture.create_from_image(herd.image)
	var passes: Array = body.creature_look.passes
	var drawn_pass := _flock_pass(passes[0],BODY_SHADER,herd,first)
	if passes.size()>1: drawn_pass.next_pass = _flock_pass(passes[1],HALO_SHADER,herd,first)
	herd.node.material_override = drawn_pass
	add_child(herd.node)
	_grow(herd)
	return herd

## A pass in its flock form: every value of the sprite's pass but a fish's
## own, its frame's page and canvas, the herd's data.
static func _flock_pass(sprite_pass: ShaderMaterial, shader: Shader, herd: Herd, first: SheetFrame) -> ShaderMaterial:
	var flock_pass := ShaderMaterial.new()
	flock_pass.shader = shader
	flock_pass.render_priority = sprite_pass.render_priority
	for uniform: Dictionary in shader.get_shader_uniform_list():
		var uniform_name := StringName(uniform.name)
		if uniform_name in OWN_UNIFORMS: continue
		var value: Variant = sprite_pass.get_shader_parameter(uniform_name)
		if value!=null: flock_pass.set_shader_parameter(uniform_name,value)
	flock_pass.set_shader_parameter(&"frame_texture",first.page)
	flock_pass.set_shader_parameter(&"frame_canvas",Vector2(first.canvas))
	flock_pass.set_shader_parameter(&"flock_data",herd.texture)
	return flock_pass

## Room for twice as many fish of the export.
func _grow(herd: Herd) -> void:
	var room := maxi(FIRST_ROOM,herd.room*2)
	herd.room = room
	herd.mesh.instance_count = room
	herd.previous.resize(room*TRANSFORM)
	herd.image = Image.create_empty(room,DATA_ROWS,false,Image.FORMAT_RGBAF)
	herd.texture.set_image(herd.image)

## The quad of a canvas as a Sprite3D lays a frame of its own (centered off):
## its corners in texels, the canvas's top row at the top (UV 0); the pivot
## and the pixel size are each fish's (dr_fish_flock.gdshaderinc).
static func _quad(canvas: Vector2i) -> ArrayMesh:
	var size := Vector2(canvas)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0.0,size.y,0.0),Vector3(size.x,size.y,0.0),Vector3(size.x,0.0,0.0),Vector3(0.0,0.0,0.0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.0,0.0),Vector2(1.0,0.0),Vector2(1.0,1.0),Vector2(0.0,1.0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

## A frame of a fish's export (`picture` its sprite or its FishPicture) when every frame of it is a sheet's cell on
## one page (null: a frame of its own or a second page; it keeps its
## sprite). Read once per export's frames.
static var _pages := {}

static func _sheet_page(picture: Object) -> SheetFrame:
	var frames: SpriteFrames = picture.sprite_frames
	if frames==null: return null
	if not _pages.has(frames):
		var first: SheetFrame = null
		for animation: StringName in frames.get_animation_names():
			for index in range(frames.get_frame_count(animation)):
				var frame := frames.get_frame_texture(animation,index) as SheetFrame
				if frame==null or (first!=null and frame.page!=first.page):
					first = null
					break
				if first==null: first = frame
			if first==null and frames.get_frame_count(animation)>0: break
		_pages[frames] = first
	return _pages[frames]
