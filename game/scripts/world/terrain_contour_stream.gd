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
## edge (pours): where no water lies below, the sheet lands on the ground.
## Frozen streams (snow) draw the same surfaces as ice. With edits the water
## model (TerrainWater, A4.8) decides: a generator stream cell whose water is
## gone (`dry`) draws none, and the courses on the 0.5 m columns draw theirs
## the same way (fine_at).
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

const CELL := TerrainContourMesher.CELL
const STEP := TerrainContourMesher.STEP
const FINE := TerrainContourMesher.FINE
const KEY := "stream"
const LAVA_KEY := "lava"
## Water surface above the bed (m), below the banks one step up.
const LIFT := 0.12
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
## How far (m) to each side of a step the bed is read.
const SIDE_PROBE := 0.3
## Sheets from this drop (m) spray at their foot.
const SPRAY_DROP := 0.6
## A sheet over dry ground below needs the flow to cross its edge at least
## this much (cosine): water pours over, it does not run off sideways.
const FALL_ACROSS := 0.5

## The cells around the water model's flowing columns (their water and
## falls are looked for there, as round stream cells).
static func flow_zone(flows: Dictionary) -> Dictionary:
	var result := {}
	for column: Vector2i in flows:
		var value: Vector4i = flows[column]
		if value.z&TerrainWater.FLAG_POOL: continue
		var cell := TerrainWater.cell_of(column)
		for dy in range(-1,2):
			for dx in range(-1,2): result[cell+Vector2i(dx,dy)] = true
	return result

## The cells whose area can hold stream water or a fall: stream cells and
## their eight neighbours (a bed may reach over into those, rock beside a
## fall flattens there); the mesher looks for beds and falls only there.
## `lake_only`: only around stream cells whose water is the lake's.
static func zone(cells: Dictionary, lake_only: bool = false) -> Dictionary:
	var result := {}
	for at: Vector2i in cells:
		var info: Dictionary = cells[at]
		if not info.has("stream") or (lake_only and not lake_water(info)): continue
		for dy in range(-1,2):
			for dx in range(-1,2): result[at+Vector2i(dx,dy)] = true
	return result

## The stream whose bed lies at `level` under `point`, as its cell's info
## (empty for none): the cell itself, or a stream neighbour whose bed
## reaches over into a higher cell or into a stream cell of another level
## (the smoothed step between two beds need not lie on the cell border),
## where the ground between the point and that cell stays at the bed level
## (so a lower terrace of another cell never takes the water; user
## 2026-09-29: angular overflow). A generator stream cell whose water is gone
## (the mesher's `dry`) has none; there, and off the generator streams, a
## course of the water model on the point's column (fine_at).
static func bed_at(m: TerrainContourMesher, point: Vector2, level: int) -> Dictionary:
	var home := Vector2i(floori(point.x/CELL),floori(point.y/CELL))
	var info := m.fields.cell(home)
	var found := {}
	if info.has("stream") and int(info.level)==level: found = info
	elif info.has("stream") or int(info.level)>level:
		for dir: Vector2i in TerracedWorldGenerator.DIRS.values():
			var other := m.fields.cell(home+dir)
			if other.has("stream") and int(other.level)==level and _joined(m,point,home+dir,level): found = other
	if not found.is_empty() and not m.dry.has(Vector2i(int(found.x),int(found.y))): return found
	return fine_at(m,point,level)

## The water of a course (TerrainWater) flowing on the column under `point`
## at `level`, as a stream cell info with its own flow; empty for none (a
## pool is flood water, TerrainContourWater).
static func fine_at(m: TerrainContourMesher, point: Vector2, level: int) -> Dictionary:
	if m.flows.is_empty(): return {}
	var column := Vector2i(floori(point.x/TerrainContourMesher.COLUMN),floori(point.y/TerrainContourMesher.COLUMN))
	var value: Variant = m.flows.get(column)
	if value==null: return {}
	var packed: Vector4i = value
	if packed.z&TerrainWater.FLAG_POOL or packed.x!=level: return {}
	return m.fine_info(column,packed)

## Height (m) of the water over a bed at `level`.
static func surface(level: int) -> float:
	return float(level)*STEP+LIFT

## Vertex colour of stream water: flow direction, foam, frozen.
static func _colour(direction: Vector2, foam: float, frozen: bool) -> Color:
	return Color(direction.x*FLOW_CENTRE+FLOW_CENTRE,direction.y*FLOW_CENTRE+FLOW_CENTRE,foam,1.0 if frozen else 0.0)

## Whether a stream cell's water is the lake's (Field.holds_lake: the lake
## draws it).
static func lake_water(info: Dictionary) -> bool:
	return TerrainContourMesher.lake_kind(str(info.get("kind","ground")))

static func _frozen(info: Dictionary) -> bool:
	return str(info.get("biome",""))=="snow"

## Surface key of a stream cell's liquid: water or lava.
static func key_of(info: Dictionary) -> String:
	return LAVA_KEY if info.has("lava") else KEY

## The water over a flat top triangle (`feet`: its corners' distances to
## the bank's foot), when it lies on a stream bed; sloped tops get none.
## Nothing is allocated before the triangle is known to be wet.
static func water(m: TerrainContourMesher, p0: Vector3, p1: Vector3, p2: Vector3, level: int, feet: Vector3) -> void:
	if not is_equal_approx(p0.y,p1.y) or not is_equal_approx(p0.y,p2.y): return
	var info := bed_at(m,Vector2(p0.x+p1.x+p2.x,p0.z+p1.z+p2.z)/3.0,level)
	if info.is_empty() or lake_water(info): return
	var direction := flow(info)
	var frozen := _frozen(info)
	var y := surface(level)
	var tri := [Vector3(p0.x,y,p0.z),Vector3(p1.x,y,p1.z),Vector3(p2.x,y,p2.z)]
	var colours := []
	for corner: Vector3 in tri: colours.append(_colour(direction,_foam(m,Vector2(corner.x,corner.z),level,direction),frozen))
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
## in a plunge pool beside the stream, the way its fall pours in; a course's
## column its own.
static func flow(info: Dictionary) -> Vector2:
	if info.has("flow"): return info.flow
	var at := Vector2i(int(info.x),int(info.y))
	var from := _main(info.get("in",{}))
	var to := _main(info.get("out",{}))
	var along := Vector2.ZERO
	if from!=TerrainStreams.NONE: along += Vector2(at-from)
	if to!=TerrainStreams.NONE: along += Vector2(to-at)
	if along==Vector2.ZERO and info.has("pour"): along = Vector2(info.pour)
	return along.normalized()

## Foam at a point of a bed: how far (as a share of FOAM_METRES) it lies
## below the nearest fall upstream within FOAM_PROBE, NO_FOAM without one.
static func _foam(m: TerrainContourMesher, point: Vector2, level: int, direction: Vector2) -> float:
	var step := CELL/FINE
	var distance := step
	while distance<=FOAM_PROBE:
		var probe := point-direction*distance
		var above := int(m.fields.sample_at(_index(probe)).level)
		if above>level and not bed_at(m,probe,above).is_empty():
			var start := CASCADE_FOAM if above-level==1 else 0.0
			return minf(start+(distance-step)/FOAM_METRES,NO_FOAM)
		distance += step
	return NO_FOAM

## Whether water pours over the edge at `point` (outward `normal`) of a
## step topped at `top`: a stream's own water lies behind it, and its flow
## crosses the edge or water lies below (a lower stream or the lake). A
## sheet falls there (fall) and the rock stays flat (TerrainContourWalls).
static func pours(m: TerrainContourMesher, point: Vector2, normal: Vector2, top: int) -> bool:
	return not _pour_source(m,point,normal,top).is_empty()

## The info of the stream whose water pours over the edge (pours), or {}.
static func _pour_source(m: TerrainContourMesher, point: Vector2, normal: Vector2, top: int) -> Dictionary:
	var high := bed_at(m,point-normal*SIDE_PROBE,top)
	if high.is_empty() or lake_water(high): return {}
	# Generated lava stops at the end of its trace (its lake at an edge)
	# unless lava lies below.
	var ends := high.has("lava") and not high.has("flow") and (high.get("out",{}) as Dictionary).is_empty()
	if not ends and flow(high).dot(normal)>=FALL_ACROSS: return high
	var below := point+normal*SIDE_PROBE
	if _in_lake(m,below): return {} if high.has("lava") else high
	var level := int(m.fields.sample_at(_index(below)).level)
	var low := bed_at(m,below,level) if level<top else {}
	# A liquid pours only onto its own kind below.
	return high if not low.is_empty() and low.has("lava")==high.has("lava") else {}

## A falling sheet in front of a step where water pours over (pours): onto
## the lake's water, a lower stream's or else the ground. `line` from
## TerrainContourWalls.crossing, `bottom`/`top` its levels.
static func fall(m: TerrainContourMesher, line: Dictionary, bottom: int, top: int) -> void:
	var mid: Vector2 = line.mid
	var normal: Vector2 = line.normal
	var info := _pour_source(m,mid,normal,top)
	if info.is_empty(): return
	var below := mid+normal*SIDE_PROBE
	var low := bed_at(m,below,bottom)
	var y0 := float(bottom)*STEP
	var sample := m.fields.sample_at(_index(below))
	if _in_lake(m,below) or (not low.is_empty() and lake_water(low)): y0 += TerrainContourMesher.WATER_SURFACE
	elif not low.is_empty(): y0 = surface(bottom)
	# A pool of the water model below: the sheet ends on its surface.
	if TerrainContourWater.flood_wet(m,sample)>=0.0: y0 = maxf(y0,float(sample.flood_level)*STEP+TerrainContourMesher.WATER_SURFACE)
	var y1 := surface(top)
	var drop := y1-y0
	if drop<=0.0: return
	var p0: Vector2 = line.p0+normal*SHEET_OFFSET
	var p1: Vector2 = line.p1+normal*SHEET_OFFSET
	var frozen := _frozen(info)
	var colour := _colour(flow(info),0.0,frozen)
	if not frozen and drop>=SPRAY_DROP:
		(m.piece.falls as Array).append({"at":Vector3(mid.x,y0,mid.y),"normal":normal,"width":(line.p0 as Vector2).distance_to(line.p1),"drop":drop,
			"lava":info.has("lava")})
	var quad := [Vector3(p0.x,y1,p0.y),Vector3(p1.x,y1,p1.y),Vector3(p1.x,y0,p1.y),Vector3(p0.x,y0,p0.y)]
	var heights := [Vector2(1.0,drop),Vector2(1.0,drop),Vector2(1.0,0.0),Vector2(1.0,0.0)]
	var facing := Vector3(normal.x,0.0,normal.y)
	var key := key_of(info)
	for tri: Array in [[0,1,2],[0,2,3]]:
		m.emit_full(key,[quad[tri[0]],quad[tri[1]],quad[tri[2]]],facing,Color.WHITE,[Vector2(drop,0.0),Vector2(drop,0.0),Vector2(drop,0.0)],
			[heights[tri[0]],heights[tri[1]],heights[tri[2]]],1.0,false,[colour,colour,colour])

## Whether the ground from `point` straight to cell `at` stays at or below
## `level` (sample by sample).
static func _joined(m: TerrainContourMesher, point: Vector2, at: Vector2i, level: int) -> bool:
	var target := point.clamp(Vector2(at)*CELL,Vector2(at+Vector2i.ONE)*CELL)
	var step := CELL/FINE
	var along := target-point
	var count := ceili(along.length()/step)
	for i in range(1,count+1):
		if int(m.fields.sample_at(_index(point+along*float(i)/float(count))).level)>level: return false
	return true

## Whether the lake's water (or ice) covers `point`.
static func _in_lake(m: TerrainContourMesher, point: Vector2) -> bool:
	var sample := m.fields.sample_at(_index(point))
	return float(sample.water)>=0.0 or float(sample.ice)>=0.0

## The neighbour with the most traces, or NONE.
static func _main(entries: Dictionary) -> Vector2i:
	var best := TerrainStreams.NONE
	for other: Vector2i in entries:
		if best==TerrainStreams.NONE or int(entries[other])>int(entries[best]): best = other
	return best

static func _index(point: Vector2) -> Vector2i:
	return Vector2i(roundi(point.x*FINE/CELL),roundi(point.y*FINE/CELL))
