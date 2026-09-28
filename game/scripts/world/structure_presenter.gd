class_name StructurePresenter
extends Node3D
## Presentation of the structure layer (A4): pieces and plates of resident
## chunks as low 3D geometry with the 16 px material patterns of built
## terrain (MaterialLooks), a navy top outline, and collision on the
## STRUCTURES layer (walkable, but terrain rays for spawns and props skip
## it). Rift cores float the tool's crystal over a slate plinth, their plots
## are marked by corner pylons and, while the tool shapes or dissolves, a
## glowing boundary line that follows the ground. Motion is stepped (hard
## frames, no interpolation; user 2026-09-27): pylons, crystals and echoes
## hover in whole texels, doors and lids swing in a few steps.

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
## One texel of the 32 px/m world art.
const TEXEL := 1.0/32.0
## Stepped motion: frames per second and the hover offsets (texels) of one loop.
const STEP_FPS := 6.0
const HOVER := [0,1,2,2,1,0,-1,-1]
const NAVY := Color("050918")
const OUTLINE_WIDTH := 0.035
const SLATE := Color("646c84")
const SLATE_DARK := Color("474e62")
const BRONZE := Color("c88a4a")
const SAPPHIRE := Color("2f7fff")
const RIFT := Color("3fc9b8")
const WOOD := "planks"

var world: GeneratedWorld
## Plot boundary lines are shown while this is true (tool in Shape/Dissolve).
var show_lines := false
## Extra plot preview while placing a core: {column, half, ok} or {}.
var preview_plot := {}
var _chunks := {}
var _plots := {}
var _lines := {}
var _preview_line: MeshInstance3D
var _hovering: Array[Node3D] = []
var _lines_shown := false
var _time := 0.0
## Housing cutaway (A4, per floor A4.5): the home room's bounding box
## {low, high, floor, ceiling, cellar}.
var _cut := {}
static var _materials := {}

func configure(owner_world: GeneratedWorld) -> void:
	world = owner_world
	world.chunk_resident.connect(func(key: String, coord: ChunkCoord) -> void: _build_chunk(Vector2i(coord.x,coord.y),key))
	world.chunk_evicted.connect(_drop_chunk)
	world.structures_changed.connect(_on_changed)
	_preview_line = MeshInstance3D.new()
	_preview_line.name = "PlotPreview"
	_preview_line.material_override = _line_material()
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
			get_tree().create_timer(SWING_SECONDS+0.02).timeout.connect(func() -> void: _rebuild_if_resident(chunk))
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
			for dx in range(-1,2): _rebuild_if_resident(chunk+Vector2i(dx,dy))
	_rebuild_plots()

func _rebuild_if_resident(chunk: Vector2i) -> void:
	var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y))
	if world.terrain.has(key): _build_chunk(chunk,key)

func _drop_chunk(key: String) -> void:
	if not _chunks.has(key): return
	var node: Node3D = _chunks[key]
	_chunks.erase(key)
	_forget_hovering(node)
	node.queue_free()

func _forget_hovering(root: Node) -> void:
	_hovering = _hovering.filter(func(node: Node3D) -> bool: return is_instance_valid(node) and not root.is_ancestor_of(node))

func _build_chunk(chunk: Vector2i, key: String) -> void:
	_drop_chunk(key)
	var layer := world.structures
	var pieces := layer.pieces_in(chunk)
	var plates := layer.plates_in(chunk)
	if pieces.is_empty() and plates.is_empty(): return
	var root := Node3D.new()
	root.name = "S_"+key.replace(",","_").replace("-","n")
	root.set_meta("chunk",chunk)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = PhysicsLayers.STRUCTURES
	body.collision_mask = 0
	body.set_meta("structure_chunk",chunk)
	root.add_child(body)
	var boxes := Boxes.new()
	_plates(boxes,body,plates,layer)
	for value: Dictionary in pieces: _piece(root,body,boxes,value,layer)
	var mesh := boxes.commit()
	if mesh!=null:
		var instance := MeshInstance3D.new()
		instance.name = "Mesh"
		instance.mesh = mesh
		root.add_child(instance)
	add_child(root)
	_chunks[key] = root

# --- Plates ---------------------------------------------------------------------

## Plate look B (A4.5, alpha-plan §7.2 "stepped rock nose"): a soft plate
## rounds every convex corner of its outline (a quarter circle of half a
## column) and its underside steps back toward its support, one 0.25 m step
## per column it hangs out (at least one step stays); a hard plate stays a
## square box. Side faces are drawn only where no neighbouring plate or
## ground covers them, so stacked and joined plates read as one body with
## the stepped nose; the navy outline runs where the top meets no equal top.
## Collision follows the visible (stepped) body.
func _plates(boxes: Boxes, body: StaticBody3D, plates: Dictionary, layer: StructureLayer) -> void:
	var spans := {}
	var rows := {}
	for key: Vector3i in plates:
		var span := _visible_span(layer,key,spans)
		var row := Vector3i(key.z,span.x,span.y-span.x)
		if not rows.has(row): rows[row] = []
		(rows[row] as Array).append(key.x)
		var drawn := _drawn(layer,key,spans)
		if drawn.y<=drawn.x: continue
		_plate_body(boxes,layer,key,plates[key],drawn,spans)
	# Collision: runs of equal visible slabs along x become one box.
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
			_collide(body,low,high)
			start = x
			last = x

## Unit-cell corners in outline order; side k runs from corner k - 1 to k.
const CORNERS := [Vector2(1,0),Vector2(1,1),Vector2(0,1),Vector2(0,0)]
## Rounded corner radius (unit cell) and arc segments.
const ROUND := 0.5
const ARC := 3

func _plate_body(boxes: Boxes, layer: StructureLayer, key: Vector3i, value: Vector4i, span: Vector2i, spans: Dictionary) -> void:
	var id := MaterialRegistry.id_of(value.x)
	var column := Vector2i(key.x,key.z)
	# The drawn top: the plate's own, or the cutaway's cut through it.
	var top := span.y
	var soft := StructureLayer.is_soft(value)
	# Natural plates (ledges, arches, islands) wear the terrain of their
	# biome: its pack top and cliff side (A4.5, like the mockup forms).
	var top_key := "top:"+id
	var side_key := "side:"+id
	if StructureLayer.is_natural(value):
		var surface := TerrainPresenter._surface(world.authority.natural.biome(column))
		var biome_set: String = surface[0]
		side_key = "nside:"+TerrainPresenter._side_set(biome_set)
		top_key = "ntop:"+biome_set if id!="stone" else "ntop:stone"
	var joined: Array[bool] = []
	var ground: Array[int] = []
	var covers: Array = []
	for side: Array in Boxes.SIDES:
		var other: Vector2i = column+(side[0] as Vector2i)
		var taken: Array[Vector2i] = []
		var meets := false
		for bottom: int in layer.plate_levels(other):
			var near := _drawn(layer,Vector3i(other.x,bottom,other.y),spans)
			if near.y>near.x: taken.append(near)
			if near.y==top: meets = true
		joined.append(meets)
		ground.append(world.authority.height(other))
		covers.append(taken)
	var rounded: Array[bool] = []
	for k in range(4): rounded.append(soft and not joined[k] and not joined[(k+1)%4])
	# The outline: points with the tag of the edge that starts there (side k,
	# or 10 + k for the arc around corner k).
	var points: Array[Vector2] = []
	var tags: Array[int] = []
	for k in range(4):
		var from: Vector2 = CORNERS[(k+3)%4]
		var to: Vector2 = CORNERS[k]
		var along := to-from
		points.append(from+along*ROUND if rounded[(k+3)%4] else from)
		tags.append(k)
		if not rounded[k]: continue
		var next: Vector2 = (CORNERS[(k+1)%4] as Vector2)-to
		var centre := to-along*ROUND+next*ROUND
		for j in range(ARC):
			var angle := PI*0.5*float(j)/ARC
			points.append(centre+(-next*cos(angle)+along*sin(angle))*ROUND)
			tags.append(10+k)
	var origin := Vector2(key.x,key.z)*COLUMN
	var y_top := top*STEP
	var y_low := span.x*STEP
	var ring: Array[Vector2] = []
	for point: Vector2 in points: ring.append(origin+point*COLUMN)
	boxes.polygon(top_key,ring,y_top,Vector3.UP)
	boxes.polygon(side_key,ring,y_low,Vector3.DOWN)
	for index in range(ring.size()):
		var a: Vector2 = ring[index]
		var b: Vector2 = ring[(index+1)%ring.size()]
		var tag: int = tags[index]
		var hidden: Array = [Vector2i(-2147483647,ground[tag])] if tag<10 else [Vector2i(-2147483647,mini(ground[tag-10],ground[(tag-9)%4]))]
		if tag<10: hidden.append_array(covers[tag])
		for part: Vector2i in _uncovered(Vector2i(span.x,top),hidden):
			boxes.wall(side_key,a,b,part.x*STEP,part.y*STEP,origin+Vector2(COLUMN,COLUMN)*0.5)
		if tag>=10 or not joined[tag]: boxes.strip(a,b,y_top+0.004,OUTLINE_WIDTH,origin+Vector2(COLUMN,COLUMN)*0.5)

## Steps [x, y) of `span` not covered by any of `covers`.
static func _uncovered(span: Vector2i, covers: Array) -> Array[Vector2i]:
	var parts: Array[Vector2i] = [span]
	for cover: Vector2i in covers:
		var next: Array[Vector2i] = []
		for part: Vector2i in parts:
			if cover.y<=part.x or cover.x>=part.y:
				next.append(part)
				continue
			if cover.x>part.x: next.append(Vector2i(part.x,cover.x))
			if cover.y<part.y: next.append(Vector2i(cover.y,part.y))
		parts = next
	return parts

## Visible steps [bottom, top) of a plate: a built soft plate's underside
## rises one step per column it hangs out past the first (at least one step
## stays); natural plates carry their stepped shape in their data.
func _visible_span(layer: StructureLayer, key: Vector3i, cache: Dictionary) -> Vector2i:
	if cache.has(key): return cache[key]
	var column := Vector2i(key.x,key.z)
	var value := layer.plate(column,key.y)
	var span := Vector2i(key.y,key.y+value.y)
	if StructureLayer.is_soft(value) and not StructureLayer.is_natural(value) and value.y>1:
		span.x += clampi(_overhang(layer,column,key.y)-1,0,value.y-1)
	cache[key] = span
	return span

## Columns a plate cell hangs out from its support: 0 resting on ground, a
## plate or a piece; 1 held by a wall or another plate from the side; else
## the nearest held cell of the same level plus the way to it (at most
## StructureAuthority.MAX_OVERHANG).
func _overhang(layer: StructureLayer, column: Vector2i, bottom: int) -> int:
	var best := StructureAuthority.MAX_OVERHANG
	var seen := {column:0}
	var queue: Array[Vector2i] = [column]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		var way: int = seen[cell]
		if way>=best: continue
		var held := _held_at(layer,cell,bottom)
		if held>=0: best = mini(best,way+held)
		for step: Vector2i in StructureAuthority.NEIGHBOURS:
			var next: Vector2i = cell+step
			if not seen.has(next) and layer.has_plate(next,bottom):
				seen[next] = way+1
				queue.append(next)
	return best

func _held_at(layer: StructureLayer, column: Vector2i, bottom: int) -> int:
	if world.authority.height(column)>=bottom or _plate_top_at(layer,column,bottom) or world.builds._piece_top(column)==bottom: return 0
	var top := bottom+layer.plate(column,bottom).y
	for step: Vector2i in StructureAuthority.NEIGHBOURS:
		var side: Vector2i = column+step
		if world.authority.height(side)>bottom: return 1
		for other: int in layer.plate_levels(side):
			if other!=bottom and other<top and other+layer.plate(side,other).y>bottom: return 1
	return -1

static func _plate_top_at(layer: StructureLayer, column: Vector2i, top: int) -> bool:
	for bottom: int in layer.plate_levels(column):
		if bottom+layer.plate(column,bottom).y==top: return true
	return false

static func _collide(body: StaticBody3D, low: Vector3, high: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = high-low
	shape.shape = box
	shape.position = (low+high)*0.5
	body.add_child(shape)
	return shape

## The drawn steps of a plate: its visible span, cut by the home cutaway
## (A4.5, 3A): over the room and its camera-side walls at floor + 1 m, over
## the room with all its walls at the ceiling of the player's floor (the far
## walls end there, floors above disappear). Collision stays whole.
func _drawn(layer: StructureLayer, key: Vector3i, spans: Dictionary) -> Vector2i:
	var span := _visible_span(layer,key,spans)
	var limit := _cut_top(Vector2i(key.x,key.z))
	return Vector2i(span.x,mini(span.y,limit))

## Highest step the cutaway leaves visible on a column (2147483647: all).
func _cut_top(column: Vector2i) -> int:
	if _cut.is_empty(): return 2147483647
	var low: Vector2i = _cut.low
	var high: Vector2i = _cut.high
	var result := 2147483647
	if column.x>=low.x-1 and column.x<=high.x+1 and column.y>=low.y-1 and column.y<=high.y+1: result = int(_cut.ceiling)
	if not _cut.cellar and column.x>=low.x and column.x<=high.x+1 and column.y>=low.y and column.y<=high.y+1:
		result = mini(result,int(_cut.floor)+CUT_STEPS)
	return result

## Visible height (m above `base`) of a door or window in the cut
## camera-side walls of the home room (INF elsewhere); collision stays.
func _clip(value: Dictionary, base: Vector3) -> float:
	if _cut.is_empty(): return INF
	var low: Vector2i = _cut.low
	var high: Vector2i = _cut.high
	var column: Vector2i = value.column
	var near := (column.x==high.x+1 and column.y>=low.y-1 and column.y<=high.y+1) or (column.y==high.y+1 and column.x>=low.x-1 and column.x<=high.x+1)
	if near and not _cut.cellar: return float(_cut.floor)*STEP+1.0-base.y
	# Above the ceiling of the player's floor: gone (3A).
	return float(_cut_top(column))*STEP-base.y

## The cut surfaces of the home cutaway as real geometry (A4, user
## 2026-09-28: no dark holes, no see-through faces): a crown at the cut
## height on every column that rose above it inside the cut rect (the
## material's top look with outline and lip toward open air), and a vertical
## face where masonry outside the rect meets a cut column (its side look).
## Lit and shadowed like any terrain.
func _build_cut_caps(low: Vector2i, high: Vector2i, floor: int) -> void:
	_drop_cut_caps()
	var authority := world.authority
	var cut := floor+CUT_STEPS
	var top := float(cut)*STEP-0.002
	var inside := func(column: Vector2i) -> bool: return column.x>=low.x and column.x<=high.x+1 and column.y>=low.y and column.y<=high.y+1
	var surfaces := {}
	for z in range(low.y-1,high.y+2):
		for x in range(low.x-1,high.x+2):
			var column := Vector2i(x,z)
			if not inside.call(column) or authority.height(column)<=cut: continue
			var material := authority.material_at(column,cut+1)
			var crown: SurfaceTool = _cap_surface(surfaces,"mtop:"+material)
			var open := []
			for side: Vector2i in [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]:
				var other := column+side
				# Outline and lip only toward open air (not toward masonry).
				open.append(authority.height(other)<=cut)
				# Masonry outside the rect that stays: its face toward the cut.
				if inside.call(other) or authority.height(other)<=cut: continue
				var face_top := float(mini(authority.height(other),authority.height(column)))*STEP
				var face_material := authority.material_at(other,cut+1)
				_cap_face(_cap_surface(surfaces,"mside:"+face_material),column,side,top,face_top)
			_cap_crown(crown,column,top,open)
	if surfaces.is_empty(): return
	var mesh := ArrayMesh.new()
	for key: String in surfaces:
		(surfaces[key] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1,MaterialLooks.material(key))
	_cut_caps = MeshInstance3D.new()
	_cut_caps.name = "CutCaps"
	_cut_caps.mesh = mesh
	add_child(_cut_caps)

func _drop_cut_caps() -> void:
	if _cut_caps!=null and is_instance_valid(_cut_caps): _cut_caps.queue_free()
	_cut_caps = null

static func _cap_surface(surfaces: Dictionary, key: String) -> SurfaceTool:
	if not surfaces.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[key] = st
	return surfaces[key]

## A crown quad as four triangles around the column centre: toward an open
## side the edge distance (UV2.y) runs 0 -> 0.25 m (outline and lip of the
## top shader), toward a cut neighbour it stays 0.25 (no edge).
static func _cap_crown(st: SurfaceTool, column: Vector2i, y: float, open: Array) -> void:
	var x0 := column.x*COLUMN
	var z0 := column.y*COLUMN
	var centre := Vector3(x0+COLUMN*0.5,y,z0+COLUMN*0.5)
	var corners := [Vector3(x0,y,z0),Vector3(x0+COLUMN,y,z0),Vector3(x0+COLUMN,y,z0+COLUMN),Vector3(x0,y,z0+COLUMN)]
	# Sides in _build_cut_caps order: -x, +x, -z, +z -> corner pairs.
	var pairs := [[3,0],[1,2],[0,1],[2,3]]
	for index in range(4):
		var edge := 0.0 if open[index] else COLUMN*0.5
		for vertex: Array in [[centre,COLUMN*0.5],[corners[pairs[index][0]],edge],[corners[pairs[index][1]],edge]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(1,1,1,10.0))
			st.set_uv2(Vector2(0,float(vertex[1])))
			st.add_vertex(vertex[0])

## A vertical face on `side` of a cut column, from the cut up to `top_y`.
static func _cap_face(st: SurfaceTool, column: Vector2i, side: Vector2i, bottom: float, top_y: float) -> void:
	if top_y<=bottom: return
	var x0 := column.x*COLUMN
	var z0 := column.y*COLUMN
	var a: Vector3
	var b: Vector3
	match side:
		Vector2i(-1,0): a = Vector3(x0,0,z0+COLUMN); b = Vector3(x0,0,z0)
		Vector2i(1,0): a = Vector3(x0+COLUMN,0,z0); b = Vector3(x0+COLUMN,0,z0+COLUMN)
		Vector2i(0,-1): a = Vector3(x0,0,z0); b = Vector3(x0+COLUMN,0,z0)
		_: a = Vector3(x0+COLUMN,0,z0+COLUMN); b = Vector3(x0,0,z0+COLUMN)
	var normal := -Vector3(side.x,0,side.y)
	# Wall UVs run 1 per 2 m like the mesher's.
	var along := func(p: Vector3) -> float: return (p.x+p.z)*0.5
	var quad := [[a,bottom],[b,bottom],[b,top_y],[a,bottom],[b,top_y],[a,top_y]]
	for vertex: Array in quad:
		var p: Vector3 = vertex[0]
		var y: float = vertex[1]
		st.set_normal(normal)
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(along.call(p),-y*0.5))
		st.add_vertex(Vector3(p.x,y,p.z))

## Cut height above the room floor in steps (1 m), as in cutaway.gdshaderinc.
const CUT_STEPS := 4
var _cut_caps: MeshInstance3D

## Cutaway rect margin past the column edges (m), see set_cutaway.
const EDGE := 0.05

## Home cutaway (A4, user decision "roof hidden + cutaway"): `room` from
## HousingRooms ({} = off). Terrain shaders hide everything above 1 m over
## the room and its camera-side walls (global uniforms); roof plates above
## the room are left out of the chunk meshes.
## A4.5 (3A per floor): everything above the ceiling of the player's floor
## over the room and all its walls goes too (`cutaway_outer`). A cellar (the
## ground outside its camera-side walls stands a storey above its floor) is
## not cut: the camera-side terrain in front of it is dithered to half
## (`cutaway_fade`), because a 1 m cut hides a deep cellar's floor.
func set_cutaway(room: Dictionary) -> void:
	var next := {}
	if not room.is_empty():
		var low: Vector2i = room.low
		var high: Vector2i = room.high
		var floor := int(room.floor)
		var middle := Vector2i((low.x+high.x)>>1,(low.y+high.y)>>1)
		var outside := mini(world.authority.height(Vector2i(high.x+2,middle.y)),world.authority.height(Vector2i(middle.x,high.y+2)))
		next = {"low":low,"high":high,"floor":floor,"ceiling":int(room.get("ceiling",floor+HousingRooms.HEADROOM)),
			"cellar":outside>=floor+HousingRooms.WALL,"depth":maxi(0,outside-floor)}
	if next==_cut: return
	var touched := {}
	for area: Dictionary in [_cut,next]:
		if area.is_empty(): continue
		for chunk: Vector2i in [StructureLayer.chunk_of(area.low-Vector2i.ONE),StructureLayer.chunk_of(area.high+Vector2i.ONE)]:
			for dy in range(-1,2):
				for dx in range(-1,2): touched[chunk+Vector2i(dx,dy)] = true
	_cut = next
	if next.is_empty():
		for name: String in ["cutaway_rect","cutaway_outer","cutaway_fade"]: RenderingServer.global_shader_parameter_set(name,Vector4.ZERO)
		_drop_cut_caps()
	else:
		# The camera looks from +x/+z: the walls at the high sides face it.
		var low: Vector2i = next.low
		var high: Vector2i = next.high
		# Wall faces lie on the column edges: the rect starts just inside the
		# room (the far walls' inner faces stay) and ends just beyond the
		# near walls' outer faces (they are cut).
		var near := Vector4(low.x*COLUMN+EDGE,low.y*COLUMN+EDGE,(high.x+2)*COLUMN+EDGE,(high.y+2)*COLUMN+EDGE)
		RenderingServer.global_shader_parameter_set("cutaway_rect",Vector4.ZERO if next.cellar else near)
		RenderingServer.global_shader_parameter_set("cutaway_floor",float(next.floor)*STEP)
		RenderingServer.global_shader_parameter_set("cutaway_outer",Vector4((low.x-1)*COLUMN,(low.y-1)*COLUMN,(high.x+2)*COLUMN,(high.y+2)*COLUMN))
		RenderingServer.global_shader_parameter_set("cutaway_ceiling",float(next.ceiling)*STEP-0.001)
		if next.cellar:
			# The terrain in front of the cellar out to where the view ray from
			# its floor meets the ground (depth x 1.4 toward the camera).
			var reach := ceili(float(next.depth)*STEP*1.4/COLUMN)
			RenderingServer.global_shader_parameter_set("cutaway_fade",Vector4(low.x*COLUMN+EDGE,low.y*COLUMN+EDGE,(high.x+2+reach)*COLUMN,(high.y+2+reach)*COLUMN))
			_drop_cut_caps()
		else:
			RenderingServer.global_shader_parameter_set("cutaway_fade",Vector4.ZERO)
			_build_cut_caps(low,high,int(next.floor))
	for chunk: Vector2i in touched: _rebuild_if_resident(chunk)

## True when the housing cutaway hides a world point (cutaway.gdshaderinc
## and _cut_top; the dithered terrain in front of a cellar counts as hidden).
## The rift tool's rays pass through what the player cannot see (A4.5).
func hides(point: Vector3, _structure: bool = false) -> bool:
	if _cut.is_empty(): return false
	var column := TerrainEdits.column_at(point.x,point.z)
	if point.y>float(_cut_top(column))*STEP-0.001: return true
	if not _cut.cellar: return false
	var low: Vector2i = _cut.low
	var high: Vector2i = _cut.high
	var reach := ceili(float(_cut.depth)*STEP*1.4/COLUMN)
	return column.x>=low.x and column.y>=low.y and column.x<=high.x+1+reach and column.y<=high.y+1+reach and point.y>float(_cut.floor)*STEP+1.0


# --- Pieces ---------------------------------------------------------------------

func _piece(root: Node3D, body: StaticBody3D, boxes: Boxes, value: Dictionary, layer: StructureLayer) -> void:
	var column: Vector2i = value.column
	var base := Vector3(column.x*COLUMN,int(value.level)*STEP,column.y*COLUMN)
	# Pieces standing in the cut (above the player's floor) are not drawn;
	# doors and windows clip themselves and keep their collision.
	if not value.kind in ["door","window"] and _clip(value,base)<=0.0: return
	match str(value.kind):
		"door": _door(root,body,boxes,value,base)
		"window": _window(body,boxes,value,base)
		"fence": _fence(body,boxes,value,base,layer)
		"chest": _chest(root,body,value,base)
		"core": _core(root,body,value,base)
		"echo": _echo(root,value,base)
		"stairs": _stairs(body,boxes,value)
		_ when value.kind in StructureLayer.FURNITURE: _furniture(root,body,boxes,value)
		"ladder": _ladder(boxes,value,base)

## Door: slate posts on both wall sides, a plank leaf on a stepped hinge.
func _door(root: Node3D, body: StaticBody3D, boxes: Boxes, value: Dictionary, base: Vector3) -> void:
	var along := int(value.rot)%2==0
	var height := 2.0
	var post := 0.07
	var thick := 0.1
	var mid := COLUMN*0.5
	var shown := minf(height,_clip(value,base))
	for side: float in [0.0,COLUMN-post]:
		if shown<=0.0: break
		var low := base+(Vector3(side,0,mid-thick) if along else Vector3(mid-thick,0,side))
		var high := low+(Vector3(post,shown,thick*2.0) if along else Vector3(thick*2.0,shown,post))
		boxes.box(low,high,"top:cobblestone","side:cobblestone")
	var hinge := Node3D.new()
	hinge.name = "Door"
	hinge.position = base+(Vector3(post,0,mid) if along else Vector3(mid,0,post))
	var leaf := MeshInstance3D.new()
	var leaf_boxes := Boxes.new()
	var width := COLUMN-post*2.0
	var leaf_height := minf(height-0.02,shown)
	if leaf_height>0.0:
		if along: leaf_boxes.box(Vector3(0,0,-thick*0.5),Vector3(width,leaf_height,thick*0.5),"top:"+WOOD,"side:"+WOOD)
		else: leaf_boxes.box(Vector3(-thick*0.5,0,0),Vector3(thick*0.5,leaf_height,width),"top:"+WOOD,"side:"+WOOD)
	if leaf_height>1.06:
		var ring := Vector3(width-0.09,1.0,-thick*0.5-0.02) if along else Vector3(-thick*0.5-0.02,1.0,width-0.09)
		leaf_boxes.box(ring,ring+Vector3(0.04,0.06,0.02) if along else ring+Vector3(0.02,0.06,0.04),"flat:"+BRONZE.to_html(false),"flat:"+BRONZE.to_html(false))
	leaf.mesh = leaf_boxes.commit()
	hinge.add_child(leaf)
	var open: bool = value.data.open
	hinge.rotation.y = (-PI*0.5 if along else PI*0.5) if open else 0.0
	hinge.set_meta("door_id",value.id)
	hinge.set_meta("along",along)
	root.add_child(hinge)
	if not open:
		var low := base+(Vector3(0,0,mid-thick*0.5) if along else Vector3(mid-thick*0.5,0,0))
		_collide(body,low,low+(Vector3(COLUMN,height,thick) if along else Vector3(thick,height,COLUMN)))
	else:
		for side: float in [0.0,COLUMN-post]:
			var low := base+(Vector3(side,0,mid-thick) if along else Vector3(mid-thick,0,side))
			_collide(body,low,low+(Vector3(post,height,thick*2.0) if along else Vector3(thick*2.0,height,post)))

## Window: plank frame and sill around a translucent glass pane.
func _window(body: StaticBody3D, boxes: Boxes, value: Dictionary, base: Vector3) -> void:
	var along := int(value.rot)%2==0
	var height := 3*STEP
	var frame := 0.06
	var depth := 0.16
	var mid := COLUMN*0.5
	var span := func(from: float, to: float, low_y: float, high_y: float, thick: float) -> Array:
		if along: return [base+Vector3(from,low_y,mid-thick*0.5),base+Vector3(to,high_y,mid+thick*0.5)]
		return [base+Vector3(mid-thick*0.5,low_y,from),base+Vector3(mid+thick*0.5,high_y,to)]
	_collide(body,base,base+Vector3(COLUMN,height,COLUMN))
	# In a cut wall the window goes with the wall.
	if _clip(value,base)<height: return
	for part: Array in [span.call(0,COLUMN,0,frame,depth+0.06),span.call(0,COLUMN,height-frame,height,depth),
			span.call(0,frame,0,height,depth),span.call(COLUMN-frame,COLUMN,0,height,depth)]:
		boxes.box(part[0],part[1],"top:"+WOOD,"side:"+WOOD)
	var pane: Array = span.call(frame,COLUMN-frame,frame,height-frame,0.03)
	boxes.box(pane[0],pane[1],"glass","glass")

## Stairs (A4.5, user look B "open wooden stairs"): per 0.5 m column a
## plank tread, a dark riser under its uphill edge and two stepped dark
## stringers along the sides, open underneath. Collision: each tread with
## its stringer depth, so the player walks up the 0.5 m steps (STEP_UP) and
## the space under the stairs stays free.
const TREAD := 0.1
const STRINGER := 0.45
func _stairs(body: StaticBody3D, boxes: Boxes, value: Dictionary) -> void:
	var dir: Vector2i = StructureLayer.DIRS[int(value.rot)%4]
	for column: Vector2i in StructureLayer.piece_footprint(value):
		var span := StructureLayer.piece_span(value,column)
		var top := span.y*STEP
		var floor_y := span.x*STEP
		var low := Vector3(column.x*COLUMN,0,column.y*COLUMN)
		var high := low+Vector3(COLUMN,0,COLUMN)
		var bottom := maxf(floor_y,top-STRINGER)
		var cut := func(a: Vector3, b: Vector3, y0: float, y1: float) -> void:
			boxes.box(Vector3(a.x,y0,a.z),Vector3(b.x,y1,b.z),"top:"+WOOD,"side:"+WOOD)
		var dark := func(a: Vector3, b: Vector3, y0: float, y1: float) -> void:
			boxes.box(Vector3(a.x,y0,a.z),Vector3(b.x,y1,b.z),"top:dark_planks","side:dark_planks")
		var side := Vector3(absf(dir.y),0,absf(dir.x))*0.1
		cut.call(low+side*0.5,high-side*0.5,top-TREAD,top)
		for edge: Array in [[low,low+Vector3(COLUMN,0,COLUMN)-Vector3(absf(dir.y),0,absf(dir.x))*(COLUMN-0.1)],
				[high-Vector3(COLUMN,0,COLUMN)+Vector3(absf(dir.y),0,absf(dir.x))*(COLUMN-0.1),high]]:
			dark.call(edge[0],edge[1],bottom,top-TREAD)
		# The riser under the uphill edge of the tread.
		var uphill := Vector3(dir.x,0,dir.y)
		var riser_low := low+side if uphill.x+uphill.z<0 else low+side+Vector3(maxf(uphill.x,0.0),0,maxf(uphill.z,0.0))*(COLUMN-0.06)
		var riser_high := riser_low+Vector3(0.06 if dir.x!=0 else COLUMN-0.2,0,0.06 if dir.y!=0 else COLUMN-0.2)
		if top-TREAD-0.25>floor_y: dark.call(riser_low,riser_high,maxf(floor_y,top-0.35),top-TREAD)
		_collide(body,Vector3(low.x,bottom,low.z),Vector3(high.x,top,high.z))

## Rope ladder (A4.5, user look L2): two ropes hooked over the edge toward
## DIRS[rot] with plank rungs every 0.32 m; no collision (it is climbed).
func _ladder(boxes: Boxes, value: Dictionary, base: Vector3) -> void:
	var dir: Vector2i = StructureLayer.DIRS[int(value.rot)%4]
	var top := (int(value.level)+int(value.data.rise))*STEP
	var mid := base+Vector3(COLUMN*0.5,0,COLUMN*0.5)+Vector3(dir.x,0,dir.y)*(COLUMN*0.5-0.1)
	var across := Vector3(absf(dir.y),0,absf(dir.x))
	var rope := "flat:9e804f"
	for offset: float in [-0.14,0.14]:
		var at := mid+across*offset
		boxes.box(Vector3(at.x-0.025,base.y+0.05,at.z-0.025),Vector3(at.x+0.025,top+0.08,at.z+0.025),rope,rope)
	var z := 0.3
	while base.y+z<top-0.1:
		var a := mid-across*0.18+Vector3(0,z,0)
		var b := mid+across*0.18+Vector3(0,z+0.07,0)
		boxes.box(Vector3(minf(a.x,b.x)-0.04*absf(dir.x),a.y,minf(a.z,b.z)-0.04*absf(dir.y)),
			Vector3(maxf(a.x,b.x)+0.04*absf(dir.x),b.y,maxf(a.z,b.z)+0.04*absf(dir.y)),"top:"+WOOD,"side:"+WOOD)
		z += 0.32
	# The hook over the edge it hangs from.
	var hook := mid+Vector3(dir.x,0,dir.y)*0.1
	boxes.box(Vector3(hook.x-0.2*across.x-0.06*absf(dir.x),top-0.02,hook.z-0.2*across.z-0.06*absf(dir.y)),
		Vector3(hook.x+0.2*across.x+0.06*absf(dir.x),top+0.08,hook.z+0.2*across.z+0.06*absf(dir.y)),"top:dark_planks","side:dark_planks")

# --- Furniture (A4.5) ------------------------------------------------------------
# Placeholder blocks until the C+ props are built (user 2026-09-28: after the
# queue-4 props merge); the bed already carries look B's colours (dark wood,
# teal blanket, white sheet and pillow, bronze band, rift crystal).

const BED_TEAL := "2c6880"
const SHEET := "d6dae2"
const WARM_LIGHT := Color(1.0,0.72,0.42)
## Real lights at once (user 2026-09-28: the 8 nearest the player).
const LIGHT_BUDGET := 8
const LIGHT_RANGE := 5.0
var _light_nodes: Array[OmniLight3D] = []
var _light_timer := 0.0

## Maps a furniture piece's own frame (across a, along l from its head edge,
## height y above its level, metres) to world space.
func _frame(value: Dictionary) -> Callable:
	var along: Vector2i = StructureLayer.DIRS[int(value.rot)%4]
	var across := Vector2i(-along.y,along.x)
	var anchor: Vector2i = value.column
	var origin := Vector2(anchor)*COLUMN
	if along.x<0 or across.x<0: origin.x += COLUMN
	if along.y<0 or across.y<0: origin.y += COLUMN
	var level := int(value.level)*STEP
	return func(a: float, l: float, y: float) -> Vector3:
		var p := origin+Vector2(across)*a+Vector2(along)*l
		return Vector3(p.x,level+y,p.y)

## An axis-aligned box between two frame points.
static func _fbox(boxes: Boxes, at: Callable, a0: float, l0: float, y0: float, a1: float, l1: float, y1: float, top: String, side: String = "") -> void:
	var p: Vector3 = at.call(a0,l0,y0)
	var q: Vector3 = at.call(a1,l1,y1)
	boxes.box(Vector3(minf(p.x,q.x),minf(p.y,q.y),minf(p.z,q.z)),Vector3(maxf(p.x,q.x),maxf(p.y,q.y),maxf(p.z,q.z)),top,side if not side.is_empty() else top)

func _furniture(root: Node3D, body: StaticBody3D, boxes: Boxes, value: Dictionary) -> void:
	var at := _frame(value)
	var size: Vector2i = StructureLayer.KINDS[value.kind].get("size",Vector2i.ONE)
	var width := size.x*COLUMN
	var length := size.y*COLUMN
	var dark := "top:dark_planks"
	var dark_side := "side:dark_planks"
	var wood := "top:"+WOOD
	var wood_side := "side:"+WOOD
	match str(value.kind):
		"bed":
			for leg: Vector2 in [Vector2(0,0),Vector2(width-0.12,0),Vector2(0,length-0.12),Vector2(width-0.12,length-0.12)]:
				_fbox(boxes,at,leg.x,leg.y,0,leg.x+0.12,leg.y+0.12,0.14,dark,dark_side)
			_fbox(boxes,at,0,0,0.12,width,length,0.25,dark,dark_side)
			_fbox(boxes,at,0.05,0.05,0.25,width-0.05,length-0.05,0.35,"flat:"+SHEET)
			_fbox(boxes,at,0.02,0.55,0.35,width-0.02,length-0.02,0.40,"flat:"+BED_TEAL)
			_fbox(boxes,at,0.02,0.48,0.35,width-0.02,0.62,0.43,"flat:"+SHEET)
			_fbox(boxes,at,0.16,0.08,0.35,width-0.16,0.44,0.46,"flat:"+SHEET)
			# Round headboard in steps, bronze band, rift crystal; low footboard.
			for step: Vector4 in [Vector4(0,width,0,0.66),Vector4(0.08,width-0.08,0.66,0.76),Vector4(0.2,width-0.2,0.76,0.83),Vector4(0.34,width-0.34,0.83,0.87)]:
				_fbox(boxes,at,step.x,-0.04,step.z,step.y,0.06,step.w,dark,dark_side)
			_fbox(boxes,at,0.08,-0.05,0.58,width-0.08,0.07,0.62,"flat:"+BRONZE.to_html(false))
			_fbox(boxes,at,width*0.5-0.05,0.06,0.66,width*0.5+0.05,0.09,0.78,"glow:"+RIFT.to_html(false))
			_fbox(boxes,at,0,length-0.08,0,width,length,0.42,dark,dark_side)
		"table":
			_fbox(boxes,at,0.02,0.02,0.66,width-0.02,length-0.02,0.75,wood,wood_side)
			for leg: Vector2 in [Vector2(0.06,0.06),Vector2(width-0.16,0.06),Vector2(0.06,length-0.16),Vector2(width-0.16,length-0.16)]:
				_fbox(boxes,at,leg.x,leg.y,0,leg.x+0.1,leg.y+0.1,0.66,dark,dark_side)
		"chair":
			_fbox(boxes,at,0.04,0.04,0.42,0.46,0.46,0.5,wood,wood_side)
			for leg: Vector2 in [Vector2(0.05,0.05),Vector2(0.37,0.05),Vector2(0.05,0.37),Vector2(0.37,0.37)]:
				_fbox(boxes,at,leg.x,leg.y,0,leg.x+0.08,leg.y+0.08,0.42,dark,dark_side)
			_fbox(boxes,at,0.05,0.04,0.5,0.45,0.12,1.0,dark,dark_side)
		"shelf","rift_shelf":
			var board := wood if value.kind=="shelf" else dark
			_fbox(boxes,at,0,0,0,width,0.08,1.5,dark,dark_side)
			for side: float in [0.0,width-0.08]: _fbox(boxes,at,side,0,0,side+0.08,0.45,1.5,dark,dark_side)
			for z: float in [0.05,0.5,1.0,1.45]: _fbox(boxes,at,0.08,0.08,z,width-0.08,0.45,z+0.05,board)
			var colours := ["8c3a34","34588c","9c8040","3c6c4c"]
			for i in range(4): _fbox(boxes,at,0.14+0.1*i,0.12,0.55,0.22+0.1*i,0.4,0.85+0.04*(i%2),"flat:"+colours[i])
			if value.kind=="rift_shelf":
				_fbox(boxes,at,0.08,0.43,1.02,width-0.08,0.46,1.06,"glow:"+RIFT.to_html(false))
				_fbox(boxes,at,width*0.5-0.05,0.18,1.05,width*0.5+0.05,0.28,1.3,"glow:"+RIFT.to_html(false))
		"rug":
			_fbox(boxes,at,0.05,0.05,0.005,width-0.05,length-0.05,0.02,"flat:7a3a3a")
			_fbox(boxes,at,0.15,0.15,0.02,width-0.15,length-0.15,0.025,"flat:b8844c")
		"plant":
			_fbox(boxes,at,0.12,0.12,0,0.38,0.38,0.32,"flat:b0643c")
			for leaf: Vector3 in [Vector3(0.1,0.1,0.55),Vector3(0.25,0.3,0.7),Vector3(0.3,0.12,0.6)]:
				_fbox(boxes,at,leaf.x,leaf.y,0.32,leaf.x+0.16,leaf.y+0.14,leaf.z,"flat:4c8a4a")
		"picture":
			_fbox(boxes,at,0.06,0.44,1.15,0.44,0.5,1.75,dark,dark_side)
			_fbox(boxes,at,0.1,0.43,1.2,0.4,0.49,1.7,"flat:c8b890")
		"lamp":
			_fbox(boxes,at,0.2,0.2,0,0.3,0.3,0.3,"flat:"+BRONZE.to_html(false))
			_fbox(boxes,at,0.13,0.13,0.3,0.37,0.37,0.5,"glow:"+Color(1.0,0.78,0.5).to_html(false))
		"lantern":
			_fbox(boxes,at,0.21,0.21,0,0.29,0.29,1.4,dark,dark_side)
			_fbox(boxes,at,0.15,0.15,1.4,0.35,0.35,1.62,"glow:"+Color(1.0,0.74,0.46).to_html(false))
			_fbox(boxes,at,0.13,0.13,1.62,0.37,0.37,1.67,dark,dark_side)
		"crystal_lamp":
			_fbox(boxes,at,0.13,0.13,0,0.37,0.37,0.1,"flat:"+SLATE.to_html(false))
			_fbox(boxes,at,0.2,0.2,0.2,0.3,0.3,0.45,"glow:"+_element_colour(str(value.data.element)).to_html(false))
	var spec: Dictionary = StructureLayer.KINDS[value.kind]
	if spec.solid:
		var p: Vector3 = at.call(0.0,0.0,0.0)
		var q: Vector3 = at.call(width,length,float(spec.height)*STEP)
		_collide(body,Vector3(minf(p.x,q.x),p.y,minf(p.z,q.z)),Vector3(maxf(p.x,q.x),q.y,maxf(p.z,q.z)))
	if value.kind in StructureLayer.LIGHTS: _light(root,value,at)

static func _element_colour(element: String) -> Color:
	return (RiftFx.STYLES.get(element,RiftFx.STYLES[""]) as Dictionary).mid

## A real light for a lamp, lantern or crystal lamp; the budget below keeps
## only the nearest LIGHT_BUDGET switched on.
func _light(root: Node3D, value: Dictionary, at: Callable) -> void:
	var light := OmniLight3D.new()
	light.name = "Light"
	var height := {"lamp":0.45,"lantern":1.5,"crystal_lamp":0.4}[str(value.kind)] as float
	light.position = at.call(0.25,0.25,height)
	light.light_color = _element_colour(str(value.data.element)) if value.kind=="crystal_lamp" else WARM_LIGHT
	light.omni_range = LIGHT_RANGE
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	light.visible = false
	root.add_child(light)
	_light_nodes.append(light)
	_light_timer = 0.0

## Switches on the LIGHT_BUDGET lights nearest the focus; their strength
## follows the night (a faint glow by day).
func _update_lights(delta: float) -> void:
	_light_nodes = _light_nodes.filter(func(node: OmniLight3D) -> bool: return is_instance_valid(node) and node.is_inside_tree())
	_light_timer -= delta
	var strength := lerpf(0.15,1.4,clampf(world.night_factor,0.0,1.0))
	for node: OmniLight3D in _light_nodes: node.light_energy = strength
	if _light_timer>0.0: return
	_light_timer = 0.5
	var focus: Vector3 = world.focus
	var sorted := _light_nodes.duplicate()
	sorted.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return a.global_position.distance_squared_to(focus)<b.global_position.distance_squared_to(focus))
	for index in range(sorted.size()): (sorted[index] as OmniLight3D).visible = index<LIGHT_BUDGET

## Fence: a post per column and two rails toward fenced neighbours.
func _fence(body: StaticBody3D, boxes: Boxes, value: Dictionary, base: Vector3, layer: StructureLayer) -> void:
	var column: Vector2i = value.column
	var centre := base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
	boxes.box(centre-Vector3(0.06,0,0.06),centre+Vector3(0.06,0.8,0.06),"top:"+WOOD,"side:"+WOOD)
	for step: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
		var joined := false
		for other: Dictionary in layer.pieces_at(column+step):
			if other.kind=="fence": joined = true
		if not joined: continue
		var reach := Vector3(step.x,0,step.y)*COLUMN*0.5
		for y: float in [0.32,0.62]:
			var a := centre+Vector3(0,y,0)
			var b := a+reach
			boxes.box(Vector3(minf(a.x,b.x)-0.03,a.y,minf(a.z,b.z)-0.03),Vector3(maxf(a.x,b.x)+0.03,a.y+0.07,maxf(a.z,b.z)+0.03),"top:"+WOOD,"side:"+WOOD)
	_collide(body,base+Vector3(0.1,0,0.1),base+Vector3(COLUMN-0.1,0.8,COLUMN-0.1))

## Chest: planks with bronze bands, a sapphire lock and a lid on a stepped hinge.
func _chest(root: Node3D, body: StaticBody3D, value: Dictionary, base: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Chest"
	node.position = base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
	node.rotation.y = -PI*0.5*int(value.rot)
	var boxes := Boxes.new()
	boxes.box(Vector3(-0.2,0,-0.15),Vector3(0.2,0.28,0.15),"top:"+WOOD,"side:"+WOOD)
	for x: float in [-0.2,0.17]:
		boxes.box(Vector3(x,0,-0.155),Vector3(x+0.03,0.28,0.155),"flat:"+BRONZE.to_html(false),"flat:"+BRONZE.to_html(false))
	var mesh := MeshInstance3D.new()
	mesh.mesh = boxes.commit()
	node.add_child(mesh)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0,0.28,-0.15)
	var lid_boxes := Boxes.new()
	lid_boxes.box(Vector3(-0.205,0,0),Vector3(0.205,0.1,0.305),"top:dark_planks","side:dark_planks")
	lid_boxes.box(Vector3(-0.03,-0.07,0.3),Vector3(0.03,0.02,0.32),"flat:"+SAPPHIRE.to_html(false),"flat:"+BRONZE.to_html(false))
	var lid_mesh := MeshInstance3D.new()
	lid_mesh.mesh = lid_boxes.commit()
	lid.add_child(lid_mesh)
	node.add_child(lid)
	node.set_meta("chest_id",value.id)
	root.add_child(node)
	_collide(body,base+Vector3(0.05,0,0.05),base+Vector3(COLUMN-0.05,0.4,COLUMN-0.05))

## Rift core: octagonal slate plinth (one teal inlay ring per stage) and the
## tool's crystal floating above it (stepped hover).
func _core(root: Node3D, body: StaticBody3D, value: Dictionary, base: Vector3) -> void:
	var centre := base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
	var node := Node3D.new()
	node.name = "Core"
	node.position = centre
	var plinth := MeshInstance3D.new()
	plinth.mesh = _prism_mesh([[0.72,0.0,0.3,SLATE],[0.5,0.3,0.55,SLATE_DARK]])
	node.add_child(plinth)
	for stage in range(int(value.data.stage)):
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh(0.62-stage*0.06,0.3+0.004,0.025)
		ring.material_override = _glow(RIFT)
		node.add_child(ring)
	var crystal := RiftFx.make_focus("")
	crystal.name = "Crystal"
	crystal.scale = Vector3.ONE*1.3
	crystal.position = Vector3(0,1.35,0)
	crystal.set_meta("base_y",1.35)
	node.add_child(crystal)
	_hovering.append(crystal)
	node.set_meta("core_id",value.id)
	root.add_child(node)
	_collide(body,centre-Vector3(0.55,0,0.55),centre+Vector3(0.55,0.55,0.55))

## Matter echo: small material cubes circling a spark over a glowing ring.
func _echo(root: Node3D, value: Dictionary, base: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Echo"
	node.position = base+Vector3(COLUMN*0.5,0,COLUMN*0.5)
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh(0.42,0.02,0.04)
	ring.material_override = _glow(RIFT)
	node.add_child(ring)
	var orbit := Node3D.new()
	orbit.name = "Orbit"
	orbit.set_meta("base_y",0.55)
	orbit.position.y = 0.55
	var ids: Array = (value.data.matter as Dictionary).keys()
	for index in range(mini(ids.size(),6)):
		var cube := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE*0.11
		cube.mesh = box
		cube.material_override = _flat(MaterialRegistry.COLOURS.get(ids[index],Color.GRAY))
		var angle := TAU*index/maxi(1,mini(ids.size(),6))
		cube.position = Vector3(cos(angle)*0.3,0.05*(index%2),sin(angle)*0.3)
		orbit.add_child(cube)
	var spark := RiftFx.make_focus("")
	spark.scale = Vector3.ONE*0.35
	orbit.add_child(spark)
	node.add_child(orbit)
	_hovering.append(orbit)
	node.set_meta("echo_id",value.id)
	root.add_child(node)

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
	stone.mesh = _prism_mesh([[0.11,0.0,0.62,SLATE],[0.07,0.62,0.78,SLATE_DARK]],4)
	float_part.add_child(stone)
	var tip := MeshInstance3D.new()
	tip.mesh = RiftFx.octahedron(0.07,0.12)
	tip.material_override = _glow(RIFT)
	tip.position.y = 0.92
	float_part.add_child(tip)
	node.add_child(float_part)
	var shadow := MeshInstance3D.new()
	shadow.mesh = _ring_mesh(0.1,0.015,0.1)
	shadow.material_override = _flat(Color(0,0,0,0.28),true)
	node.add_child(shadow)
	_hovering.append(float_part)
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
		line.material_override = _line_material()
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
	# [first column, step along the edge, Boxes.SIDES index of the outer side]
	for edge: Array in [[low,Vector2i(1,0),0],[Vector2i(high.x,low.y),Vector2i(0,1),1],[high,Vector2i(-1,0),2],[Vector2i(low.x,high.y),Vector2i(0,-1),3]]:
		var side: Array = Boxes.SIDES[int(edge[2])]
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
	for node: Node3D in _hovering:
		if not is_instance_valid(node): continue
		var phase := int(node.get_meta("phase",0))
		node.position.y = float(node.get_meta("base_y",0.0))+float(HOVER[(frame+phase)%HOVER.size()])*TEXEL*1.5
		if node.name=="Orbit": node.rotation.y = float(frame%24)*TAU/24.0
		elif node.has_node("Orbit"): (node.get_node("Orbit") as Node3D).rotation.y = float(frame%18)*TAU/18.0
	_update_lines()
	_update_preview()
	_update_lights(delta)

var _preview_key := ""
func _update_preview() -> void:
	var key := str(preview_plot)
	if key==_preview_key: return
	_preview_key = key
	if preview_plot.is_empty():
		_preview_line.hide()
		return
	_preview_line.mesh = _plot_line(preview_plot.column,int(preview_plot.half))
	_preview_line.material_override = _line_material(RIFT if preview_plot.ok else Color("f06a5a"))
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
	var sill := hinge.position+(Vector3(COLUMN*0.5,0.03,0) if along else Vector3(0,0.03,COLUMN*0.5))
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE*0.05
	for index in range(4):
		var mote := MeshInstance3D.new()
		mote.mesh = mesh
		mote.material_override = _flat(DUST,true)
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

# --- Meshes and materials -----------------------------------------------------------------

## Stacked octagonal (or `sides`-gon) prisms: [[radius, bottom, top, colour], ...].
static func _prism_mesh(tiers: Array, sides: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier: Array in tiers:
		var radius: float = tier[0]
		var bottom: float = tier[1]
		var top: float = tier[2]
		var colour: Color = tier[3]
		for index in range(sides):
			var a := TAU*(index+0.5)/sides
			var b := TAU*(index+1.5)/sides
			var pa := Vector3(cos(a)*radius,0,sin(a)*radius)
			var pb := Vector3(cos(b)*radius,0,sin(b)*radius)
			var normal := (pa+pb).normalized()
			st.set_color(colour.darkened(0.12))
			st.set_normal(normal)
			for point: Vector3 in [pa+Vector3.UP*bottom,pa+Vector3.UP*top,pb+Vector3.UP*top,pa+Vector3.UP*bottom,pb+Vector3.UP*top,pb+Vector3.UP*bottom]:
				st.add_vertex(point)
			st.set_color(colour.lightened(0.12))
			st.set_normal(Vector3.UP)
			for point: Vector3 in [Vector3(0,top,0),pb+Vector3.UP*top,pa+Vector3.UP*top]:
				st.add_vertex(point)
	var mesh := st.commit()
	mesh.surface_set_material(0,_vertex_colour())
	return mesh

## A flat ring (annulus) at height `y`: outer radius `radius`, `width` wide.
static func _ring_mesh(radius: float, y: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var inner := maxf(0.0,radius-width)
	for index in range(16):
		var a := TAU*index/16.0
		var b := TAU*(index+1)/16.0
		var oa := Vector3(cos(a)*radius,y,sin(a)*radius)
		var ob := Vector3(cos(b)*radius,y,sin(b)*radius)
		var ia := Vector3(cos(a)*inner,y,sin(a)*inner)
		var ib := Vector3(cos(b)*inner,y,sin(b)*inner)
		for point: Vector3 in [oa,ob,ib,oa,ib,ia]: st.add_vertex(point)
	return st.commit()

static func _vertex_colour() -> StandardMaterial3D:
	if _materials.has("vertex"): return _materials.vertex
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.metallic_specular = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["vertex"] = material
	return material

static func _flat(colour: Color, unshaded: bool = false) -> StandardMaterial3D:
	var key := "flat:%s:%s" % [colour.to_html(),unshaded]
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 1.0
	material.metallic_specular = 0.0
	if unshaded: material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if colour.a<1.0: material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material

static func _glow(colour: Color) -> StandardMaterial3D:
	var key := "glow:"+colour.to_html()
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material

static func _line_material(colour: Color = RIFT) -> StandardMaterial3D:
	var key := "line:"+colour.to_html()
	if _materials.has(key): return _materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(colour,0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material

## Surface material by key: "top:<id>"/"side:<id>" (16 px pattern, 0.5 m per
## tile), "glass", "flat:<hex>", "outline".
static func material(key: String) -> Material:
	if _materials.has(key): return _materials[key]
	var result := StandardMaterial3D.new()
	result.roughness = 1.0
	result.metallic_specular = 0.0
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Both sides: the box faces are wound like the terrain walls.
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	if key=="outline":
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		result.albedo_color = NAVY
	elif key=="glass":
		result.albedo_color = Color(0.72,0.9,0.94,0.55)
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		result.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif key.begins_with("flat:"):
		result.albedo_color = Color(key.trim_prefix("flat:"))
	elif key.begins_with("glow:"):
		# Lamp shades and crystals: unshaded, they shine in the dark.
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		result.albedo_color = Color(key.trim_prefix("glow:"))
	elif key.begins_with("ntop:") or key.begins_with("nside:"):
		# Natural plates (A4.5): the terrain pack art at the terrain's scale
		# (tops 256 px over 8 m, sides one tile per 2 m; box UVs are per 0.5 m).
		var top := key.begins_with("ntop:")
		var texture_set := key.get_slice(":",1)
		result.albedo_texture = load(TerrainPresenter.PACK_DIR+texture_set+("_top.png" if top else "_side.png"))
		var scale := StructurePresenter.COLUMN/(TerrainPresenter.TOP_TILE_METRES if top else TerrainPresenter.CELL_METRES)
		result.uv1_scale = Vector3(scale,scale,1.0)
		result.texture_repeat = true
		result.albedo_color = Color.WHITE if top else Color.WHITE.darkened(0.08)
	else:
		var parts := key.split(":")
		var id := parts[1]
		result.albedo_texture = _look_texture(id,parts[0])
		if MaterialLooks.OPACITY.has(id):
			result.albedo_color = Color(1,1,1,float(MaterialLooks.OPACITY[id]))
			result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[key] = result
	return result

## The built-terrain look of a material as a plain texture (pack tiles for
## stone/sand/snow/earth, the 16 px patterns for the rest).
static func _look_texture(id: String, face: String) -> Texture2D:
	var pack: Dictionary = MaterialLooks.PACK_TOPS if face=="top" else MaterialLooks.PACK_SIDES
	if pack.has(id): return load(TerrainPresenter.PACK_DIR+str(pack[id])+("_top.png" if face=="top" else "_side.png"))
	return MaterialLooks.pattern(id,face)

## Box mesh builder: faces grouped per material key, UVs from world
## position (one pattern tile per 0.5 m), plus navy outline strips.
class Boxes:
	const SIDES := [[Vector2i(0,-1),Vector2(0,0),Vector2(1,0)],[Vector2i(1,0),Vector2(1,0),Vector2(1,1)],
		[Vector2i(0,1),Vector2(1,1),Vector2(0,1)],[Vector2i(-1,0),Vector2(0,1),Vector2(0,0)]]
	var surfaces := {}

	func _tool(key: String) -> SurfaceTool:
		if not surfaces.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[key] = st
		return surfaces[key]

	func _quad(key: String, points: Array, normal: Vector3, uvs: Array) -> void:
		var st := _tool(key)
		st.set_normal(normal)
		for index: int in [0,1,2,0,2,3]:
			st.set_uv(uvs[index])
			st.add_vertex(points[index])

	func box(low: Vector3, high: Vector3, top: String, side: String) -> void:
		var tile := 1.0/StructurePresenter.COLUMN
		var c := [Vector3(low.x,low.y,low.z),Vector3(high.x,low.y,low.z),Vector3(high.x,low.y,high.z),Vector3(low.x,low.y,high.z),
			Vector3(low.x,high.y,low.z),Vector3(high.x,high.y,low.z),Vector3(high.x,high.y,high.z),Vector3(low.x,high.y,high.z)]
		var xz := func(p: Vector3) -> Vector2: return Vector2(p.x,p.z)*tile
		var xy := func(p: Vector3) -> Vector2: return Vector2(p.x,-p.y)*tile
		var zy := func(p: Vector3) -> Vector2: return Vector2(p.z,-p.y)*tile
		var top_points := [c[4],c[5],c[6],c[7]]
		_quad(top,top_points,Vector3.UP,top_points.map(xz))
		var bottom_points := [c[0],c[3],c[2],c[1]]
		_quad(side,bottom_points,Vector3.DOWN,bottom_points.map(xz))
		for face: Array in [[[c[0],c[4],c[5],c[1]],Vector3.FORWARD,xy],[[c[2],c[6],c[7],c[3]],Vector3.BACK,xy],
				[[c[3],c[7],c[4],c[0]],Vector3.LEFT,zy],[[c[1],c[5],c[6],c[2]],Vector3.RIGHT,zy]]:
			_quad(side,face[0],face[1],(face[0] as Array).map(face[2]))

	## A flat polygon (convex, fanned from its first point) at height `y`.
	func polygon(key: String, ring: Array[Vector2], y: float, normal: Vector3) -> void:
		var st := _tool(key)
		var tile := 1.0/StructurePresenter.COLUMN
		st.set_normal(normal)
		for index in range(1,ring.size()-1):
			for point: Vector2 in [ring[0],ring[index],ring[index+1]]:
				st.set_uv(point*tile)
				st.add_vertex(Vector3(point.x,y,point.y))

	## An upright face along a-b from `low` to `high`, facing away from `inside`.
	func wall(key: String, a: Vector2, b: Vector2, low: float, high: float, inside: Vector2) -> void:
		if high-low<0.001 or a.distance_to(b)<0.0001: return
		var tile := 1.0/StructurePresenter.COLUMN
		var middle := (a+b)*0.5
		var out := Vector2(b.y-a.y,a.x-b.x).normalized()
		if out.dot(middle-inside)<0.0: out = -out
		var u := func(p: Vector2) -> float: return (p.x+p.y)*tile
		_quad(key,[Vector3(a.x,low,a.y),Vector3(a.x,high,a.y),Vector3(b.x,high,b.y),Vector3(b.x,low,b.y)],Vector3(out.x,0,out.y),
			[Vector2(u.call(a),-low*tile),Vector2(u.call(a),-high*tile),Vector2(u.call(b),-high*tile),Vector2(u.call(b),-low*tile)])

	## A navy strip along a top edge a-b, reaching `width` toward `inside`.
	func strip(a: Vector2, b: Vector2, y: float, width: float, inside: Vector2) -> void:
		var inward := Vector2(b.y-a.y,a.x-b.x).normalized()
		if inward.dot(inside-(a+b)*0.5)<0.0: inward = -inward
		var points := [Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),Vector3(b.x+inward.x*width,y,b.y+inward.y*width),Vector3(a.x+inward.x*width,y,a.y+inward.y*width)]
		_quad("outline",points,Vector3.UP,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])

	## A navy strip along one top edge of the 0.5 m cell whose low corner is `low`.
	func edge(low: Vector3, side: Array, size: float, y: float, width: float) -> void:
		var origin := Vector2(low.x,low.z)
		var a: Vector2 = origin+(side[1] as Vector2)*size
		var b: Vector2 = origin+(side[2] as Vector2)*size
		var inward := Vector2(-(side[0] as Vector2i).x,-(side[0] as Vector2i).y)*width
		var points := [Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),Vector3(b.x+inward.x,y,b.y+inward.y),Vector3(a.x+inward.x,y,a.y+inward.y)]
		_quad("outline",points,Vector3.UP,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])

	func commit() -> ArrayMesh:
		if surfaces.is_empty(): return null
		var mesh := ArrayMesh.new()
		for key: String in surfaces:
			(surfaces[key] as SurfaceTool).commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count()-1,StructurePresenter.material(key))
		return mesh
