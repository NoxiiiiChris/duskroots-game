class_name TerrainDepthRound
extends RefCounted
## The round depth forms (TerrainDepths; A4.8, organic variants user
## 2026-10-01: varied, random, not one shape per kind; sinkholes steeper,
## deeper and larger, varied in size and depth). Every one has its own
## outline: a radius swinging with a few harmonics round the centre and
## stretched along an axis of its own.
##   craters (stone, snow, desert, forest): 10-40 m wide, small ones common;
##     a bowl, a terraced bowl (benches) or a pan (a broad flat floor under
##     steep walls), some with a mound in the middle (an island in a crater
##     lake); the rim's height swings round the crater; a winding gully
##     through the wall and the rim is the walked way in and out; the floor
##     dry or holding a small lake (an oasis in the desert);
##   sinkholes (stone, snow, desert, forest): shafts 6-16 m wide with sheer
##     walls down to TerrainDepths.MAX_DEPTH_METRES, a rubble cone on some
##     floors, and sinkholes 21-28 m wide with a ledge spiralling down the
##     wall to the floor (later a possible cave entrance); below the lakes'
##     level the bottom holds groundwater;
##   mountain lakes (stone, snow, on higher ground): a stepped basin with
##     its own water level cut into the slope and dammed by its rim, some
##     with an island; half of them with an outflow notch in the rim whose
##     stream runs down (TerrainStreams), the others closed.
## Static functions, pure functions of the seed and the world position.

const STEP := TerracedWorldGenerator.STEP_METRES
## Outline: the harmonics round the centre and the share of the radius each
## swings by at most; the stretch along the form's axis at most.
const LOBES := [2.0,3.0,5.0]
const LOBE_SWING := [0.14,0.1,0.06]
const STRETCH := 1.45
## Craters: radius (m; the share squared, so small ones are common), depth
## below the site (m, per climate; larger craters deeper, from x to y of
## it), the rim's height (m), its swing round the crater (share, in up to
## CRATER_RIM_LOBES waves) and its width (share of the radius beyond it), the bowl's bands (steps). Per
## variant: its share, the flat floor (share of the radius) and the wall's
## curve; a terraced bowl has BENCHES benches, each flat over CRATER_BENCH of
## its width. A crater whose floor stays above the lakes' level holds a small
## lake with the chance of its climate, CRATER_LAKE_STEPS of water over the
## floor. A mound: from CRATER_MOUND_RADIUS (m) on, its chance, its radius
## (share of the crater's) and its height (share of the depth; at most
## MOUND_GRADE steps per metre of its radius, so it is walked).
const CRATER_RADIUS := Vector2(5.0,20.0)
const CRATER_DEPTH := {"stone":Vector2(3.0,7.0),"snow":Vector2(3.0,7.0),"desert":Vector2(3.0,6.0),"forest":Vector2(2.0,4.0),"grove":Vector2(2.0,4.0)}
const CRATER_DEEPER := Vector2(0.8,1.6)
const CRATER_RIM := Vector2(0.25,2.25)
const CRATER_RIM_SWING := 0.6
const CRATER_RIM_LOBES := 3
const CRATER_RIM_WIDTH := Vector2(0.3,0.6)
const CRATER_BAND := 2
const CRATER_VARIANTS := {
	"bowl":{"share":0.45,"floor":Vector2(0.25,0.45),"curve":Vector2(1.2,2.0)},
	"terraced":{"share":0.3,"floor":Vector2(0.2,0.35),"curve":Vector2(0.9,1.1)},
	"pan":{"share":0.25,"floor":Vector2(0.6,0.75),"curve":Vector2(0.6,1.0)},
}
const BENCHES := Vector2i(2,3)
const CRATER_BENCH := 0.55
const CRATER_LAKE_CHANCE := {"desert":0.5,"forest":0.35,"grove":0.35,"stone":0.3,"snow":0.3}
const CRATER_LAKE_STEPS := Vector2i(3,6)
const CRATER_MOUND_RADIUS := 11.0
const CRATER_MOUND_CHANCE := 0.45
const CRATER_MOUND := Vector2(0.25,0.45)
const CRATER_MOUND_HEIGHT := Vector2(0.2,0.45)
const MOUND_GRADE := 1.2
const MOUND_CURVE := 1.5
## A crater's gully (the way in and out): its floor climbs GULLY_RISE steps
## per metre from the bowl's floor (a step above a crater lake) through the
## wall and the rim until it meets the ground; its half width (m; a floor of
## 2 m cells stays joined edge to edge), its walls' slope (m outward per m
## up), its bends to the side (m) and their length (m). It leaves toward
## the lowest ground of GULLY_DIRECTIONS directions that it meets within
## GULLY_SLACK (m) beyond the rim's crest height, and meets level (ground at
## most GULLY_DROP steps below its floor there: no way out over a cliff); a
## crater without one is no site.
const GULLY_RISE := 1.0
const GULLY_HALF := Vector2(1.5,2.2)
const GULLY_WALL := 0.35
const GULLY_BEND := Vector2(0.5,1.6)
const GULLY_WAVE := Vector2(10.0,18.0)
const GULLY_DIRECTIONS := 12
const GULLY_SLACK := 6.0
const GULLY_DROP := 2
## The ground along a gully's way is read every GULLY_PROBE cells.
const GULLY_PROBE := 0.5
## Sinkholes: a shaft's radius (m; the share squared) and depth (m); a
## funnel lip of x to y m deep and wide round it. A rubble cone on a shaft's
## floor: its chance, how far from the middle it stands and its radius
## (shares of the shaft's), its height (share of the depth).
const SINKHOLE_RADIUS := Vector2(3.0,8.0)
const SINKHOLE_DEPTH := Vector2(9.0,16.0)
const LIP_DEPTH := Vector2(0.5,2.0)
const LIP_WIDTH := Vector2(1.5,4.0)
const RUBBLE_CHANCE := 0.6
const RUBBLE_OFFSET := Vector2(0.2,0.7)
const RUBBLE_RADIUS := Vector2(0.5,0.9)
const RUBBLE_HEIGHT := Vector2(0.15,0.4)
## Spiral sinkholes: their chance, radius (m) and how much of the outline's
## swing they keep (a near-round shaft, so the ledge keeps its width). The
## ledge is LEDGE_METRES wide at the narrowest (2 m cells stay joined edge
## to edge), winds inward by its width per turn down to the floor in the
## middle (SPIRAL_CORE of the radius) and falls SPIRAL_GRADE steps per metre
## walked. It starts level with the lowest ground of SPIRAL_DIRECTIONS
## directions round the rim, toward it, so it is stepped onto there.
const SPIRAL_CHANCE := 0.4
const SPIRAL_RADIUS := Vector2(10.5,14.0)
const SPIRAL_CALM := 0.15
const LEDGE_METRES := 3.2
const SPIRAL_CORE := 0.15
const SPIRAL_GRADE := 0.8
const SPIRAL_DIRECTIONS := 16
## Mountain lakes: radius and bed depth (m), the bed's curve and bands
## (steps), the least height of the lake above the lakes' level (m), the rim
## kept LAKE_BANK steps above the lake's level round the basin (m). A closed
## lake stands LAKE_RIM_FILL steps above the lowest ground of its basin and
## rim (the dam on the downhill side), one with an outflow OUTFLOW_FILL steps
## above the lowest ground out to its notch's end (its water leaves over
## level ground); both cut into the slope above, at most LAKE_HEADWALL steps
## deep (steeper ground is no site). An island: from LAKE_ISLAND_RADIUS (m) on, its chance, how far
## from the middle it lies and its radius (shares of the lake's), its height
## over the water (steps).
const LAKE_RADIUS := Vector2(6.0,16.0)
const LAKE_DEPTH := Vector2(1.5,4.0)
const LAKE_SHAPE := Vector2(0.5,1.2)
const LAKE_BAND := 2
const LAKE_MIN_METRES := 6.0
const LAKE_RIM := 4.5
const LAKE_RIM_FILL := 6
const OUTFLOW_FILL := 1
const LAKE_BANK := 1
const LAKE_HEADWALL := 48
const LAKE_ISLAND_RADIUS := 9.0
const LAKE_ISLAND_CHANCE := 0.35
const LAKE_ISLAND_OFFSET := Vector2(0.0,0.45)
const LAKE_ISLAND := Vector2(0.15,0.3)
const LAKE_ISLAND_STEPS := Vector2i(1,4)
## Outflows (user 2026-09-30: mixed, with and without): the chance, how far
## beyond the rim (m) the lowest of OUTFLOW_DIRECTIONS is read, the notch's
## half width (m) and how far (m) beyond the basin it cuts the rim down.
const OUTFLOW_CHANCE := 0.5
const OUTFLOW_PROBE := 8.0
const OUTFLOW_DIRECTIONS := 16
const NOTCH_HALF := 1.2
const NOTCH_REACH := 4.0
## Hash indices of a round form's values (TerrainSites.unit; TerrainDepths
## keeps those below 16): the outline's (a swing and a phase per harmonic),
## then the forms' own.
enum {V_AXIS = 16, V_STRETCH = 17, V_SWING = 18, V_PHASE = 21, V_RADIUS = 24, V_DEPTH = 25, V_VARIANT = 26, V_FLOOR = 27, V_CURVE = 28,
	V_BENCHES = 29, V_RIM = 30, V_RIM_WIDTH = 31, V_RIM_SWING = 32, V_RIM_LOBES = 33, V_RIM_PHASE = 34, V_MOUND = 35, V_MOUND_RADIUS = 36,
	V_MOUND_HEIGHT = 37, V_MOUND_ANGLE = 38, V_MOUND_OFFSET = 39, V_LAKE = 40, V_LAKE_STEPS = 41, V_GULLY_HALF = 42, V_GULLY_BEND = 43,
	V_GULLY_WAVE = 44, V_GULLY_PHASE = 45, V_LIP = 46, V_LIP_WIDTH = 47, V_SPIRAL_TURN = 49, V_SHAPE = 50,
	V_OUTFLOW = 51, V_ISLAND_STEPS = 52}
## A gully's values: its direction, the level it starts at (steps), where it
## starts and ends along its direction (m from the centre), its half width,
## its bends (m), their wave number (1/m) and phase.
enum {G_X, G_Y, G_LEVEL, G_START, G_END, G_HALF, G_BEND, G_WAVE, G_PHASE}
## A spiral's values: the angle it starts at, its turning sense, the ledge's
## width (share of the radius), the radius its fall is measured on (m).
enum {P_START, P_TURN, P_LEDGE, P_RADIUS}
## A mound's or island's values: its centre (m), its radius (m), its height
## (steps).
enum {M_X, M_Y, M_RADIUS, M_HEIGHT}

static func _unit(region: Vector2i, index: int, salt: int) -> float:
	return TerrainSites.unit(region,index,salt)

## Gives a round form its outline: {radius (m), axis, stretch, lobes (a
## swing and a phase per harmonic), extent (m, the outline's farthest
## point), inner (m, its nearest)}. `calm` scales the swing and the stretch.
static func _outline(form: Dictionary, region: Vector2i, salt: int, radius: float, calm: float) -> void:
	var lobes := PackedFloat32Array()
	var swing := 0.0
	for i in range(LOBES.size()):
		var share := float(LOBE_SWING[i])*_unit(region,V_SWING+i,salt)*calm
		lobes.append(share)
		lobes.append(_unit(region,V_PHASE+i,salt)*TAU)
		swing += share
	var stretch := lerpf(1.0,STRETCH,_unit(region,V_STRETCH,salt)*calm)
	form.radius = radius
	form.axis = Vector2.from_angle(_unit(region,V_AXIS,salt)*TAU)
	form.stretch = stretch
	form.lobes = lobes
	form.extent = radius*stretch*(1.0+swing)
	form.inner = radius/stretch*(1.0-swing)

## Vector2(a point's distance from a round form's centre in radii of its
## outline there, its angle round the centre).
static func polar(form: Dictionary, point: Vector2) -> Vector2:
	var offset := point-(form.centre as Vector2)
	var axis: Vector2 = form.axis
	var stretch: float = form.stretch
	var local := Vector2(offset.dot(axis)/stretch,offset.dot(Vector2(-axis.y,axis.x))*stretch)
	var angle := local.angle()
	var lobes: PackedFloat32Array = form.lobes
	var swing := 1.0
	for i in range(LOBES.size()): swing += lobes[i*2]*sin(float(LOBES[i])*angle+lobes[i*2+1])
	return Vector2(local.length()/(float(form.radius)*swing),angle)

## How far (m) a point lies beyond a round form's outline, from its polar
## distance `r` (above 1).
static func _beyond(form: Dictionary, point: Vector2, r: float) -> float:
	return point.distance_to(form.centre)*(r-1.0)/r

## A cone of rubble, a mound or an island at a point: its height there
## (steps), 0 outside.
static func _mound_at(mound: PackedFloat32Array, point: Vector2) -> int:
	if mound.is_empty(): return 0
	var t := point.distance_to(Vector2(mound[M_X],mound[M_Y]))/mound[M_RADIUS]
	return 0 if t>=1.0 else roundi(mound[M_HEIGHT]*pow(1.0-t,MOUND_CURVE))

## A crater (CRATER_*), on dry ground: {the outline, variant, floor (steps),
## floor_share, curve, benches, rim (steps), rim_width (share), rim_swing
## (Vector3: share, harmonic, phase), mound, lake (water level or
## NO_TABLE), gully}.
static func crater(field: TerracedWorldGenerator.Field, region: Vector2i, result: Dictionary, salt: int) -> Dictionary:
	var climate := str(result.climate)
	var size := _unit(region,V_RADIUS,salt)
	_outline(result,region,salt,TerrainDepths.ranged(CRATER_RADIUS,size*size),1.0)
	var depth_range: Vector2 = CRATER_DEPTH.get(climate,CRATER_DEPTH.forest)
	var depth := mini(roundi(TerrainDepths.ranged(depth_range,_unit(region,V_DEPTH,salt))*TerrainDepths.ranged(CRATER_DEEPER,size)/STEP),TerrainDepths.MAX_DEPTH_STEPS)
	var floor := int(result.base)-depth
	var roll := _unit(region,V_VARIANT,salt)
	var variant := ""
	for name: String in CRATER_VARIANTS:
		variant = name
		roll -= float(CRATER_VARIANTS[name].share)
		if roll<0.0: break
	var spec: Dictionary = CRATER_VARIANTS[variant]
	result.variant = variant
	result.floor = floor
	result.floor_share = TerrainDepths.ranged(spec.floor,_unit(region,V_FLOOR,salt))
	result.curve = TerrainDepths.ranged(spec.curve,_unit(region,V_CURVE,salt))
	result.benches = BENCHES.x+int(_unit(region,V_BENCHES,salt)*(BENCHES.y-BENCHES.x+1)) if variant=="terraced" else 0
	result.rim = roundi(TerrainDepths.ranged(CRATER_RIM,_unit(region,V_RIM,salt))/STEP)
	result.rim_width = TerrainDepths.ranged(CRATER_RIM_WIDTH,_unit(region,V_RIM_WIDTH,salt))
	result.rim_swing = Vector3(CRATER_RIM_SWING*_unit(region,V_RIM_SWING,salt),1.0+floorf(_unit(region,V_RIM_LOBES,salt)*float(CRATER_RIM_LOBES)),_unit(region,V_RIM_PHASE,salt)*TAU)
	result.mound = PackedFloat32Array()
	var centre: Vector2 = result.centre
	if float(result.radius)>=CRATER_MOUND_RADIUS and _unit(region,V_MOUND,salt)<CRATER_MOUND_CHANCE:
		var wide := float(result.inner)*TerrainDepths.ranged(CRATER_MOUND,_unit(region,V_MOUND_RADIUS,salt))
		result.mound = PackedFloat32Array([centre.x,centre.y,wide,minf(float(depth)*TerrainDepths.ranged(CRATER_MOUND_HEIGHT,_unit(region,V_MOUND_HEIGHT,salt)),wide*MOUND_GRADE)])
	result.lake = TerrainDepths.NO_TABLE
	if floor>TerracedWorldGenerator.WATER_LEVEL and _unit(region,V_LAKE,salt)<float(CRATER_LAKE_CHANCE.get(climate,0.0)):
		result.lake = floor+CRATER_LAKE_STEPS.x+int(_unit(region,V_LAKE_STEPS,salt)*(CRATER_LAKE_STEPS.y-CRATER_LAKE_STEPS.x+1))
	var round_reach := float(result.extent)*(1.0+float(result.rim_width))+field.metres
	if not TerrainSites.dry_round(field,centre,round_reach): return {"kind":TerrainSites.NONE}
	result.gully = _gully(field,region,result,salt)
	if (result.gully as PackedFloat32Array).is_empty(): return {"kind":TerrainSites.NONE}
	return TerrainDepths.reaching(result,maxf(round_reach,(result.gully as PackedFloat32Array)[G_END]+GULLY_HALF.y+GULLY_BEND.y+field.metres))

## The gully of a crater (G_*): toward the lowest ground beyond the rim that
## its floor meets, empty where none of GULLY_DIRECTIONS does.
static func _gully(field: TerracedWorldGenerator.Field, region: Vector2i, form: Dictionary, salt: int) -> PackedFloat32Array:
	var centre: Vector2 = form.centre
	var metres := field.metres
	var lake := int(form.lake)
	var start := int(form.floor) if lake==TerrainDepths.NO_TABLE else maxi(int(form.floor),lake+1)
	var crest := int(form.base)+ceili(float(form.rim)*(1.0+CRATER_RIM_SWING))
	var ways := []
	for i in range(GULLY_DIRECTIONS):
		var way := Vector2.from_angle(TAU*float(i)/float(GULLY_DIRECTIONS))
		# The outline's radius along the way (polar is linear along a ray).
		var radius := 1.0/polar(form,centre+way).x
		var probe := centre+way*(radius*(1.0+float(form.rim_width))+metres)
		ways.append([field.base_level(floori(probe.x/metres),floori(probe.y/metres)),i,way,radius])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0])<int(b[0]) or (int(a[0])==int(b[0]) and int(a[1])<int(b[1])))
	for entry: Array in ways:
		var way: Vector2 = entry[2]
		var radius: float = entry[3]
		var from := radius*float(form.floor_share)
		var end := from+(float(crest-start)+GULLY_SLACK/STEP)/GULLY_RISE
		# The floor meets the ground beyond the rim.
		var s := radius*(1.0+float(form.rim_width))
		while s<=end:
			var at := centre+way*s
			var above := start+floori((s-from)*GULLY_RISE)-field.base_level(floori(at.x/metres),floori(at.y/metres))
			if above>GULLY_DROP: break
			if above>=0:
				return PackedFloat32Array([way.x,way.y,float(start),from,s+metres,TerrainDepths.ranged(GULLY_HALF,_unit(region,V_GULLY_HALF,salt)),
					TerrainDepths.ranged(GULLY_BEND,_unit(region,V_GULLY_BEND,salt)),TAU/TerrainDepths.ranged(GULLY_WAVE,_unit(region,V_GULLY_WAVE,salt)),_unit(region,V_GULLY_PHASE,salt)*TAU])
			s += metres*GULLY_PROBE
	return PackedFloat32Array()

## The level a crater's gully carves a point to (NO_CARVE outside it).
static func _gully_at(form: Dictionary, point: Vector2) -> int:
	var gully: PackedFloat32Array = form.gully
	var offset := point-(form.centre as Vector2)
	var ahead := offset.x*gully[G_X]+offset.y*gully[G_Y]
	if ahead<gully[G_START] or ahead>gully[G_END]: return TerrainDepths.NO_CARVE
	var outside := absf(offset.y*gully[G_X]-offset.x*gully[G_Y]-gully[G_BEND]*sin(ahead*gully[G_WAVE]+gully[G_PHASE]))-gully[G_HALF]
	var level := int(gully[G_LEVEL])+floori((ahead-gully[G_START])*GULLY_RISE)
	return level if outside<=0.0 else level+floori(outside/GULLY_WALL/STEP)

## A crater at a point (TerrainDepths.shape_at).
static func crater_at(form: Dictionary, point: Vector2) -> Vector3i:
	var at := polar(form,point)
	var r := at.x
	var floor := int(form.floor)
	var carve := _gully_at(form,point)
	var raise := TerrainDepths.NO_RAISE
	var table := TerrainDepths.NO_TABLE
	var rim_width: float = form.rim_width
	if r<=1.0+rim_width:
		var swing: Vector3 = form.rim_swing
		var rim := maxi(roundi(float(form.rim)*(1.0+swing.x*sin(swing.y*at.y+swing.z))),0)
		if r<=1.0:
			table = int(form.lake)
			var share: float = form.floor_share
			var bowl := floor
			if r>share:
				# The wall rises in bands from the floor to the rim's crest; a
				# terraced one in benches.
				var t := pow((r-share)/(1.0-share),float(form.curve))
				var benches := int(form.benches)
				if benches>0:
					var rung := t*float(benches)
					t = (floorf(rung)+smoothstep(CRATER_BENCH,1.0,rung-floorf(rung)))/float(benches)
				bowl = floor+floori(t*float(int(form.base)+rim-floor)/CRATER_BAND)*CRATER_BAND
			carve = mini(carve,maxi(bowl,floor+_mound_at(form.mound,point)))
		else: raise = int(form.base)+roundi(float(rim)*(1.0-(r-1.0)/rim_width))
	return Vector3i(carve,raise,table)

## A sinkhole (SINKHOLE_*, SPIRAL_*), on dry ground: {the outline, variant,
## bottom (steps), lip (steps), lip_width (m), mound (a shaft's rubble),
## spiral (P_*, or empty), top (steps, where a spiral's ledge starts)}.
static func sinkhole(field: TerracedWorldGenerator.Field, region: Vector2i, result: Dictionary, salt: int) -> Dictionary:
	var size := _unit(region,V_RADIUS,salt)
	var spiral := _unit(region,V_VARIANT,salt)<SPIRAL_CHANCE
	_outline(result,region,salt,TerrainDepths.ranged(SPIRAL_RADIUS,size) if spiral else TerrainDepths.ranged(SINKHOLE_RADIUS,size*size),SPIRAL_CALM if spiral else 1.0)
	var depth := roundi(TerrainDepths.ranged(SINKHOLE_DEPTH,_unit(region,V_DEPTH,salt))/STEP)
	var lip := roundi(TerrainDepths.ranged(LIP_DEPTH,_unit(region,V_LIP,salt))/STEP)
	var centre: Vector2 = result.centre
	result.variant = "spiral" if spiral else "shaft"
	result.lip = lip
	result.lip_width = TerrainDepths.ranged(LIP_WIDTH,_unit(region,V_LIP_WIDTH,salt))
	result.spiral = PackedFloat32Array()
	result.mound = PackedFloat32Array()
	if spiral:
		var inner: float = result.inner
		var ledge := LEDGE_METRES/inner
		var top := int(result.base)-lip
		var start := 0.0
		for i in range(SPIRAL_DIRECTIONS):
			var way := Vector2.from_angle(TAU*float(i)/float(SPIRAL_DIRECTIONS))
			var probe := centre+way*(1.0/polar(result,centre+way).x+field.metres)
			var ground := field.base_level(floori(probe.x/field.metres),floori(probe.y/field.metres))
			# Never deeper than the forms may cut.
			if ground<top and ground>=int(result.base)-TerrainDepths.MAX_DEPTH_STEPS:
				top = ground
				start = polar(result,probe).y
		result.top = top
		result.spiral = PackedFloat32Array([start,1.0 if _unit(region,V_SPIRAL_TURN,salt)<0.5 else -1.0,ledge,inner])
		# No deeper than its ledge leads.
		depth = mini(depth,int(result.base)-top+floori(_spiral_fall(result.spiral,(1.0-SPIRAL_CORE)/ledge-1.0)))
	elif _unit(region,V_MOUND,salt)<RUBBLE_CHANCE:
		var radius: float = result.inner
		var middle := centre+Vector2.from_angle(_unit(region,V_MOUND_ANGLE,salt)*TAU)*radius*TerrainDepths.ranged(RUBBLE_OFFSET,_unit(region,V_MOUND_OFFSET,salt))
		result.mound = PackedFloat32Array([middle.x,middle.y,radius*TerrainDepths.ranged(RUBBLE_RADIUS,_unit(region,V_MOUND_RADIUS,salt)),
			float(depth)*TerrainDepths.ranged(RUBBLE_HEIGHT,_unit(region,V_MOUND_HEIGHT,salt))])
	result.bottom = int(result.base)-depth
	var reach := float(result.extent)+float(result.lip_width)+field.metres
	return TerrainDepths.reaching(result,reach) if TerrainSites.dry_round(field,centre,reach) else {"kind":TerrainSites.NONE}

## How far (steps) a spiral's ledge has fallen after `turns` turns: it falls
## SPIRAL_GRADE per metre walked, and each turn is shorter than the last.
static func _spiral_fall(spiral: PackedFloat32Array, turns: float) -> float:
	var ledge := spiral[P_LEDGE]
	return SPIRAL_GRADE*TAU*spiral[P_RADIUS]*(turns*(1.0-0.5*ledge)-ledge*turns*turns*0.5)

## A sinkhole at a point (TerrainDepths.shape_at).
static func sinkhole_at(form: Dictionary, point: Vector2) -> Vector3i:
	var at := polar(form,point)
	if at.x<=1.0:
		var level := int(form.bottom)
		var spiral: PackedFloat32Array = form.spiral
		if spiral.is_empty(): level += _mound_at(form.mound,point)
		elif at.x>SPIRAL_CORE:
			# The ledge of a turn lies a ledge's width inside the turn before.
			var phase := fposmod((at.y-spiral[P_START])*spiral[P_TURN]/TAU,1.0)
			var band := floorf((1.0-at.x)/spiral[P_LEDGE]-phase)
			var top := int(form.top)
			level = top if band<0.0 else maxi(top-floori(_spiral_fall(spiral,band+phase)),level)
		return Vector3i(level,TerrainDepths.NO_RAISE,TerrainDepths.NO_TABLE)
	var lip := _beyond(form,point,at.x)
	var width: float = form.lip_width
	if lip<=width: return Vector3i(int(form.base)-roundi(float(form.lip)*(1.0-lip/width)),TerrainDepths.NO_RAISE,TerrainDepths.NO_TABLE)
	return Vector3i(TerrainDepths.NO_CARVE,TerrainDepths.NO_RAISE,TerrainDepths.NO_TABLE)

## A mountain lake (LAKE_*) on high ground that holds its basin and rim:
## {the outline, level, depth (steps), shape, island, outflow (Vector2
## direction or ZERO), source}.
static func lake(field: TerracedWorldGenerator.Field, region: Vector2i, result: Dictionary, salt: int) -> Dictionary:
	_outline(result,region,salt,TerrainDepths.ranged(LAKE_RADIUS,_unit(region,V_RADIUS,salt)),1.0)
	var centre: Vector2 = result.centre
	var extent: float = result.extent
	var reach := extent+LAKE_RIM
	var metres := field.metres
	var flowing := _unit(region,V_OUTFLOW,salt)<OUTFLOW_CHANCE
	var around := reach+(NOTCH_REACH+metres if flowing else 0.0)
	var lowest := TerrainDepths.NO_CARVE
	var highest := TerrainDepths.NO_RAISE
	for y in range(floori((centre.y-around)/metres),floori((centre.y+around)/metres)+1):
		for x in range(floori((centre.x-around)/metres),floori((centre.x+around)/metres)+1):
			var distance := ((Vector2(x,y)+Vector2(0.5,0.5))*metres).distance_to(centre)
			if distance>around: continue
			if field.lake_ground(x,y): return {"kind":TerrainSites.NONE}
			var ground := field.base_level(x,y)
			lowest = mini(lowest,ground)
			if distance<=extent: highest = maxi(highest,ground)
	var level := lowest+(OUTFLOW_FILL if flowing else LAKE_RIM_FILL)
	if float(level)*STEP<LAKE_MIN_METRES or highest-level>LAKE_HEADWALL: return {"kind":TerrainSites.NONE}
	result.level = level
	result.depth = roundi(TerrainDepths.ranged(LAKE_DEPTH,_unit(region,V_DEPTH,salt))/STEP)
	result.shape = TerrainDepths.ranged(LAKE_SHAPE,_unit(region,V_SHAPE,salt))
	result.variant = "closed"
	result.island = PackedFloat32Array()
	var inner: float = result.inner
	if float(result.radius)>=LAKE_ISLAND_RADIUS and _unit(region,V_MOUND,salt)<LAKE_ISLAND_CHANCE:
		var middle := centre+Vector2.from_angle(_unit(region,V_MOUND_ANGLE,salt)*TAU)*inner*TerrainDepths.ranged(LAKE_ISLAND_OFFSET,_unit(region,V_MOUND_OFFSET,salt))
		result.island = PackedFloat32Array([middle.x,middle.y,inner*TerrainDepths.ranged(LAKE_ISLAND,_unit(region,V_MOUND_RADIUS,salt)),
			float(LAKE_ISLAND_STEPS.x+int(_unit(region,V_ISLAND_STEPS,salt)*(LAKE_ISLAND_STEPS.y-LAKE_ISLAND_STEPS.x+1)))])
	result.outflow = Vector2.ZERO
	if flowing:
		# Out toward the lowest ground beyond the rim.
		var best := TerrainDepths.NO_CARVE
		for i in range(OUTFLOW_DIRECTIONS):
			var way := Vector2.from_angle(TAU*float(i)/float(OUTFLOW_DIRECTIONS))
			var probe := centre+way*(reach+OUTFLOW_PROBE)
			var ground := field.base_level(floori(probe.x/metres),floori(probe.y/metres))
			if ground<best:
				best = ground
				result.outflow = way
		if best>=level:
			# No lower ground to flow to: a closed lake at its own level.
			result.outflow = Vector2.ZERO
			level = lowest+LAKE_RIM_FILL
			if highest-level>LAKE_HEADWALL: return {"kind":TerrainSites.NONE}
			result.level = level
		else:
			var way: Vector2 = result.outflow
			var spring := centre+way*(1.0/polar(result,centre+way).x+metres*0.5)
			result.source = Vector2i(floori(spring.x/metres),floori(spring.y/metres))
			result.variant = "outflow"
	return TerrainDepths.reaching(result,reach+NOTCH_REACH+metres)

## A mountain lake at a point (TerrainDepths.shape_at).
static func lake_at(form: Dictionary, point: Vector2) -> Vector3i:
	var r := polar(form,point).x
	var level := int(form.level)
	var result := Vector3i(TerrainDepths.NO_CARVE,TerrainDepths.NO_RAISE,TerrainDepths.NO_TABLE)
	if r<=1.0:
		# The bed steps down in bands toward the middle, a step below the
		# water at the shore; an island stands out of it.
		var island := _mound_at(form.island,point)
		if island>0: result = Vector3i(TerrainDepths.NO_CARVE,level+island,level)
		else: result = Vector3i(level-1-floori(pow(1.0-r,float(form.shape))*float(form.depth)/LAKE_BAND)*LAKE_BAND,TerrainDepths.NO_RAISE,level)
	elif _beyond(form,point,r)<=LAKE_RIM: result = Vector3i(TerrainDepths.NO_CARVE,level+LAKE_BANK,level)
	var outflow: Vector2 = form.outflow
	if outflow!=Vector2.ZERO and r>1.0:
		# The notch: the rim cut down to the water's level along the outflow.
		var offset := point-(form.centre as Vector2)
		var ahead := offset.dot(outflow)
		if ahead>0.0 and ahead<float(form.extent)+LAKE_RIM+NOTCH_REACH and absf(offset.dot(Vector2(-outflow.y,outflow.x)))<=NOTCH_HALF: result = Vector3i(level,TerrainDepths.NO_RAISE,level)
	return result
