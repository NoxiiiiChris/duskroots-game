class_name TerrainContourStream
extends RefCounted
## Stream water of TerrainContourMesher (A4.7, alpha-plan §3.2 "Streams
## build", user 2026-09-29): the water fills the stream's cut bed from bank
## to bank, so its width follows the channel the terrain gives it (user
## 2026-09-29: "natural width, adapted to the channels"). Every top triangle
## of a stream bed (the bed level of a stream cell, or of a neighbouring
## stream cell where its bed reaches over) gets a water surface LIFT above
## it; where the bed steps down between two bed levels, a falling sheet
## covers the step across the channel's whole width, and the water below it
## foams. At lake level the water is the lake's (Field.holds_lake, user
## 2026-09-30: one surface at a mouth, generated cleanly in every layout):
## the lake fills that bed up to its banks (TerrainContourWater.wet) and the
## stream, one step higher, falls into it as a cascade; stream and lake
## water never meet flush. A fall is as wide as the water pouring over its
## edge and lands on what lies right in front of it (fall): the water below,
## or a dry rock ledge under its lip, over whose edge it runs on; where the
## lip runs into its bank (ground as high as the lip right in front of it)
## no sheet falls.
## Frozen streams (snow) draw the same surfaces as ice. With edits the water
## model (TerrainWater, A4.8) decides: a generator stream cell whose water is
## gone (`dry`) draws none, and the courses on the 0.5 m columns draw theirs
## the same way, from the samples on their columns out to the banks
## (_course). Where such water ends on ground level with its bed (a dried
## bed beside it, a course's band on open ground, a puddle), it runs out as
## a thin film (lift_at; user 2026-10-02).
## Surface "stream" for terrain_stream.gdshader: UV.x distance to the foot of
## the bank (m, the top's contact distance; on sheets their drop), COLOR.rg
## flow direction
## (0.5 + dir/2), COLOR.b foam (0 at a fall, 1 from FOAM_METRES on), COLOR.a
## frozen; UV2.x 1 on falling sheets, UV2.y their height above the water
## below (m). Every open (unfrozen) sheet of SPRAY_DROP or more is also noted
## in the piece's "falls" for its spray (WaterfallSpray): {at: foot centre,
## normal (out over the water below), width, drop (m), lava}. Lava cells
## (TerrainStreams, fragment mobs) draw the same surfaces, falls and pools
## into surface "lava" (terrain_lava.gdshader, same vertex data); a lava
## trace's end pours over an edge only onto lava below, never onto bare
## ground. Static helpers on a mesher; pure data.

## The sample slots read here (TerrainSample).
const S_POINT := TerrainSample.POINT
const S_LEVELS := TerrainSample.LEVELS
const S_LEVEL := TerrainSample.LEVEL
const S_WATER_LEVEL := TerrainSample.WATER_LEVEL
const S_FLOOD_LEVEL := TerrainSample.FLOOD_LEVEL
const S_LAKE := TerrainSample.LAKE
const S_BEDS := TerrainSample.BEDS
const S_WETNESS := TerrainSample.WETNESS
const CELL := TerrainContourMesher.CELL
const STEP := TerrainContourMesher.STEP
const FINE := TerrainContourMesher.FINE
const KEY := "stream"
const LAVA_KEY := "lava"
## The samples round a sample (the mesh joins it to some of them).
const RING := [Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1),Vector2i(-1,0),Vector2i(1,0),Vector2i(-1,1),Vector2i(0,1),Vector2i(1,1)]
## The corners of the sample grid's square round a point (bed_at), and
## the samples round a point where a ledge's fall is looked for (from this
## offset to that one, exclusive: the square and one sample round it).
const SQUARE := [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]
const LEDGE_BLOCK := Vector2i(-1,3)
## Water surface above the bed (m), below the banks one step up. As shares
## of it (_wetness): a film that has run out lies on its ground, and at a
## pool standing level with the bed the water meets the pool's surface.
const LIFT := 0.12
const WET := 1.0
const RUN_OUT := 0.0
const POOL := TerrainContourMesher.WATER_SURFACE/LIFT
## How far (m) upstream a fall is looked for (in steps of the sample grid),
## how far fallen water foams on, and the foam a one-step cascade starts at.
const FOAM_PROBE := 1.25
const FOAM_METRES := 1.4
const CASCADE_FOAM := 0.65
const NO_FOAM := 1.0
## Vertex colours carry the flow direction as FLOW_CENTRE + dir * it.
const FLOW_CENTRE := 0.5
## A falling sheet stands this far (m) in front of its step.
const SHEET_OFFSET := 0.04
## How far (m) below a step the ground is read (where a lava trace ends).
const SIDE_PROBE := 0.3
## How far (m) behind an edge the bed whose water pours over it is read.
const LIP_PROBE := 0.05
## The shares of LIP_PROBE at which the bed behind a lip is looked for
## (_lip_bed).
const LIP_REACHES := [1.0,0.3,0.1]
## A fall runs on over the edge of a dry ledge it lands on: the lip is
## looked for LEDGE_STEPS times, every LEDGE_STEP (m) from SHEET_OFFSET on,
## along LEDGE_WAYS directions over LEDGE_FAN (radians) on the edge's uphill
## side, from LEDGE_INSET (m) behind the edge.
const LEDGE_STEPS := 5
const LEDGE_STEP := 0.08
const LEDGE_WAYS := 5
const LEDGE_FAN := PI
const LEDGE_INSET := 0.02
## Halvings that find the lip between a ledge point and a bed point.
const LIP_HALVINGS := 3
## Sheets from this drop (m) spray at their foot.
const SPRAY_DROP := 0.6

## The cells around the water model's flowing columns (their water and
## falls are looked for there, as round stream cells).
static func flow_zone(flows: Dictionary) -> Dictionary:
	var result := {}
	for column: Vector2i in flows:
		var value: Vector4i = flows[column]
		if value.z&TerrainWater.FLAG_POOL==0: TerrainContourMesher.mark_around(result,TerrainWater.cell_of(column))
	return result

## The cells where the model's water may end on ground level with its bed
## (lift_at's film): round the courses (flow_zone) and round the stream
## cells whose water is gone.
static func film_zone(flowing: Dictionary, dry: Dictionary) -> Dictionary:
	var result := flowing.duplicate()
	for cell: Vector2i in dry: TerrainContourMesher.mark_around(result,cell)
	return result

## The cells whose area can hold stream water or a fall: stream cells and
## their eight neighbours (a bed may reach over into those, rock beside a
## fall flattens there); the mesher looks for beds and falls only there.
## `lake_only`: only around stream cells whose water is the lake's.
static func zone(cells: Dictionary, lake_only: bool = false) -> Dictionary:
	var result := {}
	for at: Vector2i in cells:
		var info: Dictionary = cells[at]
		if info.has("stream") and (lake_water(info) or not lake_only): TerrainContourMesher.mark_around(result,at)
	return result

## The stream whose bed lies at `level` under `point`, as its cell's info
## (empty for none): the cell itself, or a stream cell near it whose bed
## reaches over (the smoothed step between two beds need not lie on the cell
## border, and a bed's corner rounds into the cells diagonal to it). Beside
## its cell a bed reaches exactly as far as the terrain field lets its level
## (TerrainContourField.bed_owner: where its stream cell owns the smoothed
## field), so ground of another cell that happens to lie at the bed's level
## never takes the water (user 2026-09-29: angular overflow; 2026-10-01:
## water on the next cell's bank and along its walls). A generator stream
## cell whose water is gone (the mesher's `dry`) holds none; there, and off
## the generator streams, a course of the water model (_course).
static func bed_at(m: TerrainContourMesher, point: Vector2, level: int) -> Dictionary:
	var home := Vector2i(floori(point.x/CELL),floori(point.y/CELL))
	var info := m.fields.cell(home)
	if info.has("stream") and int(info.level)==level and not m.dry.has(home): return info
	if not m.stream_zone.has(home): return {}
	# The samples round the point: the mesh between them is drawn from them.
	var low := TerrainContourField.square_of(point)
	for corner: Vector2i in SQUARE:
		var found := bed_of(m,m.fields.sample_at(low+corner),level)
		if not found.is_empty(): return found
	return {}

## The stream whose water at `level` lies on a sample of the terrain field,
## memoised on the sample: the generator stream whose bed reaches it
## (_reaching: its cell's info), else a course of the water model on a
## column there (_course), or {}.
static func bed_of(m: TerrainContourMesher, sample: Array, level: int) -> Dictionary:
	var memo := _memo(sample,S_BEDS)
	var cached: Variant = memo.get(level)
	if cached!=null: return cached
	var found := _reaching(m,sample,level)
	if found.is_empty(): found = _course(m,sample,level)
	memo[level] = found
	return found

## A sample's memo in `slot` (level -> value), made on first use.
static func _memo(sample: Array, slot: int) -> Dictionary:
	var memo: Variant = sample[slot]
	if memo==null:
		memo = {}
		sample[slot] = memo
	return memo

## The stream cell that owns a sample (TerrainContourField.bed_owner) when
## the sample lies at `level`, that cell's bed too and it holds water, and
## the stream cells hold the sample against the open ground below and at
## that level (the terrain field's own rule: the band there is that bed's);
## else {}. A sample on a bank or below the bed is never the bed's: a band
## of the bed's level that holds no sample of its own is other ground.
static func _reaching(m: TerrainContourMesher, sample: Array, level: int) -> Dictionary:
	var owner := m.fields.bed_owner(sample)
	if owner==TerrainContourField.NO_OWNER or int(sample[S_LEVEL])!=level: return {}
	var levels: PackedFloat32Array = sample[S_LEVELS]
	if int(levels[owner])!=level: return {}
	var point: Vector2 = sample[S_POINT]
	var side := TerrainContourField.REACH*2+1
	var cell := Vector2i(floori(point.x/CELL),floori(point.y/CELL))+Vector2i(owner%side,owner/side)-Vector2i(TerrainContourField.REACH,TerrainContourField.REACH)
	if m.dry.has(cell): return {}
	# Against the open ground below and at the bed's level: threshold
	# level + 1.
	var shares := m.fields.bed_shares(sample,level+1)
	return m.fields.cell(cell) if shares.y>=shares.z else {}

## The stream whose water lies on the band at `level` of the mesher's
## current marching triangle (its corner samples: TerrainContourMesher
## band_corners): the water on one of the corners (bed_of; the band there is
## that bed's own apron: the terrain field draws it from the same samples).
## Outside a marching triangle (a uniform cell) bed_at.
static func band_bed(m: TerrainContourMesher, point: Vector2, level: int) -> Dictionary:
	if m.band_corners.is_empty(): return bed_at(m,point,level)
	for sample: Array in m.band_corners:
		var info := bed_of(m,sample,level)
		if not info.is_empty(): return info
	return {}

## The water of a course (TerrainWater) on a sample lying at `level`: a
## column the sample lies on (its own, or those it borders) holds water
## flowing at that level. As a stream cell info with its own flow; empty for
## none (a pool is flood water, TerrainContourWater). So the water covers
## its columns and the band on from them to the bank's own contour.
static func _course(m: TerrainContourMesher, sample: Array, level: int) -> Dictionary:
	if m.flows.is_empty() or int(sample[S_LEVEL])!=level: return {}
	var column := _column_at(m,sample,level,false)
	return {} if column==TerrainWater.NONE else m.fine_info(column,m.flows[column])

## The edit column a sample lies on (its own, or one it borders) that holds
## the water model's water at `level`: flowing water, or (`pool`) a pool
## standing there. TerrainWater.NONE without one.
static func _column_at(m: TerrainContourMesher, sample: Array, level: int, pool: bool) -> Vector2i:
	var at: Vector2 = (sample[S_POINT] as Vector2)/TerrainContourMesher.COLUMN
	for y in range(ceili(at.y)-1,floori(at.y)+1):
		for x in range(ceili(at.x)-1,floori(at.x)+1):
			var value: Variant = m.flows.get(Vector2i(x,y))
			if value!=null and ((value as Vector4i).z&TerrainWater.FLAG_POOL!=0)==pool and (value as Vector4i).x==level: return Vector2i(x,y)
	return TerrainWater.NONE

## Height (m) of the water over a bed at `level`.
static func surface(level: int) -> float:
	return float(level)*STEP+LIFT

## How high (m) stream water stands over its bed at `level` at a point: LIFT,
## and where the model's water ends on ground level with its bed, a film
## running out to nothing there (_wetness between the samples of the mesh's
## triangle). Generated water away from the model's (the mesher's
## film_zone) always stands at LIFT: its banks hold it everywhere, and
## neighbouring chunks agree whatever else their windows hold.
static func lift_at(m: TerrainContourMesher, point: Vector2, level: int) -> float:
	if m.film_zone.is_empty(): return LIFT
	var triangle := m.fields.triangle_at(point)
	var corners: Array = triangle[0]
	var shares: Vector3 = triangle[1]
	return LIFT*(_wetness(m,corners[0],level)*shares.x+_wetness(m,corners[1],level)*shares.y+_wetness(m,corners[2],level)*shares.z)

## A sample's share of the water's height over a bed at `level`, memoised on
## the sample: RUN_OUT where its ground lies at that level and holds no
## water, and on a bank or below a lip right beside such ground (the film's
## edge runs into them); POOL where its water borders a pool that stands
## level with the bed (a full pit beside a stream, a pool's outflow: one
## surface, no step between them); else WET.
static func _wetness(m: TerrainContourMesher, sample: Array, level: int) -> float:
	var memo := _memo(sample,S_WETNESS)
	var cached: Variant = memo.get(level)
	if cached!=null: return cached
	var result := WET
	if int(sample[S_LEVEL])==level:
		if _runs_out(m,sample,level): result = RUN_OUT
		elif _column_at(m,sample,level,true)!=TerrainWater.NONE: result = POOL
	else:
		var index := _index(sample[S_POINT])
		for step: Vector2i in RING:
			if _runs_out(m,m.fields.sample_at(index+step),level):
				result = RUN_OUT
				break
	memo[level] = result
	return result

## Whether the model's water runs out on a sample: its ground lies at
## `level` near the model's water (film_zone) and holds none.
static func _runs_out(m: TerrainContourMesher, sample: Array, level: int) -> bool:
	if int(sample[S_LEVEL])!=level: return false
	var point: Vector2 = sample[S_POINT]
	return m.film_zone.has(Vector2i(floori(point.x/CELL),floori(point.y/CELL))) and bed_of(m,sample,level).is_empty()

## Vertex colour of stream water: flow direction, foam, frozen.
static func _colour(direction: Vector2, foam: float, icy: bool) -> Color:
	return Color(direction.x*FLOW_CENTRE+FLOW_CENTRE,direction.y*FLOW_CENTRE+FLOW_CENTRE,foam,1.0 if icy else 0.0)

## Whether a stream cell's water is the lake's (Field.holds_lake: the lake
## draws it).
static func lake_water(info: Dictionary) -> bool:
	return TerrainContourMesher.lake_kind(str(info.get("kind","ground")))

## Whether a stream cell's water is frozen (a stream in the snow: its
## surfaces draw as ice, and it is walked on, WorldGait).
static func frozen(info: Dictionary) -> bool:
	return str(info.get("biome",""))=="snow"

## Surface key of a stream cell's liquid: water or lava.
static func key_of(info: Dictionary) -> String:
	return LAVA_KEY if info.has("lava") else KEY

## The water over a flat top triangle (`feet`: its corners' distances to
## the bank's foot), when it lies on a stream bed; sloped tops get none.
## Nothing is allocated before the triangle is known to be wet.
static func water(m: TerrainContourMesher, p0: Vector3, p1: Vector3, p2: Vector3, level: int, feet: Vector3) -> void:
	if not is_equal_approx(p0.y,p1.y) or not is_equal_approx(p0.y,p2.y): return
	var info := band_bed(m,Vector2(p0.x+p1.x+p2.x,p0.z+p1.z+p2.z)/3.0,level)
	if info.is_empty() or lake_water(info): return
	var direction := flow(info)
	var icy := frozen(info)
	var tri := []
	for corner: Vector3 in [p0,p1,p2]: tri.append(Vector3(corner.x,corner.y+lift_at(m,Vector2(corner.x,corner.z),level),corner.z))
	var colours := []
	for corner: Vector3 in tri: colours.append(_colour(direction,_foam(m,Vector2(corner.x,corner.z),level,direction),icy))
	m.emit_full(key_of(info),tri,Vector3.UP,Color.WHITE,[Vector2(feet.x,0.0),Vector2(feet.y,0.0),Vector2(feet.z,0.0)],
		[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],1.0,false,colours)

## A still surface of a liquid (a pool of the water model) as a convex
## polygon: no flow, no foam; `banks`: the corners' distances to the bank (m).
static func still(m: TerrainContourMesher, key: String, points: Array, banks: Array) -> void:
	var colour := _colour(Vector2.ZERO,NO_FOAM,false)
	for i in range(1,points.size()-1):
		m.emit_full(key,[points[0],points[i],points[i+1]],Vector3.UP,Color.WHITE,[Vector2(banks[0],0.0),Vector2(banks[i],0.0),Vector2(banks[i+1],0.0)],
			[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],1.0,false,[colour,colour,colour])

## Flow direction of a stream cell: from its main inflow to its main outflow;
## in a plunge pool beside the stream, the way its fall pours in; beside a
## wider stream's trace cell that cell's way (TerrainStreamWidth); a course's
## column its own.
static func flow(info: Dictionary) -> Vector2:
	if info.has("flow"): return info.flow
	var at := Vector2i(int(info.x),int(info.y))
	var from := main(info.get("in",{}))
	var to := main(info.get("out",{}))
	var along := Vector2.ZERO
	if from!=TerrainStreams.NONE: along += Vector2(at-from)
	if to!=TerrainStreams.NONE: along += Vector2(to-at)
	if along==Vector2.ZERO and info.has("pour"): along = Vector2(info.pour)
	if along==Vector2.ZERO and info.has("along"): along = Vector2(info.along)
	return along.normalized()

## Foam at a point of a bed: how far (as a share of FOAM_METRES) it lies
## below the nearest fall upstream within FOAM_PROBE, NO_FOAM without one.
static func _foam(m: TerrainContourMesher, point: Vector2, level: int, direction: Vector2) -> float:
	var step := CELL/FINE
	var distance := step
	while distance<=FOAM_PROBE:
		var probe := point-direction*distance
		var above := int(m.fields.sample_at(_index(probe))[S_LEVEL])
		if above>level and not bed_at(m,probe,above).is_empty():
			var start := CASCADE_FOAM if above-level==1 else 0.0
			return minf(start+(distance-step)/FOAM_METRES,NO_FOAM)
		distance += step
	return NO_FOAM

## Whether a falling sheet may hang in front of the wall at `point`
## (outward `normal`) topped at `top`: a stream's water pours over that edge
## (its banks stand above every bed beside them, TerrainStreams.level_of, so
## an open edge of its water is always a lip), or water lies right behind
## and above it (a ledge under a lip). The rock stays flat there
## (TerrainContourWalls). The cheap test for the rock, wider than fall's own:
## rock stays flat also in a slot and behind a ledge no fall runs on from,
## and a ledge deeper than a sample is not seen.
static func pours(m: TerrainContourMesher, point: Vector2, normal: Vector2, top: int) -> bool:
	return not _pour_source(m,point,normal,top,false).is_empty() or not _bed_above(m,point-normal*LIP_PROBE,top).is_empty()

## The stream whose bed lies above `top` at one of the samples round a
## point and holds water there (not a lake's), or {}.
static func _bed_above(m: TerrainContourMesher, point: Vector2, top: int) -> Dictionary:
	var low := TerrainContourField.square_of(point)
	for corner: Vector2i in SQUARE:
		var sample := m.fields.sample_at(low+corner)
		var level := int(sample[S_LEVEL])
		if level<=top: continue
		var info := bed_of(m,sample,level)
		if not info.is_empty() and not lake_water(info): return info
	return {}

## The info of the stream whose water pours over the edge (pours), or {}.
## `band`: the edge is a wall of the mesher's current marching triangle (the
## water behind it is band_bed's).
static func _pour_source(m: TerrainContourMesher, point: Vector2, normal: Vector2, top: int, band: bool) -> Dictionary:
	var high := band_bed(m,point-normal*LIP_PROBE,top) if band else bed_at(m,point-normal*LIP_PROBE,top)
	if high.is_empty() or lake_water(high): return {}
	# Generated lava stops at the end of its trace (its lake at an edge)
	# unless lava lies below.
	if not _trace_end(high): return high
	var below := point+normal*SIDE_PROBE
	if _in_lake(m,below): return {} if high.has("lava") else high
	var level := int(m.fields.sample_at(_index(below))[S_LEVEL])
	var low := bed_at(m,below,level) if level<top else {}
	# A liquid pours only onto its own kind below.
	return high if not low.is_empty() and low.has("lava")==high.has("lava") else {}

## Whether a stream cell is the last of a generated lava trace.
static func _trace_end(info: Dictionary) -> bool:
	return info.has("lava") and not info.has("flow") and (info.get("out",{}) as Dictionary).is_empty()

## The stream whose fall lands on the ledge behind the edge at `point`: a
## dry band topped at `top` right under a lip, which lies within reach of
## the edge straight over the ledge (LEDGE_STEPS). Its water runs on over
## this edge. {} without one, and where the ledge is so thin that the fall
## above drops past it (its sheet stands SHEET_OFFSET out).
static func _ledge_source(m: TerrainContourMesher, point: Vector2, normal: Vector2, top: int) -> Dictionary:
	if not _wet_above(m,point,top): return {}
	var from := point-normal*LEDGE_INSET
	for way in range(LEDGE_WAYS):
		var towards := (-normal).rotated(LEDGE_FAN*(float(way)/float(LEDGE_WAYS-1)-0.5))
		for step in range(LEDGE_STEPS):
			var behind := from+towards*(SHEET_OFFSET+LEDGE_STEP*float(step))
			var level := m.fields.level_at(behind)
			# Off the ledge, or a lip so near that its fall drops past.
			if level<top or (level>top and step==0): break
			if level>top:
				var info := bed_at(m,behind,level)
				if not info.is_empty() and not lake_water(info) and not _trace_end(info) and _lands(m,behind-towards*LEDGE_STEP,behind,level,top): return info
				break
	return {}

## Whether a stream's water lies above `top` at one of the samples round a
## point (LEDGE_BLOCK): no walk over the ledge without.
static func _wet_above(m: TerrainContourMesher, point: Vector2, top: int) -> bool:
	var low := TerrainContourField.square_of(point)
	for dy in range(LEDGE_BLOCK.x,LEDGE_BLOCK.y):
		for dx in range(LEDGE_BLOCK.x,LEDGE_BLOCK.y):
			var sample := m.fields.sample_at(low+Vector2i(dx,dy))
			var level := int(sample[S_LEVEL])
			if level>top and not bed_of(m,sample,level).is_empty(): return true
	return false

## Whether the fall over the lip between `ledge` (a point on a ledge topped
## at `top`) and `bed` (a point on the bed at `level` above it) lands on
## that ledge: the lip's own wall there, and what lies SHEET_OFFSET in front
## of it (fall's rule).
static func _lands(m: TerrainContourMesher, ledge: Vector2, bed: Vector2, level: int, top: int) -> bool:
	for step in range(LIP_HALVINGS):
		var middle := (ledge+bed)*0.5
		if m.fields.level_at(middle)>top: bed = middle
		else: ledge = middle
	var lip := m.fields.wall_at(bed,level)
	if lip.is_empty(): lip = m.fields.wall_at(ledge,level)
	if lip.is_empty(): return false
	var mid: Vector2 = lip.mid
	var normal: Vector2 = lip.normal
	# The bed's own lip (a bank's wall at that level has no water behind it).
	return not bed_at(m,mid-normal*LIP_PROBE,level).is_empty() and m.fields.level_at(mid+normal*SHEET_OFFSET)==top

## Whether ground at `top` lies behind the lip at `point` (outward `normal`),
## read at LIP_REACHES shares of LIP_PROBE (a wedge of bed thinner than the
## probe still pours). A hard edit cut along a lip leaves a crest without
## width there: no bed behind either side, and no sheet falls from it.
static func _lip_bed(m: TerrainContourMesher, point: Vector2, normal: Vector2, top: int) -> bool:
	for share: float in LIP_REACHES:
		if m.fields.level_at(point-normal*LIP_PROBE*share)==top: return true
	return false

## A falling sheet in front of a wall where water pours over its edge
## (_pour_source), or runs on over the ledge a fall above it lands on
## (_ledge_source): down to what lies right in front of it (the lake's
## water, a lower stream's, a pool's or else the ground). Its top follows
## the water's edge (lift_at: it slants where a film runs out along the
## lip, and no sheet falls where the film has run out). `line` from
## TerrainContourWalls.crossing, `top` its level.
static func fall(m: TerrainContourMesher, line: Dictionary, top: int) -> void:
	var mid: Vector2 = line.mid
	var normal: Vector2 = line.normal
	var info := _pour_source(m,mid,normal,top,true)
	var own := not info.is_empty()
	if own and not _lip_bed(m,mid,normal,top): return
	if not own: info = _ledge_source(m,mid,normal,top)
	if info.is_empty(): return
	# No fall into a slot: where the lip runs into its bank, ground as high
	# as the lip stands right in front of it.
	var near := mid+normal*SHEET_OFFSET
	var foot := m.fields.level_at(near)
	if foot>=top: return
	var sample := m.fields.sample_at(_index(near))
	var low := bed_at(m,near,foot)
	var y0 := float(foot)*STEP
	# Onto a lake: its surface, however deep its bed lies at the foot.
	var lake := float(sample[S_WATER_LEVEL])*STEP+TerrainContourMesher.WATER_SURFACE if int(sample[S_WATER_LEVEL])!=TerrainContourField.NO_LEVEL else -INF
	var still := not low.is_empty() and lake_water(low)
	if lake>y0 and (still or _in_lake(m,near)): y0 = lake
	elif not low.is_empty() and not still: y0 += lift_at(m,near,foot)
	# A pool of the water model below: the sheet ends on its surface.
	if TerrainContourWater.flood_wet(m,sample)>=0.0: y0 = maxf(y0,float(sample[S_FLOOD_LEVEL])*STEP+TerrainContourMesher.WATER_SURFACE)
	var rim := float(top)*STEP
	var lifts := Vector2(lift_at(m,line.p0,top),lift_at(m,line.p1,top)) if own else Vector2.ZERO
	if own and lifts==Vector2.ZERO: return
	var drops := Vector2(maxf(rim+lifts.x-y0,0.0),maxf(rim+lifts.y-y0,0.0))
	var drop := maxf(drops.x,drops.y)
	if drop<=TerrainContourMesher.EPSILON: return
	var p0: Vector2 = line.p0+normal*SHEET_OFFSET
	var p1: Vector2 = line.p1+normal*SHEET_OFFSET
	var icy := frozen(info)
	var colour := _colour(flow(info),0.0,icy)
	if not icy and drop>=SPRAY_DROP:
		(m.piece.falls as Array).append({"at":Vector3(mid.x,y0,mid.y),"normal":normal,"width":(line.p0 as Vector2).distance_to(line.p1),"drop":drop,
			"lava":info.has("lava")})
	var quad := [Vector3(p0.x,y0+drops.x,p0.y),Vector3(p1.x,y0+drops.y,p1.y),Vector3(p1.x,y0,p1.y),Vector3(p0.x,y0,p0.y)]
	var heights := [Vector2(1.0,drops.x),Vector2(1.0,drops.y),Vector2(1.0,0.0),Vector2(1.0,0.0)]
	var facing := Vector3(normal.x,0.0,normal.y)
	var key := key_of(info)
	for tri: Array in [[0,1,2],[0,2,3]]:
		m.emit_full(key,[quad[tri[0]],quad[tri[1]],quad[tri[2]]],facing,Color.WHITE,[Vector2(drop,0.0),Vector2(drop,0.0),Vector2(drop,0.0)],
			[heights[tri[0]],heights[tri[1]],heights[tri[2]]],1.0,false,[colour,colour,colour])

## Whether the lake's water (or ice) covers `point`.
static func _in_lake(m: TerrainContourMesher, point: Vector2) -> bool:
	var sample := m.fields.sample_at(_index(point))
	return float(sample[S_LAKE])>=0.0

## The neighbour with the most traces, or NONE; a tie goes to the lower x,
## then the lower y, so the answer never depends on the dictionary's order.
static func main(entries: Dictionary) -> Vector2i:
	var best := TerrainStreams.NONE
	for other: Vector2i in entries:
		if best==TerrainStreams.NONE: best = other
		elif int(entries[other])!=int(entries[best]):
			if int(entries[other])>int(entries[best]): best = other
		elif other.x<best.x or (other.x==best.x and other.y<best.y): best = other
	return best

static func _index(point: Vector2) -> Vector2i:
	return Vector2i(roundi(point.x*FINE/CELL),roundi(point.y*FINE/CELL))
