class_name TerrainStreamRoute
extends RefCounted
## The way a stream takes (A4.8 part 7, user 2026-10-06: "natural streams",
## courses by the terrain: direct and steep in the mountains, wide bends in
## the lowland, no right angles). Every cell has one way on, a pure function
## of the cell alone: so two streams that come to the same cell run on as
## one (a confluence), whatever chunk asks and in whatever order.
## The way follows a potential: the continuous height (smooth: it leads
## down the slopes and across the terraces), the depth forms cut into it (a
## gorge draws a stream in, a rim turns it away), a slow meander noise (it
## only shows where the ground is nearly level) and a push away from craters
## and sinkholes (the streams go round them). Every step lowers the
## potential, so no way circles. A step never climbs a terrain level,
## except over a low rise the way is known to leave again: up to
## CLIMB_STEPS above the cell, back at or below the cell's level within
## BRIDGE_CELLS (the way on is followed that far). There the stream cuts
## its bed through (TerrainStreams: a trace's bed never rises), so a small
## bump of the ground makes a cut bank and not the end of a stream.
## The direction of the potential's slope is kept by a dither along the
## cell diagonals (a Bresenham line through the lattice, by the cell's
## position alone): a slope at 30 degrees is walked as two cells along and
## one across, not as one long run and one long turn.
## Static functions on a Field (its memo caches); pure data.

## A way may climb this many steps over a rise it leaves again within
## BRIDGE_CELLS cells.
const CLIMB_STEPS := 4
const BRIDGE_CELLS := 8
## Meander noise: height (m) and wave length (m).
const MEANDER_METRES := 0.3
const MEANDER_WAVE := 44.0
const MEANDER_SALT := 0x3ea1
## Craters and sinkholes push the potential up by ROUND_PUSH (m) inside
## their reach, fading out over ROUND_MARGIN (m) beyond it; inside the
## reach itself no stream runs.
const ROUND_PUSH := 1.5
const ROUND_MARGIN := 12.0
## Phase of the dither (a half: the turn of a line lies in its middle).
const DITHER_PHASE := 0.5
## A noise seed is a positive int.
const NOISE_SEED_MASK := 0x7FFFFFF

## The potential (m) of a cell for the streams salted `salt`, memoised in
## the field.
static func potential(field: TerracedWorldGenerator.Field, salt: int, x: int, y: int) -> float:
	var key := Vector2i(x,y)
	var cached: Variant = field.stream_potentials.get(key)
	if cached!=null: return cached
	if field.stream_meander==null:
		field.stream_meander = TerracedWorldGenerator._noise((salt^MEANDER_SALT)&NOISE_SEED_MASK,1.0/MEANDER_WAVE,1)
	var at := TerrainRelief.point(field,x,y)
	var result := TerrainRelief.smooth_parts(field,x,y).x-TerrainRelief.river_cut(field,x,y)+float(field.terrain_level(x,y)-field.base_level(x,y))*TerracedWorldGenerator.STEP_METRES \
		+field.stream_meander.get_noise_2d(at.x,at.y)*MEANDER_METRES+round_share(field,x,y)*ROUND_PUSH
	field.stream_potentials[key] = result
	return result

## How far a cell lies inside the round forms the streams keep out of
## (TerrainDepths.round_share): 1 inside one, 0 from ROUND_MARGIN beyond.
static func round_share(field: TerracedWorldGenerator.Field, x: int, y: int) -> float:
	return field.owner.depth_sites().round_share(field.owner,x,y,field.depth_sites,ROUND_MARGIN)

## Whether a liquid may lie on a cell: out of craters and sinkholes, lava on
## lava ground (TerrainStreams.lava_ground), water off the ash; in a cave by
## its waters' zones (CaveWaters: no craters there to ask).
static func own_ground(field: TerracedWorldGenerator.Field, at: Vector2i, lava: bool) -> bool:
	if field.owner.cave!=null: return field.waters!=null and (field.waters.lava_ground(at) if lava else field.waters.water_ground(at))
	if round_share(field,at.x,at.y)>=1.0: return false
	return TerrainStreams.lava_ground(field,at) if lava else field.climate(at.x,at.y)!=TerrainAsh.BIOME

## The cell a stream at `at` runs on to, or NONE where it ends (a hollow, or
## the end of its ground), memoised in the field (one liquid and one set of
## `blocked` cells per field). `blocked`: cells a trace keeps out of (a
## lake outflow's own lake).
static func next(field: TerracedWorldGenerator.Field, salt: int, at: Vector2i, lava: bool, blocked: Dictionary) -> Vector2i:
	var cached: Variant = field.stream_ways.get(at)
	if cached!=null: return cached
	var own := potential(field,salt,at.x,at.y)
	var slope := Vector2(potential(field,salt,at.x+1,at.y)-potential(field,salt,at.x-1,at.y),
		potential(field,salt,at.x,at.y+1)-potential(field,salt,at.x,at.y-1))
	var sx := -1 if slope.x>0.0 else 1
	var sy := -1 if slope.y>0.0 else 1
	var steep := absf(slope.x)+absf(slope.y)
	var share := absf(slope.x)/steep if steep>0.0 else 0.5
	# The diagonal the cell lies on counts the steps of a line downhill.
	var diagonal := sx*at.x+sy*at.y
	var along_x := floori(float(diagonal+1)*share+DITHER_PHASE)!=floori(float(diagonal)*share+DITHER_PHASE)
	var first := Vector2i(sx,0) if along_x else Vector2i(0,sy)
	var second := Vector2i(0,sy) if along_x else Vector2i(sx,0)
	var best := TerrainStreams.NONE
	for step: Vector2i in [first,second]:
		if best==TerrainStreams.NONE and _open(field,salt,at,own,at+step,lava,blocked): best = at+step
	if best==TerrainStreams.NONE:
		# Downhill is shut: the lower of the two ways back, if one leads down.
		var lowest := own
		for step: Vector2i in [-first,-second]:
			var other := at+step
			if not _open(field,salt,at,lowest,other,lava,blocked): continue
			best = other
			lowest = potential(field,salt,other.x,other.y)
	field.stream_ways[at] = best
	return best

## Whether a stream may step from `from` to `to`: its own ground, below the
## potential `below`, and not up a level but over a rise it leaves again
## (_bridges).
static func _open(field: TerracedWorldGenerator.Field, salt: int, from: Vector2i, below: float, to: Vector2i, lava: bool, blocked: Dictionary) -> bool:
	if blocked.has(to) or potential(field,salt,to.x,to.y)>=below or not own_ground(field,to,lava): return false
	var level := field.terrain_level(from.x,from.y)
	var rise := field.terrain_level(to.x,to.y)-level
	return rise<=0 or (rise<=CLIMB_STEPS and _bridges(field,salt,to,level,lava,blocked))

## Whether the way on from `to` comes back to `level` or below within
## BRIDGE_CELLS cells without rising more than CLIMB_STEPS above it.
static func _bridges(field: TerracedWorldGenerator.Field, salt: int, to: Vector2i, level: int, lava: bool, blocked: Dictionary) -> bool:
	var at := to
	for i in range(BRIDGE_CELLS):
		at = next(field,salt,at,lava,blocked)
		if at==TerrainStreams.NONE: return false
		var other := field.terrain_level(at.x,at.y)
		if other<=level: return true
		if other>level+CLIMB_STEPS: return false
	return false
