class_name TerrainDepthGorge
extends RefCounted
## The gorges of the depth forms (TerrainDepths; A4.8, organic variants user
## 2026-10-01: varied, random, not one shape per kind). A gorge is a floor
## carved along a winding path, by the climate at its site:
##   gorges (stone, snow): up to TerrainDepths.MAX_DEPTH_METRES deep through
##     the ridges, the floor climbing walkably from both ends (graded);
##   canyons (desert): alike with a dry, broader floor and benched walls;
##   sunken lanes (forest, grove, grass): 1-3 m deep, following the ground;
##   channels (swamp): half flooded (their floor below the lakes' level
##     holds groundwater, TerracedWorldGenerator.Field.is_water).
## What varies from gorge to gorge: the path (one or two broad bends and a
## jitter per point), the floor's width along it (a swing, and sometimes a
## chamber where it opens wide), each wall on its own (steep or a gentle
## flank one can walk; a bench part of the way up with a ledge), and a side
## arm that joins the floor from one side. Deeper gorges get wider (user
## 2026-09-30: about 0.7 m of width per metre of depth on average): the walls
## step back as they rise.
## Static functions, pure functions of the seed and the world position.

const STYLE := {"stone":"gorge","snow":"gorge","desert":"canyon","forest":"lane","grove":"lane","grass":"lane","swamp":"channel"}
## Per style: path length, floor width and depth (m); graded styles cut
## through the relief, the floor running straight between the ends' ground
## and at most the depth below the ground; the others follow the ground at
## the depth, fading in over TAPER_METRES from both ends.
## `lowest`: the floor's lowest level (steps; canyons and lanes stay dry
## above the lakes' level, channels sink below it and hold groundwater).
## Walls: `slope` (m outward per m of height) of a steep wall, the chance of
## a gentle flank instead (GENTLE_SLOPE), of a bench in a wall and of a side
## arm.
const STYLES := {
	"gorge":{"length":Vector2(70.0,120.0),"floor":Vector2(3.0,4.5),"depth":Vector2(8.0,16.0),"graded":true,"lowest":1,
		"slope":Vector2(0.2,0.55),"gentle":0.2,"bench":0.5,"branch":0.4},
	"canyon":{"length":Vector2(80.0,130.0),"floor":Vector2(3.5,6.0),"depth":Vector2(5.0,12.0),"graded":true,"lowest":1,
		"slope":Vector2(0.15,0.4),"gentle":0.0,"bench":0.85,"branch":0.5},
	"lane":{"length":Vector2(50.0,90.0),"floor":Vector2(3.0,4.0),"depth":Vector2(1.0,3.0),"graded":false,"lowest":1,
		"slope":Vector2(0.3,0.8),"gentle":0.45,"bench":0.0,"branch":0.3},
	"channel":{"length":Vector2(50.0,100.0),"floor":Vector2(3.0,5.0),"depth":Vector2(1.5,2.5),"graded":false,"lowest":TerrainEdits.MIN_HEIGHT,
		"slope":Vector2(0.4,1.0),"gentle":0.5,"bench":0.0,"branch":0.4},
}
const GENTLE_SLOPE := Vector2(1.2,2.0)
## A bench: its height (share of the gorge's depth) and its ledge (m).
const BENCH_HEIGHT := Vector2(0.3,0.6)
const BENCH_LEDGE := Vector2(2.0,5.0)
## Path points (a winding polyline): the broad bends' reach to the side
## (share of the length) and their count along the path, and each point's
## own jitter (share of the length). The ends stay on the line.
const PATH_POINTS := 13
const BEND := Vector2(0.05,0.18)
const BEND_WAVES := Vector2(0.6,1.6)
const JITTER := 0.025
## The floor's half width swings by SWING of itself along the path (two
## waves, their lengths in m and shares), never below MIN_HALF (m: a floor of
## 2 m cells stays joined edge to edge along any direction). A chamber: its
## chance, its place (share of the length), its length (m) and how much of
## the half width it adds.
const SWING := 0.35
const SWING_WAVES := [Vector2(25.0,45.0),Vector2(9.0,16.0)]
const SWING_SHARES := [0.6,0.4]
const MIN_HALF := 1.45
const CHAMBER_CHANCE := 0.5
const CHAMBER_PLACE := Vector2(0.25,0.75)
const CHAMBER_METRES := Vector2(6.0,12.0)
const CHAMBER_GAIN := Vector2(0.8,1.6)
## A side arm: where it leaves the path (share of its length), its angle to
## it and its length (share of the path's).
const BRANCH_PLACE := Vector2(0.3,0.7)
const BRANCH_ANGLE := Vector2(0.7,1.3)
const BRANCH_LENGTH := Vector2(0.3,0.5)
## Every floor is walked: it rises at most FLOOR_STEP steps from one cell of
## its length to the next (where the ground steps, the floor cuts a ramp
## into the higher side). Of DIRECTIONS path directions of a graded style the
## one carving most wins; it must cut at least MIN_CUT steps deep somewhere,
## else the ground there holds no gorge and the site takes the SHALLOW style
## (a dry wash in flat desert, a gully on a flat mountain).
const FLOOR_STEP := 2
const DIRECTIONS := 6
const MIN_CUT := 10
const SHALLOW := "lane"
const TAPER_METRES := 12.0
## Graded gorges (and lanes) with a floor dropping at least this many steps
## from end to end carry a stream from their high end with this chance
## (user: "often a stream on the floor").
const STREAM_DROP := 4
const STREAM_CHANCE := 0.6
const STEP := TerracedWorldGenerator.STEP_METRES
## No junction: a path's floor is its own from both ends.
const NO_JUNCTION := 2147483647
## Hash indices of a gorge's values (TerrainSites.unit; TerrainDepths keeps
## those below 16). An arm's own values start at ARM (the path) and BRANCH
## (the side arm), ARM_VALUES apart; a side's at SIDE, SIDE_VALUES apart.
enum {V_LENGTH = 16, V_ANGLE, V_DEPTH, V_STREAM, V_FLOOR, V_BRANCH, V_BRANCH_PLACE, V_BRANCH_ANGLE, V_BRANCH_SIDE, V_BRANCH_LENGTH}
enum {A_BEND = 0, A_WAVES = 1, A_PHASE = 2, A_SWING = 3, A_SWING_PHASE = 5, A_CHAMBER = 7, A_CHAMBER_PLACE = 8, A_CHAMBER_METRES = 9, A_CHAMBER_GAIN = 10, A_JITTER = 11}
const ARM := 32
const BRANCH := 64
enum {S_GENTLE, S_SLOPE, S_BENCH, S_BENCH_HEIGHT, S_BENCH_LEDGE, S_UPPER}
const SIDE := 96
const SIDE_VALUES := 8

## A gorge at `result`'s site (its centre, base and climate): {style, and
## the path as an arm: points, lengths (m along the path), floors (steps per
## `sample` m along it), halves (the floor's half width, m, alike), sample
## (m), sides (per side [slope, bench (steps; 0: none), ledge (m), the
## slope above the bench]); branch (a side arm with the same keys, or empty);
## source (the cell of a stream's spring or none)}; kind NONE where no path
## fits.
static func build(field: TerracedWorldGenerator.Field, region: Vector2i, result: Dictionary, salt: int) -> Dictionary:
	var style: String = STYLE.get(str(result.climate),SHALLOW)
	var centre: Vector2 = result.centre
	var best := _main(field,region,centre,STYLES[style],salt)
	if best.is_empty() and bool(STYLES[style].graded):
		style = SHALLOW
		best = _main(field,region,centre,STYLES[style],salt)
	if best.is_empty(): return {"kind":TerrainSites.NONE}
	var spec: Dictionary = STYLES[style]
	var depth_steps := _depth(region,spec,salt)
	var half := TerrainDepths.ranged(spec.floor,TerrainSites.unit(region,V_FLOOR,salt))*0.5
	var sides := [_side(region,spec,depth_steps,salt,0),_side(region,spec,depth_steps,salt,1)]
	_dress(best,region,salt,ARM,half,sides)
	result.merge(best)
	result.style = style
	result.branch = _branch(field,region,result,spec,depth_steps,half,salt)
	# A stream from the high end when the floor drops enough.
	var floors: PackedInt32Array = result.floors
	var drop := floors[0]-floors[floors.size()-1]
	if absi(drop)>=STREAM_DROP and style!="channel" and TerrainSites.unit(region,V_STREAM,salt)<STREAM_CHANCE:
		var lengths: PackedFloat32Array = result.lengths
		var spring := along(result.points,lengths,0.0 if drop>=0 else lengths[-1])
		result.source = Vector2i(floori(spring.x/field.metres),floori(spring.y/field.metres))
	var reach := 0.0
	for arm: Dictionary in [result,result.branch]:
		if arm.is_empty(): continue
		var widest := 0.0
		for width: float in (arm.halves as PackedFloat32Array): widest = maxf(widest,width)
		for point: Vector2 in (arm.points as PackedVector2Array): reach = maxf(reach,point.distance_to(centre)+widest)
	var wall := 0.0
	for side: PackedFloat32Array in sides: wall = maxf(wall,float(depth_steps)*STEP*maxf(side[0],side[3])+side[2])
	return TerrainDepths.reaching(result,reach+wall+field.metres)

## A style's depth at a site (steps).
static func _depth(region: Vector2i, spec: Dictionary, salt: int) -> int:
	return mini(roundi(TerrainDepths.ranged(spec.depth,TerrainSites.unit(region,V_DEPTH,salt))/STEP),TerrainDepths.MAX_DEPTH_STEPS)

## The path of a gorge of a style through `centre` with its floors, or empty
## where none fits: a graded style takes the direction of DIRECTIONS that
## carves most, the others their first.
static func _main(field: TerracedWorldGenerator.Field, region: Vector2i, centre: Vector2, spec: Dictionary, salt: int) -> Dictionary:
	var length := TerrainDepths.ranged(spec.length,TerrainSites.unit(region,V_LENGTH,salt))
	var depth_steps := _depth(region,spec,salt)
	var graded := bool(spec.graded)
	var best := {}
	var most := -1
	var deepest := 0
	for i in range(DIRECTIONS if graded else 1):
		var direction := Vector2.from_angle(TerrainSites.unit(region,V_ANGLE,salt)*TAU+PI*float(i)/float(DIRECTIONS))
		var path := _path(field,region,centre-direction*length*0.5,direction,length,salt,ARM)
		var floors := _floors(field,path,spec,depth_steps,NO_JUNCTION)
		if floors.is_empty(): continue
		var carve := 0
		var cut := 0
		var grounds: PackedInt32Array = path.grounds
		for k in range(floors.size()):
			carve += grounds[k]-floors[k]
			cut = maxi(cut,grounds[k]-floors[k])
		if carve>most:
			most = carve
			deepest = cut
			best = path
			best.floors = floors
	return {} if graded and deepest<MIN_CUT else best

## A winding path from `start` along `direction`: {points, lengths (m along
## it), grounds (base level per cell of length), sample (m)}. `index`: the
## arm's first hash index.
static func _path(field: TerracedWorldGenerator.Field, region: Vector2i, start: Vector2, direction: Vector2, length: float, salt: int, index: int) -> Dictionary:
	var across := Vector2(-direction.y,direction.x)
	var bend := TerrainDepths.ranged(BEND,TerrainSites.unit(region,index+A_BEND,salt))
	var waves := TerrainDepths.ranged(BEND_WAVES,TerrainSites.unit(region,index+A_WAVES,salt))
	var phase := TerrainSites.unit(region,index+A_PHASE,salt)*TAU
	var points := PackedVector2Array()
	for i in range(PATH_POINTS):
		var t := float(i)/float(PATH_POINTS-1)
		# The ends stay on the line, the points between wind to the sides.
		var side := (bend*sin(TAU*waves*t+phase)+JITTER*(TerrainSites.unit(region,index+A_JITTER+i,salt)*2.0-1.0))*sin(PI*t)
		points.append(start+direction*t*length+across*side*length)
	var lengths := PackedFloat32Array([0.0])
	for i in range(1,points.size()): lengths.append(lengths[-1]+points[i].distance_to(points[i-1]))
	var grounds := PackedInt32Array()
	for k in range(ceili(lengths[-1]/field.metres)+1):
		var point := along(points,lengths,minf(float(k)*field.metres,lengths[-1]))
		grounds.append(field.base_level(floori(point.x/field.metres),floori(point.y/field.metres)))
	return {"points":points,"lengths":lengths,"grounds":grounds,"sample":field.metres}

## The floor per cell of a path's length (steps), or empty where the path
## crosses a lake or its floor would lie deeper than
## TerrainDepths.MAX_DEPTH_STEPS under the ground. A side arm starts on the
## floor it joins (`junction`, steps) and climbs to the ground at its far
## end.
static func _floors(field: TerracedWorldGenerator.Field, path: Dictionary, spec: Dictionary, depth_steps: int, junction: int) -> PackedInt32Array:
	var grounds: PackedInt32Array = path.grounds
	var lengths: PackedFloat32Array = path.lengths
	var count := grounds.size()
	var floors := PackedInt32Array()
	var lowest := int(spec.lowest)
	var first := grounds[0] if junction==NO_JUNCTION else junction
	for k in range(count):
		var ground := grounds[k]
		if ground<TerracedWorldGenerator.WATER_LEVEL and lowest>=TerracedWorldGenerator.WATER_LEVEL: return PackedInt32Array()
		var floor := ground
		if bool(spec.graded):
			var line := roundi(lerpf(float(first),float(grounds[count-1]),float(k)/float(maxi(count-1,1))))
			floor = clampi(line,ground-depth_steps,ground)
		else:
			var s := float(k)*field.metres
			var fade := smoothstep(0.0,TAPER_METRES,lengths[-1]-s if junction!=NO_JUNCTION else minf(s,lengths[-1]-s))
			floor = ground-roundi(float(depth_steps)*fade)
		floors.append(maxi(floor,mini(lowest,ground)))
	# Walked: no cell of the floor stands more than FLOOR_STEP above the one
	# before or after it.
	for k in range(1,count): floors[k] = mini(floors[k],floors[k-1]+FLOOR_STEP)
	for k in range(count-2,-1,-1): floors[k] = mini(floors[k],floors[k+1]+FLOOR_STEP)
	for k in range(count):
		if grounds[k]-floors[k]>TerrainDepths.MAX_DEPTH_STEPS: return PackedInt32Array()
	return floors

## Gives an arm its floor widths along the path (`halves`) and its walls.
static func _dress(arm: Dictionary, region: Vector2i, salt: int, index: int, half: float, sides: Array) -> void:
	var lengths: PackedFloat32Array = arm.lengths
	var sample: float = arm.sample
	var waves := PackedFloat32Array()
	for i in range(SWING_WAVES.size()):
		waves.append(TAU/TerrainDepths.ranged(SWING_WAVES[i],TerrainSites.unit(region,index+A_SWING+i,salt)))
		waves.append(TerrainSites.unit(region,index+A_SWING_PHASE+i,salt)*TAU)
	var chamber := TerrainSites.unit(region,index+A_CHAMBER,salt)<CHAMBER_CHANCE
	var place := TerrainDepths.ranged(CHAMBER_PLACE,TerrainSites.unit(region,index+A_CHAMBER_PLACE,salt))*lengths[-1]
	var span := TerrainDepths.ranged(CHAMBER_METRES,TerrainSites.unit(region,index+A_CHAMBER_METRES,salt))
	var gain := TerrainDepths.ranged(CHAMBER_GAIN,TerrainSites.unit(region,index+A_CHAMBER_GAIN,salt))
	var halves := PackedFloat32Array()
	for k in range((arm.floors as PackedInt32Array).size()):
		var s := float(k)*sample
		var swing := 0.0
		for i in range(SWING_WAVES.size()): swing += float(SWING_SHARES[i])*sin(s*waves[i*2]+waves[i*2+1])
		var width := half*(1.0+SWING*swing)
		if chamber: width += half*gain*exp(-pow((s-place)/span,2.0))
		halves.append(maxf(width,MIN_HALF))
	arm.halves = halves
	arm.sides = sides
	arm.erase("grounds")

## A wall: [slope (m outward per m up), bench (steps above the floor; 0:
## none), ledge (m), the slope above the bench].
static func _side(region: Vector2i, spec: Dictionary, depth_steps: int, salt: int, side: int) -> PackedFloat32Array:
	var index := SIDE+side*SIDE_VALUES
	var gentle := TerrainSites.unit(region,index+S_GENTLE,salt)<float(spec.gentle)
	var slope := TerrainDepths.ranged(GENTLE_SLOPE if gentle else spec.slope,TerrainSites.unit(region,index+S_SLOPE,salt))
	var bench := 0.0
	var ledge := 0.0
	if not gentle and TerrainSites.unit(region,index+S_BENCH,salt)<float(spec.bench):
		bench = roundf(float(depth_steps)*TerrainDepths.ranged(BENCH_HEIGHT,TerrainSites.unit(region,index+S_BENCH_HEIGHT,salt)))
		ledge = TerrainDepths.ranged(BENCH_LEDGE,TerrainSites.unit(region,index+S_BENCH_LEDGE,salt))
	return PackedFloat32Array([slope,bench,ledge,TerrainDepths.ranged(spec.slope,TerrainSites.unit(region,index+S_UPPER,salt))])

## The side arm of a gorge, or empty: it leaves the path's floor to one side
## and climbs to the ground at its own end.
static func _branch(field: TerracedWorldGenerator.Field, region: Vector2i, form: Dictionary, spec: Dictionary, depth_steps: int, half: float, salt: int) -> Dictionary:
	if TerrainSites.unit(region,V_BRANCH,salt)>=float(spec.branch): return {}
	var points: PackedVector2Array = form.points
	var lengths: PackedFloat32Array = form.lengths
	var floors: PackedInt32Array = form.floors
	var s := TerrainDepths.ranged(BRANCH_PLACE,TerrainSites.unit(region,V_BRANCH_PLACE,salt))*lengths[-1]
	var turn := TerrainDepths.ranged(BRANCH_ANGLE,TerrainSites.unit(region,V_BRANCH_ANGLE,salt))*(1.0 if TerrainSites.unit(region,V_BRANCH_SIDE,salt)<0.5 else -1.0)
	var direction := (points[points.size()-1]-points[0]).normalized().rotated(turn)
	var length := TerrainDepths.ranged(BRANCH_LENGTH,TerrainSites.unit(region,V_BRANCH_LENGTH,salt))*lengths[-1]
	var arm := _path(field,region,along(points,lengths,s),direction,length,salt,BRANCH)
	var junction := floors[clampi(roundi(s/float(form.sample)),0,floors.size()-1)]
	var own := _floors(field,arm,spec,depth_steps,junction)
	if own.is_empty(): return {}
	arm.floors = own
	_dress(arm,region,salt,BRANCH,half,form.sides)
	return arm

## The point `s` metres along a path.
static func along(points: PackedVector2Array, lengths: PackedFloat32Array, s: float) -> Vector2:
	for i in range(1,points.size()):
		if s<=lengths[i] or i==points.size()-1:
			var span := maxf(lengths[i]-lengths[i-1],TerrainDepths.EPSILON)
			return points[i-1].lerp(points[i],clampf((s-lengths[i-1])/span,0.0,1.0))
	return points[0]

## A gorge at a point (TerrainDepths.shape_at): the lower of its path's and
## its side arm's carve.
static func at(form: Dictionary, point: Vector2) -> Vector3i:
	var carve := _arm_at(form,point)
	var branch: Dictionary = form.branch
	if not branch.is_empty(): carve = mini(carve,_arm_at(branch,point))
	return Vector3i(carve,TerrainDepths.NO_RAISE,TerrainDepths.NO_TABLE)

## An arm at a point: its floor within the floor's width, the wall of that
## side beyond.
static func _arm_at(arm: Dictionary, point: Vector2) -> int:
	var points: PackedVector2Array = arm.points
	var lengths: PackedFloat32Array = arm.lengths
	var best := INF
	var s := 0.0
	var side := 0
	for i in range(1,points.size()):
		var a := points[i-1]
		var ab := points[i]-a
		var t := clampf((point-a).dot(ab)/maxf(ab.length_squared(),TerrainDepths.EPSILON),0.0,1.0)
		var distance := point.distance_squared_to(a+ab*t)
		if distance<best:
			best = distance
			s = lengths[i-1]+t*ab.length()
			side = 0 if ab.cross(point-a)>=0.0 else 1
	var floors: PackedInt32Array = arm.floors
	var halves: PackedFloat32Array = arm.halves
	var k := clampf(s/float(arm.sample),0.0,float(floors.size()-1))
	var low := floori(k)
	var high := mini(low+1,floors.size()-1)
	var floor := roundi(lerpf(float(floors[low]),float(floors[high]),k-float(low)))
	var outside := sqrt(best)-lerpf(halves[low],halves[high],k-float(low))
	return floor if outside<=0.0 else floor+_wall(arm.sides[side],outside)

## A wall's height (steps) above the floor, `outside` metres from its foot.
static func _wall(side: PackedFloat32Array, outside: float) -> int:
	var rise := outside/side[0]/STEP
	if side[1]<=0.0 or rise<side[1]: return floori(rise)
	var beyond := outside-side[1]*STEP*side[0]-side[2]
	return int(side[1]) if beyond<=0.0 else int(side[1])+floori(beyond/side[3]/STEP)
