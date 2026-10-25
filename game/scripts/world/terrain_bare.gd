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
##
## Spots (user pick 2026-10-24, look B3): besides the patches, small spots
## of about 1 to 6 m in several kinds per biome (SPOTS), from a finer
## noise, their kind from a slower one. A kind with a bare set (KINDS:
## earth, gravel, forest floor) is drawn by the tops like a patch (bare_at,
## terrain_bare.gdshaderinc); the others show in the cover alone (moss:
## low cushions instead of blades, trampled: a few low, dry blades;
## GroundCoverBuild). Props keep off every spot (clear_at). The tops'
## uniforms are set as chunks build (spot_parameters).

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
## Spots: their noise's size (m) and finer wobble (size, amplitude), the
## size of the kind field (m) and the offsets keeping them apart from the
## other fields; the kinds a spot can be, with the bare set each draws (""
## the cover alone), and the most kinds per biome (the shader's arrays).
const SPOT_METRES := 2.6
const SPOT_DETAIL_METRES := 0.9
const SPOT_DETAIL := 0.25
const SPOT_SHIFT := Vector2(17.3,43.9)
const SPOT_DETAIL_SHIFT := Vector2(91.1,23.3)
const KIND_METRES := 7.0
const KIND_SHIFT := Vector2(53.7,88.1)
const KINDS := {"earth":"earth","gravel":"scree","forest":"forest","moss":"","trampled":""}
## A kind the cover shows may wear the ground through (a kind's optional
## third entry, its "wear": that share of its spot shows the biome's bare
## set in clumps of WEAR_METRES; trampled ground). Drawn only: the cover
## still grows there (bare_at leaves it out).
const WEAR_METRES := 0.35
const WEAR_SHIFT := Vector2(77.9,5.1)
## Trampled ground's wear (user pick 2026-10-24, look D5: the earth shows
## through clearly).
const TRAMPLED_WEAR := 0.65
## Per biome [share, [[kind, weight, wear?], ...]]: the share of the spot field
## above its threshold (0.22 leaves about 12 % of the ground as spots,
## read over a 120 m square), the kinds by weight; the generated green
## biomes (magic keeps its patches alone until it is generated and has
## a bare tile of its own, user 2026-10-23).
const SPOTS := {
	"grass":[0.22,[["earth",2.0],["gravel",1.0],["moss",2.0],["trampled",2.0,TRAMPLED_WEAR]]],
	"grove":[0.22,[["earth",2.0],["gravel",1.0],["moss",2.0],["trampled",2.0,TRAMPLED_WEAR]]],
	"forest":[0.22,[["forest",2.0],["moss",2.0],["earth",1.0]]],
}
const MOST_KINDS := 4
## The shader's kind codes past the bare sets: shown by the cover, unused.
const COVER_KIND := -1
const NO_KIND := -2
## Widest band: the mesher's real-edge distance saturates at the interior's
## lowest field value ((0.5 - noise) * FIELD_METRES); a dither step below it,
## so no band shows inside broad plateaus.
const EDGE_LIMIT := (0.5-TerrainContourField.NOISE_AMP)*TerrainContourMesher.FIELD_METRES-DITHER
## The spots in use: SPOTS, or a look under review (try_spots).
static var _spots: Dictionary = SPOTS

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

## True where open ground of `biome` lies bare at (x, z) (the patches and
## the spots of a drawn kind; the edge band follows the mesher's edges and
## is not part of this test).
static func bare_at(biome: String, x: float, z: float) -> bool:
	if not OF.has(biome): return false
	if _patch_at(biome,x,z): return true
	var kind := spot_at(biome,x,z)
	return not kind.is_empty() and not str(KINDS[kind]).is_empty()

## True where no prop may stand at (x, z): bare ground or a spot of any
## kind ("never at props").
static func clear_at(biome: String, x: float, z: float) -> bool:
	return bare_at(biome,x,z) or not spot_at(biome,x,z).is_empty()

## The kind of the spot at (x, z) of open ground of `biome`, "" off spots.
static func spot_at(biome: String, x: float, z: float) -> String:
	var spec: Array = _spots.get(biome,[])
	if spec.is_empty() or not OF.has(biome): return ""
	var p := Vector2(x,z)
	var threshold := 1.0-float(spec[0])
	# As the patches: well below, no spot (one noise instead of two).
	var base := value_noise(p/SPOT_METRES+SPOT_SHIFT)
	if base+SPOT_DETAIL*0.5<=threshold: return ""
	if base+(value_noise(p/SPOT_DETAIL_METRES+SPOT_DETAIL_SHIFT)-0.5)*SPOT_DETAIL<=threshold: return ""
	return _kind(spec[1],value_noise(p/KIND_METRES+KIND_SHIFT))

## The kind `pick` (0..1) falls on in a spot's kinds, by their weights.
static func _kind(kinds: Array, pick: float) -> String:
	var total := 0.0
	for entry: Array in kinds: total += float(entry[1])
	var upto := 0.0
	for entry: Array in kinds:
		upto += float(entry[1])/total
		if pick<upto: return str(entry[0])
	return str((kinds[-1] as Array)[0])

## Review tools (tests/capture_cover_looks.gd): `spots` ({biome: [share,
## [[kind, weight]]]}) in place of SPOTS for chunks built afterwards; empty:
## back to SPOTS.
static func try_spots(spots: Dictionary) -> void:
	_spots = SPOTS if spots.is_empty() else spots.duplicate(true)

## The tops' spot uniforms (terrain_bare.gdshaderinc) per biome slot of
## TerrainPresenter.BIOME_INDEX.
static func spot_parameters(result: ShaderMaterial) -> void:
	var shares := PackedFloat32Array()
	var kinds := PackedInt32Array()
	var upto := PackedFloat32Array()
	var wear := PackedFloat32Array()
	for index in range(TerrainPresenter.BIOME_SLOTS):
		var biome: String = TerrainPresenter.BIOME_INDEX[mini(index,TerrainPresenter.BIOME_INDEX.size()-1)]
		var spec: Array = _spots.get(biome,[0.0,[]]) if OF.has(biome) else [0.0,[]]
		shares.append(float(spec[0]))
		var total := 0.0
		for entry: Array in spec[1]: total += float(entry[1])
		var sum := 0.0
		for k in range(MOST_KINDS):
			if k>=(spec[1] as Array).size():
				kinds.append(NO_KIND)
				upto.append(1.0)
				wear.append(1.0)
				continue
			var entry: Array = spec[1][k]
			sum += float(entry[1])/total
			var drawn := str(KINDS[str(entry[0])])
			var worn := float(entry[2]) if entry.size()>2 else 0.0
			if not drawn.is_empty(): kinds.append(SETS.find(drawn))
			elif worn>0.0: kinds.append(slot(biome))
			else: kinds.append(COVER_KIND)
			upto.append(sum)
			wear.append(1.0 if not drawn.is_empty() else worn)
	result.set_shader_parameter("spot_share",shares)
	result.set_shader_parameter("spot_kinds",kinds)
	result.set_shader_parameter("spot_upto",upto)
	result.set_shader_parameter("spot_wear",wear)
	result.set_shader_parameter("wear_metres",WEAR_METRES)
	result.set_shader_parameter("wear_shift",WEAR_SHIFT)
	result.set_shader_parameter("spot_metres",SPOT_METRES)
	result.set_shader_parameter("spot_detail_metres",SPOT_DETAIL_METRES)
	result.set_shader_parameter("spot_detail",SPOT_DETAIL)
	result.set_shader_parameter("spot_shift",SPOT_SHIFT)
	result.set_shader_parameter("spot_detail_shift",SPOT_DETAIL_SHIFT)
	result.set_shader_parameter("kind_metres",KIND_METRES)
	result.set_shader_parameter("kind_shift",KIND_SHIFT)

## The patch test of bare_at.
static func _patch_at(biome: String, x: float, z: float) -> bool:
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
