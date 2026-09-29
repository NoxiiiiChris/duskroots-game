class_name TerrainBare
extends RefCounted
## Bare ground (A4.7, alpha-plan §3.2; look approved by the user 2026-09-29
## from the stage mockups): what lies under a biome's cover shows in noise
## patches of open ground and in an eroded band along real edges (drops of
## 0.5 m and more, not the 0.25 m micro steps). terrain_top.gdshader draws
## it; this class holds its tuning (the shader gets it from TerrainPresenter)
## and answers the patch test in world space, so scattered props (and ground
## cover, which asks bare_at) keep off bare patches ("never at props"). The
## shader tests the texel centre and its blended biome, so at patch and biome
## borders the two can differ by a texel or a dither step. Pure functions of
## world position: the same for every client and the server.

## Bare tiles (tools/tile_pack/bare_art.py, "<set>_bare.png"), atlas order.
const SETS := ["earth","forest","scree","snowrock","hardpan","mud"]
## Bare set under stream water (the cut bed of every stream cell).
const STREAM_BED := "scree"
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
## Eroded band along real edges: mean width (m), share of edges left without
## it and the size (m) of its gaps.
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

## Share of a biome's open ground left bare (0 without a bare set).
static func share(biome: String) -> float:
	return float(OF.get(biome,["",0.0])[1])

## True where open ground of `biome` lies bare at (x, z) (the patches; the
## edge band follows the mesher's edges and is not part of this test).
static func bare_at(biome: String, x: float, z: float) -> bool:
	if not OF.has(biome): return false
	return patch(Vector2(x,z))>1.0-share(biome)

## The patch field at a ground point (the shader's, without its dither).
static func patch(p: Vector2) -> float:
	return value_noise(p/PATCH_METRES+PATCH_SHIFT)+(value_noise(p/DETAIL_METRES+DETAIL_SHIFT)-0.5)*DETAIL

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
