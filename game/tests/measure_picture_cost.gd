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
##     passes), and from one whose flat tops are merged into rectangles on
##     the mesher's 0.25 m grid (what coarser tops would gain there; a trial
##     of the tool, not the game's mesh);
##   * the terrain, the props, the creatures, the ground cover, the 3D world;
##   * the picture's size (the 3D scale, the window).
## It changes nothing for good and decides nothing: what it suggests goes to
## the user as pictures.
## Run on a quiet machine, windowed, never beside another Godot or a render.
## Usage: Godot --path game --script res://tests/measure_picture_cost.gd
const CaptureStart := preload("res://tests/capture_start.gd")
const FramePhases := preload("res://tests/frame_phases.gd")
const SAMPLE_SECONDS := 2.0
const SETTLE_FRAMES := 30
const ROUNDS := 3
const WAIT_MSEC := 60000
const WINDOW := Vector2i(1280,800)
const MAP_SETTING := "rendering/lights_and_shadows/directional_shadow/size"
const BITS_SETTING := "rendering/lights_and_shadows/directional_shadow/16_bits"
const SMALLER_MAPS: Array[int] = [2048,1024]
const HALF := 0.5
const BASE := "as it is"
const STAND_IN := "CostStandIn"
## The mesher's fine grid (m) and a full square's area on it.
const FINE := TerrainContourMesher.CELL/TerrainContourMesher.FINE
const SQUARE := FINE*FINE
const AREA_SLACK := 0.0005
## Mesher surfaces that cast nothing (blended water).
const NO_CAST: Array[String] = [TerrainContourStream.KEY,"water"]

var app: Node
var world: GeneratedWorld
var phases: Node
## What a variant changed, to put back: node -> its value before.
var _kept := {}

func _initialize() -> void:
	call_deferred("run")

## The median frame and render phase (ms) over SAMPLE_SECONDS.
func _sample() -> Vector2:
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
	return Vector2(frames[frames.size()/2],renders[renders.size()/2])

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
## mesher's `data`), its flat tops merged into rectangles when `merged`:
## full squares of the fine grid on one level join, the rest stays.
func _cast_faces(data: Dictionary, merged: bool) -> PackedVector3Array:
	var result := PackedVector3Array()
	var squares := {}   # level -> {fine square -> [area, first triangle index in `tops`]}
	var tops := PackedVector3Array()
	for key: String in data.surfaces:
		if key in NO_CAST: continue
		var points: PackedVector3Array = data.surfaces[key].vertices
		if not merged or not (key.begins_with("top") or key.begins_with("mtop")):
			result.append_array(points)
			continue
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
			var centre := (Vector2(a.x,a.z)+Vector2(b.x,b.z)+Vector2(c.x,c.z))/3.0
			var square := Vector2i(floori(centre.x/FINE),floori(centre.y/FINE))
			if not squares.has(level): squares[level] = {}
			var held: Array = (squares[level] as Dictionary).get(square,[0.0,[]])
			held[0] = float(held[0])+absf((b.x-a.x)*(c.z-a.z)-(c.x-a.x)*(b.z-a.z))*0.5
			(held[1] as Array).append(tops.size())
			squares[level][square] = held
			tops.append_array(PackedVector3Array([a,b,c]))
	for level: int in squares:
		var of_level: Dictionary = squares[level]
		var full := {}
		for square: Vector2i in of_level:
			var held: Array = of_level[square]
			if absf(float(held[0])-SQUARE)<=AREA_SLACK: full[square] = true
			else:
				for first: int in held[1]: result.append_array(tops.slice(first,first+3))
		var y := float(level)/TerrainShadowMesh.SNAP
		var order := full.keys()
		order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y<b.y or (a.y==b.y and a.x<b.x))
		var taken := {}
		for square: Vector2i in order:
			if taken.has(square): continue
			var wide := 1
			while full.has(square+Vector2i(wide,0)) and not taken.has(square+Vector2i(wide,0)): wide += 1
			var deep := 1
			var grows := true
			while grows:
				for step in range(wide):
					var next := square+Vector2i(step,deep)
					if not full.has(next) or taken.has(next): grows = false
				if grows: deep += 1
			for dz in range(deep):
				for dx in range(wide): taken[square+Vector2i(dx,dz)] = true
			var from := Vector2(square)*FINE
			var to := Vector2(square+Vector2i(wide,deep))*FINE
			var corners := [Vector3(from.x,y,from.y),Vector3(to.x,y,from.y),Vector3(to.x,y,to.y),Vector3(from.x,y,to.y)]
			result.append_array(PackedVector3Array([corners[0],corners[1],corners[2],corners[0],corners[2],corners[3]]))
	return result

## Every chunk casts from a stand-in of its ground's triangles with a plain
## material instead of its ground mesh (returns the stand-ins' triangles).
func _stand_in(merged: bool) -> int:
	var triangles := 0
	for body: StaticBody3D in _bodies():
		var faces := _cast_faces(body.get_meta("mesh_data",{}),merged)
		triangles += faces.size()/3
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = faces
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var node := MeshInstance3D.new()
		node.name = STAND_IN
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		node.material_override = TerrainShadowMesh._wall_material()
		body.add_child(node)
		(body.get_node("GroundMesh") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return triangles

func _stand_down() -> void:
	for body: StaticBody3D in _bodies():
		var node := body.get_node_or_null(STAND_IN)
		if node!=null:
			body.remove_child(node)
			node.free()
		TerrainShadowMesh.attach(body)

func _cover() -> Array:
	var result := []
	for body: Node in _bodies():
		for quadrant in range(4):
			var cover := body.get_node_or_null(GroundCover.NAME+str(quadrant))
			if cover!=null: result.append(cover)
	return result

func run() -> void:
	root.size = WINDOW
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP,true)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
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
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	phases = FramePhases.new()
	root.add_child(phases)
	var sun: DirectionalLight3D = app.sun
	var map := int(ProjectSettings.get_setting(MAP_SETTING))
	var bits := bool(ProjectSettings.get_setting(BITS_SETTING))
	var splits := sun.directional_shadow_mode
	var step := TerrainShadowMesh.mode
	var creatures: Array = app.mobs.get_children().filter(func(node: Node) -> bool: return node is Node3D) if app.mobs!=null else []
	var vertices := 0
	for ground: MeshInstance3D in _grounds():
		for surface in range(ground.mesh.get_surface_count()): vertices += (ground.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	print("COST view: %d chunks with %d ground vertices, %d props, %d creatures, shadow map %d, splits mode %d, terrain shadow step %s, window %s" % [
		world.terrain.size(),vertices,_props().size(),creatures.size(),map,splits,step,str(root.size)])
	var plain := _stand_in(false)
	_stand_down()
	var joined := _stand_in(true)
	_stand_down()
	print("COST stand-ins: %d triangles as the ground has them, %d with the flat tops merged" % [plain,joined])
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
	variants["terrain casts from a plain stand-in"] = [func() -> void: _stand_in(false),func() -> void: _stand_down()]
	variants["terrain casts from a stand-in with merged tops"] = [func() -> void: _stand_in(true),func() -> void: _stand_down()]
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
	variants["3D picture at half size"] = [func() -> void: root.scaling_3d_scale = HALF,func() -> void: root.scaling_3d_scale = 1.0]
	variants["window at half size"] = [func() -> void: root.size = WINDOW/2,func() -> void: root.size = WINDOW]
	var readings := {}
	var counts := {}
	for name: String in variants: readings[name] = []
	for round in range(ROUNDS):
		var order: Array = variants.keys()
		if round%2==1: order.reverse()
		for name: String in order:
			await (variants[name][0] as Callable).call()
			(readings[name] as Array).append(await _sample())
			counts[name] = _counts()
			await (variants[name][1] as Callable).call()
	var base := 0.0
	for name: String in variants:
		var rows: Array = readings[name]
		var frames: Array = rows.map(func(row: Vector2) -> float: return row.x)
		var renders: Array = rows.map(func(row: Vector2) -> float: return row.y)
		frames.sort()
		renders.sort()
		var frame: float = frames[frames.size()/2]
		if name==BASE: base = frame
		print("COST %s: frame %.1f ms (%+.1f), render %.1f ms; rounds %s; %s" % [name,frame,frame-base,renders[renders.size()/2],
			str(rows.map(func(row: Vector2) -> float: return snappedf(row.x,0.1))),counts[name]])
	quit(0)
