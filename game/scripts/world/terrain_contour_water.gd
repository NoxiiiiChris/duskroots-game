class_name TerrainContourWater
extends RefCounted
## Lake, ice and flood water of TerrainContourMesher's triangles (split out
## of the mesher, A4.7 2026-09-29): water surfaces over the ground that lies
## below their level (A4.8: real, stepped beds under the water, so the shore
## is the bank's own contour) near the lake cells, reaching up to the banks
## of stream beds at the lake's level (2026-09-30), the shore distance for
## foam and bands, and the pools of the water model (TerrainWater, A4.8:
## flood columns of the edit window) as flood water joining its lake, or as
## lava. Static helpers on a mesher; pure data.

## The sample slots read here (TerrainSample).
const S_POINT := TerrainSample.POINT
const S_WATER := TerrainSample.WATER
const S_ICE := TerrainSample.ICE
const S_LAKE := TerrainSample.LAKE
const S_FROST := TerrainSample.FROST
const S_WATER_LEVEL := TerrainSample.WATER_LEVEL
const S_FLOOD := TerrainSample.FLOOD
const S_FLOOD_LEVEL := TerrainSample.FLOOD_LEVEL
const S_LEVEL := TerrainSample.LEVEL
const S_CHANNEL_WATER := TerrainSample.CHANNEL_WATER
const S_CHANNEL_ICE := TerrainSample.CHANNEL_ICE
const CELL := TerrainContourMesher.CELL
const STEP := TerrainContourMesher.STEP
const FIELD_METRES := TerrainContourMesher.FIELD_METRES
const FAR := TerrainContourMesher.FAR
const WATER_SURFACE := TerrainContourMesher.WATER_SURFACE
const NO_LEVEL := TerrainContourField.NO_LEVEL
const NO_FIELD := TerrainContourField.NO_FIELD
## A triangle draws a surface when a corner's field lies above this (the
## field falls about 1 per FIELD_METRES away from the water).
const NEAR_FIELD := -0.25

## Flood water may reach this far past its flooded columns (metres), up to the
## rounded wall of the pit.
const FLOOD_SPILL := 0.35
## Natural lake field margin within which flood water joins the lake.
const LAKE_BRIDGE := 0.3
## How far past flooded columns (metres) the join may cover lake-level ground.
const LAKE_BRIDGE_METRES := 1.0
## Lake field margin that counts as open water at a flooded mouth (foam).
const MOUTH_OPEN := 1.0
## How far (field units) the lake cells' smoothed field reaches past its own
## outline, so the ground below the water's level draws the shore there.
const LAKE_REACH := 0.35
## The shore field saturates inside a lake (the fields stop growing about a
## metre from the shore): from this value on the water shader reads its
## per-chunk shore distance instead (a CELL-wide distance), so stepped beds
## under the water draw no patches of shallower tone.
const SHORE_SATURATION := 0.45

## Water/ice surface clipped to the smoothed shore; `dist` (UV2.y) is the
## estimated distance to the shoreline for the shader's bands and foam.
## `flood`: the flood water here is water's (a pool of lava draws as
## lava_pool instead).
static func lake(m: TerrainContourMesher, corners: Array, kind: String, flood: bool = true) -> void:
	var key := S_WATER if kind=="water" else S_ICE
	var flooded := flood and key==S_WATER
	var near := false
	var level := NO_LEVEL
	for sample: Array in corners:
		if wet(m,sample,key,flooded)>NEAR_FIELD: near = true
		level = maxi(level,int(sample[S_WATER_LEVEL]))
		if flooded: level = maxi(level,int(sample[S_FLOOD_LEVEL]))
	if not near or level==NO_LEVEL: return
	# Vertex = [x, z, the surface's field, its shore field, its part of a
	# lake that is frozen in part].
	var outline := []
	for sample: Array in corners: outline.append([sample[S_POINT].x,sample[S_POINT].y,wet(m,sample,key,flooded),shore(m,sample,key,flooded),_part(sample,key,flooded)])
	var piece := TerrainContourMesher.clip(TerrainContourMesher.clip(outline,2,true),4,true)
	if piece.size()<3: return
	var y := float(level)*STEP+WATER_SURFACE
	var points := []
	var distances := []
	for vertex: Array in piece:
		points.append(Vector3(vertex[0],y,vertex[1]))
		# The field rises ~1 per 2.2 m across a shore: a cheap distance
		# estimate near the shore, the chunk's shore field further out.
		var field := float(vertex[3])
		distances.append(clampf(field*FIELD_METRES,0.0,CELL) if field<SHORE_SATURATION else CELL)
	polygon(m,kind,points,distances)

## The river current (TerrainRivers.current) at a point, blended bilinearly
## between the cell centres round it, so it fades in and out over a cell.
static func current_at(m: TerrainContourMesher, point: Vector2) -> Vector2:
	var grid := point/CELL-Vector2(0.5,0.5)
	var low := Vector2i(floori(grid.x),floori(grid.y))
	var share := grid-Vector2(low)
	var result := Vector2.ZERO
	for corner: Vector2i in TerrainContourStream.SQUARE:
		var weight := (share.x if corner.x==1 else 1.0-share.x)*(share.y if corner.y==1 else 1.0-share.y)
		result += Vector2(m.fields.cell(low+corner).get("current",Vector2.ZERO))*weight
	return result

## Lake field (water or ice) at a sample: where the ground lies below the
## water's level near the lake cells (their smoothed field reaches LAKE_REACH
## past its outline, so the bank's contour is the shore), reaching up to the
## banks of the stream beds at the lake's level (_channel). A lake that is
## frozen in part is one lake to both surfaces (its shore is theirs; _part
## divides it between them). Flood water fills
## exactly where the ground (edits included) lies below its surface near
## flooded columns, so its shoreline, foam and the dug pit's rounded edge are
## the same contour.
static func wet(m: TerrainContourMesher, sample: Array, key: int, flooded: bool) -> float:
	var lake := float(sample[key])
	if lake>NO_FIELD and int(sample[S_WATER_LEVEL])!=NO_LEVEL: lake = minf(float(sample[S_LAKE])+LAKE_REACH,-m.fields.g(sample,int(sample[S_WATER_LEVEL])))
	var value := maxf(lake,_channel(m,sample,key))
	if not flooded or int(sample[S_FLOOD_LEVEL])==NO_LEVEL: return value
	var reach := float(sample[S_FLOOD])+FLOOD_SPILL/FIELD_METRES
	var below := -m.fields.g(sample,int(sample[S_FLOOD_LEVEL]))
	# Where a flooded trench meets its lake, water also covers the lake-level
	# ground between them, so trench and lake join into one surface.
	var bridge := minf(minf(float(sample[S_FLOOD])+LAKE_BRIDGE_METRES/FIELD_METRES,-m.fields.g(sample,int(sample[S_FLOOD_LEVEL])+1)),value+LAKE_BRIDGE)
	return maxf(value,maxf(minf(reach,below),bridge))

## A surface's part of a lake that is frozen in part, as a field (0 and
## above: its own): the ice lies where the lake cells' frost margin holds,
## the open water where it does not, so they meet along one smooth line (no
## ice over open water). FAR where the lake is one surface's alone, and for
## flood water (a pool is never ice).
static func _part(sample: Array, key: int, flooded: bool) -> float:
	if float(sample[S_ICE if key==S_WATER else S_WATER])<=NO_FIELD or (flooded and int(sample[S_FLOOD_LEVEL])!=NO_LEVEL): return FAR
	return float(sample[S_FROST]) if key==S_ICE else -float(sample[S_FROST])

## The flood-water part of `wet` alone (trench plus its join with the
## lake); -FAR without flood water nearby.
static func flood_wet(m: TerrainContourMesher, sample: Array) -> float:
	if int(sample[S_FLOOD_LEVEL])==NO_LEVEL: return -FAR
	var reach := float(sample[S_FLOOD])+FLOOD_SPILL/FIELD_METRES
	var below := -m.fields.g(sample,int(sample[S_FLOOD_LEVEL]))
	var bridge := minf(minf(float(sample[S_FLOOD])+LAKE_BRIDGE_METRES/FIELD_METRES,-m.fields.g(sample,int(sample[S_FLOOD_LEVEL])+1)),float(sample[S_WATER])+LAKE_BRIDGE)
	return maxf(minf(reach,below),bridge)

## Shore-distance field for the water shader's foam and shallow bands. Like
## `wet`, but where a flooded trench joins its lake the mouth counts as open
## water: the natural shoreline crossing the mouth drew a foam line and a
## pale shallow band there, which read as a sand bar (user 2026-09-26).
## The trench's own banks keep their foam (the flood field is 0 there).
static func shore(m: TerrainContourMesher, sample: Array, key: int, flooded: bool) -> float:
	var water := wet(m,sample,key,flooded)
	if not flooded or int(sample[S_FLOOD_LEVEL])==NO_LEVEL: return water
	var mouth := minf(float(sample[S_FLOOD])+LAKE_BRIDGE_METRES/FIELD_METRES,float(sample[key])+MOUTH_OPEN)
	return maxf(water,minf(mouth,maxf(water,0.0)+MOUTH_OPEN))

## A pool of lava (TerrainWater) over the ground below its surface near its
## columns: the flood field alone, a still surface of lava
## (TerrainContourStream.still).
static func lava_pool(m: TerrainContourMesher, corners: Array) -> void:
	var near := false
	var level := NO_LEVEL
	var outline := []
	for sample: Array in corners:
		var field := flood_wet(m,sample)
		if field>NEAR_FIELD: near = true
		level = maxi(level,int(sample[S_FLOOD_LEVEL]))
		outline.append([sample[S_POINT].x,sample[S_POINT].y,field,field])
	if not near or level==NO_LEVEL: return
	var piece := TerrainContourMesher.clip(outline,2,true)
	if piece.size()<3: return
	var y := float(level)*STEP+WATER_SURFACE
	var points := []
	var banks := []
	for vertex: Array in piece:
		points.append(Vector3(vertex[0],y,vertex[1]))
		banks.append(clampf(float(vertex[3])*FIELD_METRES,0.0,CELL))
	TerrainContourStream.still(m,TerrainContourStream.LAVA_KEY,points,banks)

## A stream's bed whose water is the lake's (Field.holds_lake) holds it up
## to its banks (user 2026-09-30: no dry strip and no second water at a
## mouth): how far below the next level's field the sample lies there, the
## banks' own contour; -FAR elsewhere. Memoised on the sample per surface.
static func _channel(m: TerrainContourMesher, sample: Array, key: int) -> float:
	if m.lake_zone.is_empty(): return -FAR
	var point: Vector2 = sample[S_POINT]
	if not m.lake_zone.has(Vector2i(floori(point.x/CELL),floori(point.y/CELL))): return -FAR
	var memo := S_CHANNEL_WATER if key==S_WATER else S_CHANNEL_ICE
	var cached: Variant = sample[memo]
	if cached!=null: return cached
	var result := -FAR
	var level := int(sample[S_LEVEL])
	var info := TerrainContourStream.bed_at(m,point,level)
	if not info.is_empty() and TerrainContourStream.lake_water(info) and (str(info.kind)=="ice")==(key==S_ICE): result = -m.fields.g(sample,level+1)
	sample[memo] = result
	return result

## Water or ice triangles of a convex polygon (UV2.y: shore distance). Ice
## is walked on (A4.8: the lake bed lies below it), so it is floor too.
## Open water carries a river's current (current_at) in COLOR.rg as
## FLOW_CENTRE + current/2, COLOR.a 0 (terrain_water.gdshader: COLOR.a 1, a
## decal's white, is still water).
static func polygon(m: TerrainContourMesher, kind: String, points: Array, distances: Array) -> void:
	var colours := []
	if kind=="water":
		for point: Vector3 in points:
			var current := current_at(m,Vector2(point.x,point.z))*TerrainContourStream.FLOW_CENTRE
			colours.append(Color(TerrainContourStream.FLOW_CENTRE+current.x,TerrainContourStream.FLOW_CENTRE+current.y,1.0,0.0))
	for i in range(1,points.size()-1):
		var order := [0,i,i+1]
		var tri := [points[0],points[i],points[i+1]]
		var extra := []
		var tints := []
		for k: int in order:
			extra.append(Vector2(0.0,float(distances[k])))
			if not colours.is_empty(): tints.append(colours[k])
		m.emit_full(kind,tri,Vector3.UP,Color.WHITE,[],extra,TerrainPresenter.TOP_TILE_METRES,false,tints)
		if kind=="ice": m.piece.floor.append_array(PackedVector3Array(tri))
