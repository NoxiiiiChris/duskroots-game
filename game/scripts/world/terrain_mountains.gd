class_name TerrainMountains
extends RefCounted
## The mountains of the relief (TerrainRelief; A4.8, user 2026-10-04: no more
## blocks with rounded corners, natural and varied in every biome). Inside
## the mountain mask four forms mix at random, each a height profile of
## 0..1 over the lowland:
##   ridges and chains: ridged noise, each octave weighted by the ones
##     before it (crest lines with spurs), the crest's height swinging along
##     it (saddles);
##   single peaks: cones round jittered summits, each with its own height
##     and radius, leaning to one side (a steep and a gentler flank);
##   broken massifs: blunt summits standing close, cut by valleys along the
##     zero lines of their noise;
##   table mountains: a threshold of their noise as a flat top on a talus
##     foot, a second threshold as an upper storey, and single buttes before
##     them.
## The form of a place is the best of four scores: the climate's shares
## (desert tables and towers, cold rugged ridges and peaks, mild soft ridges,
## swamp low knolls, ash broken) plus a low-frequency noise per form, blended
## over FORM_BLEND, so every form is possible everywhere and none meets
## another at a seam. The climate also sets how rugged a mountain is (its
## profile's sharpness, its roughness and how much of its flanks are walls)
## and how tall. Static functions on a Field (noise objects, memo caches);
## pure data.

enum {RIDGE, PEAK, MASSIF, TABLE, BUTTE}
const FORMS := 4
## Climates of a mountain: mild (forest, grass), cold, desert, swamp, ash.
## Per climate the shares of the forms (RIDGE, PEAK, MASSIF, TABLE), how
## rugged its mountains are and their height (share of the massif's).
const SHARES := [
	[0.6,0.1,0.2,0.1],
	[0.4,0.35,0.2,0.05],
	[0.1,0.2,0.1,0.6],
	[0.2,0.5,0.2,0.1],
	[0.15,0.15,0.6,0.1]]
const RUGGED := [0.25,1.0,0.9,0.1,0.8]
const HEIGHT := [0.8,1.0,0.85,0.3,0.9]
## Climate tendencies from the temperature and the ash noise (desert and
## swamp: TerrainRelief).
const COLD_HEAT := Vector2(-0.4,-0.15)
const ASH_NOISE := Vector2(0.2,0.36)
## A tall massif is rugged in any climate (the massif noise's share from x
## to y).
const TALL_RUGGED := Vector2(0.5,0.9)
## Form scores: the form noise's weight beside the climate's shares, the
## distance in its domain between the forms' samples (m) and the score band
## below the best over which forms blend.
const FORM_SPREAD := 0.9
const FORM_SHIFT := 5000.0
const FORM_BLEND := 0.12
## Erosion (user 2026-10-06: mountains differ more in size, height and
## form, as the worlds of Minecraft and Terraria do): a low-frequency noise
## of its own says how worn a massif is, in any climate. Over its band a
## massif's height goes from x to y of its climate's, and its ruggedness
## shifts by -EROSION_RUGGED to +EROSION_RUGGED: worn, low, rounded hill
## country here, a young, tall, jagged range there.
const EROSION := Vector2(-0.45,0.45)
const EROSION_HEIGHT := Vector2(0.7,1.3)
const EROSION_RUGGED := 0.35
## Domain warp (m): of the mask's outline and of the profiles; the warp's
## second axis is read this far away.
const MASK_WARP := 90.0
const PROFILE_WARP := 40.0
const WARP_SHIFT := 3000.0
## The mask's share (x to y) over which mountains rise to their full height.
const LIFT := Vector2(0.05,0.45)
## A massif's foot: the share of its height that rises with the mask alone
## (a rocky base), swinging down to FOOT_LOW of it with the smooth mountain
## noise; and the pedestal: the share that rises with the form's profile
## broadened (its exponent), a base round every ridge and summit.
const FOOT := 0.12
const FOOT_LOW := 0.4
const PEDESTAL := 0.24
const PEDESTAL_EXPONENT := 0.35
## Ridges: the crest line's exponent from soft to rugged, the finer octaves'
## weights (spurs; the second weighted by the first) and the height they
## leave at least, the sample shift between the octaves (m) and their
## scales, and the crest's
## lowest height (saddles).
const RIDGE_EXPONENT := Vector2(1.3,2.4)
const SPUR_GAINS := Vector2(0.65,0.35)
const SPUR_LOW := 0.5
const RIDGE_SHIFT := 700.0
const SPUR_SCALES := Vector2(2.0,4.0)
const SADDLE := 0.5
## Summits per kind: grid (m), chance per grid cell, radius (m), height
## (share), lean (share of the radius it grows toward one side). A radius
## with its lean stays within the grid, so a point reads 3 x 3 cells.
const SUMMITS := {
	PEAK:{"grid":180.0,"chance":0.9,"radius":Vector2(60.0,135.0),"height":Vector2(0.4,1.0),"lean":Vector2(0.1,0.3)},
	MASSIF:{"grid":150.0,"chance":0.9,"radius":Vector2(70.0,120.0),"height":Vector2(0.4,1.0),"lean":Vector2(0.0,0.2)},
	BUTTE:{"grid":80.0,"chance":0.3,"radius":Vector2(9.0,22.0),"height":Vector2(0.35,0.8),"lean":Vector2(0.0,0.2)},
}
## A cone's exponent from soft (a dome instead) to rugged; a massif's blunt
## summits; a butte's flat top (share of its radius).
const PEAK_EXPONENT := 1.7
const MASSIF_EXPONENT := 0.8
const BUTTE_TOP := 0.6
## Valleys of a broken massif: the valley noise's band round zero and the
## height left on the valley floor (share).
const VALLEY_WIDTH := 0.18
const VALLEY_FLOOR := 0.2
## Table mountains: the table noise's band of the top and of the upper
## storey, the lower storey's height (share), the talus foot's height (share)
## and its band below the top's.
const TABLE_TOP := Vector2(0.12,0.17)
const TABLE_UPPER := Vector2(0.36,0.41)
const TABLE_LOW := 0.62
const TALUS := 0.14
const TALUS_BAND := 0.22
## Rock (the biome rule's mountain share, TerracedWorldGenerator.STONE_MASK,
## and the cliff bands): a mountain's rise (m) from x to y.
const ROCK_RISE := Vector2(1.2,5.0)
## Flanks (user 2026-10-04: a mix of walls and slopes, steep and gentle
## sides at random): the share of a tier that is wall on a gentle side
## (soft to rugged), rising to 1 over the flank noise's band.
const GENTLE := Vector2(0.2,0.55)
const FLANK := Vector2(-0.2,0.3)
## Roughness: the mountain noise's high octaves in metres per unit, soft to
## rugged.
const ROUGH_METRES := Vector2(5.0,16.0)
## Tier ladder (m): the heights of the cliff tiers from the lakes' level up,
## repeating; wall heights of about 2-10 m.
const LADDER := [3.0,5.0,2.0,8.0,4.0,10.0,3.0,6.0]
const LADDER_SPAN := 41.0
## The ladder shifts by up to this (m) with its noise, so tiers tilt gently
## and their edges lie at different heights from place to place.
const LADDER_SHIFT := 2.5
const SALT := 0x51c7
## Hash indices of a summit's values.
enum {S_CHANCE, S_X, S_Y, S_RADIUS, S_HEIGHT, S_LEAN, S_ANGLE}

## A point of the noise domain warped by `metres`.
static func warped(field: TerracedWorldGenerator.Field, at: Vector2, metres: float) -> Vector2:
	return at+Vector2(field.warp.get_noise_2d(at.x,at.y),field.warp.get_noise_2d(at.x+WARP_SHIFT,at.y-WARP_SHIFT))*metres

## The mountain at a point inside the mask: Vector4(rise m (smooth), rock
## 0..1, wall share of its tiers 0..1, roughness m per unit). `desert` and
## `swamp` are the climate tendencies of TerrainRelief.
static func rise(field: TerracedWorldGenerator.Field, at: Vector2, mask: float, heat: float, desert: float, swamp: float) -> Vector4:
	var cold := 1.0-smoothstep(COLD_HEAT.x,COLD_HEAT.y,heat)
	var ash := smoothstep(ASH_NOISE.x,ASH_NOISE.y,field.ash.get_noise_2d(at.x,at.y))
	var total := maxf(cold+desert+swamp+ash,1.0)
	var climates: PackedFloat32Array = [maxf(1.0-cold-desert-swamp-ash,0.0),cold/total,desert/total,swamp/total,ash/total]
	var tallness := smoothstep(TerrainRelief.MASSIF_SPREAD.x,TerrainRelief.MASSIF_SPREAD.y,field.massif.get_noise_2d(at.x,at.y))
	var rugged := 0.0
	var height := 0.0
	var scores: PackedFloat32Array = [0.0,0.0,0.0,0.0]
	for climate in range(climates.size()):
		var share := climates[climate]
		if share<=0.0: continue
		rugged += share*float(RUGGED[climate])
		height += share*float(HEIGHT[climate])
		for form in range(FORMS): scores[form] += share*float(SHARES[climate][form])
	var young := smoothstep(EROSION.x,EROSION.y,field.erosion.get_noise_2d(at.x,at.y))
	rugged = clampf(maxf(rugged,smoothstep(TALL_RUGGED.x,TALL_RUGGED.y,tallness))+(young*2.0-1.0)*EROSION_RUGGED,0.0,1.0)
	height *= lerpf(EROSION_HEIGHT.x,EROSION_HEIGHT.y,young)
	var best := -INF
	for form in range(FORMS):
		scores[form] += FORM_SPREAD*field.form.get_noise_2d(at.x+FORM_SHIFT*form,at.y-FORM_SHIFT*form)
		best = maxf(best,scores[form])
	var point := warped(field,at,PROFILE_WARP)
	var profile := 0.0
	var weights := 0.0
	for form in range(FORMS):
		var weight := clampf((scores[form]-best+FORM_BLEND)/FORM_BLEND,0.0,1.0)
		if weight<=0.0: continue
		weights += weight
		match form:
			RIDGE: profile += weight*_ridge(field,point,rugged)
			PEAK: profile += weight*_cones(field,point,PEAK,rugged)
			MASSIF: profile += weight*_massif(field,point)
			TABLE: profile += weight*_table(field,point)
	var tall := lerpf(TerrainRelief.MOUNTAIN_METRES.x,TerrainRelief.MOUNTAIN_METRES.y,tallness)*height*smoothstep(LIFT.x,LIFT.y,mask)
	profile /= weights
	var metres := ((1.0-FOOT-PEDESTAL)*profile+PEDESTAL*pow(profile,PEDESTAL_EXPONENT)+FOOT*lerpf(FOOT_LOW,1.0,_swing(field,point)))*tall
	var steep := lerpf(lerpf(GENTLE.x,GENTLE.y,rugged),1.0,smoothstep(FLANK.x,FLANK.y,field.flank.get_noise_2d(at.x,at.y)))
	return Vector4(metres,smoothstep(ROCK_RISE.x,ROCK_RISE.y,metres),steep,lerpf(ROUGH_METRES.x,ROUGH_METRES.y,rugged))

## The smooth mountain noise at a point as 0..1.
static func _swing(field: TerracedWorldGenerator.Field, point: Vector2) -> float:
	return clampf(field.mountain_low.get_noise_2d(point.x,point.y)*field.mountain_scale*0.5+0.5,0.0,1.0)

## Ridged noise: the crest line sharpened by the ruggedness, finer ridged
## octaves as its spurs, the crest's height swinging along it (saddles).
static func _ridge(field: TerracedWorldGenerator.Field, point: Vector2, rugged: float) -> float:
	var crest := pow(clampf(1.0-absf(field.ridge.get_noise_2d(point.x,point.y)),0.0,1.0),lerpf(RIDGE_EXPONENT.x,RIDGE_EXPONENT.y,rugged))
	var second := 1.0-absf(field.ridge.get_noise_2d(point.x*SPUR_SCALES.x+RIDGE_SHIFT,point.y*SPUR_SCALES.x))
	var third := (1.0-absf(field.ridge.get_noise_2d(point.x*SPUR_SCALES.y,point.y*SPUR_SCALES.y+RIDGE_SHIFT)))*second
	return crest*lerpf(SPUR_LOW,1.0,clampf(SPUR_GAINS.x*second+SPUR_GAINS.y*third,0.0,1.0))*lerpf(SADDLE,1.0,_swing(field,point))

## The highest of the summits of a kind reaching a point: cones (a dome when
## soft), a massif's blunt summits or flat-topped buttes.
static func _cones(field: TerracedWorldGenerator.Field, point: Vector2, kind: int, rugged: float) -> float:
	var grid: float = SUMMITS[kind].grid
	var cell := Vector2i(floori(point.x/grid),floori(point.y/grid))
	var best := 0.0
	for dy in range(-1,2):
		for dx in range(-1,2):
			var summit := _summit(field,cell+Vector2i(dx,dy),kind)
			if summit.is_empty(): continue
			var offset := point-Vector2(summit[0],summit[1])
			var t := offset.length()/(summit[2]*(1.0+summit[4]*cos(offset.angle()-summit[5])))
			if t>=1.0: continue
			var shape := 0.0
			match kind:
				PEAK: shape = lerpf(1.0-smoothstep(0.0,1.0,t),pow(1.0-t,PEAK_EXPONENT),rugged)
				MASSIF: shape = pow(1.0-t,MASSIF_EXPONENT)
				BUTTE: shape = 1.0-smoothstep(BUTTE_TOP,1.0,t)
			best = maxf(best,summit[3]*shape)
	return best

## The summit of a grid cell of a kind: [x, y, radius, height, lean, the
## lean's angle], or empty without one; memoised in the Field.
static func _summit(field: TerracedWorldGenerator.Field, cell: Vector2i, kind: int) -> PackedFloat32Array:
	var key := Vector3i(cell.x,cell.y,kind)
	var cached: Variant = field.summits.get(key)
	if cached!=null: return cached
	var spec: Dictionary = SUMMITS[kind]
	var salt := field.owner.world_salt(SALT+kind)
	var result := PackedFloat32Array()
	if TerrainSites.unit(cell,S_CHANCE,salt)<float(spec.chance):
		var grid: float = spec.grid
		var radius: Vector2 = spec.radius
		var height: Vector2 = spec.height
		var lean: Vector2 = spec.lean
		result = [(cell.x+TerrainSites.unit(cell,S_X,salt))*grid,(cell.y+TerrainSites.unit(cell,S_Y,salt))*grid,
			lerpf(radius.x,radius.y,TerrainSites.unit(cell,S_RADIUS,salt)),lerpf(height.x,height.y,TerrainSites.unit(cell,S_HEIGHT,salt)),
			lerpf(lean.x,lean.y,TerrainSites.unit(cell,S_LEAN,salt)),TerrainSites.unit(cell,S_ANGLE,salt)*TAU]
	field.summits[key] = result
	return result

## A broken massif: blunt summits cut by valleys.
static func _massif(field: TerracedWorldGenerator.Field, point: Vector2) -> float:
	var cut := smoothstep(0.0,VALLEY_WIDTH,absf(field.valley.get_noise_2d(point.x,point.y)))
	return _cones(field,point,MASSIF,1.0)*lerpf(VALLEY_FLOOR,1.0,cut)

## A table mountain: the flat top on its talus foot, an upper storey, and
## the buttes before it.
static func _table(field: TerracedWorldGenerator.Field, point: Vector2) -> float:
	var value := field.table.get_noise_2d(point.x,point.y)
	var top := smoothstep(TABLE_TOP.x,TABLE_TOP.y,value)
	var storeys := top*lerpf(TABLE_LOW,1.0,smoothstep(TABLE_UPPER.x,TABLE_UPPER.y,value))
	var foot := TALUS*smoothstep(TABLE_TOP.x-TALUS_BAND,TABLE_TOP.x,value)
	return maxf(maxf(storeys,foot),_cones(field,point,BUTTE,1.0))

## Vector2(the tier a height stands on, the next tier up) of the ladder (m).
static func tier(height: float) -> Vector2:
	var base := floorf(height/LADDER_SPAN)*LADDER_SPAN
	var level := base
	for gap: float in LADDER:
		if height<level+gap: return Vector2(level,level+gap)
		level += gap
	return Vector2(level,level+float(LADDER[0]))
