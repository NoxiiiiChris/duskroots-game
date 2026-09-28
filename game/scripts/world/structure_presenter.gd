class_name StructurePresenter
extends Node3D
## Presentation of the structure layer (A4): pieces and plates of resident
## chunks as low 3D geometry with the 16 px material patterns of built
## terrain (MaterialLooks), a navy top outline, and collision on the
## STRUCTURES layer (walkable, but terrain rays for spawns and props skip
## it); solid pieces sit on a second body that is also on PIECES, which mobs
## collide with. Rift cores float the tool's crystal over a slate plinth, their plots
## are marked by corner pylons and, while the tool shapes or dissolves, a
## glowing boundary line that follows the ground. Motion is stepped (hard
## frames, no interpolation; user 2026-09-27): pylons, crystals and echoes
## hover in whole texels, doors and lids swing in a few steps.
## Split by responsibility into StructureLooks (palette, materials, small
## meshes), StructureBoxes (box meshes, collision), StructurePieces (pieces)
## and StructureCutaway (the home cutaway).

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
## One texel of the 32 px/m world art.
const TEXEL := 1.0/32.0
## Stepped motion: frames per second and the hover offsets (texels) of one loop.
const STEP_FPS := 6.0
const HOVER := [0,1,2,2,1,0,-1,-1]
const OUTLINE_WIDTH := 0.035

var world: GeneratedWorld
## Plot boundary lines are shown while this is true (tool in Shape/Dissolve).
var show_lines := false
## Extra plot preview while placing a core: {column, half, ok} or {}.
var preview_plot := {}
var _chunks := {}
var _plots := {}
var _lines := {}
var _preview_line: MeshInstance3D
## Stepped hovering nodes (crystals, pylons, echo orbits).
var hovering: Array[Node3D] = []
var piece_view := StructurePieces.new()
var cutaway: StructureCutaway
var _lines_shown := false
var _time := 0.0

func configure(owner_world: GeneratedWorld) -> void:
	world = owner_world
	world.chunk_resident.connect(func(key: String, coord: ChunkCoord) -> void: _build_chunk(Vector2i(coord.x,coord.y),key))
	world.chunk_evicted.connect(_drop_chunk)
	world.structures_changed.connect(_on_changed)
	piece_view.view = self
	cutaway = StructureCutaway.new()
	cutaway.name = "Cutaway"
	cutaway.view = self
	add_child(cutaway)
	_preview_line = MeshInstance3D.new()
	_preview_line.name = "PlotPreview"
	_preview_line.material_override = StructureLooks.line_material()
	_preview_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_preview_line)

## Rebuilds every resident chunk and every plot (after "load last save").
func rebuild_all() -> void:
	for key: String in _chunks.keys():
		var chunk: Vector2i = _chunks[key].get_meta("chunk")
		_build_chunk(chunk,key)
	_rebuild_plots()

func _on_changed(result: Dictionary) -> void:
	# A door that only opened or closed swings in hard frames first; its
	# collision follows once the swing has played.
	var door: Dictionary = result.get("piece",{})
	if not door.is_empty() and door.get("kind","")=="door" and (result.get("placed",[]) as Array).is_empty() and (result.get("removed",[]) as Array).is_empty():
		var hinge := door_node(str(door.id))
		if hinge!=null:
			var along: bool = hinge.get_meta("along",true)
			swing(hinge,(-PI*0.5 if along else PI*0.5) if door.data.open else 0.0)
			var chunk := StructureLayer.chunk_of(door.column)
			get_tree().create_timer(SWING_SECONDS+0.02).timeout.connect(func() -> void: rebuild_if_resident(chunk))
			return
	var touched := {}
	var layer := world.structures
	for id: String in result.get("placed",[]):
		var value := layer.piece(id)
		if not value.is_empty(): touched[StructureLayer.chunk_of(value.column)] = true
	for value: Dictionary in result.get("removed_pieces",[]): touched[StructureLayer.chunk_of(value.column)] = true
	for key: Vector3i in result.get("plates",[]): touched[StructureLayer.chunk_of(Vector2i(key.x,key.z))] = true
	var changed: Dictionary = result.get("piece",{})
	if not changed.is_empty() and changed.has("column"): touched[StructureLayer.chunk_of(changed.column)] = true
	for extra: Vector2i in result.get("chunks",[]): touched[extra] = true
	for chunk: Vector2i in touched:
		# Fences join their neighbours across a chunk edge: rebuild around.
		for dy in range(-1,2):
			for dx in range(-1,2): rebuild_if_resident(chunk+Vector2i(dx,dy))
	_rebuild_plots()

func rebuild_if_resident(chunk: Vector2i) -> void:
	var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y))
	if world.terrain.has(key): _build_chunk(chunk,key)

func _drop_chunk(key: String) -> void:
	if not _chunks.has(key): return
	var node: Node3D = _chunks[key]
	_chunks.erase(key)
	_forget_hovering(node)
	node.queue_free()

func _forget_hovering(root: Node) -> void:
	hovering = hovering.filter(func(node: Node3D) -> bool: return is_instance_valid(node) and not root.is_ancestor_of(node))

func _build_chunk(chunk: Vector2i, key: String) -> void:
	_drop_chunk(key)
	var layer := world.structures
	var pieces := layer.pieces_in(chunk)
	var plates := layer.plates_in(chunk)
	if pieces.is_empty() and plates.is_empty(): return
	var root := Node3D.new()
	root.name = "S_"+key.replace(",","_").replace("-","n")
	root.set_meta("chunk",chunk)
	# Plates are walked on (mobs through MobFooting); pieces also block mobs.
	var body := _body(root,"Body",PhysicsLayers.STRUCTURES,chunk)
	var solid := _body(root,"Pieces",PhysicsLayers.STRUCTURES|PhysicsLayers.PIECES,chunk)
	var boxes := StructureBoxes.new()
	_plates(boxes,body,plates,layer)
	for value: Dictionary in pieces: piece_view.build(root,solid,boxes,value,layer)
	var mesh := boxes.commit()
	if mesh!=null:
		var instance := MeshInstance3D.new()
		instance.name = "Mesh"
		instance.mesh = mesh
		root.add_child(instance)
	add_child(root)
	_chunks[key] = root

static func _body(root: Node3D, body_name: String, layer: int, chunk: Vector2i) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	body.set_meta("structure_chunk",chunk)
	root.add_child(body)
	return body

# --- Plates ---------------------------------------------------------------------

func _plates(boxes: StructureBoxes, body: StaticBody3D, plates: Dictionary, layer: StructureLayer) -> void:
	for key: Vector3i in plates:
		if cutaway.hides_plate(key): continue
		var slab: Vector3i = plates[key]
		var id := MaterialRegistry.id_of(slab.x)
		var low := Vector3(key.x*COLUMN,key.y*STEP,key.z*COLUMN)
		var high := low+Vector3(COLUMN,slab.y*STEP,COLUMN)
		boxes.box(low,high,"top:"+id,"side:"+id)
		# Navy outline on the top edges where the neighbour top differs.
		var top := key.y+slab.y
		for side: Array in StructureBoxes.SIDES:
			var other: Vector2i = Vector2i(key.x,key.z)+(side[0] as Vector2i)
			if not _plate_top_at(layer,other,top): boxes.edge(low,side,COLUMN,high.y+0.004,OUTLINE_WIDTH)
	# Collision: runs of equal slabs along x become one box.
	var rows := {}
	for key: Vector3i in plates:
		var slab: Vector3i = plates[key]
		var row := Vector3i(key.z,key.y,slab.y)
		if not rows.has(row): rows[row] = []
		(rows[row] as Array).append(key.x)
	for row: Vector3i in rows:
		var xs: Array = rows[row]
		xs.sort()
		var start: int = xs[0]
		var last: int = xs[0]
		for index in range(1,xs.size()+1):
			var x: int = xs[index] if index<xs.size() else 2147483647
			if x==last+1:
				last = x
				continue
			var low := Vector3(start*COLUMN,row.y*STEP,row.x*COLUMN)
			var high := Vector3((last+1)*COLUMN,(row.y+row.z)*STEP,(row.x+1)*COLUMN)
			StructureBoxes.collide(body,low,high)
			start = x
			last = x

static func _plate_top_at(layer: StructureLayer, column: Vector2i, top: int) -> bool:
	for bottom: int in layer.plate_levels(column):
		if bottom+layer.plate(column,bottom).y==top: return true
	return false

# --- Plots ---------------------------------------------------------------------------

func _rebuild_plots() -> void:
	var cores := world.structures.cores()
	var alive := {}
	for core: Dictionary in cores:
		var key := "%s|%d" % [core.id,int(core.data.stage)]
		alive[core.id] = true
		if _plots.has(core.id) and _plots[core.id].get_meta("key")==key: continue
		if _plots.has(core.id): _drop_plot(core.id)
		var node := Node3D.new()
		node.name = "Plot"
		node.set_meta("key",key)
		for corner: Vector2i in _corners(core): node.add_child(_pylon(corner))
		add_child(node)
		_plots[core.id] = node
	for id: String in _plots.keys():
		if not alive.has(id): _drop_plot(id)
	_lines_shown = not show_lines
	_update_lines()

func _drop_plot(id: String) -> void:
	var node: Node3D = _plots[id]
	_plots.erase(id)
	_forget_hovering(node)
	node.queue_free()
	if _lines.has(id):
		(_lines[id] as Node).queue_free()
		_lines.erase(id)

## The four corner columns (inside the plot) of a core's square.
static func _corners(core: Dictionary) -> Array[Vector2i]:
	var half := StructureAuthority.half_of(core)
	var at: Vector2i = core.column
	return [at+Vector2i(-half,-half),at+Vector2i(half-1,-half),at+Vector2i(half-1,half-1),at+Vector2i(-half,half-1)]

## A corner pylon: a slim slate obelisk with a teal tip, hovering stepwise.
func _pylon(corner: Vector2i) -> Node3D:
	var ground := float(world.authority.height(corner))*STEP
	var node := Node3D.new()
	node.position = Vector3((corner.x+0.5)*COLUMN,ground,(corner.y+0.5)*COLUMN)
	var float_part := Node3D.new()
	float_part.set_meta("base_y",0.12)
	float_part.set_meta("phase",posmod(corner.x*7+corner.y*3,HOVER.size()))
	float_part.position.y = 0.12
	var stone := MeshInstance3D.new()
	stone.mesh = StructureLooks.prism_mesh([[0.11,0.0,0.62,StructureLooks.SLATE],[0.07,0.62,0.78,StructureLooks.SLATE_DARK]],4)
	float_part.add_child(stone)
	var tip := MeshInstance3D.new()
	tip.mesh = RiftFx.octahedron(0.07,0.12)
	tip.material_override = StructureLooks.glow(StructureLooks.RIFT)
	tip.position.y = 0.92
	float_part.add_child(tip)
	node.add_child(float_part)
	var shadow := MeshInstance3D.new()
	shadow.mesh = StructureLooks.ring_mesh(0.1,0.015,0.1)
	shadow.material_override = StructureLooks.flat(Color(0,0,0,0.28),true)
	node.add_child(shadow)
	hovering.append(float_part)
	return node

## Boundary line of each plot (and of a core being placed), on the ground.
func _update_lines() -> void:
	if show_lines==_lines_shown and _lines.size()==_plots.size(): return
	_lines_shown = show_lines
	for id: String in _lines: (_lines[id] as Node).queue_free()
	_lines.clear()
	if not show_lines: return
	for core: Dictionary in world.structures.cores():
		var line := MeshInstance3D.new()
		line.mesh = _plot_line(core.column,StructureAuthority.half_of(core))
		line.material_override = StructureLooks.line_material()
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line)
		_lines[core.id] = line

## A strip along the plot square's edge columns at their ground height,
## with risers where the ground steps (the line follows the terrain).
func _plot_line(at: Vector2i, half: int) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := at-Vector2i(half,half)
	var high := at+Vector2i(half,half)-Vector2i.ONE
	var w := 0.06
	# [first column, step along the edge, StructureBoxes.SIDES index of the outer side]
	for edge: Array in [[low,Vector2i(1,0),0],[Vector2i(high.x,low.y),Vector2i(0,1),1],[high,Vector2i(-1,0),2],[Vector2i(low.x,high.y),Vector2i(0,-1),3]]:
		var side: Array = StructureBoxes.SIDES[int(edge[2])]
		var previous := NAN
		for index in range(half*2):
			var column: Vector2i = (edge[0] as Vector2i)+(edge[1] as Vector2i)*index
			var y := float(world.authority.height(column))*STEP+0.04
			var origin := Vector2(column)*COLUMN
			var a: Vector2 = origin+(side[1] as Vector2)*COLUMN
			var b: Vector2 = origin+(side[2] as Vector2)*COLUMN
			var inward := Vector2(-(side[0] as Vector2i).x,-(side[0] as Vector2i).y)*w
			for point: Vector2 in [a,b,b+inward,a,b+inward,a+inward]:
				mesh.surface_add_vertex(Vector3(point.x,y,point.y))
			if not is_nan(previous) and absf(previous-y)>0.01:
				var bottom := minf(previous,y)
				var top := maxf(previous,y)
				var d := a+inward
				for point: Vector3 in [Vector3(a.x,bottom,a.y),Vector3(a.x,top,a.y),Vector3(d.x,top,d.y),Vector3(a.x,bottom,a.y),Vector3(d.x,top,d.y),Vector3(d.x,bottom,d.y)]:
					mesh.surface_add_vertex(point)
			previous = y
	mesh.surface_end()
	return mesh

func _process(delta: float) -> void:
	_time += delta
	# Stepped hover: whole texels, hard frames (no interpolation).
	var frame := int(floorf(_time*STEP_FPS))
	for node: Node3D in hovering:
		if not is_instance_valid(node): continue
		var phase := int(node.get_meta("phase",0))
		node.position.y = float(node.get_meta("base_y",0.0))+float(HOVER[(frame+phase)%HOVER.size()])*TEXEL*1.5
		if node.name=="Orbit": node.rotation.y = float(frame%24)*TAU/24.0
		elif node.has_node("Orbit"): (node.get_node("Orbit") as Node3D).rotation.y = float(frame%18)*TAU/18.0
	_update_lines()
	_update_preview()

var _preview_key := ""
func _update_preview() -> void:
	var key := str(preview_plot)
	if key==_preview_key: return
	_preview_key = key
	if preview_plot.is_empty():
		_preview_line.hide()
		return
	_preview_line.mesh = _plot_line(preview_plot.column,int(preview_plot.half))
	_preview_line.material_override = StructureLooks.line_material(StructureLooks.RIFT if preview_plot.ok else Color("f06a5a"))
	_preview_line.show()

# --- Stepped door and lid swing -------------------------------------------------------

## Door / lid swing (user decision 2026-09-27): five hard frames toward the
## target, then a settle: opening swings a little past and back, closing
## knocks against the frame and bounces a hair ("clack"). No interpolation.
const SWING_FRAMES := [0.2,0.45,0.7,0.9,1.0]
const SWING_OPEN_SETTLE := [1.07,1.0]
const SWING_CLOSE_SETTLE := [0.96,1.0]
const SWING_FRAME_SECONDS := 0.055
const SWING_SECONDS := SWING_FRAME_SECONDS*7.0
const DUST := Color("b9ab8e")

## Swings a door leaf (rotation y) or chest lid (rotation x) to `target`.
static func swing(node: Node3D, target: float) -> void:
	if not is_instance_valid(node): return
	var door := node.name=="Door"
	var start := node.rotation.y if door else node.rotation.x
	if is_equal_approx(start,target): return
	var opening := absf(target)>absf(start)
	var tween := node.create_tween()
	for fraction: float in SWING_FRAMES+(SWING_OPEN_SETTLE if opening else SWING_CLOSE_SETTLE):
		var value := lerpf(start,target,fraction)
		tween.tween_callback(func() -> void:
			if not is_instance_valid(node): return
			if door: node.rotation.y = value
			else: node.rotation.x = value)
		tween.tween_interval(SWING_FRAME_SECONDS)
	if door: _dust(node)

## A few dust motes kick up at the threshold of a swinging door and drift
## up in hard steps, then vanish.
static func _dust(hinge: Node3D) -> void:
	var parent := hinge.get_parent() as Node3D
	if parent==null: return
	var along: bool = hinge.get_meta("along",true)
	var half: float = float(hinge.get_meta("leaf",COLUMN))*0.5
	var sill := hinge.position+(Vector3(half,0.03,0) if along else Vector3(0,0.03,half))
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE*0.05
	for index in range(4):
		var mote := MeshInstance3D.new()
		mote.mesh = mesh
		mote.material_override = StructureLooks.flat(DUST,true)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side := (index-1.5)*0.12
		mote.position = sill+(Vector3(side,0,0) if along else Vector3(0,0,side))
		parent.add_child(mote)
		var drift := Vector3(side*0.4,0.07,0.04 if along else 0.0)
		var tween := mote.create_tween()
		tween.tween_interval(0.04*index)
		for step in range(4):
			tween.tween_callback(func() -> void:
				if is_instance_valid(mote): mote.position += drift)
			tween.tween_interval(0.07)
		tween.tween_callback(mote.queue_free)

## The door hinge node of a door piece in the resident scene, or null.
func door_node(id: String) -> Node3D:
	return _find("door_id",id)

## The chest node of a chest piece in the resident scene, or null.
func chest_node(id: String) -> Node3D:
	return _find("chest_id",id)

func _find(meta: String, id: String) -> Node3D:
	for root: Node in _chunks.values():
		for child: Node in root.get_children():
			if child.get_meta(meta,"")==id: return child
	return null
