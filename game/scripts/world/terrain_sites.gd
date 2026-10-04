class_name TerrainSites
extends RefCounted
## Region sites of the terrain (TerrainLandmarks, TerrainDepths; shared since
## A4.8, 2026-10-01): at most one site per region of `region_cells()` cells,
## built once per world by the subclass (`_build`) and memoised behind a
## mutex (streaming workers share it; a cache, not state: the server and
## every client compute the same), the sites reaching into a region, a
## site's hash values and the dry-ground probe. A site is a read-only
## dictionary with at least {kind (NONE: no site), centre (m), reach (m, its
## outline's farthest point)}.

const NONE := 0
## A site's whole outline keeps this far (m) from the world's spawn (the
## world start meshes no tall walls, and a new player starts on open ground).
const SPAWN_CLEAR := 80.0
## Dry-ground probe: a site's centre and DRY_PROBES points round its reach
## lie at least this far (m) above the lakes.
const DRY_METRES := 0.5
const DRY_PROBES := 8
## Hash salts per value of a site are its salt + index * INDEX_SALT.
const INDEX_SALT := 31

var _sites := {}
var _near := {}
var _lock := Mutex.new()

## Cells along a region's side.
func region_cells() -> int:
	return 1

## The site of a region, {kind: NONE} without one.
func _build(_generator: TerracedWorldGenerator, _region: Vector2i) -> Dictionary:
	return {"kind":NONE}

## The site of a region, memoised for the world, read-only.
func site(generator: TerracedWorldGenerator, region: Vector2i) -> Dictionary:
	_lock.lock()
	var cached: Variant = _sites.get(region)
	_lock.unlock()
	if cached!=null: return cached
	var result := _build(generator,region)
	result.make_read_only()
	_lock.lock()
	_sites[region] = result
	_lock.unlock()
	return result

## The sites that reach into a region (its own and its eight neighbours'),
## memoised for the world (under the lock) and in `cache` (a Field's own, so
## the hot path skips the lock).
func near(generator: TerracedWorldGenerator, region: Vector2i, cache: Dictionary) -> Array:
	var own: Variant = cache.get(region)
	if own!=null: return own
	_lock.lock()
	var cached: Variant = _near.get(region)
	_lock.unlock()
	if cached!=null:
		cache[region] = cached
		return cached
	var span := region_cells()*generator.cell_metres()
	var area := Rect2(Vector2(region)*span,Vector2(span,span))
	var result := []
	for dy in range(-1,2):
		for dx in range(-1,2):
			var other := site(generator,region+Vector2i(dx,dy))
			if int(other.kind)!=NONE and area.grow(float(other.reach)).has_point(other.centre): result.append(other)
	result.make_read_only()
	_lock.lock()
	_near[region] = result
	_lock.unlock()
	cache[region] = result
	return result

## The region of a cell.
func region_of(x: int, y: int) -> Vector2i:
	return Vector2i(floori(float(x)/region_cells()),floori(float(y)/region_cells()))

## Deterministic value in [0, 1] of a region and a value index.
static func unit(region: Vector2i, index: int, salt: int) -> float:
	return TerrainStreams.hash01(region,salt+index*INDEX_SALT)

## Whether the ground at `centre` and round it at `reach` (DRY_PROBES
## points) stays dry: lakes nearby would flood a site's foot.
static func dry_round(field: TerracedWorldGenerator.Field, centre: Vector2, reach: float) -> bool:
	var metres := field.owner.cell_metres()
	for i in range(DRY_PROBES+1):
		var probe := centre+(Vector2.ZERO if i==0 else Vector2.from_angle(TAU*i/DRY_PROBES)*reach)
		if field.height(floori(probe.x/metres),floori(probe.y/metres))<TerracedWorldGenerator.WATER_METRES+DRY_METRES: return false
	return true
