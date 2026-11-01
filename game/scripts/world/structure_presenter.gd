class_name StructurePresenter
extends Node3D
## Presentation of the structure layer (A4): pieces and plates of resident
## chunks as low 3D geometry with the 16 px material patterns of built
## terrain (MaterialLooks), a navy top outline, and collision on the
## STRUCTURES layer (walkable, but terrain rays for spawns and props skip
## it); solid pieces sit on a second body that is also on PIECES, which
## mobs collide with. Rift cores float the tool's crystal over a slate
## plinth, their plots are marked by corner pylons and, while the tool shapes or dissolves, a
## glowing boundary line that follows the ground. Motion is stepped (hard
## frames, no interpolation; user 2026-09-27): pylons, crystals and echoes
## hover in whole texels, doors and lids swing in a few steps.
## A4.5: split by responsibility into StructureLooks (palette, materials),
## StructureBoxes (box meshes, collision), PlateLook (plate look B),
## StructurePieces (pieces, furniture, lights) and StructureCutaway (the
## home cutaway).
## A4.8 part 8 (performance rule 7): a chunk is built through the world's
## jobs in bounded steps (StructureChunkBuild) outside the tree, at its first
## residency, after an edit and for a new cut, and comes in whole: its
## visuals and its collision change in one call.

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
## One texel of the 32 px/m world art.
const TEXEL := 1.0/32.0
## Stepped motion: frames per second and the hover offsets (texels) of one loop.
const STEP_FPS := 6.0
const HOVER := [0,1,2,2,1,0,-1,-1]
## The name a chunk's build steps run under in the world's jobs.
const JOB := "structures"
## How far (columns) a structure's look reads beside it: a plate's sides
## read its neighbours' visible spans, and a soft plate's stepped underside
## looks MAX_OVERHANG columns along the plates it joins, each asking its own
## neighbours. An edit rebuilds the chunks within this reach of it.
const LOOK_REACH := StructureAuthority.MAX_OVERHANG+2

var world: GeneratedWorld
## Plot boundary lines are shown while this is true (tool in Shape/Dissolve).
var show_lines := false
## Extra plot preview while placing a core: {column, half, ok} or {}.
var preview_plot := {}
## A build step's slice of the frame (µs; tests take 0: one item a step).
var slice_usec := StructureChunkBuild.SLICE_USEC
## The chunks' roots in the tree: chunk key -> Node3D.
var _chunks := {}
## The builds on their way: chunk key -> StructureChunkBuild.
var _builds := {}
## The newest batch of builds that swap in together (a cut's), or null.
var _batch: StructureChunkBuild.Batch
## The newest door swing of a chunk still playing: chunk key -> serial.
var _swings := {}
var _plots := {}
var _lines := {}
var _preview_line: MeshInstance3D
## Stepped hovering nodes (crystals, pylons, echo orbits).
var hovering: Array[Node3D] = []
var plate_look := PlateLook.new()
var piece_view := StructurePieces.new()
var cutaway: StructureCutaway
## The A4.8 depth view (gorges, craters, sinkholes, dug pits).
var depth_view := DepthCutaway.new()
var _lines_shown := false
var _time := 0.0

func configure(owner_world: GeneratedWorld) -> void:
	world = owner_world
	world.structures_changed.connect(_on_changed)
	plate_look.view = self
	piece_view.view = self
	cutaway = StructureCutaway.new()
	cutaway.name = "Cutaway"
	cutaway.view = self
	add_child(cutaway)
	depth_view.authority = world.authority
	depth_view.cave = world.cave!=null
	depth_view.layout = world.cave
	_preview_line = MeshInstance3D.new()
	_preview_line.name = "PlotPreview"
	_preview_line.material_override = StructureLooks.line_material()
	_preview_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_preview_line)

## A chunk is admitted (GeneratedWorld._admit): its structures build beside
## its terrain's stages, and it is walkable (resident) only once they are in
## (building; Codex 2026-10-23: floors and walls of a chunk streamed in were
## missing for the frames between).
func admit(chunk: Vector2i, key: String) -> void:
	# One that arrives while a new cut waits for its chunks joins them: it
	# builds to that cut and comes in with it (Codex 2026-10-23).
	var waiting := _batch!=null and _batch.open and _batch.chunks.has(chunk)
	_request(chunk,key,false,_batch if waiting else null)

## True while a build of the chunk is on its way.
func building(key: String) -> bool:
	return _builds.has(key)

## A chunk leaves (GeneratedWorld._detach, also before its terrain came in):
## its build on its way and its root go.
func evicted(key: String) -> void:
	var build: StructureChunkBuild = _builds.get(key)
	if build!=null:
		_discard(build)
		_leave(build)
	_drop_shown(key)

## Rebuilds every resident chunk and every plot (after "load last save"):
## a chunk the save gives structures may have held none before.
func rebuild_all() -> void:
	for key: String in world.terrain.keys():
		var coord := ChunkStreamingPlan._coord_from_key(key,ChunkRuntimeCoordinator.WORLD)
		_request(Vector2i(coord.x,coord.y),key,true)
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
			# A build of the chunk on its way may hold the door as it was: it
			# is built again (in its batch). Every build of the chunk is held
			# back until the swing has played (_request), so neither the old
			# door nor the end of the swing jumps in.
			var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y))
			# Only the newest swing of a chunk lets go (two doors, or one swung
			# twice, within a swing).
			var serial := int(_swings.get(key,0))+1
			_swings[key] = serial
			if _builds.has(key): _request(chunk,key,true)
			get_tree().create_timer(SWING_SECONDS+0.02).timeout.connect(_swung.bind(chunk,serial))
			return
	for chunk: Vector2i in _reach(result): rebuild_if_resident(chunk)
	_rebuild_plots()

## The chunks a structures_changed result reaches, in build order: each
## chunk within LOOK_REACH columns of a column it touched, and the 3 x 3
## round a whole chunk an undo names; the touched chunks come last, so they
## build first (an edit's job goes before the waiting ones, the newest first).
func _reach(result: Dictionary) -> Array[Vector2i]:
	var touched := {}
	var near := {}
	for column: Vector2i in world.structures.touched_columns(result,true):
		touched[StructureLayer.chunk_of(column)] = true
		# LOOK_REACH is less than a chunk: the corners of the reach's square
		# lie in every chunk it overlaps.
		for corner: Vector2i in [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
			near[StructureLayer.chunk_of(column+corner*LOOK_REACH)] = true
	for whole: Vector2i in result.get("chunks",[]):
		touched[whole] = true
		for dy in range(-1,2):
			for dx in range(-1,2): near[whole+Vector2i(dx,dy)] = true
	var order: Array[Vector2i] = []
	for chunk: Vector2i in near:
		if not touched.has(chunk): order.append(chunk)
	for chunk: Vector2i in touched: order.append(chunk)
	return order

## Rebuilds a resident chunk, or one whose first build is on its way,
## before the jobs that wait (an edit, a cut, a door's swing); `batch` swaps
## it in with others.
func rebuild_if_resident(chunk: Vector2i, batch: StructureChunkBuild.Batch = null) -> void:
	var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y))
	if world.terrain.has(key) or _builds.has(key): _request(chunk,key,true,batch)

## Rebuilds `chunks` and swaps them in together, then calls `apply` (a new
## cut: its chunks and its globals change in one frame). A batch still open
## is closed and its chunks join this one: what it would have swapped in is
## built again.
func rebuild_together(chunks: Array[Vector2i], apply: Callable) -> void:
	var all := {}
	for chunk: Vector2i in chunks: all[chunk] = true
	for chunk: Vector2i in cancel_together(): all[chunk] = true
	var batch := StructureChunkBuild.Batch.new()
	batch.apply = apply
	batch.chunks.assign(all.keys())
	_batch = batch
	for chunk: Vector2i in batch.chunks: rebuild_if_resident(chunk,batch)
	if batch.pending==0: _finish(batch)

## Closes the batch still open (a newer cut): its `apply` never runs and
## what it holds built is built again (for the cut it was built to is gone;
## a chunk not resident yet must not be left without a build). Returns its
## chunks, which the caller rebuilds.
func cancel_together() -> Array[Vector2i]:
	var chunks: Array[Vector2i] = []
	if _batch==null or not _batch.open: return chunks
	_batch.open = false
	chunks = _batch.chunks
	for build: StructureChunkBuild in _builds.values():
		if build.batch==_batch and build.parked: _request(build.chunk,build.key,true)
	return chunks

## Starts the build of a chunk (`first`: before the waiting jobs); a build
## of it on its way is discarded, and the new one takes its place in its
## batch unless `batch` names one. While a door of the chunk swings it is
## held back (_swung; Codex 2026-10-23).
func _request(chunk: Vector2i, key: String, first: bool, batch: StructureChunkBuild.Batch = null) -> void:
	var inherited := false
	var old: StructureChunkBuild = _builds.get(key)
	if old!=null:
		_discard(old)
		if old.batch!=null and old.batch.open and (batch==null or batch==old.batch):
			inherited = true
			batch = old.batch
			if old.parked: batch.pending += 1
		else: _leave(old)
	var build := StructureChunkBuild.create(self,chunk,key,batch)
	build.held = _swings.has(key)
	_builds[key] = build
	if batch!=null and not inherited: batch.pending += 1
	world.queue_job(JOB,key,_step.bind(build),first)

## One bounded step of a build; the next goes before the waiting jobs, so a
## build on its way finishes first. A finished build swaps in, or waits for
## its batch or a door's swing.
func _step(build: StructureChunkBuild) -> void:
	if _builds.get(build.key)!=build: return
	if not build.step(slice_usec):
		world.queue_job(JOB,build.key,_step.bind(build),true)
		return
	if not build.held: _complete(build)

func _complete(build: StructureChunkBuild) -> void:
	if build.batch!=null and build.batch.open:
		build.parked = true
		build.batch.pending -= 1
		if build.batch.pending==0: _finish(build.batch)
		return
	_builds.erase(build.key)
	_swap(build)

## A door's swing `serial` has played: unless a newer swing of the chunk
## plays on, a build held back for it comes in (or goes on and comes in when
## done); without one the chunk is built again, its collision following the
## door.
func _swung(chunk: Vector2i, serial: int) -> void:
	var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y))
	if int(_swings.get(key,0))!=serial: return
	_swings.erase(key)
	var build: StructureChunkBuild = _builds.get(key)
	if build==null:
		rebuild_if_resident(chunk)
		return
	if not build.held: return
	build.held = false
	if build.done(): _complete(build)

## A batch's last build is done: all of them swap in, then its `apply`.
func _finish(batch: StructureChunkBuild.Batch) -> void:
	batch.open = false
	for build: StructureChunkBuild in _builds.values():
		if build.batch==batch and build.parked:
			_builds.erase(build.key)
			_swap(build)
	batch.apply.call()

## A build leaves its batch unfinished (evicted, or discarded for another
## batch's build): the batch waits for it no longer.
func _leave(build: StructureChunkBuild) -> void:
	var batch := build.batch
	if batch==null or not batch.open: return
	if not build.parked: batch.pending -= 1
	if batch.pending==0: _finish(batch)

## Frees a build on its way and what hovers in it.
func _discard(build: StructureChunkBuild) -> void:
	if _builds.get(build.key)==build: _builds.erase(build.key)
	if build.root!=null and is_instance_valid(build.root):
		_forget_hovering(build.root)
		build.root.free()
	build.root = null

## A finished build comes in: the chunk's old root leaves the tree and the
## new one enters it in this call, so its visuals and collision change
## together (and the old lamps leave the light budget at once).
func _swap(build: StructureChunkBuild) -> void:
	_drop_shown(build.key)
	var root := build.root
	build.root = null
	if build.empty():
		root.free()
		return
	add_child(root)
	_chunks[build.key] = root
	piece_view.lights_moved()

## Rebuilds the caps over a shown chunk in this call: the terrain swapped
## new ground in under the cut (StructureCutaway.ground_swapped), and the
## caps change with its mesh. A root keeps to the cut it was built to; a
## chunk without one takes `area`, the cut shown.
func recap(chunk: Vector2i, area: Dictionary) -> void:
	var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(chunk.x,chunk.y))
	# A build on its way that read the old ground for its caps is built
	# again (in its batch; Codex 2026-10-23).
	var going: StructureChunkBuild = _builds.get(key)
	if going!=null and going.read_caps(): _request(chunk,key,true)
	if not world.terrain.has(key): return
	var root: Node3D = _chunks.get(key)
	var own: Dictionary = root.get_meta(StructureChunkBuild.CUT_META,area) if root!=null else area
	var mesh := cutaway.caps_mesh(own,chunk)
	if root!=null and root.has_node(StructureChunkBuild.CAPS_NODE):
		var old := root.get_node(StructureChunkBuild.CAPS_NODE)
		root.remove_child(old)
		old.queue_free()
	if mesh==null: return
	if root==null:
		root = new_root(chunk,key)
		root.set_meta(StructureChunkBuild.CUT_META,own)
		add_child(root)
		_chunks[key] = root
	var caps := MeshInstance3D.new()
	caps.name = StructureChunkBuild.CAPS_NODE
	caps.mesh = mesh
	root.add_child(caps)

func _drop_shown(key: String) -> void:
	if not _chunks.has(key): return
	var node: Node3D = _chunks[key]
	_chunks.erase(key)
	_forget_hovering(node)
	remove_child(node)
	node.queue_free()

func _forget_hovering(root: Node) -> void:
	hovering = hovering.filter(func(node: Node3D) -> bool: return is_instance_valid(node) and not root.is_ancestor_of(node))

func _notification(what: int) -> void:
	# Builds on their way hold roots outside the tree.
	if what!=NOTIFICATION_PREDELETE: return
	for build: StructureChunkBuild in _builds.values():
		if build.root!=null and is_instance_valid(build.root): build.root.free()
	_builds.clear()

## A chunk's root, outside the tree: its name and its chunk.
static func new_root(chunk: Vector2i, key: String) -> Node3D:
	var root := Node3D.new()
	root.name = "S_"+key.replace(",","_").replace("-","n")
	root.set_meta("chunk",chunk)
	return root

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
	# The pylon goes with the cuts as one by its foot on the ground.
	CutawayPieces.follow(node)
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
	# The glowing blocks pulse in hard steps; their lights with them.
	piece_view.update_lights(delta,StructureLooks.pulse(float(Time.get_ticks_msec())/1000.0))

## The plot outline shown (a copy of `preview_plot`, compared by content each
## frame: no key string built, package 8 H6); null before the first.
var _preview_shown: Variant = null
func _update_preview() -> void:
	if _preview_shown is Dictionary and preview_plot==_preview_shown: return
	_preview_shown = preview_plot.duplicate()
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
