class_name WorldRemnants
extends RefCounted
## Rift remnants (A3 world finds, alpha-plan §5.1): very very rare, placed
## deterministically per seed and 16 m chunk (never depends on load order).
## Kinds: "shape" (teaches an unknown tool shape), "recipe" (teaches an
## unknown fusion recipe), "cache" (10..30 units of one buildable material).
## A dissolved remnant is gone for good (TerrainEdits removed set).

## About one remnant per this many chunks (≈ 1 per 110 m × 110 m).
const CHUNKS_PER_REMNANT := 48
const KINDS := ["shape","recipe","cache"]
const CACHE_MIN := 10
const CACHE_MAX := 30
const MARGIN := 2.0

## {key, x, z, kind, material, amount, seed} or {} (no remnant in this chunk).
static func candidate(seed: WorldSeed, coord: ChunkCoord) -> Dictionary:
	if seed==null or coord==null: return {}
	var digest := seed.domain_hash("rift-remnant",coord.key())
	var chance := digest.substr(0,7).hex_to_int()/float(0x10000000)
	if chance>=1.0/CHUNKS_PER_REMNANT: return {}
	var span := 16.0-2.0*MARGIN
	var x := coord.x*16.0+MARGIN+digest.substr(7,7).hex_to_int()/float(0x10000000)*span
	var z := coord.y*16.0+MARGIN+digest.substr(14,7).hex_to_int()/float(0x10000000)*span
	var kind: String = KINDS[digest.substr(21,4).hex_to_int()%KINDS.size()]
	var material: String = MaterialRegistry.BUILDABLE[digest.substr(25,4).hex_to_int()%MaterialRegistry.BUILDABLE.size()]
	var amount := CACHE_MIN+digest.substr(29,4).hex_to_int()%(CACHE_MAX-CACHE_MIN+1)
	return {"key":"rift:"+coord.key(),"x":x,"z":z,"kind":kind,"material":material,"amount":amount,
		"seed":digest.substr(33,7).hex_to_int()}
