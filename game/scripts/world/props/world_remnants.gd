class_name WorldRemnants
extends RefCounted
## Rift remnants (A3 world finds, alpha-plan §5.1): very very rare, placed
## deterministically per seed and 16 m chunk (never depends on load order).
## Kinds: "shape" (teaches an unknown tool shape), "recipe" (teaches an
## unknown fusion recipe), "cache" (10..30 units of one buildable material).
## A dissolved remnant is gone for good (TerrainEdits removed set).
## Ancient teaser (alpha-plan §14.3, user 2026-09-26): a remnant carries the
## signature of the terrestrial Ancient of its biome (BIOME_FORCE). Trace
## sites (giant root, footprint, spiral stone, ember vent, frozen shard,
## meteorite) are placed even more rarely; they only appear once their
## Blender-pipeline art exists in the prop catalogue ("trace_<kind>").

## About one remnant per this many chunks (≈ 1 per 110 m × 110 m).
const CHUNKS_PER_REMNANT := 48
## A4.5 shape splinters (user 2026-09-28): one remnant in SPLINTER_SHARE also
## holds a furniture splinter (while a special piece is unknown), and rare
## splinter finds of their own lie in the world.
const SPLINTER_SHARE := 4
const CHUNKS_PER_SPLINTER := 96
const KINDS := ["shape","recipe","cache"]
const CACHE_MIN := 10
const CACHE_MAX := 30
const MARGIN := 2.0
## Remnant materials: the BUILDABLE entries up to obsidian. Later buildables
## (basalt, 2026-09-29) stay out, so remnants of existing worlds keep theirs.
const REMNANT_MATERIALS := 19
## Biome -> force of the Ancient whose signature a remnant carries.
const BIOME_FORCE := {"grass":"nature","grove":"nature","forest":"nature","swamp":"nature","magic":"nature",
	"stone":"earth","beach":"water","desert":"flame","snow":"frost","ash":"flame"}
## About one trace site per this many chunks; the meteorite is celestial
## decoration only (no signature) and rarer still.
const CHUNKS_PER_TRACE := 64
const METEOR_SHARE := 0.1
const TRACE_BY_FORCE := {"nature":"root","earth":"footprint","water":"spiral","flame":"vent","frost":"frozen"}

## Ancient id whose signature a remnant in `biome` carries.
static func ancient_for(biome: String) -> String:
	return AncientRegistry.for_element(BIOME_FORCE.get(biome,"nature"))

## {key, x, z, kind, prop_id} of a trace site in this chunk for `biome_at`
## (callable (x, z) -> biome), or {} (none, or no art for it yet).
static func trace_candidate(seed: WorldSeed, coord: ChunkCoord, biome_at: Callable) -> Dictionary:
	if seed==null or coord==null: return {}
	var digest := seed.domain_hash("ancient-trace",coord.key())
	if digest.substr(0,7).hex_to_int()/float(0x10000000)>=1.0/CHUNKS_PER_TRACE: return {}
	var x := coord.x*16.0+MARGIN+digest.substr(7,7).hex_to_int()/float(0x10000000)*(16.0-2.0*MARGIN)
	var z := coord.y*16.0+MARGIN+digest.substr(14,7).hex_to_int()/float(0x10000000)*(16.0-2.0*MARGIN)
	var biome := str(biome_at.call(x,z)) if biome_at.is_valid() else ""
	if biome.is_empty() or not BIOME_FORCE.has(biome): return {}
	var meteor := digest.substr(21,7).hex_to_int()/float(0x10000000)<METEOR_SHARE
	var kind: String = "meteor" if meteor else TRACE_BY_FORCE[BIOME_FORCE[biome]]
	return {"key":"trace:"+coord.key(),"x":x,"z":z,"kind":kind,"prop_id":"trace_"+kind,
		"ancient":"" if meteor else ancient_for(biome)}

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
	var material: String = MaterialRegistry.BUILDABLE[digest.substr(25,4).hex_to_int()%REMNANT_MATERIALS]
	var amount := CACHE_MIN+digest.substr(29,4).hex_to_int()%(CACHE_MAX-CACHE_MIN+1)
	var seed_value := digest.substr(33,7).hex_to_int()
	return {"key":"rift:"+coord.key(),"x":x,"z":z,"kind":kind,"material":material,"amount":amount,
		"seed":seed_value,"splinter":seed_value%SPLINTER_SHARE==0}

## A splinter find of its own in a chunk (rare), or {}.
static func splinter_candidate(seed: WorldSeed, coord: ChunkCoord) -> Dictionary:
	if seed==null or coord==null: return {}
	var digest := seed.domain_hash("shape-splinter",coord.key())
	if digest.substr(0,7).hex_to_int()/float(0x10000000)>=1.0/CHUNKS_PER_SPLINTER: return {}
	var span := 16.0-2.0*MARGIN
	return {"key":"splinter:"+coord.key(),"x":coord.x*16.0+MARGIN+digest.substr(7,7).hex_to_int()/float(0x10000000)*span,
		"z":coord.y*16.0+MARGIN+digest.substr(14,7).hex_to_int()/float(0x10000000)*span,"kind":"splinter",
		"seed":digest.substr(21,7).hex_to_int()}
