class_name TerrainDepths
extends TerrainSites
## Depth forms (A4.8 part 2, alpha-plan §3.2 "Depth variation A4.8", user
## 2026-09-30): about one form per 150-250 m (one site per REGION_CELLS
## region, its chance by the climate at the site), landscape only for now:
##   gorges: a winding floor 2-4 m wide carved along a path. In the
##     mountains (stone, snow) up to MAX_DEPTH_METRES deep through the
##     ridges, the floor climbing walkably from both ends (graded); desert
##     canyons alike with a dry floor; sunken lanes 1-3 m deep in forest and
##     grass; half-flooded channels in the swamp (their floor below the
##     lakes' level holds groundwater, TerracedWorldGenerator.Field.is_water);
##   craters (stone, snow, desert, forest): a stepped bowl 10-30 m wide with
##     a raised rim, its floor dry or holding a small lake (an oasis in the
##     desert);
##   sinkholes (stone, snow, desert, forest): a steep shaft 4-10 m wide and
##     up to MAX_DEPTH_METRES deep (later a possible cave entrance, A4.6);
##     below the lakes' level its bottom holds groundwater;
##   mountain lakes (stone, snow, on higher terraces): a stepped basin with
##     its own water level, the terrace's; half of them with an outflow notch
##     in the rim whose stream runs down (TerrainStreams).
## Deeper gorges get wider (user 2026-09-30: about WIDEN_PER_DEPTH m of width
## per metre of depth): their walls step back as they rise. A form carves
## the terrain and raises crater and lake rims in whole 0.25 m steps after
## the one-cell despeckle (Field.terrain_level), so narrow floors survive.
## Volcano craters are reserved for the ash biome's package.
## Pure functions of the seed and the world position (sites memoised for the
## world, TerrainSites): every chunk sees the same forms.

const REGION_CELLS := 96
## A site's centre keeps this many cells from its region's edge.
const MARGIN_CELLS := 16
enum {GORGE = 1, CRATER, SINKHOLE, LAKE}
const KIND_NAMES := ["none","gorge","crater","sinkhole","lake"]
## Per climate at the site: the chance of a form and the shares of its kinds.
const BIOME_FORMS := {
	"stone":[1.0,[[GORGE,0.35],[CRATER,0.2],[SINKHOLE,0.2],[LAKE,0.25]]],
	"snow":[1.0,[[GORGE,0.4],[CRATER,0.15],[SINKHOLE,0.15],[LAKE,0.3]]],
	"desert":[0.9,[[GORGE,0.45],[CRATER,0.3],[SINKHOLE,0.25]]],
	"forest":[0.85,[[GORGE,0.4],[CRATER,0.3],[SINKHOLE,0.3]]],
	"grove":[0.85,[[GORGE,0.4],[CRATER,0.3],[SINKHOLE,0.3]]],
	"grass":[0.7,[[GORGE,1.0]]],
	"swamp":[0.8,[[GORGE,1.0]]],
}
## The gorge style per climate and per style: path length, floor width and
## depth (m); graded styles cut through the relief, the floor climbing from
## both ends at most FLOOR_RISE steps per cell and at most the depth below
## the ground; the others follow the ground at the depth, fading in over
## TAPER_METRES from both ends. `lowest`: the floor's lowest level (steps;
## canyons and lanes stay dry above the lakes' level, channels sink below
## it and hold groundwater).
const GORGE_STYLE := {"stone":"gorge","snow":"gorge","desert":"canyon","forest":"lane","grove":"lane","grass":"lane","swamp":"channel"}
const GORGE_STYLES := {
	"gorge":{"length":Vector2(70.0,120.0),"floor":Vector2(2.5,4.0),"depth":Vector2(8.0,16.0),"graded":true,"lowest":1},
	"canyon":{"length":Vector2(80.0,130.0),"floor":Vector2(3.0,4.0),"depth":Vector2(5.0,12.0),"graded":true,"lowest":1},
	"lane":{"length":Vector2(50.0,90.0),"floor":Vector2(2.0,3.0),"depth":Vector2(1.0,3.0),"graded":false,"lowest":1},
	"channel":{"length":Vector2(50.0,100.0),"floor":Vector2(2.5,4.0),"depth":Vector2(1.5,2.5),"graded":false,"lowest":TerrainEdits.MIN_HEIGHT},
}
## Path points (a winding polyline) and their sideways offset (share of the
## length).
const PATH_POINTS := 7
const MEANDER := 0.1
## Graded floors run straight between the ends' ground (never above the
## ground, never deeper than the style's depth); a floor rising more than
## FLOOR_STEP steps from one cell to the next is no way through. Of
## GORGE_DIRECTIONS path directions the one carving deepest wins.
const FLOOR_STEP := 2
const GORGE_DIRECTIONS := 6
const TAPER_METRES := 12.0
## Width added per metre of depth (user 2026-09-30); half of it per side.
const WIDEN_PER_DEPTH := 0.7
## Deepest form (user 2026-09-30: up to 16 m).
const MAX_DEPTH_METRES := 16.0
## Graded gorges (and lanes) with a floor dropping at least this many steps
## from end to end carry a stream from their high end with this chance
## (user: "often a stream on the floor").
const GORGE_STREAM_DROP := 4
const GORGE_STREAM_CHANCE := 0.6
## Craters: radius (m), depth below the site (m, per climate), rim height (m)
## and width (share of the radius beyond it), the flat floor (share of the
## radius), the bowl's curve and its bands (steps). A crater whose floor
## stays above the lakes' level holds a small lake with the chance of its
## climate, CRATER_LAKE_STEPS of water over the floor.
const CRATER_RADIUS := Vector2(5.0,15.0)
const CRATER_DEPTH := {"stone":Vector2(3.0,7.0),"snow":Vector2(3.0,7.0),"desert":Vector2(3.0,6.0),"forest":Vector2(2.0,4.0),"grove":Vector2(2.0,4.0)}
const CRATER_RIM := Vector2(0.75,2.0)
const CRATER_RIM_WIDTH := 0.4
const CRATER_FLOOR := 0.4
const CRATER_SHAPE := 1.6
const CRATER_BAND := 2
const CRATER_LAKE_CHANCE := {"desert":0.5,"forest":0.35,"grove":0.35,"stone":0.3,"snow":0.3}
const CRATER_LAKE_STEPS := Vector2i(3,6)
## Sinkholes: radius (m) and depth (m); a funnel lip LIP_STEPS deep and
## LIP_METRES wide around the shaft.
const SINKHOLE_RADIUS := Vector2(2.0,5.0)
const SINKHOLE_DEPTH := Vector2(6.0,16.0)
const LIP_STEPS := 2
const LIP_METRES := 1.5
## Mountain lakes: radius and bed depth (m), the least height of the site
## above the lakes' level (m, "higher terraces"), the rim kept at the lake's
## level round the basin (m) and how many steps it may be raised (a terrace
## falling away further rejects the site), the bed's bands and curve.
const LAKE_RADIUS := Vector2(6.0,12.0)
const LAKE_DEPTH := Vector2(1.5,4.0)
const LAKE_MIN_METRES := 8.0
const LAKE_RIM := 2.5
const LAKE_RIM_FILL := 4
const LAKE_BAND := 2
const LAKE_SHAPE := 0.7
## Outflows (user 2026-09-30: mixed, with and without): the chance, how far
## beyond the rim (m) the lowest of OUTFLOW_DIRECTIONS is read, the notch's
## half width (m) and how far (m) beyond the basin it cuts the rim down.
const OUTFLOW_CHANCE := 0.5
const OUTFLOW_PROBE := 8.0
const OUTFLOW_DIRECTIONS := 16
const NOTCH_HALF := 1.2
const NOTCH_REACH := 4.0
## Outline wobble of round forms (share of the radius, lobes).
const WOBBLE := 0.1
const LOBES := 4.0
## A region tries SITE_TRIES places for its form (the first that fits
## wins). Forms keep SPAWN_CLEAR from the spawn; they start on dry ground,
## round forms stay on it (TerrainSites.dry_round).
const SITE_TRIES := 4
## Value indices of a try's position (TRY_INDEX + try * 2 and + 1).
const TRY_INDEX := 100
const STEP := TerracedWorldGenerator.STEP_METRES
## Shortest span (m, and m squared) a path segment is divided by.
const EPSILON := 0.0001
## shape_at: no carve, no raise, no own water level.
const NO_CARVE := 2147483647
const NO_RAISE := -2147483648
const NO_TABLE := -2147483648
const SALT := 0x3d9e

func region_cells() -> int:
	return REGION_CELLS

## The site of a region: {kind, centre (m), base (steps), reach (m), climate,
## and per kind: gorge {style, points, lengths (m along the path), floors
## (steps per SAMPLE along the path), sample (m), half (m, half the floor),
## source (Vector2i cell of a stream's spring or none)}, crater {radius,
## floor, rim (steps), phase, lake (water level or NO_TABLE)}, sinkhole
## {radius, bottom, phase}, lake {radius, level, depth (steps), phase,
## outflow (Vector2 direction or ZERO), source}}; kind NONE without one.
func _build(generator: TerracedWorldGenerator, region: Vector2i) -> Dictionary:
	var result := {"kind":NONE}
	var cells := REGION_CELLS-2*MARGIN_CELLS
	var salt := generator.world_salt(SALT)
	# Own field: a site reads the ground before the forms only.
	var field := TerracedWorldGenerator.Field.new(generator)
	var roll := unit(region,0,salt)
	for attempt in range(SITE_TRIES):
		var at := region*REGION_CELLS+Vector2i(MARGIN_CELLS,MARGIN_CELLS)+Vector2i(int(unit(region,TRY_INDEX+attempt*2,salt)*cells),int(unit(region,TRY_INDEX+attempt*2+1,salt)*cells))
		var centre := (Vector2(at)+Vector2(0.5,0.5))*generator.cell_metres()
		var climate := field.climate(at.x,at.y)
		var forms: Array = BIOME_FORMS.get(climate,[0.0,[]])
		if roll>=float(forms[0]) or field.lake_ground(at.x,at.y) or TerracedWorldGenerator.from_spawn(centre)<=SPAWN_CLEAR: continue
		result = _shape(field,region,_pick(forms[1],unit(region,3,salt)),centre,at,climate,salt)
		if int(result.kind)!=NONE and (TerracedWorldGenerator.from_spawn(centre)-float(result.reach)<SPAWN_CLEAR or _crowded(generator,result)): result = {"kind":NONE}
		if int(result.kind)!=NONE: break
	return result

## The kind whose share band holds `roll`.
static func _pick(shares: Array, roll: float) -> int:
	var sum := 0.0
	for entry: Array in shares:
		sum += float(entry[1])
		if roll<sum: return int(entry[0])
	return int(shares[-1][0]) if not shares.is_empty() else NONE

## Whether a landmark (TerrainLandmarks) reaches into the form.
static func _crowded(generator: TerracedWorldGenerator, form: Dictionary) -> bool:
	var centre: Vector2 = form.centre
	var landmarks := generator.landmark_sites()
	var region := landmarks.region_of(floori(centre.x/generator.cell_metres()),floori(centre.y/generator.cell_metres()))
	for dy in range(-1,2):
		for dx in range(-1,2):
			var landmark := landmarks.site(generator,region+Vector2i(dx,dy))
			if int(landmark.kind)==TerrainLandmarks.NONE: continue
			if (landmark.centre as Vector2).distance_to(centre)<float(landmark.reach)+float(form.reach): return true
	return false

static func _shape(field: TerracedWorldGenerator.Field, region: Vector2i, kind: int, centre: Vector2, at: Vector2i, climate: String, salt: int) -> Dictionary:
	var base := field.base_level(at.x,at.y)
	var result := {"kind":kind,"centre":centre,"base":base,"climate":climate,"source":TerrainStreams.NONE}
	match kind:
		GORGE: return _gorge(field,region,result,salt)
		CRATER: return _crater(field,region,result,salt)
		SINKHOLE: return _sinkhole(field,region,result,salt)
		LAKE: return _lake(field,region,result,salt)
	return {"kind":NONE}

## A gorge's path, floor profile and reach (GORGE_STYLES): graded styles
## take the direction of GORGE_DIRECTIONS that carves deepest with a
## walkable floor, the others their first.
static func _gorge(field: TerracedWorldGenerator.Field, region: Vector2i, result: Dictionary, salt: int) -> Dictionary:
	var style: String = GORGE_STYLE.get(str(result.climate),"lane")
	var spec: Dictionary = GORGE_STYLES[style]
	var length := lerpf((spec.length as Vector2).x,(spec.length as Vector2).y,unit(region,10,salt))
	var depth := lerpf((spec.depth as Vector2).x,(spec.depth as Vector2).y,unit(region,12,salt))
	var depth_steps := mini(roundi(depth/STEP),roundi(MAX_DEPTH_METRES/STEP))
	var graded := bool(spec.graded)
	var best := {}
	var best_carve := -1
	for i in range(GORGE_DIRECTIONS if graded else 1):
		var path := _path(field,region,result.centre,unit(region,11,salt)*TAU+PI*float(i)/float(GORGE_DIRECTIONS),length,salt)
		var floors := _floors(field,path,spec,depth_steps)
		if floors.is_empty(): continue
		var carve := 0
		var grounds: PackedInt32Array = path.grounds
		for k in range(floors.size()): carve += grounds[k]-floors[k]
		if carve>best_carve:
			best_carve = carve
			best = path
			best.floors = floors
	if best.is_empty() or (graded and best_carve<=0): return {"kind":NONE}
	var floors: PackedInt32Array = best.floors
	var count := floors.size()
	var points: PackedVector2Array = best.points
	var lengths: PackedFloat32Array = best.lengths
	var sample := field.metres
	# A stream from the high end when the floor drops enough.
	var drop := floors[0]-floors[count-1]
	if absi(drop)>=GORGE_STREAM_DROP and style!="channel" and unit(region,13,salt)<GORGE_STREAM_CHANCE:
		var spring := along(points,lengths,0.0 if drop>=0 else lengths[-1])
		result.source = Vector2i(floori(spring.x/field.metres),floori(spring.y/field.metres))
	var half := lerpf((spec.floor as Vector2).x,(spec.floor as Vector2).y,unit(region,14,salt))*0.5
	result.style = style
	result.points = points
	result.lengths = lengths
	result.floors = floors
	result.sample = sample
	result.half = half
	var reach := 0.0
	var centre: Vector2 = result.centre
	for point: Vector2 in points: reach = maxf(reach,point.distance_to(centre))
	# The walls step back WIDEN_PER_DEPTH / 2 per metre of depth.
	result.reach = reach+half+float(depth_steps)*STEP*WIDEN_PER_DEPTH*0.5+field.metres
	result.reach_squared = float(result.reach)*float(result.reach)
	return result

## A winding path through `centre` along `angle`: {points, lengths (m along
## it), grounds (base level per cell of length)}.
static func _path(field: TerracedWorldGenerator.Field, region: Vector2i, centre: Vector2, angle: float, length: float, salt: int) -> Dictionary:
	var direction := Vector2.from_angle(angle)
	var across := Vector2(-direction.y,direction.x)
	var points := PackedVector2Array()
	for i in range(PATH_POINTS):
		var t := float(i)/float(PATH_POINTS-1)-0.5
		# The ends stay on the line, the points between wind to the sides.
		var side := 0.0 if i==0 or i==PATH_POINTS-1 else (unit(region,20+i,salt)-0.5)*2.0*MEANDER*length
		points.append(centre+direction*t*length+across*side)
	var lengths := PackedFloat32Array([0.0])
	for i in range(1,points.size()): lengths.append(lengths[-1]+points[i].distance_to(points[i-1]))
	var grounds := PackedInt32Array()
	for k in range(ceili(lengths[-1]/field.metres)+1):
		var point := along(points,lengths,minf(float(k)*field.metres,lengths[-1]))
		grounds.append(field.base_level(floori(point.x/field.metres),floori(point.y/field.metres)))
	return {"points":points,"lengths":lengths,"grounds":grounds}

## The floor per cell of a path's length (steps), or empty where a graded
## floor would not be walkable (a step of more than FLOOR_STEP) or the path
## crosses a lake.
static func _floors(field: TerracedWorldGenerator.Field, path: Dictionary, spec: Dictionary, depth_steps: int) -> PackedInt32Array:
	var grounds: PackedInt32Array = path.grounds
	var lengths: PackedFloat32Array = path.lengths
	var count := grounds.size()
	var floors := PackedInt32Array()
	var lowest := int(spec.lowest)
	for k in range(count):
		var ground := grounds[k]
		if ground<TerracedWorldGenerator.WATER_LEVEL and lowest>=TerracedWorldGenerator.WATER_LEVEL: return PackedInt32Array()
		var floor := ground
		if bool(spec.graded):
			var line := roundi(lerpf(float(grounds[0]),float(grounds[count-1]),float(k)/float(maxi(count-1,1))))
			floor = clampi(line,ground-depth_steps,ground)
		else:
			var s := float(k)*field.metres
			var fade := smoothstep(0.0,TAPER_METRES,minf(s,lengths[-1]-s))
			floor = ground-roundi(float(depth_steps)*fade)
		floor = maxi(floor,mini(lowest,ground))
		if bool(spec.graded) and k>0 and absi(floor-floors[k-1])>FLOOR_STEP: return PackedInt32Array()
		floors.append(floor)
	return floors

## A crater's bowl (CRATER_*), on dry ground.
static func _crater(field: TerracedWorldGenerator.Field, region: Vector2i, result: Dictionary, salt: int) -> Dictionary:
	var climate := str(result.climate)
	var radius := lerpf(CRATER_RADIUS.x,CRATER_RADIUS.y,unit(region,30,salt))
	var depth_range: Vector2 = CRATER_DEPTH.get(climate,CRATER_DEPTH.forest)
	var depth := roundi(lerpf(depth_range.x,depth_range.y,unit(region,31,salt))/STEP)
	var rim := roundi(lerpf(CRATER_RIM.x,CRATER_RIM.y,unit(region,32,salt))/STEP)
	var floor := int(result.base)-depth
	result.radius = radius
	result.floor = floor
	result.rim = rim
	result.phase = unit(region,33,salt)*TAU
	result.lake = NO_TABLE
	if floor>TerracedWorldGenerator.WATER_LEVEL and unit(region,34,salt)<float(CRATER_LAKE_CHANCE.get(climate,0.0)):
		result.lake = floor+CRATER_LAKE_STEPS.x+int(unit(region,35,salt)*(CRATER_LAKE_STEPS.y-CRATER_LAKE_STEPS.x+1))
	result.reach = radius*(1.0+WOBBLE)*(1.0+CRATER_RIM_WIDTH)+field.metres
	result.reach_squared = float(result.reach)*float(result.reach)
	return result if dry_round(field,result.centre,float(result.reach)) else {"kind":NONE}

## A sinkhole's shaft (SINKHOLE_*), on dry ground.
static func _sinkhole(field: TerracedWorldGenerator.Field, region: Vector2i, result: Dictionary, salt: int) -> Dictionary:
	var radius := lerpf(SINKHOLE_RADIUS.x,SINKHOLE_RADIUS.y,unit(region,40,salt))
	var depth := roundi(lerpf(SINKHOLE_DEPTH.x,SINKHOLE_DEPTH.y,unit(region,41,salt))/STEP)
	result.radius = radius
	result.bottom = int(result.base)-depth
	result.phase = unit(region,42,salt)*TAU
	result.reach = radius*(1.0+WOBBLE)+LIP_METRES+field.metres
	result.reach_squared = float(result.reach)*float(result.reach)
	return result if dry_round(field,result.centre,float(result.reach)) else {"kind":NONE}

## A mountain lake (LAKE_*) on a high, broad terrace, its outflow notch.
static func _lake(field: TerracedWorldGenerator.Field, region: Vector2i, result: Dictionary, salt: int) -> Dictionary:
	var level := int(result.base)
	if float(level)*STEP<LAKE_MIN_METRES: return {"kind":NONE}
	var radius := lerpf(LAKE_RADIUS.x,LAKE_RADIUS.y,unit(region,50,salt))
	var centre: Vector2 = result.centre
	# The terrace must hold the basin and its rim: nothing within them lies
	# more than LAKE_RIM_FILL steps below the lake's level.
	var reach := radius*(1.0+WOBBLE)+LAKE_RIM
	var metres := field.metres
	var low := Vector2i(floori((centre.x-reach)/metres),floori((centre.y-reach)/metres))
	var high := Vector2i(floori((centre.x+reach)/metres),floori((centre.y+reach)/metres))
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			if ((Vector2(x,y)+Vector2(0.5,0.5))*metres).distance_to(centre)>reach: continue
			if field.base_level(x,y)<level-LAKE_RIM_FILL or field.lake_ground(x,y): return {"kind":NONE}
	result.radius = radius
	result.level = level
	result.depth = roundi(lerpf(LAKE_DEPTH.x,LAKE_DEPTH.y,unit(region,51,salt))/STEP)
	result.phase = unit(region,52,salt)*TAU
	result.outflow = Vector2.ZERO
	if unit(region,53,salt)<OUTFLOW_CHANCE:
		# Out toward the lowest ground beyond the rim.
		var best := NO_CARVE
		for i in range(OUTFLOW_DIRECTIONS):
			var way := Vector2.from_angle(TAU*float(i)/float(OUTFLOW_DIRECTIONS))
			var probe := centre+way*(reach+OUTFLOW_PROBE)
			var ground := field.base_level(floori(probe.x/metres),floori(probe.y/metres))
			if ground<best:
				best = ground
				result.outflow = way
		if best>=level: result.outflow = Vector2.ZERO
		else:
			var spring := centre+(result.outflow as Vector2)*(radius*(1.0+WOBBLE)+metres*0.5)
			result.source = Vector2i(floori(spring.x/metres),floori(spring.y/metres))
	result.reach = reach+NOTCH_REACH+metres
	result.reach_squared = float(result.reach)*float(result.reach)
	return result

## The point `s` metres along a path.
static func along(points: PackedVector2Array, lengths: PackedFloat32Array, s: float) -> Vector2:
	for i in range(1,points.size()):
		if s<=lengths[i] or i==points.size()-1:
			var span := maxf(lengths[i]-lengths[i-1],EPSILON)
			return points[i-1].lerp(points[i],clampf((s-lengths[i-1])/span,0.0,1.0))
	return points[0]

## Vector3i(carve, raise, own water level) of the forms at a cell: the
## lowest level they allow (NO_CARVE: none), the level rims raise the
## ground to (NO_RAISE: none) and the water level of a crater or mountain
## lake (NO_TABLE: the lakes' level). `cache` is the calling Field's (near).
func shape_at(generator: TerracedWorldGenerator, x: int, y: int, cache: Dictionary) -> Vector3i:
	var result := Vector3i(NO_CARVE,NO_RAISE,NO_TABLE)
	var forms := near(generator,region_of(x,y),cache)
	if forms.is_empty(): return result
	var point := (Vector2(x,y)+Vector2(0.5,0.5))*generator.cell_metres()
	for form: Dictionary in forms:
		if point.distance_squared_to(form.centre)>float(form.reach_squared): continue
		var part := Vector3i(NO_CARVE,NO_RAISE,NO_TABLE)
		match int(form.kind):
			GORGE: part = _gorge_at(form,point)
			CRATER: part = _crater_at(form,point)
			SINKHOLE: part = _sinkhole_at(form,point)
			LAKE: part = _lake_at(form,point)
		result = Vector3i(mini(result.x,part.x),maxi(result.y,part.y),maxi(result.z,part.z))
	return result

## A gorge at a point: its floor near the path, the walls stepping back
## WIDEN_PER_DEPTH / 2 per metre of depth.
static func _gorge_at(form: Dictionary, point: Vector2) -> Vector3i:
	var points: PackedVector2Array = form.points
	var lengths: PackedFloat32Array = form.lengths
	var best := INF
	var along := 0.0
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var ab := b-a
		var t := clampf((point-a).dot(ab)/maxf(ab.length_squared(),EPSILON),0.0,1.0)
		var d := point.distance_to(a+ab*t)
		if d<best:
			best = d
			along = lengths[i-1]+t*ab.length()
	var floors: PackedInt32Array = form.floors
	var k := clampf(along/float(form.sample),0.0,float(floors.size()-1))
	var floor := roundi(lerpf(float(floors[floori(k)]),float(floors[mini(floori(k)+1,floors.size()-1)]),k-floorf(k)))
	var outside := best-float(form.half)
	if outside<=0.0: return Vector3i(floor,NO_RAISE,NO_TABLE)
	return Vector3i(floor+floori(outside/(WIDEN_PER_DEPTH*0.5)/STEP),NO_RAISE,NO_TABLE)

## A point's distance from a round form's centre in radii, bent by the
## outline's wobble.
static func _round(form: Dictionary, point: Vector2) -> float:
	var offset := point-(form.centre as Vector2)
	return offset.length()/(float(form.radius)*(1.0+WOBBLE*sin(offset.angle()*LOBES+float(form.phase))))

static func _crater_at(form: Dictionary, point: Vector2) -> Vector3i:
	var r := _round(form,point)
	var floor := int(form.floor)
	var rim := int(form.base)+int(form.rim)
	var table := int(form.lake) if r<=1.0 else NO_TABLE
	if r<=CRATER_FLOOR: return Vector3i(floor,NO_RAISE,table)
	if r<=1.0:
		# The bowl rises in bands from the floor to the rim's crest.
		var t := pow((r-CRATER_FLOOR)/(1.0-CRATER_FLOOR),CRATER_SHAPE)
		var level := floor+(floori(t*float(rim-floor)/CRATER_BAND)*CRATER_BAND)
		return Vector3i(level,NO_RAISE,table)
	if r<=1.0+CRATER_RIM_WIDTH:
		var fall := (r-1.0)/CRATER_RIM_WIDTH
		return Vector3i(NO_CARVE,int(form.base)+roundi(float(form.rim)*(1.0-fall)),NO_TABLE)
	return Vector3i(NO_CARVE,NO_RAISE,NO_TABLE)

static func _sinkhole_at(form: Dictionary, point: Vector2) -> Vector3i:
	var r := _round(form,point)
	if r<=1.0: return Vector3i(int(form.bottom),NO_RAISE,NO_TABLE)
	var lip := (r-1.0)*float(form.radius)
	if lip<=LIP_METRES: return Vector3i(int(form.base)-LIP_STEPS,NO_RAISE,NO_TABLE)
	return Vector3i(NO_CARVE,NO_RAISE,NO_TABLE)

static func _lake_at(form: Dictionary, point: Vector2) -> Vector3i:
	var r := _round(form,point)
	var level := int(form.level)
	var result := Vector3i(NO_CARVE,NO_RAISE,NO_TABLE)
	var rim := 1.0+LAKE_RIM/float(form.radius)
	if r<=1.0:
		# The bed steps down in bands toward the middle, a step below the
		# water at the shore.
		var sink := floori(pow(1.0-r,LAKE_SHAPE)*float(form.depth)/LAKE_BAND)*LAKE_BAND
		result = Vector3i(level-1-sink,NO_RAISE,level)
	elif r<=rim: result = Vector3i(NO_CARVE,level,level)
	var outflow: Vector2 = form.outflow
	if outflow!=Vector2.ZERO:
		# The notch: the rim cut down to the water's level along the outflow.
		var offset := point-(form.centre as Vector2)
		var ahead := offset.dot(outflow)
		var reach := float(form.radius)*(1.0+WOBBLE)+LAKE_RIM+NOTCH_REACH
		if ahead>0.0 and ahead<reach and absf(offset.dot(Vector2(-outflow.y,outflow.x)))<=NOTCH_HALF and r>1.0: result = Vector3i(level,NO_RAISE,level)
	return result

## The stream springs of forms (gorge high ends, lake outflows) in a stream
## region: [[cell, form centre, form radius (m; 0: none to avoid)], ...]
## (TerrainStreams traces them like region springs; an outflow's trace keeps
## out of its own lake).
func springs(generator: TerracedWorldGenerator, stream_region: Vector2i) -> Array:
	var result := []
	var low := stream_region*TerrainStreams.REGION_CELLS
	var area := Rect2i(low,Vector2i(TerrainStreams.REGION_CELLS,TerrainStreams.REGION_CELLS))
	var region := region_of(low.x,low.y)
	for dy in range(-1,2):
		for dx in range(-1,2):
			var form := site(generator,region+Vector2i(dx,dy))
			if int(form.kind)==NONE or form.source==TerrainStreams.NONE or not area.has_point(form.source): continue
			var avoid := float(form.radius)*(1.0+WOBBLE) if int(form.kind)==LAKE else 0.0
			result.append([form.source,form.centre,avoid])
	return result
