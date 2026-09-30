class_name TerrainContourWater
extends RefCounted
## Lake, ice and flood water of TerrainContourMesher's triangles (split out
## of the mesher, A4.7 2026-09-29): water surfaces clipped to the smoothed
## shore (reaching up to the banks of stream beds at lake level, 2026-09-30),
## the shore distance for foam and bands, the lake bed's shelf, and flood
## water in dug columns joining its lake (A1 flooding rule). Static helpers
## on a mesher; pure data.

const CELL := TerrainContourMesher.CELL
const STEP := TerrainContourMesher.STEP
const FIELD_METRES := TerrainContourMesher.FIELD_METRES
const FAR := TerrainContourMesher.FAR
const WATER_BED := TerrainContourMesher.WATER_BED
const WATER_SURFACE := TerrainContourMesher.WATER_SURFACE

## Flood water may reach this far past its flooded columns (metres), up to the
## rounded wall of the pit.
const FLOOD_SPILL := 0.35
## Natural lake field margin within which flood water joins the lake.
const LAKE_BRIDGE := 0.3
## How far past flooded columns (metres) the join may cover lake-level ground.
const LAKE_BRIDGE_METRES := 1.0
## Lake field margin that counts as open water at a flooded mouth (foam).
const MOUTH_OPEN := 1.0
## Sample key prefix of the memoised channel field (_channel).
const CHANNEL_MEMO := "channel_"

## Water/ice surface clipped to the smoothed shore; `dist` (UV2.y) is the
## estimated distance to the shoreline for the shader's bands and foam.
static func lake(m: TerrainContourMesher, corners: Array, kind: String) -> void:
	var key := "water" if kind=="water" else "ice"
	var near := false
	var level := -999
	for sample: Dictionary in corners:
		if wet(m,sample,key)>-0.25: near = true
		level = maxi(level,int(sample.water_level))
		if key=="water": level = maxi(level,int(sample.flood_level))
	if not near or level==-999: return
	var outline := []
	for sample: Dictionary in corners: outline.append([sample.point.x,sample.point.y,wet(m,sample,key),shore(m,sample,key)])
	var piece := TerrainContourMesher.clip(outline,2,true)
	if piece.size()<3: return
	var y := float(level)*STEP+WATER_SURFACE
	var points := []
	var distances := []
	for vertex: Array in piece:
		points.append(Vector3(vertex[0],y,vertex[1]))
		# The field rises ~1 per 2.2 m across a shore: a cheap distance estimate.
		distances.append(clampf(float(vertex[3])*FIELD_METRES,0.0,CELL))
	polygon(m,kind,points,distances)

## Lake field (water or ice) at a sample, reaching up to the banks of the
## stream beds at lake level (_channel). Flood water fills exactly where the
## ground (edits included) lies below its surface near flooded columns, so its
## shoreline, foam and the dug pit's rounded edge are the same contour.
static func wet(m: TerrainContourMesher, sample: Dictionary, key: String) -> float:
	var value := maxf(float(sample[key]),_channel(m,sample,key))
	if key!="water" or int(sample.flood_level)==-999: return value
	var reach := float(sample.flood)+FLOOD_SPILL/FIELD_METRES
	var below := -m.fields.g(sample,int(sample.flood_level))
	# Where a flooded trench meets its lake, water also covers the lake-level
	# ground between them, so trench and lake join into one surface.
	var bridge := minf(minf(float(sample.flood)+LAKE_BRIDGE_METRES/FIELD_METRES,-m.fields.g(sample,int(sample.flood_level)+1)),value+LAKE_BRIDGE)
	return maxf(value,maxf(minf(reach,below),bridge))

## The flood-water part of `wet` alone (trench plus its join with the
## lake); -FAR without flood water nearby.
static func flood_wet(m: TerrainContourMesher, sample: Dictionary) -> float:
	if int(sample.flood_level)==-999: return -FAR
	var reach := float(sample.flood)+FLOOD_SPILL/FIELD_METRES
	var below := -m.fields.g(sample,int(sample.flood_level))
	var bridge := minf(minf(float(sample.flood)+LAKE_BRIDGE_METRES/FIELD_METRES,-m.fields.g(sample,int(sample.flood_level)+1)),float(sample.water)+LAKE_BRIDGE)
	return maxf(minf(reach,below),bridge)

## Shore-distance field for the water shader's foam and shallow bands. Like
## `wet`, but where a flooded trench joins its lake the mouth counts as open
## water: the natural shoreline crossing the mouth drew a foam line and a
## pale shallow band there, which read as a sand bar (user 2026-09-26).
## The trench's own banks keep their foam (the flood field is 0 there).
static func shore(m: TerrainContourMesher, sample: Dictionary, key: String) -> float:
	var water := wet(m,sample,key)
	if key!="water" or int(sample.flood_level)==-999: return water
	var mouth := minf(float(sample.flood)+LAKE_BRIDGE_METRES/FIELD_METRES,float(sample[key])+MOUTH_OPEN)
	return maxf(water,minf(mouth,maxf(water,0.0)+MOUTH_OPEN))

## A stream's bed whose water is the lake's (Field.holds_lake) holds it up
## to its banks (user 2026-09-30: no dry strip and no second water at a
## mouth): how far below the next level's field the sample lies there, the
## banks' own contour; -FAR elsewhere. Memoised on the sample per key.
static func _channel(m: TerrainContourMesher, sample: Dictionary, key: String) -> float:
	if m.lake_zone.is_empty(): return -FAR
	var point: Vector2 = sample.point
	if not m.lake_zone.has(Vector2i(floori(point.x/CELL),floori(point.y/CELL))): return -FAR
	var memo := CHANNEL_MEMO+key
	var cached: Variant = sample.get(memo)
	if cached!=null: return cached
	var result := -FAR
	var level := int(sample.level)
	var at := TerrainContourStream.bed_at(m,point,level)
	if at!=TerrainStreams.NONE:
		var info := m.fields.cell(at)
		if TerrainContourStream.lake_water(info) and (str(info.kind)=="ice")==(key=="ice"): result = -m.fields.g(sample,level+1)
	sample[memo] = result
	return result

## Lake bed depth below the terrace level at a sample: shelves in from the shore.
static func bed(sample: Dictionary) -> float:
	var wet := maxf(float(sample.water),float(sample.ice))
	return WATER_BED*clampf(wet*4.0,0.0,1.0) if wet>0.0 else 0.0

## Water or ice triangles of a convex polygon (UV2.y: shore distance).
static func polygon(m: TerrainContourMesher, kind: String, points: Array, distances: Array) -> void:
	for i in range(1,points.size()-1):
		var order := [0,i,i+1]
		var tri := [points[0],points[i],points[i+1]]
		var extra := []
		for k: int in order: extra.append(Vector2(0.0,float(distances[k])))
		m.emit_full(kind,tri,Vector3.UP,Color.WHITE,[],extra,TerrainPresenter.TOP_TILE_METRES)
