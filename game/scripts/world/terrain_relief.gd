class_name TerrainRelief
extends RefCounted
## The v6 relief of TerracedWorldGenerator (split out of its Field,
## 2026-09-30): the continuous height of a cell's sample point (continent,
## rolling hills flattened in swamp and desert climates, mountains inside a
## low-frequency mountain mask, each massif with its own height) and the
## natural ground it becomes (cliff bands, passes, rock stairs, micro
## relief). Static functions on a Field (its noise objects and memo caches);
## pure data.

## v6 relief (metres; user 2026-09-29, §3.2). Continent and hills everywhere,
## hills flattened by up to HILL_FLATTEN in swamp and desert climates.
const CONTINENT_METRES := 6.0
const BASE_METRES := 2.2
const HILL_METRES := 3.2
const HILL_FLATTEN := 0.8
## Mountains (user 2026-09-29: a massif about every 600-800 m, each with its
## own height): peak height inside the mask, from x to y by the massif noise
## (natural peaks of about 8-40 m); the mask blends in over a band of the mask
## noise, raised on high continent.
const MOUNTAIN_METRES := Vector2(6.0,40.0)
const MASSIF_SPREAD := Vector2(-0.35,0.35)
const MOUNTAIN_SHAPE := 1.1
const MASK_LOW := -0.05
const MASK_HIGH := 0.45
const MASK_CONTINENT := 0.35
## How fast the mountain mask turns ground into cliff zones (mask x gain).
const MASK_CLIFF_GAIN := 2.0
## Cliff bands: lowland cliffs 2.5 m (1.5-3 m with the micro relief), mountain
## cliffs 6 m (4-8 m). Lowland cliff zones cover a smoothstep band of their
## noise (rare).
const LOWLAND_BAND := 2.5
const MOUNTAIN_BAND := 6.0
const CLIFF_ZONE_LOW := 0.2
const CLIFF_ZONE_HIGH := 0.4
## Bands follow the smooth relief (the mountain and hill noise's first
## SMOOTH_OCTAVES), so walls run in calm lines and small dips never become
## band-deep pits.
const SMOOTH_OCTAVES := 2
## Passes (user 2026-09-29 "passes and steps"): where the pass noise is within
## x of zero they are whole, fading out by y. Inside, the mountains keep the
## smooth relief (a gentler slope) and mountain ground snaps to STAIR_METRES
## rock steps (walked or jumped: at most a jump per 2 m cell on steep ground).
const PASS_WIDTH := Vector2(0.065,0.115)
const STAIR_METRES := 0.5
## Rock stairs (same decision): where the stair noise, read at the wall point
## uphill, is within x of zero (fading out by y), the ground below a wall
## climbs to its edge at STAIR_GRADE (m per m) in STAIR_METRES steps (user
## 2026-09-29: steps up to 1 m, jumped), so most walls have a way up every few
## dozen metres. The slope is probed
## across the neighbour cells; flatter ground than MIN_SLOPE has no wall
## ahead.
const STAIR_WIDTH := Vector2(0.11,0.18)
const STAIR_GRADE := 0.35
const MIN_SLOPE := 0.02
## Hollows (the smooth relief curving up by x..y per m, its Laplacian) get
## stairs all round, so no hollow becomes a pit without a way out.
const HOLLOW_CURVE := Vector2(0.004,0.012)
const MICRO_METRES := 0.5
## Flat climates (fraction of the hills removed): desert and swamp tendencies.
const DESERT_HEAT := Vector2(0.12,0.28)
const DESERT_DRY := Vector2(-0.15,0.0)
const SWAMP_WET := Vector2(0.2,0.35)

## Relief shape at the cell's north-west vertex (the cell's sample point):
## Vector4(continuous height m, mountain mask 0..1, cliffiness 0..1,
## natural ground m). The ground: inside cliff zones the height snaps down
## to its band of the smooth relief (lowland and mountain bands blended by
## the mask), so a band edge is one wall; micro relief keeps plateaus
## alive; mountain passes snap to rock steps, and rock stairs climb to the
## walls (_stairs).
static func shape(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector4:
	var key := Vector2i(x,y)
	var cached: Variant = field.shapes.get(key)
	if cached!=null: return cached
	var at := point(field,x,y)
	var relief := _relief(field,x,y)
	var mask := relief.w
	var zone := smoothstep(CLIFF_ZONE_LOW,CLIFF_ZONE_HIGH,field.cliff_zone.get_noise_2d(at.x,at.y))
	# Without mountains or a cliff zone a pass changes nothing.
	var way := 0.0 if mask<=0.0 and zone<=0.0 else 1.0-smoothstep(PASS_WIDTH.x,PASS_WIDTH.y,absf(field.passes.get_noise_2d(at.x,at.y)))
	var h := relief.x+field.detail.get_noise_2d(at.x,at.y)*_hills(relief)
	if relief.z>0.0:
		var rise := field.mountain.get_noise_2d(at.x,at.y)
		if way>0.0: rise = lerpf(rise,field.mountain_low.get_noise_2d(at.x,at.y)*field.mountain_scale,way)
		h += _peaks(rise,relief.z)
	var cliffs := clampf(mask*MASK_CLIFF_GAIN+zone,0.0,1.0)*(1.0-way)*(1.0-relief.y)
	var ground := h
	if h>=TerracedWorldGenerator.WATER_METRES and cliffs>0.0:
		var parts := _smooth_parts(field,x,y)
		var smooth := parts.x
		# Mountain tiers stand on the lowland's own bands, never below them;
		# the next edge up is the lower of the next tier and the next
		# lowland band.
		var lowland := floorf(parts.y/LOWLAND_BAND)*LOWLAND_BAND
		var tier := floorf(smooth/MOUNTAIN_BAND)*MOUNTAIN_BAND
		var band := lerpf(floorf(smooth/LOWLAND_BAND)*LOWLAND_BAND,maxf(tier,lowland),mask)
		var next := tier+MOUNTAIN_BAND if tier>=lowland else minf(tier+MOUNTAIN_BAND,lowland+LOWLAND_BAND)
		var edge := lerpf(floorf(smooth/LOWLAND_BAND+1.0)*LOWLAND_BAND,next,mask)
		ground = _stairs(field,x,y,smooth,edge,lerpf(h,band,cliffs)+field.micro.get_noise_2d(at.x,at.y)*MICRO_METRES*cliffs,cliffs)
	if way*mask>0.0 and h>=TerracedWorldGenerator.WATER_METRES: ground = lerpf(ground,floorf(ground/STAIR_METRES)*STAIR_METRES,way*mask)
	var result := Vector4(h,mask,cliffs,ground)
	field.shapes[key] = result
	return result

## The cell's sample point in the noise domain.
static func point(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector2:
	return Vector2(x*field.metres+field.offset.x,y*field.metres+field.offset.y)

## Vector4(base height m, flatness 0..1 (swamp and desert climates),
## mountain height m, mountain mask 0..1) at the cell's sample point.
static func _relief(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector4:
	var key := Vector2i(x,y)
	var cached: Variant = field.reliefs.get(key)
	if cached!=null: return cached
	var at := point(field,x,y)
	var land := field.continent.get_noise_2d(at.x,at.y)
	var mask := smoothstep(MASK_LOW,MASK_HIGH,field.mountain_mask.get_noise_2d(at.x,at.y)+land*MASK_CONTINENT)
	var heat := field.temperature.get_noise_2d(at.x,at.y)
	var wet := field.moisture.get_noise_2d(at.x,at.y)
	var desert := smoothstep(DESERT_HEAT.x,DESERT_HEAT.y,heat)*(1.0-smoothstep(DESERT_DRY.x,DESERT_DRY.y,wet))
	var flat := maxf(desert,smoothstep(SWAMP_WET.x,SWAMP_WET.y,wet))*(1.0-mask)
	var tall := lerpf(MOUNTAIN_METRES.x,MOUNTAIN_METRES.y,smoothstep(MASSIF_SPREAD.x,MASSIF_SPREAD.y,field.massif.get_noise_2d(at.x,at.y)))*mask
	var result := Vector4(land*CONTINENT_METRES+BASE_METRES,flat,tall,mask)
	field.reliefs[key] = result
	return result

static func _hills(relief: Vector4) -> float:
	return HILL_METRES*(1.0-HILL_FLATTEN*relief.y)

## Vector2(smooth relief m, its lowland part without the mountains) at the
## cell's sample point: hills and mountains of their first octaves only.
static func _smooth_parts(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector2:
	var key := Vector2i(x,y)
	var cached: Variant = field.smooths.get(key)
	if cached!=null: return cached
	var relief := _relief(field,x,y)
	var at := point(field,x,y)
	var lowland := relief.x+field.detail_low.get_noise_2d(at.x,at.y)*field.detail_scale*_hills(relief)
	var peaks := 0.0 if relief.z<=0.0 else _peaks(field.mountain_low.get_noise_2d(at.x,at.y)*field.mountain_scale,relief.z)
	var result := Vector2(lowland+peaks,lowland)
	field.smooths[key] = result
	return result

static func _peaks(rise: float, tall: float) -> float:
	return pow(maxf(rise*0.5+0.5,0.0),MOUNTAIN_SHAPE)*tall

## The ground with the rock stairs (STAIR_WIDTH): below the next band edge
## uphill (the smooth relief's slope across the neighbour cells) the ground
## climbs to it at STAIR_GRADE where the stair noise at the wall point is
## near zero; so a stair runs straight up to its wall.
static func _stairs(field: TerracedWorldGenerator.Field, x: int, y: int, smooth: float, edge: float, ground: float, cliffs: float) -> float:
	if edge<=smooth: return ground
	var east := _smooth_parts(field,x+1,y).x
	var west := _smooth_parts(field,x-1,y).x
	var south := _smooth_parts(field,x,y+1).x
	var north := _smooth_parts(field,x,y-1).x
	var metres := field.metres
	var up := Vector2(east-west,south-north)/(2.0*metres)
	var slope := up.length()
	if slope<MIN_SLOPE: return ground
	var run := (edge-smooth)/slope
	var ramp := floorf((edge-run*STAIR_GRADE)/STAIR_METRES)*STAIR_METRES
	if ramp<=ground: return ground
	var wall := point(field,x,y)+up/slope*run
	var zone := 1.0-smoothstep(STAIR_WIDTH.x,STAIR_WIDTH.y,absf(field.stairs.get_noise_2d(wall.x,wall.y)))
	var curve := (east+west+south+north-4.0*smooth)/(metres*metres)
	zone = maxf(zone,smoothstep(HOLLOW_CURVE.x,HOLLOW_CURVE.y,curve))
	return lerpf(ground,ramp,zone*cliffs)
