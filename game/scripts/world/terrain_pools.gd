class_name TerrainPools
extends RefCounted
## Ponds and puddles of TerracedWorldGenerator (split out 2026-09-29): per
## chunk up to one pond and three puddles from the world's digest, each on
## dry, flat, level ground of one terrace away from streams, their basins and
## banks (where a stream ends, its basin holds the water: TerrainStreams). A
## pool is {x, z (m), radius (m), kind, level (steps), look (ponds), phase
## (Vector3 outline phases)}. Ponds lie in every climate but the ash fields
## (A4.8, user 2026-10-01: a rare oasis in the desert, frozen ponds in the
## snow); puddles not in the desert and the snow. Pure data.

## Radius range (m) per kind.
const SPECS := {"pond":{"min":1.4,"max":3.2},"puddle":{"min":0.4,"max":1.1}}
## Climates without ponds or puddles (the ash fields hold lava, not water),
## and without puddles (dry sand swallows them, snow covers them).
const NO_POOLS := ["ash"]
const NO_PUDDLES := ["desert","snow"]
## Pool rolls per chunk: the first is a pond, the others puddles.
const ROLLS := 4
## Chance of a pond and of a puddle, in the swamp and elsewhere; of a pond
## in the desert (an oasis, rare).
const POND_CHANCE := Vector2(0.45,0.16)
const PUDDLE_CHANCE := Vector2(0.2,0.3)
const OASIS_CHANCE := 0.06
## The ground a pool needs reaches this share of its radius (its lobes stay
## inside), and pools keep SPACING metres between those reaches.
const REACH := 1.3
const SPACING := 0.4
## Distance (m) from the chunk edge beyond the reach.
const EDGE := 0.5
## The outline's lobes: amplitude per harmonic (3, 5, 2 around).
const LOBES := Vector3(0.16,0.09,0.06)
## Digest reads: hex digits per value and their scale.
const HEX_DIGITS := 4
const HEX_SCALE := 65536.0

## Ponds and puddles owned by a chunk.
static func of(generator: TerracedWorldGenerator, coord: ChunkCoord) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not generator.valid() or generator.cave!=null or coord==null or not coord.valid(): return result
	var size := generator.chunk_cells()
	var metres := generator.cell_metres()
	var chunk_m := size*metres
	var field := TerracedWorldGenerator.Field.new(generator)
	for index in range(ROLLS):
		var digest := generator.digest("terrain-pool",coord.key()+"/"+str(index))
		var kind := "pond" if index==0 else "puddle"
		var biome := field.climate(coord.x*size+size/2,coord.y*size+size/2)
		if NO_POOLS.has(biome) or (kind=="puddle" and NO_PUDDLES.has(biome)): continue
		if _read(digest,0)>=_chance(kind,biome): continue
		var spec: Dictionary = SPECS[kind]
		var radius: float = lerpf(spec.min,spec.max,_read(digest,1))
		var margin := radius*REACH+EDGE
		var x: float = coord.x*chunk_m+margin+_read(digest,2)*(chunk_m-2.0*margin)
		var z: float = coord.y*chunk_m+margin+_read(digest,3)*(chunk_m-2.0*margin)
		var level := TerracedWorldGenerator.ANY_LEVEL
		var fits := true
		for gy in range(floori((z-radius*REACH)/metres),floori((z+radius*REACH)/metres)+1):
			for gx in range(floori((x-radius*REACH)/metres),floori((x+radius*REACH)/metres)+1):
				var info := field.cell(gx,gy)
				if info.kind!="ground" or info.has("stream") or field.bank(gx,gy) or (level!=TerracedWorldGenerator.ANY_LEVEL and info.level!=level): fits = false
				level = int(info.level)
		if not fits: continue
		var overlaps := false
		for other: Dictionary in result:
			if Vector2(x-other.x,z-other.z).length()<radius*REACH+float(other.radius)*REACH+SPACING: overlaps = true
		if overlaps: continue
		result.append({"x":x,"z":z,"radius":radius,"kind":kind,"level":level,"look":pond_look(biome) if kind=="pond" else "",
			"phase":Vector3(_read(digest,4),_read(digest,5),_read(digest,6))*TAU})
	return result

## Chance of a pool of `kind` in a chunk of `biome`.
static func _chance(kind: String, biome: String) -> float:
	if kind=="puddle": return PUDDLE_CHANCE.x if biome=="swamp" else PUDDLE_CHANCE.y
	if biome=="desert": return OASIS_CHANCE
	return POND_CHANCE.x if biome=="swamp" else POND_CHANCE.y

## Pond look: murky in the swamp, frozen in the snow, the lakes' clear water
## elsewhere (user 2026-09-29; an oasis in the desert is clear water too).
static func pond_look(biome: String) -> String:
	if biome=="swamp": return "murky"
	return "frozen" if biome=="snow" else "clear"

## Whether a pool is water to wade in (a frozen pond is walked on).
static func open_water(pool: Dictionary) -> bool:
	return str(pool.get("kind",""))=="pond" and str(pool.get("look",""))!="frozen"

## Rounded, lobed pool outline shared by the pool shaders and gameplay:
## negative inside, positive outside (in radius units).
static func distance(pool: Dictionary, x: float, z: float) -> float:
	var offset := Vector2(x-float(pool.x),z-float(pool.z))
	var angle := offset.angle()
	var phase: Vector3 = pool.phase
	var shape := 1.0+LOBES.x*sin(3.0*angle+phase.x)+LOBES.y*sin(5.0*angle+phase.y)+LOBES.z*sin(2.0*angle+phase.z)
	return offset.length()/float(pool.radius)-shape

## Value `index` (0..1) of a digest.
static func _read(digest: String, index: int) -> float:
	return digest.substr(index*HEX_DIGITS,HEX_DIGITS).hex_to_int()/HEX_SCALE
