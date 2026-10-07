class_name TerrainRelief
extends RefCounted
## The v6 relief of TerracedWorldGenerator (split out of its Field,
## 2026-09-30): the continuous height of a cell's sample point (continent,
## rolling hills flattened in swamp and desert climates, mountains inside a
## low-frequency mountain mask, each massif with its own height and form,
## TerrainMountains) and the natural ground it becomes (cliff bands and the
## mountains' tier ladder, passes, rock stairs, micro relief). Static functions on a Field (its noise objects and memo caches);
## pure data.

## v6 relief (metres; user 2026-09-29, §3.2). Continent and hills everywhere,
## hills flattened by up to HILL_FLATTEN in swamp and desert climates.
const CONTINENT_METRES := 6.0
const BASE_METRES := 2.2
const HILL_METRES := 3.2
const HILL_FLATTEN := 0.8
## Mountains (user 2026-09-29: a massif about every 600-800 m, each with its
## own height): the height of a massif's highest summits over the lowland,
## from x to y by the massif noise; the mask blends in over a band of the mask
## noise, raised on high continent.
const MOUNTAIN_METRES := Vector2(12.0,32.0)
const MASSIF_SPREAD := Vector2(-0.35,0.35)
const MASK_LOW := -0.05
const MASK_HIGH := 0.45
const MASK_CONTINENT := 0.35
## The mask's finer noise: foothills and lone hills before a massif, bays
## into it (user 2026-10-06: mountains differ in size).
const MASK_OUTLIER := 0.22
## Cliff bands: lowland cliffs 2.5 m (1.5-3 m with the micro relief); the
## mountains' tiers are TerrainMountains.LADDER. Lowland cliff zones cover a
## smoothstep band of their noise (rare).
const LOWLAND_BAND := 2.5
const CLIFF_ZONE_LOW := 0.2
const CLIFF_ZONE_HIGH := 0.4
## Bands follow the smooth relief (the hill noise's first SMOOTH_OCTAVES and
## the mountains' profiles without their roughness), so walls run in calm
## lines and small dips never become band-deep pits.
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
## Vector4(continuous height m, rock 0..1 (the mountain's share,
## TerrainMountains), cliffiness 0..1, natural ground m). The ground: inside
## cliff zones the height snaps down to its band of the smooth relief
## (lowland bands and the mountains' uneven tier ladder blended by the rock),
## so a band edge is one wall; on a mountain's gentle sides only a share of
## each tier is wall and the rest slope; micro relief keeps plateaus alive;
## mountain passes snap to rock steps, and rock stairs climb to the walls
## (_stairs).
static func shape(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector4:
	var key := Vector2i(x,y)
	var cached: Variant = field.shapes.get(key)
	if cached!=null: return cached
	var at := point(field,x,y)
	var relief := _relief(field,x,y)
	var mountain: Vector4 = field.mountains[key]
	var rock := mountain.y
	var zone := smoothstep(CLIFF_ZONE_LOW,CLIFF_ZONE_HIGH,field.cliff_zone.get_noise_2d(at.x,at.y))
	# Without mountains or a cliff zone a pass changes nothing.
	var way := 0.0 if rock<=0.0 and zone<=0.0 else 1.0-smoothstep(PASS_WIDTH.x,PASS_WIDTH.y,absf(field.passes.get_noise_2d(at.x,at.y)))
	var h := relief.x+field.detail.get_noise_2d(at.x,at.y)*_hills(relief)+mountain.x
	# The mountain noise's high octaves roughen the rock, not the passes.
	if rock>0.0 and way<1.0: h += (field.mountain.get_noise_2d(at.x,at.y)-field.mountain_low.get_noise_2d(at.x,at.y)*field.mountain_scale)*mountain.w*rock*(1.0-way)
	var cliffs := clampf(rock*mountain.z+zone,0.0,1.0)*(1.0-way)*(1.0-relief.y)
	var ground := h
	if h>=TerracedWorldGenerator.WATER_METRES and cliffs>0.0:
		var parts := smooth_parts(field,x,y)
		var smooth := parts.x
		# Mountain tiers stand on the lowland's own bands, never below them;
		# the next edge up is the lower of the next tier and the next
		# lowland band. The ladder shifts with its noise.
		var lowland := floorf(parts.y/LOWLAND_BAND)*LOWLAND_BAND
		var shift := 0.0 if rock<=0.0 else field.ladder.get_noise_2d(at.x,at.y)*TerrainMountains.LADDER_SHIFT
		var tiers := TerrainMountains.tier(smooth+shift)-Vector2(shift,shift)
		var band := lerpf(floorf(smooth/LOWLAND_BAND)*LOWLAND_BAND,maxf(tiers.x,lowland),rock)
		var next := tiers.y if tiers.x>=lowland else minf(tiers.y,lowland+LOWLAND_BAND)
		var edge := lerpf(floorf(smooth/LOWLAND_BAND+1.0)*LOWLAND_BAND,next,rock)
		ground = _stairs(field,x,y,smooth,edge,lerpf(h,band,cliffs)+field.micro.get_noise_2d(at.x,at.y)*MICRO_METRES*cliffs,cliffs)
	if way*rock>0.0 and h>=TerracedWorldGenerator.WATER_METRES: ground = lerpf(ground,floorf(ground/STAIR_METRES)*STAIR_METRES,way*rock)
	# A river's channel and valley (TerrainRivers) lower the height and the
	# ground alike.
	var river := TerrainRivers.cut(field,x,y,h,smooth_parts(field,x,y).y,relief.w)
	if river<h:
		field.river_cuts[key] = h-river
		ground = minf(ground,river)
		h = river
	var result := Vector4(h,rock,cliffs,ground)
	field.shapes[key] = result
	return result

## How far (m) a river lowered the continuous height of a cell (0: none).
static func river_cut(field: TerracedWorldGenerator.Field, x: int, y: int) -> float:
	shape(field,x,y)
	return field.river_cuts.get(Vector2i(x,y),0.0)

## The cell's sample point in the noise domain.
static func point(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector2:
	return Vector2(x*field.metres+field.offset.x,y*field.metres+field.offset.y)

## Vector4(base height m, flatness 0..1 (swamp and desert climates), 0,
## mountain mask 0..1) at the cell's sample point; the mountain there
## (TerrainMountains.rise, zero outside the mask) goes to the Field's
## `mountains`. The mask's outline is warped and carries a finer noise, so it
## runs in bays and spurs with hills before it.
static func _relief(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector4:
	var key := Vector2i(x,y)
	var cached: Variant = field.reliefs.get(key)
	if cached!=null: return cached
	var at := point(field,x,y)
	var land := field.continent.get_noise_2d(at.x,at.y)
	var outline := TerrainMountains.warped(field,at,TerrainMountains.MASK_WARP)
	var mask := smoothstep(MASK_LOW,MASK_HIGH,field.mountain_mask.get_noise_2d(outline.x,outline.y)+land*MASK_CONTINENT+field.outlier.get_noise_2d(at.x,at.y)*MASK_OUTLIER)
	var heat := field.temperature.get_noise_2d(at.x,at.y)
	var wet := field.moisture.get_noise_2d(at.x,at.y)
	var desert := smoothstep(DESERT_HEAT.x,DESERT_HEAT.y,heat)*(1.0-smoothstep(DESERT_DRY.x,DESERT_DRY.y,wet))
	var swamp := smoothstep(SWAMP_WET.x,SWAMP_WET.y,wet)
	var result := Vector4(land*CONTINENT_METRES+BASE_METRES,maxf(desert,swamp)*(1.0-mask),0.0,mask)
	field.reliefs[key] = result
	field.mountains[key] = TerrainMountains.rise(field,at,mask,heat,desert,swamp) if mask>0.0 else Vector4.ZERO
	return result

static func _hills(relief: Vector4) -> float:
	return HILL_METRES*(1.0-HILL_FLATTEN*relief.y)

## Vector2(smooth relief m, its lowland part without the mountains) at the
## cell's sample point: the hills of their first octaves and the mountain's
## rise.
static func smooth_parts(field: TerracedWorldGenerator.Field, x: int, y: int) -> Vector2:
	var key := Vector2i(x,y)
	var cached: Variant = field.smooths.get(key)
	if cached!=null: return cached
	var relief := _relief(field,x,y)
	var at := point(field,x,y)
	var lowland := relief.x+field.detail_low.get_noise_2d(at.x,at.y)*field.detail_scale*_hills(relief)
	var result := Vector2(lowland+(field.mountains[key] as Vector4).x,lowland)
	field.smooths[key] = result
	return result

## The ground with the rock stairs (STAIR_WIDTH): below the next band edge
## uphill (the smooth relief's slope across the neighbour cells) the ground
## climbs to it at STAIR_GRADE where the stair noise at the wall point is
## near zero; so a stair runs straight up to its wall.
static func _stairs(field: TerracedWorldGenerator.Field, x: int, y: int, smooth: float, edge: float, ground: float, cliffs: float) -> float:
	if edge<=smooth: return ground
	var east := smooth_parts(field,x+1,y).x
	var west := smooth_parts(field,x-1,y).x
	var south := smooth_parts(field,x,y+1).x
	var north := smooth_parts(field,x,y-1).x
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
