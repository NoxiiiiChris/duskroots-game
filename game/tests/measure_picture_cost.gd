extends SceneTree
## What the picture costs (a tool, not a test;
## Documentation/plan/performance.md): seed 1 at the spawn, noon. One thing
## at a time is taken away or made smaller, the variants interleaved over
## ROUNDS, and each one's median frame and render phase (FramePhases) read,
## with the renderer's counts of draw calls, objects and primitives:
##   * the sun's shadow as a whole, its casters (terrain, props, all), its
##     map's size and its splits;
##   * the terrain casting from a stand-in of its own triangles with a plain
##     material (what the terrain shaders' discards cost in the shadow
##     passes), and from stand-ins whose flat tops are merged on the
##     mesher's 0.25 m grid: freely (the upper bound of what coarser tops
##     gain there) and cell by cell with every rim point kept (what a mesh
##     without T-junctions could carry; trials of the tool, not the game's
##     mesh); and each of them with its equal points shared by an index;
##   * the terrain casting with the cutaway's discard kept in the shadow
##     passes, as it was until 2026-10-13 (the ground's shaders' twins,
##     TerrainCastShaders), and with the cliff fringe's discard left out of
##     them too: what a discard costs there, everything else equal;
##   * the ground's own meshes indexed (SurfaceTool.index: vertices equal in
##     every attribute are shared, so the triangles and the picture stay the
##     same, in the picture and in the shadow passes);
##   * the terrain, the props, the creatures, the ground cover, the 3D world;
##   * the picture's size (the 3D scale, the window).
## It changes nothing for good and decides nothing: what it suggests goes to
## the user as pictures.
## Run on a quiet machine, windowed, never beside another Godot or a render.
## The engine's `--render-thread separate` before `--path` reads the same
## variants with the renderer on its own thread.
## Usage: Godot --path game --script res://tests/measure_picture_cost.gd
##   [-- --rounds=<n>] [--only=<part of a variant's name>,<another>] [--vsync]
## `--vsync` turns the vertical sync on, as a player has it: the frames then
## fall on the screen's refreshes, and the share of late ones (over LATE_MS)
## says whether a variant holds the refresh rate.
## `--profile` prints, for each variant's first round, the root viewport's
## measured render times (CPU side and GPU).
## `--only` keeps "as it is" and the variants whose name holds one of the
## parts: fewer variants over more rounds settle a small difference.
## `--full-screen=<n>` reads in the exclusive full screen of monitor n (as
## Godot numbers them that day) instead of the 1280x800 window.
## `--pictures=<folder>` saves, after the rounds, a picture of every variant
## with the clocks stopped and the HUD hidden, counts the pixels in which it
## differs from "as it is" and marks them in a second picture; "as it is" is
## taken once more at the end (a count above 0 there is the scene's own
## unrest, not a variant's).
const CaptureStart := preload("res://tests/capture_start.gd")
const FramePhases := preload("res://tests/frame_phases.gd")
const SAMPLE_SECONDS := 2.0
const SETTLE_FRAMES := 30
const ROUNDS := 8
const ROUNDS_ARGUMENT := "--rounds="
const ONLY_ARGUMENT := "--only="
const VSYNC_ARGUMENT := "--vsync"
const PROFILE_ARGUMENT := "--profile"
const PICTURES_ARGUMENT := "--pictures="
## Frames a variant settles before its picture, and the mark of a differing pixel.
const PICTURE_SETTLE_FRAMES := 20
## The clocks' speed while the pictures are taken: all but stopped. At 0 the
## game's frame takes seconds (non-finite transforms from a delta of zero),
## and a picture two minutes; at this, ten minutes of pictures are 0.6 ms of
## the game's time.
const PICTURE_TIME_SCALE := 0.000001
const DIFFERENCE_MARK := Color(1.0,0.0,0.25)
const DIFFERENCE_DIM := 0.35
const PROFILE_SECONDS := 4.0
## A frame that missed a 60 Hz refresh (16.7 ms).
const LATE_MS := 20.0
const WAIT_MSEC := 60000
const WINDOW := Vector2i(1280,800)
const MAP_SETTING := "rendering/lights_and_shadows/directional_shadow/size"
const BITS_SETTING := "rendering/lights_and_shadows/directional_shadow/16_bits"
const SMALLER_MAPS: Array[int] = [2048,1024]
const HALF := 0.5
const BASE := "as it is"
const STAND_IN := "CostStandIn"
## Parts of the names of the variants that need the trial meshes.
const TRIAL_STAND_IN := "stand-in"
const TRIAL_INDEXED := "indexed"
## The mesher's fine grid (m) and a full square's area on it.
const FINE := TerrainContourMesher.CELL/TerrainContourMesher.FINE
const SQUARE := FINE*FINE
const AREA_SLACK := 0.0005
## What the top shaders read of a top's per-vertex distances (m): a corner at
## or beyond these draws no bare band, outline, lip or foot shade
## (terrain_top.gdshader, terrain_material_top.gdshader, TerrainBare).
const REAL_FAR := TerrainBare.EDGE_LIMIT+TerrainBare.DITHER*0.5
const RIM_FAR := 0.16
const FOOT_FAR := 0.5
## How a stand-in's flat tops are joined: not at all; freely over the chunk
## (the upper bound: T-junctions, no regard for what the shaders read); or as
## the game's mesh could carry them (CELLWISE): only squares whose corners the
## top shaders read as far from every edge, inside one 2 m cell and one
## surface, each rectangle a fan that keeps every 0.25 m point of its rim (no
## T-junctions, and a cell an edit re-meshes stays its own).
enum Join {NONE,FREE,CELLWISE}
## Mesher surfaces that cast nothing (blended water).
const NO_CAST: Array[String] = [TerrainContourStream.KEY,"water"]
## The cliff fringe's discard and the same line kept out of the shadow passes
## (the trial "... without the cliff fringe in the shadow passes").
const FRINGE_LINE := "if (below >= reach) discard;"
const FRINGE_GUARDED := "if (!IN_SHADOW_PASS && below >= reach) discard;"
## The ground shaders' render mode and the same with back faces culled (the
## trial "ground with back faces culled").
const CULL_OFF := "render_mode cull_disabled"
const CULL_BACK := "render_mode cull_back"
## The top shader's scan of the 3x3 cells round a pixel: from its first line
## to the line after it, and what stands there in the trial without it.
const SCAN_FROM := "\tint ids[9];"
const SCAN_TO := "\tif (bed) biome = bed_biome;"
const SCAN_INSTEAD := "\tfloat heat = 0.0;\n\tint biome = own_biome;\n\tfloat dither = bayer4(px) - 0.5;\n"
const SIZE_ARGUMENT := "--size="
const FULL_SCREEN_ARGUMENT := "--full-screen="
const NO_SCREEN := -1
## The switch's cost is read over this many turns (on, off, ...), each with
## this many frames before and after it.
const SWITCH_TURNS := 6
const SWITCH_FRAMES := 5

var app: Node
var world: GeneratedWorld
var phases: Node
## What a variant changed, to put back: node -> its value before.
var _kept := {}
## The stand-ins' meshes, built once: "join|indexed" -> {body -> mesh}.
var _stand_ins := {}
## The grounds' meshes as they are and indexed: ground -> [mesh, indexed].
var _indexed := {}
## The trial shaders and materials of _with_changed_shaders, built once:
## "<trial>|<instance id>" -> the copy (null: the trial leaves that shader as it is).
var _guarded := {}

func _initialize() -> void:
	call_deferred("run")

## The median frame and render phase (ms) over SAMPLE_SECONDS, and the share
## of late frames (%).
func _sample() -> Vector3:
	for index in range(SETTLE_FRAMES): await process_frame
	phases.frame()
	var frames: Array[float] = []
	var renders: Array[float] = []
	var last := Time.get_ticks_usec()
	var began := last
	while Time.get_ticks_usec()-began<SAMPLE_SECONDS*1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now-last)/1000.0)
		renders.append(float(phases.frame()[FramePhases.RENDER]))
		last = now
	frames.sort()
	renders.sort()
	var late := frames.filter(func(frame: float) -> bool: return frame>LATE_MS).size()
	return Vector3(frames[frames.size()/2],renders[renders.size()/2],100.0*late/frames.size())

## Prints the root viewport's measured render times of the view as it
## stands: what the renderer's CPU side and the GPU spend on it.
func _profile(name: String) -> void:
	var cpu: Array[float] = []
	var gpu: Array[float] = []
	var began := Time.get_ticks_usec()
	while Time.get_ticks_usec()-began<PROFILE_SECONDS*1000000.0:
		await process_frame
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	cpu.sort()
	gpu.sort()
	print("PROFILE %s: viewport cpu %.2f ms (p10 %.2f, p90 %.2f), gpu %.2f ms (p10 %.2f, p90 %.2f)" % [name,cpu[cpu.size()/2],cpu[cpu.size()/10],cpu[cpu.size()*9/10],
		gpu[gpu.size()/2],gpu[gpu.size()/10],gpu[gpu.size()*9/10]])

func _counts() -> String:
	return "%d draw calls, %d objects, %d primitives" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]

func _step(mode: String) -> void:
	TerrainShadowMesh.mode = mode
	world.shadows.refresh_all()
	var waited := Time.get_ticks_msec()
	while not world.shadows._tasks.is_empty() and Time.get_ticks_msec()-waited<WAIT_MSEC: await process_frame

func _bodies() -> Array:
	return world.terrain.values()

## The chunks' props (their nodes carry the scatter's prop id).
func _props() -> Array:
	var result := []
	for body: Node in _bodies():
		for child: Node in body.get_children():
			if child.has_meta("prop_id") and child is Node3D: result.append(child)
	return result

func _grounds() -> Array:
	return _bodies().map(func(body: Node) -> Node: return body.get_node_or_null("GroundMesh")).filter(func(node: Node) -> bool: return node!=null)

## Every mesh below `roots` that casts a shadow.
func _casters(roots: Array) -> Array:
	var result := []
	for origin: Node in roots:
		for node: Node in origin.find_children("*","GeometryInstance3D",true,false)+[origin]:
			if node is GeometryInstance3D and (node as GeometryInstance3D).cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: result.append(node)
	return result

## Sets `property` of every node to `value` and remembers what it was.
func _set_all(nodes: Array, property: StringName, value: Variant) -> void:
	_kept = {}
	for node: Node in nodes:
		_kept[node] = node.get(property)
		node.set(property,value)

func _put_back(property: StringName) -> void:
	for node: Variant in _kept:
		if is_instance_valid(node): (node as Node).set(property,_kept[node])
	_kept = {}

## The triangles a chunk's ground casts from (every opaque surface of the
## mesher's `data`), its flat tops joined as `join` says: full squares of the
## fine grid on one level join, the rest stays.
func _cast_faces(data: Dictionary, join: Join) -> PackedVector3Array:
	var result := PackedVector3Array()
	var squares := {}   # group -> {fine square -> [area, first triangle indices in `tops`, far]}
	var levels := {}    # group -> level
	var tops := PackedVector3Array()
	for key: String in data.surfaces:
		if key in NO_CAST: continue
		var surface: Dictionary = data.surfaces[key]
		var points: PackedVector3Array = surface.vertices
		var built := key.begins_with("mtop")
		if join==Join.NONE or not (key.begins_with("top") or built):
			result.append_array(points)
			continue
		var uvs: PackedVector2Array = surface.uvs
		var uv2s: PackedVector2Array = surface.uv2s
		var colors: PackedColorArray = surface.colors
		for index in range(0,points.size()-2,3):
			var a := points[index]
			var b := points[index+1]
			var c := points[index+2]
			var low := Vector2(minf(a.x,minf(b.x,c.x)),minf(a.z,minf(b.z,c.z)))
			var high := Vector2(maxf(a.x,maxf(b.x,c.x)),maxf(a.z,maxf(b.z,c.z)))
			# Sloped faces and the whole-cell quads stay as they are.
			if not is_equal_approx(a.y,b.y) or not is_equal_approx(a.y,c.y) or high.x-low.x>FINE+AREA_SLACK or high.y-low.y>FINE+AREA_SLACK:
				result.append_array(PackedVector3Array([a,b,c]))
				continue
			var level := roundi(a.y*TerrainShadowMesh.SNAP)
			var group := "%d|%s" % [level,key] if join==Join.CELLWISE else str(level)
			levels[group] = level
			var far := true
			for corner in range(index,index+3):
				far = far and colors[corner].a>=FOOT_FAR and (uv2s[corner].y>=RIM_FAR if built else uvs[corner].x>=REAL_FAR)
			var centre := (Vector2(a.x,a.z)+Vector2(b.x,b.z)+Vector2(c.x,c.z))/3.0
			var square := Vector2i(floori(centre.x/FINE),floori(centre.y/FINE))
			if not squares.has(group): squares[group] = {}
			var held: Array = (squares[group] as Dictionary).get(square,[0.0,[],true])
			held[0] = float(held[0])+absf((b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z))*0.5
			(held[1] as Array).append(tops.size())
			held[2] = bool(held[2]) and far
			squares[group][square] = held
			tops.append_array(PackedVector3Array([a,b,c]))
	for group: String in squares:
		var of_group: Dictionary = squares[group]
		var full := {}
		for square: Vector2i in of_group:
			var held: Array = of_group[square]
			if absf(float(held[0])-SQUARE)<=AREA_SLACK and (join==Join.FREE or bool(held[2])): full[square] = true
			else:
				for first: int in held[1]: result.append_array(tops.slice(first,first+3))
		var y := float(levels[group])/TerrainShadowMesh.SNAP
		var order := full.keys()
		order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
		var taken := {}
		for square: Vector2i in order:
			if taken.has(square): continue
			var wide := 1
			while _joins(full,taken,join,square,square+Vector2i(wide,0)): wide += 1
			var deep := 1
			var grows := true
			while grows:
				for step in range(wide): grows = grows and _joins(full,taken,join,square,square+Vector2i(step,deep))
				if grows: deep += 1
			for dz in range(deep):
				for dx in range(wide): taken[square+Vector2i(dx,dz)] = true
			if join==Join.FREE:
				var from := Vector2(square)*FINE
				var to := Vector2(square+Vector2i(wide,deep))*FINE
				var corners := [Vector3(from.x,y,from.y),Vector3(to.x,y,from.y),Vector3(to.x,y,to.y),Vector3(from.x,y,to.y)]
				result.append_array(PackedVector3Array([corners[0],corners[1],corners[2],corners[0],corners[2],corners[3]]))
			elif wide*deep>wide+deep: _fan(result,square,wide,deep,y)
			else:
				for dz in range(deep):
					for dx in range(wide):
						for first: int in of_group[square+Vector2i(dx,dz)][1]: result.append_array(tops.slice(first,first+3))
	return result

## Whether the full square `next` may join the rectangle begun at `square`.
func _joins(full: Dictionary, taken: Dictionary, join: Join, square: Vector2i, next: Vector2i) -> bool:
	if not full.has(next) or taken.has(next): return false
	return join==Join.FREE or _cell(next)==_cell(square)

## The 2 m cell of a fine square.
func _cell(square: Vector2i) -> Vector2i:
	return Vector2i(floori(square.x/float(TerrainContourMesher.FINE)),floori(square.y/float(TerrainContourMesher.FINE)))

## A rectangle of fine squares as a fan round its centre that keeps every
## fine point of its rim (two triangles a rim step).
func _fan(result: PackedVector3Array, square: Vector2i, wide: int, deep: int, y: float) -> void:
	var rim: Array[Vector2] = []
	for step in range(wide): rim.append(Vector2(square.x+step,square.y))
	for step in range(deep): rim.append(Vector2(square.x+wide,square.y+step))
	for step in range(wide): rim.append(Vector2(square.x+wide-step,square.y+deep))
	for step in range(deep): rim.append(Vector2(square.x,square.y+deep-step))
	var centre := (Vector2(square)+Vector2(wide,deep)*0.5)*FINE
	for index in range(rim.size()):
		var from := rim[index]*FINE
		var to := rim[(index+1)%rim.size()]*FINE
		result.append_array(PackedVector3Array([Vector3(centre.x,y,centre.y),Vector3(from.x,y,from.y),Vector3(to.x,y,to.y)]))

## Every chunk casts from a stand-in of its ground's triangles with a plain
## material instead of its ground mesh, its equal points shared by an index
## when `indexed` (returns the stand-ins' triangles).
func _stand_in(join: Join, indexed: bool = false) -> int:
	var triangles := 0
	var kind := "%d|%s" % [join,indexed]
	if not _stand_ins.has(kind): _stand_ins[kind] = {}
	var built: Dictionary = _stand_ins[kind]
	for body: StaticBody3D in _bodies():
		if not built.has(body):
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			# A built body keeps its pieces alone (TerrainMeshData).
			arrays[Mesh.ARRAY_VERTEX] = _cast_faces(TerrainContourMesher.merge((body.get_meta("mesh_data",{}) as Dictionary).get("pieces",{})),join)
			var made := ArrayMesh.new()
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			built[body] = _shared(made) if indexed else made
		var mesh: ArrayMesh = built[body]
		triangles += _triangles(mesh)
		var node := MeshInstance3D.new()
		node.name = STAND_IN
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.material_override = TerrainShadowMesh._wall_material()
		body.add_child(node)
		(body.get_node("GroundMesh") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return triangles

## `mesh` with the vertices that are equal in every attribute shared by an
## index: the same triangles, surface for surface, with their materials.
func _shared(mesh: ArrayMesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in range(mesh.get_surface_count()):
		var tool := SurfaceTool.new()
		tool.create_from(mesh,surface)
		tool.index()
		tool.commit(result)
		result.surface_set_material(surface,mesh.surface_get_material(surface))
	return result

func _triangles(mesh: ArrayMesh) -> int:
	var result := 0
	for surface in range(mesh.get_surface_count()):
		var indices := mesh.surface_get_array_index_len(surface)
		result += (indices if indices>0 else mesh.surface_get_array_len(surface))/3
	return result

func _vertices(mesh: ArrayMesh) -> int:
	var result := 0
	for surface in range(mesh.get_surface_count()): result += mesh.surface_get_array_len(surface)
	return result

## Builds the grounds' indexed meshes; returns their vertices.
func _index_grounds() -> int:
	var result := 0
	for ground: MeshInstance3D in _grounds():
		var shared := _shared(ground.mesh as ArrayMesh)
		_indexed[ground] = [ground.mesh,shared]
		result += _vertices(shared)
	return result

## Every ground draws and casts from its indexed mesh (`on`) or its own.
func _use_indexed(on: bool) -> void:
	for ground: Variant in _indexed:
		if is_instance_valid(ground): (ground as MeshInstance3D).mesh = _indexed[ground][1 if on else 0]

func _stand_down() -> void:
	for body: StaticBody3D in _bodies():
		var node := body.get_node_or_null(STAND_IN)
		if node!=null:
			body.remove_child(node)
			node.free()
		TerrainShadowMesh.attach(body)

## Every ground surface whose shader `change` (code -> code) alters draws
## and casts with a copy of its material that holds the changed shader (a
## trial; the copies are built once per `trial`); returns the surfaces changed.
func _with_changed_shaders(trial: String, change: Callable) -> int:
	var changed := 0
	for ground: MeshInstance3D in _grounds():
		for surface in range(ground.mesh.get_surface_count()):
			var material := ground.mesh.surface_get_material(surface) as ShaderMaterial
			if material==null or material.shader==null: continue
			# A ground material may hold its shader's twin: the file's form is changed.
			var held := TerrainCastShaders.source_of(material)
			var source := held if held!=null else material.shader
			var shader_key := "%s|%d" % [trial,source.get_instance_id()]
			if not _guarded.has(shader_key):
				var code: String = change.call(source.code)
				var shader: Shader = null
				if code!=source.code:
					shader = Shader.new()
					shader.code = code
				_guarded[shader_key] = shader
			if _guarded[shader_key]==null: continue
			var material_key := "%s|%d" % [trial,material.get_instance_id()]
			if not _guarded.has(material_key):
				var copy := material.duplicate() as ShaderMaterial
				copy.shader = _guarded[shader_key]
				_guarded[material_key] = copy
			ground.set_surface_override_material(surface,_guarded[material_key])
			changed += 1
	return changed

## The top shader's code without its scan of the 3x3 cells round a pixel
## (the biome borders' blend and the lava's heat): every pixel takes its own
## cell's biome. An upper bound of what a cheaper scan can gain; the borders
## turn into the cells' staircase.
func _without_scan(code: String) -> String:
	var from := code.find(SCAN_FROM)
	var to := code.find(SCAN_TO)
	if from<0 or to<from: return code
	return code.substr(0,from)+SCAN_INSTEAD+code.substr(to)

## What it costs when a cut comes on or goes off (TerrainCastShaders): the
## call that gives every ground material its other shader, and the frames
## after it, beside the frames of a moment before.
func _switch_cost() -> void:
	for turn in range(SWITCH_TURNS):
		var before := 0.0
		for frame in range(SWITCH_FRAMES):
			var began := Time.get_ticks_usec()
			await process_frame
			before = maxf(before,(Time.get_ticks_usec()-began)/1000.0)
		var started := Time.get_ticks_usec()
		TerrainCastShaders.cut_in_shadows(turn%2==0)
		var call_ms := (Time.get_ticks_usec()-started)/1000.0
		var after := PackedStringArray()
		for frame in range(SWITCH_FRAMES):
			var began := Time.get_ticks_usec()
			await process_frame
			after.append("%.1f" % ((Time.get_ticks_usec()-began)/1000.0))
		print("COST switch %d (%s, %d materials held): the call %.2f ms, the frames after it %s ms, the slowest of the %d frames before %.1f ms" % [
			turn,"the twins" if turn%2==0 else "the files' form",TerrainCastShaders._held.size(),call_ms,", ".join(after),SWITCH_FRAMES,before])
	TerrainCastShaders.cut_in_shadows(CutawayGlobals.active)

func _unguard() -> void:
	for ground: MeshInstance3D in _grounds():
		for surface in range(ground.mesh.get_surface_count()): ground.set_surface_override_material(surface,null)

## The pixels in which `image` differs from `base` (-1: another size); with
## `marked` given, that picture becomes the dimmed base with them marked.
func _differing(base: Image, image: Image, marked: Image = null) -> int:
	if base.get_size()!=image.get_size(): return -1
	if marked==null and base.get_data()==image.get_data(): return 0
	var count := 0
	for y in range(base.get_height()):
		for x in range(base.get_width()):
			var differs := base.get_pixel(x,y)!=image.get_pixel(x,y)
			if differs: count += 1
			if marked!=null: marked.set_pixel(x,y,DIFFERENCE_MARK if differs else base.get_pixel(x,y)*DIFFERENCE_DIM)
	return count

## A picture of every variant with the clocks stopped, and how far it is from
## the first one's ("as it is"), which is taken again at the end.
func _pictures(variants: Dictionary, folder: String) -> void:
	app.hud.visible = false
	app.tool_layer.visible = false
	Engine.time_scale = PICTURE_TIME_SCALE
	var base: Image
	var names: Array = variants.keys()
	names.append(BASE)
	for index in range(names.size()):
		var name: String = names[index]
		await (variants[name][0] as Callable).call()
		for frame in range(PICTURE_SETTLE_FRAMES): await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var again := index==names.size()-1
		var file := name.replace(" ","_")+("_again" if again else "")
		image.save_png("%s/%s.png" % [folder,file])
		if base==null: base = image
		var count := _differing(base,image)
		if count>0:
			var marked := Image.create(base.get_width(),base.get_height(),false,Image.FORMAT_RGBA8)
			_differing(base,image,marked)
			marked.save_png("%s/%s_differs.png" % [folder,file])
		print("PICTURE %s%s: %d of %d pixels differ from \"%s\"" % [name," (again)" if again else "",count,image.get_width()*image.get_height(),BASE])
		await (variants[name][1] as Callable).call()
	Engine.time_scale = 1.0
	app.hud.visible = true
	app.tool_layer.visible = true

func _cover() -> Array:
	var result := []
	for body: Node in _bodies():
		for quadrant in range(4):
			var cover := body.get_node_or_null(GroundCover.NAME+str(quadrant))
			if cover!=null: result.append(cover)
	return result

func run() -> void:
	var rounds := ROUNDS
	var only := PackedStringArray()
	var vsync := false
	var profile := false
	var pictures := ""
	## The monitor whose exclusive full screen is read (NO_SCREEN: the window).
	var full_screen := NO_SCREEN
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(ROUNDS_ARGUMENT): rounds = maxi(1,int(argument.trim_prefix(ROUNDS_ARGUMENT)))
		elif argument.begins_with(ONLY_ARGUMENT): only = argument.trim_prefix(ONLY_ARGUMENT).split(",",false)
		elif argument==VSYNC_ARGUMENT: vsync = true
		elif argument==PROFILE_ARGUMENT: profile = true
		elif argument.begins_with(PICTURES_ARGUMENT): pictures = argument.trim_prefix(PICTURES_ARGUMENT)
		elif argument.begins_with(FULL_SCREEN_ARGUMENT): full_screen = int(argument.trim_prefix(FULL_SCREEN_ARGUMENT))
	root.size = WINDOW
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	if full_screen!=NO_SCREEN:
		# The window as the game's own settings apply it (measure_play.gd).
		var values: Dictionary = app.settings.applied.duplicate(true)
		values["graphics/window_mode"] = "exclusive_fullscreen"
		values["graphics/monitor"] = full_screen
		if app.display_adapter.apply(values)!=OK:
			print("COST: no full screen on monitor %d" % full_screen); quit(1); return
	app.developer_seed = "1"
	app.open_world(null)
	if not await CaptureStart.wait_ready(self,app):
		print("COST: world fell back"); quit(1); return
	app.begin()
	app.session.time_frozen = true
	app.session.world.state.minute = 720
	world = app.world_root
	var waited := Time.get_ticks_msec()
	while not world.jobs_idle() and Time.get_ticks_msec()-waited<WAIT_MSEC: await process_frame
	for index in range(240): await process_frame
	# Set either way: the stored settings may hold it off.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	# The settings' frame cap (the screen's refresh rate by default) would bound the reading.
	Engine.max_fps = 0
	phases = FramePhases.new()
	root.add_child(phases)
	var sun: DirectionalLight3D = app.sun
	var map := int(ProjectSettings.get_setting(MAP_SETTING))
	var bits := bool(ProjectSettings.get_setting(BITS_SETTING))
	var splits := sun.directional_shadow_mode
	var step := TerrainShadowMesh.mode
	var creatures: Array = app.mobs.get_children().filter(func(node: Node) -> bool: return node is Node3D) if app.mobs!=null else []
	var vertices := 0
	for ground: MeshInstance3D in _grounds(): vertices += _vertices(ground.mesh as ArrayMesh)
	var drawn := root.get_texture().get_image()
	print("COST view: %d chunks with %d ground vertices, %d props, %d creatures, shadow map %d, splits mode %d, terrain shadow step %s, window %s on screen %d, picture %s" % [
		world.terrain.size(),vertices,_props().size(),creatures.size(),map,splits,step,str(root.size),root.current_screen,str(drawn.get_size()) if drawn!=null else "none"])
	var cast := &"cast_shadow"
	var shown := &"visible"
	var off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# name -> [apply, restore]
	var variants := {}
	variants[BASE] = [func() -> void: pass,func() -> void: pass]
	variants["sun shadow off"] = [func() -> void: sun.shadow_enabled = false,func() -> void: sun.shadow_enabled = true]
	variants["nothing casts (the shadow is only read)"] = [func() -> void: _set_all(_casters([world,app.player]+creatures),cast,off),func() -> void: _put_back(cast)]
	variants["terrain casts nothing"] = [func() -> void: _set_all(_casters(_grounds()),cast,off),func() -> void: _put_back(cast)]
	variants["terrain casts from walls"] = [func() -> void: await _step(TerrainShadowMesh.EFFICIENT),func() -> void: await _step(step)]
	variants["terrain casts from a plain stand-in"] = [func() -> void: _stand_in(Join.NONE),func() -> void: _stand_down()]
	variants["terrain casts from a stand-in with merged tops"] = [func() -> void: _stand_in(Join.FREE),func() -> void: _stand_down()]
	variants["terrain casts from a stand-in with tops merged cell by cell"] = [func() -> void: _stand_in(Join.CELLWISE),func() -> void: _stand_down()]
	variants["terrain casts from an indexed plain stand-in"] = [func() -> void: _stand_in(Join.NONE,true),func() -> void: _stand_down()]
	variants["terrain casts from an indexed stand-in with merged tops"] = [func() -> void: _stand_in(Join.FREE,true),func() -> void: _stand_down()]
	variants["terrain shaders with the cutaway kept in the shadow passes (as until 2026-10-13)"] = [func() -> void: TerrainCastShaders.cut_in_shadows(true),
		func() -> void: TerrainCastShaders.cut_in_shadows(CutawayGlobals.active)]
	variants["terrain shaders without the cliff fringe in the shadow passes"] = [func() -> void: _with_changed_shaders("fringe",func(code: String) -> String: return code.replace(FRINGE_LINE,FRINGE_GUARDED)),
		func() -> void: _unguard()]
	variants["ground with back faces culled"] = [func() -> void: _with_changed_shaders("cull",func(code: String) -> String: return code.replace(CULL_OFF,CULL_BACK)),func() -> void: _unguard()]
	variants["terrain top without its scan of the cells round a pixel"] = [func() -> void: _with_changed_shaders("scan",_without_scan),func() -> void: _unguard()]
	variants["ground with copies of its own materials (the trials' own difference)"] = [func() -> void: _with_changed_shaders("copy",func(code: String) -> String: return code+"\n"),func() -> void: _unguard()]
	variants["ground meshes indexed"] = [func() -> void: _use_indexed(true),func() -> void: _use_indexed(false)]
	variants["props cast nothing"] = [func() -> void: _set_all(_casters(_props()),cast,off),func() -> void: _put_back(cast)]
	for smaller: int in SMALLER_MAPS:
		variants["shadow map %d" % smaller] = [func() -> void: RenderingServer.directional_shadow_atlas_set_size(smaller,bits),
			func() -> void: RenderingServer.directional_shadow_atlas_set_size(map,bits)]
	variants["one shadow split"] = [func() -> void: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL,
		func() -> void: sun.directional_shadow_mode = splits]
	variants["terrain hidden"] = [func() -> void: _set_all(_grounds(),shown,false),func() -> void: _put_back(shown)]
	variants["props hidden"] = [func() -> void: _set_all(_props(),shown,false),func() -> void: _put_back(shown)]
	variants["creatures hidden"] = [func() -> void: _set_all(creatures,shown,false),func() -> void: _put_back(shown)]
	variants["ground cover hidden"] = [func() -> void: _set_all(_cover(),shown,false),func() -> void: _put_back(shown)]
	variants["3D world hidden"] = [func() -> void: world.visible = false,func() -> void: world.visible = true]
	var scale_3d := root.scaling_3d_scale
	variants["3D picture at half size"] = [func() -> void: root.scaling_3d_scale = scale_3d*HALF,func() -> void: root.scaling_3d_scale = scale_3d]
	variants["window at half size"] = [func() -> void: root.size = WINDOW/2,func() -> void: root.size = WINDOW]
	if not only.is_empty():
		for name: String in variants.keys():
			var wanted := name==BASE
			for part: String in only: wanted = wanted or name.contains(part)
			if not wanted: variants.erase(name)
	# The trial meshes are built only for a run that samples them.
	if variants.keys().any(func(name: String) -> bool: return name.contains(TRIAL_STAND_IN) or name.contains(TRIAL_INDEXED)):
		var plain := _stand_in(Join.NONE)
		_stand_down()
		var joined := _stand_in(Join.FREE)
		_stand_down()
		var cellwise := _stand_in(Join.CELLWISE)
		_stand_down()
		print("COST stand-ins: %d triangles as the ground has them, %d with the flat tops merged freely, %d merged cell by cell with their rims kept" % [plain,joined,cellwise])
		var stand_in_points := 0
		_stand_in(Join.NONE,true)
		for mesh: ArrayMesh in (_stand_ins["%d|%s" % [Join.NONE,true]] as Dictionary).values(): stand_in_points += _vertices(mesh)
		_stand_down()
		print("COST indexed: the ground's %d vertices are %d when equal ones are shared; its plain stand-in has %d points" % [vertices,_index_grounds(),stand_in_points])
	print("COST rounds: %d over %d variants, the renderer on %s, vsync %s, screen %.0f Hz" % [rounds,variants.size(),
		"the main thread" if RenderingServer.is_on_render_thread() else "its own thread","on" if vsync else "off",DisplayServer.screen_get_refresh_rate()])
	if profile:
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var readings := {}
	var counts := {}
	for name: String in variants: readings[name] = []
	for round in range(rounds):
		var order: Array = variants.keys()
		if round%2==1: order.reverse()
		for name: String in order:
			await (variants[name][0] as Callable).call()
			(readings[name] as Array).append(await _sample())
			if profile and round==0: await _profile(name)
			counts[name] = _counts()
			await (variants[name][1] as Callable).call()
	var base := 0.0
	for name: String in variants:
		var rows: Array = readings[name]
		var frames: Array = rows.map(func(row: Vector3) -> float: return row.x)
		var renders: Array = rows.map(func(row: Vector3) -> float: return row.y)
		var lates: Array = rows.map(func(row: Vector3) -> float: return row.z)
		frames.sort()
		renders.sort()
		lates.sort()
		var frame: float = frames[frames.size()/2]
		if name==BASE: base = frame
		print("COST %s: frame %.1f ms (%+.1f), render %.1f ms, late frames %.0f %%; rounds %s; %s" % [name,frame,frame-base,renders[renders.size()/2],
			lates[lates.size()/2],str(rows.map(func(row: Vector3) -> float: return snappedf(row.x,0.1))),counts[name]])
	await _switch_cost()
	if not pictures.is_empty(): await _pictures(variants,pictures)
	quit(0)
