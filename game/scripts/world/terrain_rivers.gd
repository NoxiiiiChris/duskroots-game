class_name TerrainRivers
extends RefCounted
## Rivers (A4.8 part 7, user 2026-10-06: river networks down to the lakes,
## 6 to 10 m wide, deep with fords, meeting a lake flush at its level): a
## river is a winding channel cut into the lowland down below the lakes'
## level, so its water is the lakes' own (one surface, the lakes' beds,
## banks, depth and shore rules) and every river that touches a lake is one
## water with it. The channels follow the zero lines of a slow noise, warped
## into bends: endless, and a pure function of the position alone.
## Along a river its bed changes between deep reaches and fords (a slow
## noise along it) and its width with a second one. Beside the channel the
## ground falls to it as a valley over VALLEY metres. A river lives in the
## lowland only: where the smooth relief rises past LOWLAND, inside the
## mountains and round the spawn the channel fades out into a dry dale
## (the brooks run down it into the river, TerrainStreamRoute).
## Static functions on a Field (its noise objects); pure data.

## Warp of the river noise's domain: reach (m) by the warp noise.
const WARP_METRES := 46.0
## The warp's second axis reads the noise this far (m) away.
const WARP_SHIFT := Vector2(431.0,-277.0)
## Beyond this value of the river noise no channel is near (the cheap test).
const FAR_NOISE := 0.2
## The noise's slope is measured over this span (m); a flatter slope than
## MIN_SLOPE (per m) counts as that (a saddle of the noise would make a
## pond as wide as the valley).
const SLOPE_SPAN := 2.0
const MIN_SLOPE := 0.0022
## Half the channel's flat bed (m), from x to y by the width noise.
const HALF_BED := Vector2(1.4,3.2)
## The bed lies FORD (m) below the lakes' level on a ford and up to DEEP in
## a deep reach; fords lie where the bed noise is below FORD_NOISE.x, the
## bed is at its deepest from FORD_NOISE.y on.
const FORD := 0.35
const DEEP := 2.6
const FORD_NOISE := Vector2(-0.3,0.15)
## The width noise reads the bed noise this far (m) away.
const WIDTH_SHIFT := Vector2(-613.0,389.0)
## The channel's bank climbs from the bed to RIM (m above the lakes) over
## BANK metres; from there the valley rises to the ground over VALLEY.
const RIM := 0.3
const BANK := 2.0
const VALLEY := 14.0
## Rivers are whole where the smooth lowland lies below x (m) and gone from
## y on; inside the mountains (their mask from x to y) they fade the same
## way, and round the spawn from y (m) in to x.
const LOWLAND := Vector2(3.2,5.2)
const MOUNTAIN := Vector2(0.0,0.25)
const SPAWN := Vector2(70.0,110.0)
## The current (current): the smooth lowland is compared this far (m) up
## and down the channel; below a difference of SLACK (m) it slackens.
const CURRENT_PROBE := 40.0
const SLACK := 0.6

## The height (m) the river at a cell's sample point lowers the ground to,
## or INF without one near: `lowland` the smooth lowland there, `mask` the
## mountain mask. The ground takes the lower of its own and this.
static func cut(field: TerracedWorldGenerator.Field, x: int, y: int, height: float, lowland: float, mask: float) -> float:
	var whole := (1.0-smoothstep(LOWLAND.x,LOWLAND.y,lowland))*(1.0-smoothstep(MOUNTAIN.x,MOUNTAIN.y,mask))
	if whole<=0.0: return INF
	whole *= smoothstep(SPAWN.x,SPAWN.y,TerracedWorldGenerator.from_spawn(Vector2(x,y)*field.metres))
	if whole<=0.0: return INF
	var at := TerrainRelief.point(field,x,y)
	var value := _noise(field,at)
	if absf(value)>FAR_NOISE: return INF
	var slope := Vector2(_noise(field,at+Vector2(SLOPE_SPAN,0.0))-value,_noise(field,at+Vector2(0.0,SLOPE_SPAN))-value).length()/SLOPE_SPAN
	var beside := absf(value)/maxf(slope,MIN_SLOPE)
	var half := lerpf(HALF_BED.x,HALF_BED.y,field.river_bed.get_noise_2d(at.x+WIDTH_SHIFT.x,at.y+WIDTH_SHIFT.y)*0.5+0.5)
	if beside>=half+BANK+VALLEY: return INF
	var bed := -lerpf(FORD,DEEP,smoothstep(FORD_NOISE.x,FORD_NOISE.y,field.river_bed.get_noise_2d(at.x,at.y)))
	var target := bed
	if beside>half+BANK: target = lerpf(RIM,maxf(height,RIM),smoothstep(0.0,1.0,(beside-half-BANK)/VALLEY))
	elif beside>half: target = lerpf(bed,RIM,(beside-half)/BANK)
	return lerpf(height,target,whole) if target<height else INF

## The current of the river at a cell (user 2026-10-07: rivers flow,
## faster in mid-channel): the way downstream along the channel, as long as
## its strength (1 on the channel's line, 0 at the top of its bank), or
## ZERO off the channel. A channel runs along the zero line of the river
## noise; downstream is the way along it to the lower smooth lowland
## CURRENT_PROBE metres off on either side, and where both lie within
## SLACK metres of each other the river slackens (no current that turns
## round in the open).
static func current(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector2:
	if TerrainRelief.river_cut(field,x,y)<=0.0: return Vector2.ZERO
	var at := TerrainRelief.point(field,x,y)
	var value := _noise(field,at)
	var gradient := Vector2(_noise(field,at+Vector2(SLOPE_SPAN,0.0))-value,_noise(field,at+Vector2(0.0,SLOPE_SPAN))-value)/SLOPE_SPAN
	var slope := maxf(gradient.length(),MIN_SLOPE)
	var half := lerpf(HALF_BED.x,HALF_BED.y,field.river_bed.get_noise_2d(at.x+WIDTH_SHIFT.x,at.y+WIDTH_SHIFT.y)*0.5+0.5)
	var centre := 1.0-clampf(absf(value)/slope/(half+BANK),0.0,1.0)
	if centre<=0.0 or gradient.is_zero_approx(): return Vector2.ZERO
	var along := Vector2(-gradient.y,gradient.x).normalized()
	var reach := Vector2i((along*CURRENT_PROBE/field.metres).round())
	var fall := TerrainRelief.smooth_parts(field,x-reach.x,y-reach.y).y-TerrainRelief.smooth_parts(field,x+reach.x,y+reach.y).y
	return along*signf(fall)*centre*smoothstep(0.0,SLACK,absf(fall))

## The river noise at a point of the noise domain, its domain warped.
static func _noise(field: TerracedWorldGenerator.Field, at: Vector2) -> float:
	var warp := Vector2(field.river_warp.get_noise_2d(at.x,at.y),field.river_warp.get_noise_2d(at.x+WARP_SHIFT.x,at.y+WARP_SHIFT.y))*WARP_METRES
	return field.river.get_noise_2d(at.x+warp.x,at.y+warp.y)
