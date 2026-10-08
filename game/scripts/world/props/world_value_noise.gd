class_name WorldValueNoise
extends RefCounted
## Smooth value noise of a world: lattice values drawn from the world seed's
## hash of a domain (one per octave and lattice point), blended with
## smoothstep. Pure in the seed, so every chunk reads the same field
## (WorldGroves' stands, WorldWaterPlants' grown stretches).

var _seed: WorldSeed
var _domain: String
## Lattice values already drawn: "octave:i,j" -> value in [0, 1).
var _lattice := {}

static func create(seed: WorldSeed, domain: String) -> WorldValueNoise:
	if seed==null or domain.is_empty(): return null
	var noise := WorldValueNoise.new()
	noise._seed = seed
	noise._domain = domain
	return noise

## One octave at (u, v) in lattice units, in [0, 1).
func at(u: float, v: float, octave: int) -> float:
	var i := floori(u)
	var j := floori(v)
	var fu := smooth(u-i)
	var fv := smooth(v-j)
	var top := lerpf(value(octave,i,j),value(octave,i+1,j),fu)
	var low := lerpf(value(octave,i,j+1),value(octave,i+1,j+1),fu)
	return lerpf(top,low,fv)

static func smooth(t: float) -> float:
	return t*t*(3.0-2.0*t)

## The lattice value of an octave at (i, j).
func value(octave: int, i: int, j: int) -> float:
	var key := str(octave)+":"+str(i)+","+str(j)
	if not _lattice.has(key):
		_lattice[key] = WorldPropScatter.roll_at(_seed.domain_hash(_domain,key),0)/float(WorldPropScatter.ROLL_SCALE)
	return _lattice[key]
