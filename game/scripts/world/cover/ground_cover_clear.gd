class_name GroundCoverClear
extends RefCounted
## Where the standing ground cover keeps clear (A4.7, user 2026-09-30):
## the tops' bare ground (TerrainBare patches and the eroded band along real
## edges), the ponds and puddles, and the ground a tuft's sprite would hide
## in front of them. A prop's tussock (stand and rim) grows there all the
## same, except inside a pool (user 2026-09-29, binding). Split out of
## GroundCover; static helpers on its per-quadrant data.

## A tuft of height h hides h over the ground's screen squash behind it
## (on its far side, screen up), read at POOL_VIEW_SAMPLES points.
const POOL_VIEW := 1.0/TerrainTexel.SQUASH
const POOL_VIEW_SAMPLES := 3
## A pool's outline reaches at most this many radii from its centre
## (TerrainPools.distance: 1 + 0.16 + 0.09 + 0.06).
const POOL_LOBES := 1.31
const CELL := TerrainPresenter.CELL_METRES

## The presentation's own view of untouched ground (real edges), per world
## generator: independent of the edit authority, a cache like the tile
## masks.
static var _natural: TerrainNaturalField
static var _natural_lock := Mutex.new()

## Per 2 m cell of the area (laid out as GroundCover's ground cells):
## [biome, whether a real edge can lie within its bare band] for biomes with
## bare ground, else null.
static func bare_cells(world: GeneratedWorld, origin: Vector2, size: float) -> Array:
	var count := int(ceilf(size/CELL))
	var result: Array = []
	for j in range(count):
		for i in range(count):
			var x := origin.x+(i+0.5)*CELL
			var z := origin.y+(j+0.5)*CELL
			var cell := world.cell_at(x,z)
			var biome := str(cell.get("biome",""))
			if not TerrainBare.OF.has(biome):
				result.append(null)
				continue
			var level := int(cell.get("level",0))
			var edge := false
			for dy in range(-1,2):
				for dx in range(-1,2):
					edge = edge or int(world.cell_at(x+dx*CELL,z+dy*CELL).get("level",level))<=level-TerrainBare.REAL_EDGE_STEPS
			result.append([biome,edge])
	return result

## True where the tops draw bare ground at (x, z) (TerrainBare: patches and
## the band along real edges; user 2026-09-30: no cover on bare earth);
## `cell` its entry of bare_cells.
static func shows_bare(world: GeneratedWorld, cell: Variant, x: float, z: float) -> bool:
	return bare(natural_of(world),cell,x,z)

## shows_bare on the world's natural field (natural_of), from any thread: the
## field fills caches while it reads, so one reader at a time.
static func bare(natural: TerrainNaturalField, cell: Variant, x: float, z: float) -> bool:
	if cell==null: return false
	if TerrainBare.bare_at(cell[0],x,z): return true
	if not cell[1] or not TerrainBare.band_open(x,z): return false
	_natural_lock.lock()
	var edge := natural.real_edge(Vector2(x,z))
	_natural_lock.unlock()
	return TerrainBare.in_band(x,z,edge)

## The pools that reach into the area or within `view` metres of it (a tuft
## there may hide them), from every resident chunk that close: a pool lies
## inside its own chunk (TerrainPools).
static func pools_near(world: GeneratedWorld, origin: Vector2, size: float, view: float) -> Array:
	var result: Array = []
	var area := Rect2(origin,Vector2(size,size))
	var widest := 0.0
	for spec: Dictionary in TerrainPools.SPECS.values(): widest = maxf(widest,float(spec.max))
	var reach := area.grow(widest*POOL_LOBES+GroundCover.POOL_MARGIN+view)
	var first := ChunkRuntimeCoordinator.coord_for_position(Vector3(reach.position.x,0.0,reach.position.y))
	var last := ChunkRuntimeCoordinator.coord_for_position(Vector3(reach.end.x,0.0,reach.end.y))
	for cy in range(first.y,last.y+1):
		for cx in range(first.x,last.x+1):
			var key := ChunkRuntimeCoordinator.key_for(ChunkCoord.create(cx,cy))
			if not world.terrain.has(key): continue
			for pool: Dictionary in (world.terrain[key] as Node).get_meta("pools",[]):
				if area.grow(float(pool.radius)*POOL_LOBES+GroundCover.POOL_MARGIN+view).has_point(Vector2(float(pool.x),float(pool.z))): result.append(pool)
	return result

## The ground a tuft of `height` (m) hides behind it (screen up).
static func hidden(height: float) -> Vector3:
	return CardinalFacing.screen_to_world(Vector2.UP)*height*POOL_VIEW

## Whether a tuft at (x, z) stands in a pool or hides one behind it
## (`hidden`: the ground its sprite covers).
static func hides_pool(pools: Array, x: float, z: float, hidden_ground: Vector3) -> bool:
	if pools.is_empty(): return false
	for k in range(POOL_VIEW_SAMPLES+1):
		var share := float(k)/float(POOL_VIEW_SAMPLES)
		if in_pool(pools,x+hidden_ground.x*share,z+hidden_ground.z*share): return true
	return false

## True inside a pool's rounded outline (plus GroundCover.POOL_MARGIN).
static func in_pool(pools: Array, x: float, z: float) -> bool:
	for pool: Dictionary in pools:
		if TerrainPools.distance(pool,x,z)*float(pool.radius)<GroundCover.POOL_MARGIN: return true
	return false

## The natural field of the world's generator (main thread; read it through
## bare()).
static func natural_of(world: GeneratedWorld) -> TerrainNaturalField:
	var generator: TerracedWorldGenerator = world.runtime.generator
	if _natural==null or _natural.generator!=generator: _natural = TerrainNaturalField.create(generator)
	return _natural
