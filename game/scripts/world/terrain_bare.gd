class_name TerrainBare
extends RefCounted
## Bare ground (A4.7, alpha-plan §3.2; look approved by the user 2026-09-29
## from the stage mockups): what lies under a biome's cover shows in noise
## patches of open ground and in an eroded band along real edges (drops of
## 0.5 m and more, not the 0.25 m micro steps). terrain_top.gdshader draws
## it; this class holds its tuning (the shader gets it from TerrainPresenter)
## and answers the patch and band tests in world space, so scattered props
## keep off bare patches ("never at props") and the ground cover off all
## bare ground (GroundCoverClear). The shader tests the texel centre and its
## blended biome, so at patch and biome borders the two can differ by a
## texel or a dither step. It also names the beds under stream and lake
## water. Pure functions of world position: the same for every client and
## the server.

## Bare tiles (tools/tile_pack/bare_art.py, "<set>_bare.png"), atlas order.
const SETS := ["earth","forest","scree","snowrock","hardpan","mud"]
## Beds under water (user 2026-09-30: no gravel in sand, no sand in the
## stone biome): under stream water a bare set per biome (STREAM_BED
## elsewhere), under lake water one per climate (sand elsewhere); "" is the
## lakes' sand (the "water" surface).
const STREAM_BED := "scree"
const STREAM_BEDS := {"desert":"","beach":"","water":"","swamp":"mud"}
const LAKE_BEDS := {"stone":"scree","snow":"scree","swamp":"mud"}
## Per biome: [bare set, share of open ground left bare]; others stay covered.
const OF := {"grass":["earth",0.12],"grove":["earth",0.12],"forest":["forest",0.25],"stone":["scree",0.15],
	"snow":["snowrock",0.2],"desert":["hardpan",0.15],"swamp":["mud",0.2],"magic":["earth",0.1]}
## Patch noise: size (m) and its finer wobble (size, amplitude); the offsets
## that keep both apart from the other noise fields.
const PATCH_METRES := 6.0
const DETAIL_METRES := 1.3
const DETAIL := 0.22
const PATCH_SHIFT := Vector2(31.7,12.9)
const DETAIL_SHIFT := Vector2(5.3,71.1)
## Eroded band along real edges (drops of REAL_EDGE_STEPS or more): mean
## width (m), share of edges left without it and the size (m) of its gaps.
const REAL_EDGE_STEPS := 2
const EDGE_METRES := 0.55
const EDGE_GAPS := 0.5
const EDGE_GAP_METRES := 3.0
const GAP_SHIFT := Vector2(63.1,7.7)
## Dither amplitude at the patch borders (shader only).
const DITHER := 0.05
## Widest band: the mesher's real-edge distance saturates at the interior's
## lowest field value ((0.5 - noise) * FIELD_METRES); a dither step below it,
## so no band shows inside broad plateaus.
const EDGE_LIMIT := (0.5-TerrainContourField.NOISE_AMP)*TerrainContourMesher.FIELD_METRES-DITHER
## terrain_texel.gdshaderinc's integer hash.
const HASH_X := 1597334673
const HASH_Y := 3812015801
const MASK := 0xFFFFFFFF
const HASH_SCALE := 1.0/4294967295.0

## Bare set index of a biome, or -1.
static func slot(biome: String) -> int:
	return SETS.find(str(OF.get(biome,["",0.0])[0]))

## Bare slot of the bed under stream water in `biome`, -1 for the lakes' sand.
static func stream_bed(biome: String) -> int:
	return SETS.find(str(STREAM_BEDS.get(biome,STREAM_BED)))

## Bare slot of the bed under lake water in `climate`, -1 for the lakes' sand.
static func lake_bed(climate: String) -> int:
	return SETS.find(str(LAKE_BEDS.get(climate,"")))

## Share of a biome's open ground left bare (0 without a bare set).
static func share(biome: String) -> float:
	return float(OF.get(biome,["",0.0])[1])

## True where open ground of `biome` lies bare at (x, z) (the patches; the
## edge band follows the mesher's edges and is not part of this test).
static func bare_at(biome: String, x: float, z: float) -> bool:
	if not OF.has(biome): return false
	var p := Vector2(x,z)
	var threshold := 1.0-share(biome)
	var base := value_noise(p/PATCH_METRES+PATCH_SHIFT)
	# The patch field is base plus the detail wobble (the shader's, without
	# its dither), which adds at most DETAIL / 2: well below, no patch (the
	# common case, one noise instead of two).
	if base+DETAIL*0.5<=threshold: return false
	return base+(value_noise(p/DETAIL_METRES+DETAIL_SHIFT)-0.5)*DETAIL>threshold

## The eroded band of a biome with bare ground (OF), the shader's rule
## without its dither (ground cover keeps off it and bare_at): open at (x, z),
## not one of its gaps.
static func band_open(x: float, z: float) -> bool:
	return value_noise(Vector2(x,z)/EDGE_GAP_METRES+GAP_SHIFT)>EDGE_GAPS

## Within the band at (x, z), `edge_metres` from a real edge
## (TerrainNaturalField.real_edge).
static func in_band(x: float, z: float, edge_metres: float) -> bool:
	var wobble := value_noise(Vector2(x,z)/DETAIL_METRES+DETAIL_SHIFT)-0.5
	return edge_metres<minf(EDGE_METRES*(1.0+wobble),EDGE_LIMIT)

## terrain_texel.gdshaderinc terrain_value_noise.
static func value_noise(p: Vector2) -> float:
	var i := p.floor()
	var f := p-i
	f = f*f*(Vector2(3.0,3.0)-2.0*f)
	return lerpf(lerpf(_hash(i),_hash(i+Vector2(1,0)),f.x),lerpf(_hash(i+Vector2(0,1)),_hash(i+Vector2(1,1)),f.x),f.y)

## terrain_texel.gdshaderinc terrain_hash (uvec2(ivec2(p)): truncation,
## 32-bit wrap).
static func _hash(p: Vector2) -> float:
	var qx := (int(p.x)&MASK)*HASH_X&MASK
	var qy := (int(p.y)&MASK)*HASH_Y&MASK
	return float(((qx^qy)*HASH_X)&MASK)*HASH_SCALE
