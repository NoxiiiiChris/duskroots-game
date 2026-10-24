class_name TerrainEdgeHeights
extends RefCounted
## The ground's heights for the edge cues' foot shadow (W3, the user's pick
## of 2026-10-23; terrain_edge_cues.gdshaderinc): each resident chunk's
## floor (its tops, hollow floors below them included) rasterised on a
## worker into CHUNK_TEXELS x CHUNK_TEXELS levels, the highest over each
## texel's centre as level + LEVEL_BIAS (0: none, read as the lowest level).
## The chunks lie in one map wrapped round the world, the global
## `terrain_edge_heights`: a chunk's square sits at its coordinate modulo
## SLOTS, so the map never moves with the player. SLOTS exceeds the resident
## span (ChunkRuntimeCoordinator unload_radius * 2 + 1 chunks), so no two
## resident chunks share a square.
##
## One per GeneratedWorld (its TerrainShadowField holds it and calls collect
## each frame): it finds new, swapped and evicted chunks itself by their
## mesh data, so no build or edit path has to call it. The map is this
## device's picture only, never world state; it shows the world that
## collected last while not parked (a cave, then the overworld again). Main
## thread only, besides the workers' rasterising.

const TEXELS := 8
const CHUNK_TEXELS := 128
const SLOTS := 8
const LEVEL_BIAS := TerrainPresenter.LEVEL_BIAS
const STEP := TerrainContourMesher.STEP
const LEVEL_MAX := 255
const TRIANGLE := 3
## Cells along a chunk (TerrainPresenter._origin counts in cells).
const CHUNK_CELLS := 8
## The globals the cue include reads (project.godot shader_globals).
const MAP := &"terrain_edge_heights"
const MAP_TEXELS := &"terrain_edge_texels"

var world: GeneratedWorld
## Chunk key -> {task, out, data}: the levels of that mesh data being rasterised.
var _tasks := {}
## Chunk key -> {data, coord, heights}: the levels of the chunk's mesh data.
var _chunks := {}

## The wrapped map and who painted it last (a WeakRef: a field or a tool).
static var _image: Image
static var _texture: ImageTexture
static var _painter: WeakRef
## Map square -> chunk key painted there.
static var _owners := {}
static var _dirty := false

func _init(owner: GeneratedWorld) -> void:
	world = owner

## Each frame: takes finished levels, starts the levels of new or swapped
## chunks, forgets evicted ones, and paints the map while the world is shown.
func collect() -> void:
	step(world.terrain,world.parked)

## `collect` on a chunk table (key -> body with "mesh_data"); `parked`
## keeps the map as another world painted it.
func step(terrain: Dictionary, parked: bool) -> void:
	var painting: bool = not parked and _painter!=null and _painter.get_ref()==self
	for key: String in _tasks.keys():
		var job: Dictionary = _tasks[key]
		if not WorkerThreadPool.is_task_completed(job.task): continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_tasks.erase(key)
		var body: Node = terrain.get(key)
		if body==null or not is_same(body.get_meta("mesh_data",{}),job.data): continue
		_chunks[key] = {"data":job.data,"coord":chunk_of(key),"heights":job.out.heights}
		if painting: _paint(key,_chunks[key].coord,job.out.heights)
	for key: String in terrain:
		var data: Dictionary = (terrain[key] as Node).get_meta("mesh_data",{})
		if data.is_empty(): continue
		if _chunks.has(key) and is_same(_chunks[key].data,data): continue
		# A worker on older data finishes first (its levels are dropped above).
		if _tasks.has(key): continue
		_start(key,data)
	for key: String in _chunks.keys():
		if terrain.has(key): continue
		if painting: _clear(key,_chunks[key].coord)
		_chunks.erase(key)
	if parked: return
	if not painting:
		_repaint()
		for key: String in _chunks: _paint(key,_chunks[key].coord,_chunks[key].heights)
		_painter = weakref(self)
	_flush()

## Waits for the workers (the world leaves the tree).
func shut() -> void:
	for key: String in _tasks: WorkerThreadPool.wait_for_task_completion(_tasks[key].task)
	_tasks.clear()

func _start(key: String, data: Dictionary) -> void:
	var out := {}
	# The worker gets what it reads, never `data` itself (the main thread
	# lets its merged copy go, TerrainMeshData): the pieces, else the floor.
	var pieces: Dictionary = data.get("pieces",{})
	var faces: PackedVector3Array = data.get("floor",PackedVector3Array()) if pieces.is_empty() else PackedVector3Array()
	var origin := Vector2(chunk_of(key))*ChunkRuntimeCoordinator.CHUNK_METRES
	_tasks[key] = {"out":out,"data":data,"task":WorkerThreadPool.add_task(_levels.bind(pieces,faces,origin,out))}

## Worker: the levels of a chunk at `origin` (m) from its pieces' floors, or
## from `faces` when it has no pieces.
static func _levels(pieces: Dictionary, faces: PackedVector3Array, origin: Vector2, out: Dictionary) -> void:
	out["heights"] = levels_of(pieces,faces,origin)

## A chunk's levels (CHUNK_TEXELS squared) at `origin` (m): every piece's
## floor, or `faces` when `pieces` is empty.
static func levels_of(pieces: Dictionary, faces: PackedVector3Array, origin: Vector2) -> PackedByteArray:
	var heights := PackedByteArray()
	heights.resize(CHUNK_TEXELS*CHUNK_TEXELS)
	if pieces.is_empty(): rasterize(faces,heights,CHUNK_TEXELS,origin)
	for piece: Dictionary in pieces.values(): rasterize(piece.get("floor",PackedVector3Array()),heights,CHUNK_TEXELS,origin)
	return heights

## The chunk coordinate of a chunk key ("<space>/x,y").
static func chunk_of(key: String) -> Vector2i:
	return TerrainPresenter._origin(key)/CHUNK_CELLS

## Writes the triangles of `faces` (flat floors, world metres; a floor's
## level is its height in STEP) into `heights`, `width` texels a row from
## `origin` (m), keeping each texel's highest. A texel counts when its centre
## lies inside a triangle or on its edge.
static func rasterize(faces: PackedVector3Array, heights: PackedByteArray, width: int, origin: Vector2) -> void:
	var rows := heights.size()/width
	for i in range(0,faces.size()-TRIANGLE+1,TRIANGLE):
		var a := (Vector2(faces[i].x,faces[i].z)-origin)*TEXELS
		var b := (Vector2(faces[i+1].x,faces[i+1].z)-origin)*TEXELS
		var c := (Vector2(faces[i+2].x,faces[i+2].z)-origin)*TEXELS
		var value := clampi(roundi((faces[i].y+faces[i+1].y+faces[i+2].y)/(TRIANGLE*STEP))+LEVEL_BIAS,0,LEVEL_MAX)
		var first := maxi(0,ceili(minf(a.y,minf(b.y,c.y))-0.5))
		var last := mini(rows-1,floori(maxf(a.y,maxf(b.y,c.y))-0.5))
		for row in range(first,last+1):
			var y := row+0.5
			var span := _span(a,b,y,_span(b,c,y,_span(c,a,y,Vector2(INF,-INF))))
			var at := row*width
			for column in range(maxi(0,ceili(span.x-0.5)),mini(width-1,floori(span.y-0.5))+1):
				if heights[at+column]<value: heights[at+column] = value

## `span` (lowest, highest x) widened by where the edge p-q crosses row `y`.
static func _span(p: Vector2, q: Vector2, y: float, span: Vector2) -> Vector2:
	if (p.y<y and q.y<y) or (p.y>y and q.y>y): return span
	if is_equal_approx(p.y,q.y): return Vector2(minf(span.x,minf(p.x,q.x)),maxf(span.y,maxf(p.x,q.x)))
	var x := p.x+(y-p.y)/(q.y-p.y)*(q.x-p.x)
	return Vector2(minf(span.x,x),maxf(span.y,x))

## Shows only `chunks` (chunk coordinate -> levels_of) for a tool that
## builds its ground without a world (a stage); `painter` holds the map
## until a world collects again.
static func show(painter: Object, chunks: Dictionary) -> void:
	_repaint()
	for coord: Vector2i in chunks: _paint(str(coord),coord,chunks[coord])
	_painter = weakref(painter)
	_flush()

## The map's square of chunk `coord` (in texels).
static func square_of(coord: Vector2i) -> Vector2i:
	return Vector2i(posmod(coord.x,SLOTS),posmod(coord.y,SLOTS))*CHUNK_TEXELS

## The map as painted (tests).
static func image() -> Image:
	return _image

static func _repaint() -> void:
	if _image==null: _image = Image.create(SLOTS*CHUNK_TEXELS,SLOTS*CHUNK_TEXELS,false,Image.FORMAT_R8)
	else: _image.fill(Color.BLACK)
	_owners.clear()
	_dirty = true

static func _paint(key: String, coord: Vector2i, heights: PackedByteArray) -> void:
	if _image==null: _repaint()
	var chunk := Image.create_from_data(CHUNK_TEXELS,CHUNK_TEXELS,false,Image.FORMAT_R8,heights)
	var square := square_of(coord)
	_image.blit_rect(chunk,Rect2i(0,0,CHUNK_TEXELS,CHUNK_TEXELS),square)
	_owners[square] = key
	_dirty = true

## Clears chunk `key`'s square unless another chunk painted it since.
static func _clear(key: String, coord: Vector2i) -> void:
	var square := square_of(coord)
	if _image==null or _owners.get(square)!=key: return
	_image.fill_rect(Rect2i(square,Vector2i.ONE*CHUNK_TEXELS),Color.BLACK)
	_owners.erase(square)
	_dirty = true

## Sends the map to the graphics chip when it changed (once a frame at most).
static func _flush() -> void:
	if not _dirty: return
	_dirty = false
	if _texture!=null:
		_texture.update(_image)
		return
	_texture = ImageTexture.create_from_image(_image)
	RenderingServer.global_shader_parameter_set(MAP,_texture)
	RenderingServer.global_shader_parameter_set(MAP_TEXELS,float(TEXELS))
