class_name TerrainCliffRock
extends RefCounted
## The rock field of natural cliff walls (A4.7, 2026-09-29; TerrainCliffRelief
## emits it): rock columns of irregular width across a wall, each a stack of
## blocks of irregular height. A block has a front that bends out to a ridge
## and bevels into its column joints (dark crevices or shallow seams); it sits
## further out or further in than the block above, so lit caps (ledges) and
## shaded overhangs alternate at staggered heights. The uppermost block of a
## column reaches the rim or ends a little below it, the lowest flares out at
## the foot.
##
## Everything is a pure function of world position (u: the screen x of a
## wall's base line, CardinalFacing; world height) and the world seed.
## Smooth seeded noise shapes the large forms (rock masses standing out or
## back together, strata bands where joints gather, the rim's rise and fall,
## lean zones); Gaussian jitter spreads column widths, joint heights and
## depths around their means, so few are extreme (user 2026-09-29:
## Perlin/Gaussian noise where it helps). One instance per mesher
## (TerrainContourMesher.rock) memoizes its columns: single-threaded per job.

## Columns across the wall (m): mean width, Gaussian spread of their joints
## (share of the width, clipped below half so joints never cross), share of
## joints that are crevices (the others are shallow seams).
const COLUMN_WIDTH := 1.1
const COLUMN_SPREAD := 0.18
const COLUMN_CLIP := 0.42
const CREVICE_SHARE := 0.4
## Joints up a column: world cells of JOINT_CELL metres hold at most one
## joint each. The chance per cell is the column's own (Gaussian around
## JOINT_CHANCE, so some columns stay tall) plus the strata noise (bands
## STRATA_METRES high, drifting over STRATA_DRIFT metres along the wall).
## A joint sits around the cell's middle (Gaussian over JOINT_SPREAD of the
## cell; its deviation is JOINT_SPREAD/POSITION_SIGMAS) and bends once across
## the column (the kink anywhere in the middle KINK_SPREAD), each side slanted
## up to SLANT (m per m across) but rising or falling at most EXCURSION (m),
## so block tops read as irregular polygons and joints never cross. No joint
## within BLOCK_GAP of the foot or the rim.
const JOINT_CELL := 0.5
const JOINT_CHANCE := 0.5
const JOINT_CHANCE_SPREAD := 0.15
const STRATA := 0.15
const STRATA_METRES := 1.2
const STRATA_DRIFT := 9.0
const JOINT_SPREAD := 0.5
const POSITION_SIGMAS := 6.0
const KINK_SPREAD := 0.7
const SLANT := 0.3
const EXCURSION := 0.14
const BLOCK_GAP := 0.22
## Block front (m out of the wall) range: the rock mass noise (masses about
## MASS_METRES across, MASS_HIGH high) sets it, Gaussian jitter varies it.
## How much further out a block's foot sits than its top (m, either way)
## follows the lean noise (zones about LEAN_METRES, LEAN_GAIN times the noise)
## plus jitter: a front leaning back catches more light, one leaning out less.
const DEPTH_MIN := 0.04
const DEPTH_MAX := 0.46
const MASS := 0.22
const MASS_METRES := 4.5
const MASS_HIGH := 3.5
const DEPTH_JITTER := 0.2
const LEAN := 0.16
const LEAN_METRES := 2.5
const LEAN_GAIN := 1.4
const LEAN_JITTER := 0.3
## Joint depths (m): crevices lie in the wall, seams just before it; their
## bevel widths (m).
const CREVICE := -0.07
const SEAM := 0.02
const CREVICE_BEVEL := Vector2(0.07,0.16)
const SEAM_BEVEL := Vector2(0.16,0.32)
## A block keeps at least this much front (m). The front bends out to a
## vertical ridge somewhere in its middle RIDGE_SPREAD, RIDGE_OUT metres out
## (mean, Gaussian deviation, limit): a chunk with two faces the sun lights
## differently.
const FRONT_MIN := 0.02
const RIDGE_SPREAD := 0.5
const RIDGE_OUT := Vector3(0.06,0.035,0.14)
## Foot: extra depth of the lowest block (scree; up to FLARE, hashed so the
## foot never forms one continuous plinth) and its limit (m).
const FLARE := 0.12
const FOOT_MAX := 0.3
## Rim: the rim noise (about RIM_METRES along the wall) lets groups of
## columns reach it (below RIM_FLUSH) and the others end up to RIM_DROP below
## it (m, from RIM_DROP_MIN, full at RIM_FULL), each by RIM_JITTER around
## that; never more than RIM_SHARE of the wall; the rim face's bevels (m).
const RIM_METRES := 4.0
const RIM_FLUSH := -0.15
const RIM_FULL := 0.55
const RIM_DROP := 0.5
const RIM_DROP_MIN := 0.12
const RIM_JITTER := 0.25
const RIM_SHARE := 0.5
const RIM_BEVEL := 0.12
## Wall features on tall walls (A4.7, user 2026-09-29: ledges and overhangs
## "medium"): walls of at least FEATURE_WALL metres take one per group of
## FEATURE_COLUMNS columns with FEATURE_CHANCE (hashed by the group and the
## wall's foot and rim level, so a wall keeps its own): a ledge (one block
## at LEDGE_AT of the wall, never below LEDGE_FLOOR above the foot, stands
## LEDGE_OUT further out), an overhang (the top block reaches the rim and
## stands OVERHANG_OUT out, leaning out at the top by OVERHANG_LEAN of that)
## or, with NOSE_SHARE, a rock nose (the middle column bulges NOSE_OUT out,
## NOSE_TOP of that at its top; its neighbours NOSE_SIDE of it). Features
## swell in and out across their group (a sine over the columns). Collision
## stays the flat wall.
const FEATURE_WALL := 2.5
const FEATURE_COLUMNS := 5
const FEATURE_CHANCE := 0.3
const OVERHANG_SHARE := 0.4
const NOSE_SHARE := 0.2
const LEDGE_AT := Vector2(0.45,0.75)
const LEDGE_FLOOR := 1.4
const LEDGE_OUT := 0.7
const OVERHANG_OUT := 0.9
const OVERHANG_LEAN := 0.5
const NOSE_OUT := 0.8
const NOSE_TOP := 0.6
const NOSE_SIDE := 0.35
enum {NO_FEATURE, LEDGE, OVERHANG, NOSE}
## Hash key of a wall: foot level * WALL_KEY + rim level (levels stay far
## below it).
const WALL_KEY := 1024
## Form size per rock set (TerrainCliffRelief.ROCK): mountain rock breaks in
## larger columns and blocks (sizes, depths, bevels and noise scales; not the
## foot limit).
const SCALE := [1.0,1.5,1.5,1.2,1.0,1.2,1.5]
## Rock noise: seed offset from the world seed, octaves, and how far apart
## (in noise units) its independent fields lie.
const NOISE_SEED := 4099
const NOISE_OCTAVES := 3
const FIELD_SHIFT := 157.31
## Spans (m) below this count as none (bevels, facets, crossings).
const MIN_SPAN := 0.0001
## Memo key resolution of the form size.
const SCALE_KEY := 100.0
## Hash salts.
const BOUNDARY_SALT := 11
const CREVICE_SALT := 17
const CHANCE_SALT := 23
const RIM_SALT := 41
const JOINT_SALT := 53
const POSITION_SALT := 59
const SLANT_SALT := 67
const DEPTH_SALT := 71
const KINK_SALT := 77
const LEAN_SALT := 79
const BEVEL_SALT := 83
const SLANT_B_SALT := 89
const RIDGE_SALT := 91
const RIDGE_OUT_SALT := 95
const RANDOM_SALT := 101
const FLARE_SALT := 107
const MASS_SALT := 113
const STRATA_SALT := 127
const RIM_NOISE_SALT := 131
const LEAN_NOISE_SALT := 137
const FEATURE_SALT := 139
const FEATURE_KIND_SALT := 149
const LEDGE_SALT := 151

## The rock of one column across the wall between the foot and the rim.
## Joint j bends at kinks[j], where it lies at heights[j], and rises by
## slopes_a[j] / slopes_b[j] per metre left / right of it; joint 0 is the
## foot, the last the rim. Block b lies between joints b and b+1; above the
## last block is the terrace top (depth 0).
class Column:
	var left := 0.0
	var right := 0.0
	var centre := 0.0
	## Depth at the left and right joint; whether each is a crevice.
	var left_depth := 0.0
	var right_depth := 0.0
	var left_crevice := false
	var right_crevice := false
	var heights := PackedFloat64Array()
	var kinks := PackedFloat64Array()
	var slopes_a := PackedFloat64Array()
	var slopes_b := PackedFloat64Array()
	## Per block: front depth (m) at mid height, how much further out its
	## foot is than its top (m), where its bevels end and its ridge stands
	## (u), how far the ridge stands out (m), random byte.
	var depths := PackedFloat64Array()
	var leans := PackedFloat64Array()
	var front_a := PackedFloat64Array()
	var front_b := PackedFloat64Array()
	var ridges := PackedFloat64Array()
	var ridge_out := PackedFloat64Array()
	var randoms := PackedInt32Array()

	func add_joint(y: float, kink: float, slope_a: float, slope_b: float) -> void:
		heights.append(y)
		kinks.append(kink)
		slopes_a.append(slope_a)
		slopes_b.append(slope_b)

	func joint_y(j: int, u: float) -> float:
		var offset := u-kinks[j]
		return heights[j]+offset*(slopes_a[j] if offset<0.0 else slopes_b[j])

	## Depth of block b at u (m out of the wall) at its foot or its top:
	## the front up to its ridge, bevels down to the joint depths, the terrace
	## top (0) above the last block.
	func depth(b: int, u: float, at_top: bool) -> float:
		if b>=depths.size(): return 0.0
		var front := depths[b]+leans[b]*(-0.5 if at_top else 0.5)
		if u<front_a[b]: return lerpf(left_depth,front,(u-left)/(front_a[b]-left))
		if u>front_b[b]: return lerpf(right_depth,front,(right-u)/(right-front_b[b]))
		if u<ridges[b]: return front+ridge_out[b]*(u-front_a[b])/maxf(ridges[b]-front_a[b],TerrainCliffRock.MIN_SPAN)
		return front+ridge_out[b]*(front_b[b]-u)/maxf(front_b[b]-ridges[b],TerrainCliffRock.MIN_SPAN)

var _seed := 0
var _noise: FastNoiseLite
var _columns := {}

func _init(seed: int) -> void:
	_seed = seed

## Column k of a wall from `bottom` to `top` (m) at form size `scale`.
## `plain`: without its wall feature (beside streams, where a ledge or an
## overhang would hide a waterfall).
func column(k: int, bottom: float, top: float, scale: float, plain: bool = false) -> Column:
	var key := Vector4i(k,roundi(bottom/TerrainContourMesher.STEP),roundi(top/TerrainContourMesher.STEP),roundi(scale*SCALE_KEY)*2+int(plain))
	if not _columns.has(key): _columns[key] = _build(k,bottom,top,scale,plain)
	return _columns[key]

## Left joint of column k (u) at form size `scale`.
static func boundary(k: int, scale: float) -> float:
	return (float(k)+clampf(_gauss(k,0,BOUNDARY_SALT)*COLUMN_SPREAD,-COLUMN_CLIP,COLUMN_CLIP))*COLUMN_WIDTH*scale

## Column index at u.
static func column_at(u: float, scale: float) -> int:
	var k := floori(u/(COLUMN_WIDTH*scale))
	if u<boundary(k,scale): return k-1
	if u>=boundary(k+1,scale): return k+1
	return k

## Hashed value in 0..1 (GroundCover's integer hash).
static func _unit(a: int, b: int, salt: int) -> float:
	return GroundCover._hash(a,b,salt)

## Roughly Gaussian (-3..3, deviation 1): the sum of three hashed uniforms.
static func _gauss(a: int, b: int, salt: int) -> float:
	return (_unit(a,b,salt)+_unit(a,b,salt+1)+_unit(a,b,salt+2)-1.5)*2.0

static func _crevice(k: int) -> bool:
	return _unit(k,0,CREVICE_SALT)<CREVICE_SHARE

static func _bevel(crevice: bool, t: float) -> float:
	var span := CREVICE_BEVEL if crevice else SEAM_BEVEL
	return lerpf(span.x,span.y,t)

## Rock noise field `salt` (-1..1) at (u, y) metres over the given scales.
func _field(u: float, y: float, across: float, high: float, salt: int) -> float:
	if _noise==null: _noise = TerracedWorldGenerator._noise(_seed+NOISE_SEED,1.0,NOISE_OCTAVES)
	return _noise.get_noise_2d(u/across+float(salt)*FIELD_SHIFT,y/high)

## The wall feature of column k on a wall from `bottom` to `top` (m):
## [kind, weight 0..1 across its group, ledge height (m)]; per world (seed).
func feature(k: int, bottom: float, top: float) -> Array:
	if top-bottom<FEATURE_WALL: return [NO_FEATURE,0.0,0.0]
	var group := floori(float(k)/FEATURE_COLUMNS)
	var wall := roundi(bottom/TerrainContourMesher.STEP)*WALL_KEY+roundi(top/TerrainContourMesher.STEP)
	if _unit(group,wall,FEATURE_SALT+_seed)>=FEATURE_CHANCE: return [NO_FEATURE,0.0,0.0]
	var roll := _unit(group,wall,FEATURE_KIND_SALT+_seed)
	var local := k-group*FEATURE_COLUMNS
	if roll<NOSE_SHARE:
		var middle := FEATURE_COLUMNS/2
		var weight := 1.0 if local==middle else (NOSE_SIDE if absi(local-middle)==1 else 0.0)
		return [NOSE,weight,0.0]
	var swell := sin(PI*(float(local)+0.5)/FEATURE_COLUMNS)
	if roll<NOSE_SHARE+OVERHANG_SHARE: return [OVERHANG,swell,0.0]
	var at := lerpf(LEDGE_AT.x,LEDGE_AT.y,_unit(group,wall,LEDGE_SALT+_seed))
	return [LEDGE,swell,maxf(bottom+(top-bottom)*at,bottom+LEDGE_FLOOR)]

## Column k between the foot and the rim (m): world-anchored joints, then
## per block its depth, lean, bevels and random byte; then its wall feature.
func _build(k: int, bottom: float, top: float, scale: float, plain: bool) -> Column:
	var column := Column.new()
	column.left = boundary(k,scale)
	column.right = boundary(k+1,scale)
	column.centre = (column.left+column.right)*0.5
	column.left_crevice = _crevice(k)
	column.right_crevice = _crevice(k+1)
	column.left_depth = (CREVICE if column.left_crevice else SEAM)*scale
	column.right_depth = (CREVICE if column.right_crevice else SEAM)*scale
	var cell_metres := JOINT_CELL*scale
	var gap := BLOCK_GAP*scale
	var width := column.right-column.left
	# The rim rises and falls with its noise; flush columns come in groups.
	var drop := 0.0
	var special := [NO_FEATURE,0.0,0.0] if plain else feature(k,bottom,top)
	var rim_noise := _field(column.centre,0.0,RIM_METRES*scale,1.0,RIM_NOISE_SALT)
	# An overhang reaches the rim.
	if rim_noise>RIM_FLUSH and not (int(special[0])==OVERHANG and float(special[1])>0.0):
		var jitter := 1.0+(2.0*_unit(k,0,RIM_SALT)-1.0)*RIM_JITTER
		drop = minf(lerpf(RIM_DROP_MIN,RIM_DROP,smoothstep(RIM_FLUSH,RIM_FULL,rim_noise))*jitter*scale,(top-bottom)*RIM_SHARE)
	var rim := top-drop
	var chance := JOINT_CHANCE+_gauss(k,0,CHANCE_SALT)*JOINT_CHANCE_SPREAD
	column.add_joint(bottom,column.centre,0.0,0.0)
	# World cell of every joint above the foot: a block takes its upper
	# joint's, so the blocks of pieces with another foot height still match.
	var marks := PackedInt32Array()
	var last := floori(rim/cell_metres)
	for cell in range(floori(bottom/cell_metres),last+1):
		var centre_y := (float(cell)+0.5)*cell_metres
		var strata := _field(column.centre,centre_y,STRATA_DRIFT*scale,STRATA_METRES*scale,STRATA_SALT)*STRATA
		if _unit(k,cell,JOINT_SALT)>=chance+strata: continue
		var offset := _gauss(k,cell,POSITION_SALT)*JOINT_SPREAD/POSITION_SIGMAS
		var y := centre_y+offset*cell_metres
		if y<=bottom+gap or y>=rim-gap: continue
		var kink := column.centre+(_unit(k,cell,KINK_SALT)-0.5)*KINK_SPREAD*width
		# Each side rises or falls at most EXCURSION, so joints never cross.
		var reach := EXCURSION*scale
		var slope_a := clampf((2.0*_unit(k,cell,SLANT_SALT)-1.0)*SLANT,-reach/(kink-column.left),reach/(kink-column.left))
		var slope_b := clampf((2.0*_unit(k,cell,SLANT_B_SALT)-1.0)*SLANT,-reach/(column.right-kink),reach/(column.right-kink))
		column.add_joint(y,kink,slope_a,slope_b)
		marks.append(cell)
	if drop>0.0:
		column.add_joint(rim,column.centre,0.0,0.0)
		marks.append(last+1)
	column.add_joint(top,column.centre,0.0,0.0)
	marks.append(last+2)
	for b in range(column.heights.size()-1):
		var m := marks[b]
		column.randoms.append(GroundCover._hash_bits(k,m,RANDOM_SALT) & 255)
		var rim_face := drop>0.0 and b==column.heights.size()-2
		var depth := 0.0
		var lean := 0.0
		if not rim_face:
			var middle := (column.heights[b]+column.heights[b+1])*0.5
			# Rock masses stand out or back together; each block varies a little.
			var mass := _field(column.centre,middle,MASS_METRES*scale,MASS_HIGH*scale,MASS_SALT)*MASS
			depth = lerpf(DEPTH_MIN,DEPTH_MAX,clampf(0.5+mass+_gauss(k,m,DEPTH_SALT)*DEPTH_JITTER,0.0,1.0))*scale
			var zone := _field(column.centre,middle,LEAN_METRES*scale,LEAN_METRES*scale,LEAN_NOISE_SALT)
			lean = clampf(zone*LEAN_GAIN+_gauss(k,m,LEAN_SALT)*LEAN_JITTER,-1.0,1.0)*LEAN*scale
			if b==0:
				# The foot flares out and leans back like scree.
				depth = minf(depth+FLARE*_unit(k,m,FLARE_SALT),FOOT_MAX)
				lean = absf(lean)
			# The front never leans behind half its depth.
			lean = clampf(lean,-depth,depth)
		column.depths.append(depth)
		column.leans.append(lean)
		var bevel_a := (RIM_BEVEL if rim_face else _bevel(column.left_crevice,_unit(k,m,BEVEL_SALT)))*scale
		var bevel_b := (RIM_BEVEL if rim_face else _bevel(column.right_crevice,_unit(k,m+1,BEVEL_SALT)))*scale
		# Narrow columns keep a flat front between their bevels.
		var room := maxf(width-FRONT_MIN,0.0)/maxf(bevel_a+bevel_b,MIN_SPAN)
		if room<1.0:
			bevel_a *= room
			bevel_b *= room
		var a := column.left+maxf(bevel_a,MIN_SPAN)
		var c := column.right-maxf(bevel_b,MIN_SPAN)
		column.front_a.append(a)
		column.front_b.append(c)
		column.ridges.append(lerpf(a,c,0.5+(_unit(k,m,RIDGE_SALT)-0.5)*RIDGE_SPREAD))
		var out := 0.0 if rim_face else clampf(RIDGE_OUT.x+_gauss(k,m,RIDGE_OUT_SALT)*RIDGE_OUT.y,0.0,RIDGE_OUT.z)*scale
		column.ridge_out.append(out)
	_feature(column,special,scale)
	return column

## Pushes a column's blocks out by its wall feature (see feature()).
static func _feature(column: Column, special: Array, scale: float) -> void:
	var weight := float(special[1])
	if weight<=0.0: return
	var blocks := column.depths.size()
	match int(special[0]):
		LEDGE:
			for b in range(1,blocks):
				if column.heights[b]<=float(special[2]) and float(special[2])<column.heights[b+1] and column.depths[b]>0.0:
					column.depths[b] += LEDGE_OUT*weight*scale
					column.leans[b] = 0.0
		OVERHANG:
			# A wall of one block keeps its scree foot.
			var b := blocks-1
			if b<1: return
			var out := OVERHANG_OUT*weight*scale
			column.depths[b] += out
			column.leans[b] = -out*OVERHANG_LEAN
		NOSE:
			for b in range(1,blocks):
				var t := float(b)/float(maxi(blocks-1,1))
				column.depths[b] += NOSE_OUT*weight*scale*lerpf(1.0,NOSE_TOP,t)
