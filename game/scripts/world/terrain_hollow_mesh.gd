class_name TerrainHollowMesh
extends RefCounted
## The mesh and collision of the hollows under the ground (A4.8 tunnels,
## TerrainHollows) and the mouths they cut into the terrain's walls. Static
## helpers on a TerrainContourMesher whose `hollows` holds the chunk's window
## (column -> spans); pure data, built on the worker with the cell's piece.
##
## Per span of a column: its floor (a walkable top in the material found at
## that depth, floor collision), its ceiling and, toward each of the four
## neighbours, a wall wherever the neighbour is ground at that height (not a
## hollow of its own, not the open air above its top); ceiling and walls
## collide with the steps on the ground layer. Where a hollow meets open air
## the terrain's own wall stands on that column edge (the authority cuts
## mouths square: TerrainHollowOps.square), and `cut` takes the hollow's
## height out of that wall's collision and look.
## A span's liquid (TerrainWater.below, A4.8 underground water) is drawn with
## the surfaces of the land's liquids, no look of its own: a pool as still
## water ("water") or lava, a course's water over the floor as a stream with
## its flow; a full hollow's surface stands just under its ceiling.

const STEP := TerrainContourMesher.STEP
const COLUMN := TerrainContourMesher.COLUMN
const CELL := TerrainContourMesher.CELL
const CELL_COLUMNS := TerrainContourMesher.CELL_COLUMNS
const NEIGHBOURS := TerrainEditAuthority.NEIGHBOURS
## How far (m) behind a wall its high column is read.
const BEHIND := 0.25
## A full hollow's liquid surface stands this far (m) under its ceiling.
const FULL_GAP := 0.04
## Walls darken toward their foot as the terrain's do; a ceiling is as dark
## as a wall's foot.
const WALL_TONE := 0.08
## Walls and ceiling (user 2026-10-10, on captures): they run on without a
## seam. In a cave (TerrainContourMesher.underground) they show the ground
## texture of that depth, the floor's ("mwall:<id>", MaterialLooks). On the
## surface they show the material that lies there too (earth, sand, snow
## near the surface), but stone as the mountains' rock on the walls
## (TerrainCliffRelief, its blocks lying flat in the wall). Dug walls follow
## the same rule (TerrainContourWalls.segments).
const GROUND_KEY := "mwall:"
const ROCK_KEY := GROUND_KEY+"stone"

## The ground top (steps) of a column as the mesher knows it.
static func top(m: TerrainContourMesher, column: Vector2i) -> int:
	var edit: Variant = m.fields.columns.get(column)
	if edit!=null and ((edit as Vector3i).y&TerrainContourMesher.STYLE_MASK)!=TerrainEdits.WATER_ONLY: return (edit as Vector3i).x
	return m.fields.natural_column(column).x

## The parts of the levels low..high that `held` leaves ground, bottom up:
## [[from, to], ...].
static func ground(held: PackedInt32Array, low: int, high: int) -> Array:
	var result := []
	var at := low
	for i in range(0,held.size(),2):
		if held[i+1]<=at: continue
		if held[i]>=high: break
		if held[i]>at: result.append([at,held[i]])
		at = maxi(at,held[i+1])
	if at<high: result.append([at,high])
	return result

## A terrain wall from `bottom` to `top` (levels) with the mouths of the
## hollows behind it cut out: the parts that stay, bottom up.
static func cut(m: TerrainContourMesher, line: Dictionary, bottom: float, top: float) -> Array:
	if m.hollows.is_empty(): return [[bottom,top]]
	var behind: Vector2 = line.mid-line.normal*BEHIND
	var held: Variant = m.hollows.get(Vector2i(floori(behind.x/COLUMN),floori(behind.y/COLUMN)))
	if held==null: return [[bottom,top]]
	var result := []
	for part: Array in ground(held,int(bottom),int(top)): result.append([float(part[0]),float(part[1])])
	return result

## Emits the hollows of the columns of one 2 m cell into the mesher's piece.
static func emit(m: TerrainContourMesher, cell: Vector2i) -> void:
	if m.hollows.is_empty(): return
	var biome := ""
	var surfaces := {}
	for dy in range(CELL_COLUMNS):
		for dx in range(CELL_COLUMNS):
			var column := cell*CELL_COLUMNS+Vector2i(dx,dy)
			var held: Variant = m.hollows.get(column)
			if held==null: continue
			if biome.is_empty(): biome = str(m.fields.cell(cell).get("biome","grass"))
			var spans: PackedInt32Array = held
			for i in range(0,spans.size(),2): _span(m,column,spans[i],spans[i+1],biome,surfaces)

static func _surface(m: TerrainContourMesher, column: Vector2i, surfaces: Dictionary) -> int:
	if not surfaces.has(column): surfaces[column] = m.fields.natural_column(column).x
	return surfaces[column]

static func _span(m: TerrainContourMesher, column: Vector2i, floor: int, ceiling: int, biome: String, surfaces: Dictionary) -> void:
	var low := Vector2(column)*COLUMN
	var high := low+Vector2(COLUMN,COLUMN)
	var surface := _surface(m,column,surfaces)
	var tile := TerrainPresenter.TOP_TILE_METRES
	var none := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
	# The floor: a top in what the ground is at that depth.
	var y := float(floor)*STEP
	var ring := [Vector3(low.x,y,low.y),Vector3(high.x,y,low.y),Vector3(high.x,y,high.y),Vector3(low.x,y,high.y)]
	var floor_key := "mtop:"+MaterialRegistry.natural(biome,surface,floor)
	var floor_tone := Color.WHITE.darkened(TerrainContourMesher.shade(floor))
	var u := TerrainContourTops.u_of(floor,false)
	for tri: Array in [[ring[0],ring[1],ring[2]],[ring[0],ring[2],ring[3]]]:
		var uvs := []
		for point: Vector3 in tri: uvs.append(Vector2(TerrainContourMesher.FAR,point.z/tile))
		var far := Vector2(u,TerrainContourMesher.FAR)
		m.emit_full(floor_key,tri,Vector3.UP,floor_tone,uvs,[far,far,far],tile,true)
		TerrainContourTops.floor_face(m.piece.floor,tri[0],tri[1],tri[2])
	var liquid: Variant = m.below.get(Vector3i(column.x,column.y,floor)) if not m.below.is_empty() else null
	if liquid!=null: _liquid(m,low,high,ceiling,liquid)
	var tone := Color.WHITE.darkened(WALL_TONE)
	var foot := tone.darkened(TerrainContourMesher.WALL_FOOT_SHADE)
	# The ceiling, seen and hit from below.
	y = float(ceiling)*STEP
	var lid := [Vector3(low.x,y,low.y),Vector3(high.x,y,low.y),Vector3(high.x,y,high.y),Vector3(low.x,y,high.y)]
	var lid_key := GROUND_KEY+MaterialRegistry.natural(biome,surface,ceiling+1)
	for tri: Array in [[lid[0],lid[1],lid[2]],[lid[0],lid[2],lid[3]]]:
		var uvs := []
		for point: Vector3 in tri: uvs.append(Vector2(point.x,point.z)/tile)
		m.emit_full(lid_key,tri,Vector3.DOWN,foot,uvs,none,tile)
		m.piece.steps.append_array(PackedVector3Array(tri))
	# The walls: the neighbours' ground at this height.
	var height := float(ceiling-floor)*STEP
	for offset: Vector2i in NEIGHBOURS:
		var other := column+offset
		var parts := ground(m.hollows.get(other,PackedInt32Array()),floor,mini(ceiling,top(m,other)))
		if parts.is_empty(): continue
		var p0 := Vector2(high.x if offset.x>0 else low.x,high.y if offset.y>0 else low.y)
		var p1 := p0+Vector2(absi(offset.y),absi(offset.x))*COLUMN
		var inward := Vector2(-offset.x,-offset.y)
		var facing := Vector3(inward.x,0.0,inward.y)
		var beyond := _surface(m,other,surfaces)
		for part: Array in parts:
			var y0 := float(part[0])*STEP
			var y1 := float(part[1])*STEP
			m.piece.steps.append_array(PackedVector3Array([Vector3(p0.x,y0,p0.y),Vector3(p0.x,y1,p0.y),Vector3(p1.x,y1,p1.y),
				Vector3(p0.x,y0,p0.y),Vector3(p1.x,y1,p1.y),Vector3(p1.x,y0,p1.y)]))
			for run: Array in _runs(biome,beyond,int(part[0]),int(part[1])):
				var s0 := float(run[0])*STEP
				var s1 := float(run[1])*STEP
				if not m.underground and run[2]==ROCK_KEY:
					TerrainCliffRelief.emit(m,p0,p1,inward,inward,s0,s1,biome,false,true)
					continue
				var quad := [Vector3(p0.x,s1,p0.y),Vector3(p1.x,s1,p1.y),Vector3(p1.x,s0,p1.y),Vector3(p0.x,s0,p0.y)]
				for tri: Array in [[quad[0],quad[1],quad[2]],[quad[0],quad[2],quad[3]]]:
					var uvs := []
					var colors := []
					for point: Vector3 in tri:
						uvs.append(Vector2(point.x if offset.x==0 else point.z,-point.y)/tile)
						colors.append(foot.lerp(tone,clampf((point.y-float(floor)*STEP)/height,0.0,1.0)))
					m.emit_full(run[2],tri,facing,tone,uvs,none,tile,false,colors)

## [[from, to, surface key], ...] of ground from `low` to `high` (steps)
## under a natural surface at `surface`, bottom up, one run per material.
static func _runs(biome: String, surface: int, low: int, high: int) -> Array:
	var result := []
	for step in range(low+1,high+1):
		var key := GROUND_KEY+MaterialRegistry.natural(biome,surface,step)
		if not result.is_empty() and result[-1][2]==key: result[-1][1] = step
		else: result.append([step-1,step,key])
	return result

## The liquid of a span over the column [low, high]: a pool's surface at its
## level (under the ceiling), a course's over the floor with its flow.
static func _liquid(m: TerrainContourMesher, low: Vector2, high: Vector2, ceiling: int, value: Vector4i) -> void:
	var lava := value.z&TerrainWater.FLAG_LAVA!=0
	var pool := value.z&TerrainWater.FLAG_POOL!=0
	var y := TerrainContourStream.surface(value.x)
	if pool: y = float(value.x)*STEP+TerrainContourMesher.WATER_SURFACE
	y = minf(y,float(ceiling)*STEP-FULL_GAP)
	var ring := [Vector3(low.x,y,low.y),Vector3(high.x,y,low.y),Vector3(high.x,y,high.y),Vector3(low.x,y,high.y)]
	if pool and not lava:
		var still := Color(TerrainContourStream.FLOW_CENTRE,TerrainContourStream.FLOW_CENTRE,1.0,0.0)
		var open := Vector2(0.0,CELL)
		for tri: Array in [[ring[0],ring[1],ring[2]],[ring[0],ring[2],ring[3]]]:
			m.emit_full("water",tri,Vector3.UP,Color.WHITE,[],[open,open,open],TerrainPresenter.TOP_TILE_METRES,false,[still,still,still])
		return
	var key := TerrainContourStream.LAVA_KEY if lava else TerrainContourStream.KEY
	var colour := TerrainContourStream._colour(TerrainWater.direction(value),TerrainContourStream.NO_FOAM,false)
	var bank := Vector2(CELL,0.0)
	for tri: Array in [[ring[0],ring[1],ring[2]],[ring[0],ring[2],ring[3]]]:
		m.emit_full(key,tri,Vector3.UP,Color.WHITE,[bank,bank,bank],[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],1.0,false,[colour,colour,colour])
