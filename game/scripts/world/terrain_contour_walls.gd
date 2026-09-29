class_name TerrainContourWalls
extends RefCounted
## The walls of TerrainContourMesher's triangles (split out of the mesher,
## A4.7 2026-09-29): where a threshold field crosses a triangle, its
## collision (a climbable step or a railed cliff wall) and its look (natural
## rock from 0.5 m through TerrainCliffRelief, built layers, dug steps and
## low edges as flat faces), coincident walls merged, rock flattened next to
## edits. Static helpers on a mesher; pure data.

const CELL := TerrainContourMesher.CELL
const STEP := TerrainContourMesher.STEP
const FINE := TerrainContourMesher.FINE
const COLUMN := TerrainContourMesher.COLUMN
const EPSILON := TerrainContourMesher.EPSILON
const CLIFF_LEVELS := TerrainContourMesher.CLIFF_LEVELS
const WALL_FOOT_SHADE := TerrainContourMesher.WALL_FOOT_SHADE
const STYLE_MASK := TerrainContourMesher.STYLE_MASK
const LAYER_SHIFT := TerrainContourMesher.LAYER_SHIFT
const MATERIAL_MASK := TerrainContourMesher.MATERIAL_MASK
const COUNT_SHIFT := TerrainContourMesher.COUNT_SHIFT
const SECOND_SHIFT := TerrainContourMesher.SECOND_SHIFT
const SECOND_COUNT_SHIFT := TerrainContourMesher.SECOND_COUNT_SHIFT

## Walls of one triangle this close (m, about a texel) show as one wall.
const MERGE_METRES := 0.03
## Natural rock is flat at edited columns and full from this far (m) away:
## deeper than its deepest block, so it never reaches into them.
const EDIT_CLEARANCE := 1.0
## Natural rock is flat where a stream falls over it and full this far (m)
## beyond the water's edge (TerrainStreams).
const FALL_CLEARANCE := 1.2
## How far (m) out and in from a wall the natural ground is read (dug or
## natural steps), and behind it the terrace (biome, rock set).
const NATURAL_PROBE := 0.25
const TERRACE_PROBE := 0.3
## Rail height (m) above a cliff wall's top; how far out on both sides
## cliff_across reads the ground (m).
const RAIL := 1.2
const LEDGE_PROBE := 0.6

## The walls of a triangle, bottom up: [field index, bottom, top] (levels)
## per band boundary. Every wall keeps its own collision. Walls whose lines
## coincide (within MERGE_METRES: the band between them has no width, as
## where an edit meets a cliff or nested levels share an edge) show as one
## wall on the lowest line, so the rock runs from the real foot to the real
## rim with one fringe instead of stacked walls.
## `ground`: lowest level in this triangle (see collision).
## `corners`: the triangle's samples (the field normals of natural rock).
static func build(m: TerrainContourMesher, polygon: Array, walls: Array, ground: float, corners: Array) -> void:
	var run := {}
	for wall: Array in walls:
		var line := crossing(polygon,int(wall[0]))
		if line.is_empty(): continue
		collision(m,line,float(wall[1]),float(wall[2]),ground)
		if not run.is_empty() and coincide(run.line,line):
			run.top = float(wall[2])
			continue
		if not run.is_empty(): look(m,run.line,run.bottom,run.top,run.level,corners)
		run = {"line":line,"bottom":float(wall[1]),"top":float(wall[2]),"level":int(wall[2])}
	if not run.is_empty(): look(m,run.line,run.bottom,run.top,run.level,corners)

## Where field `index` crosses the triangle: {p0, p1 (x, z), edges ([i, t]
## per end: from corner i toward the next), normal (toward the low side),
## mid}, or {} when it does not.
static func crossing(polygon: Array, index: int) -> Dictionary:
	var ends := []
	var edges := []
	var high_side := Vector2.ZERO
	var count := polygon.size()
	for i in range(count):
		var a: Array = polygon[i]
		var b: Array = polygon[(i+1)%count]
		var va := float(a[index])
		var vb := float(b[index])
		if va>=0.0: high_side += Vector2(a[0],a[1])
		if (va>=0.0)!=(vb>=0.0):
			var t := va/(va-vb)
			ends.append(Vector2(lerpf(a[0],b[0],t),lerpf(a[1],b[1],t)))
			edges.append([i,t])
	if ends.size()!=2 or ends[0].distance_to(ends[1])<0.001: return {}
	var along: Vector2 = ends[1]-ends[0]
	var normal := Vector2(-along.y,along.x).normalized()
	var mid: Vector2 = (ends[0]+ends[1])*0.5
	# Face the low side; the high side is where the field is positive.
	var positives := 0
	for vertex: Array in polygon:
		if float(vertex[index])>=0.0: positives += 1
	if positives>0 and normal.dot(high_side/positives-mid)>0.0: normal = -normal
	return {"p0":ends[0],"p1":ends[1],"edges":edges,"normal":normal,"mid":mid}

## True when two wall lines of a triangle run within MERGE_METRES.
static func coincide(a: Dictionary, b: Dictionary) -> bool:
	var a0: Vector2 = a.p0
	var a1: Vector2 = a.p1
	return (a0.distance_to(b.p0)<=MERGE_METRES and a1.distance_to(b.p1)<=MERGE_METRES) or \
		(a0.distance_to(b.p1)<=MERGE_METRES and a1.distance_to(b.p0)<=MERGE_METRES)

## Collision of one wall from `bottom` to `top` (levels): a climbable step
## face, or from CLIFF_LEVELS a cliff wall with a rail. A cliff is judged by
## the whole drop from `ground` (the triangle's lowest level), so a thin
## ledge inside a cliff never makes it climbable.
static func collision(m: TerrainContourMesher, line: Dictionary, bottom: float, top: float, ground: float) -> void:
	var p0: Vector2 = line.p0
	var p1: Vector2 = line.p1
	var y0 := bottom*STEP
	var y1 := top*STEP
	var quad := [Vector3(p0.x,y1,p0.y),Vector3(p1.x,y1,p1.y),Vector3(p1.x,y0,p1.y),Vector3(p0.x,y0,p0.y)]
	if top-minf(bottom,ground)>=CLIFF_LEVELS or cliff_across(m,line.mid,line.normal):
		var rail := [quad[0]+Vector3.UP*RAIL,quad[1]+Vector3.UP*RAIL]
		m.piece.walls.append_array(PackedVector3Array([quad[3],rail[0],rail[1],quad[3],rail[1],quad[2]]))
	else:
		m.piece.steps.append_array(PackedVector3Array([quad[3],quad[0],quad[1],quad[3],quad[1],quad[2]]))

## The look of a wall (or of coincident walls, see build) from `bottom` to
## `top` (levels) along the zero line of threshold `level`'s field: its
## natural steps from 0.5 m are rock (A4.7, TerrainCliffRelief), built
## layers, dug steps and low natural steps flat faces (segments).
static func look(m: TerrainContourMesher, line: Dictionary, bottom: float, top: float, level: int, corners: Array) -> void:
	var p0: Vector2 = line.p0
	var p1: Vector2 = line.p1
	var normal: Vector2 = line.normal
	var mid: Vector2 = line.mid
	var y0 := bottom*STEP
	var y1 := top*STEP
	if m.stream_zone.has(Vector2i(floori(mid.x/CELL),floori(mid.y/CELL))): TerrainContourStream.fall(m,line,int(bottom),int(top))
	var biome := terrace_biome(m,mid-normal*TERRACE_PROBE,int(top))
	var surface := TerrainPresenter._surface(biome)
	var key := "side:"+TerrainPresenter._side_set(str(surface[0]))
	var edited := false
	for corner: Dictionary in corners:
		if corner.edited: edited = true
	# Every natural run from 0.5 m is rock; the rest stays flat.
	var flat := []
	var normals := []
	for segment: Array in segments(m,mid,normal,int(bottom),int(top),key,edited):
		if segment[2]!=key or not TerrainCliffRelief.applies(float(segment[0]),float(segment[1])):
			flat.append(segment)
			continue
		if normals.is_empty():
			var gradients := []
			for corner: Dictionary in corners: gradients.append(gradient(m,corner,level))
			var edges: Array = line.edges
			normals = [edge_normal(gradients,edges[0],normal),edge_normal(gradients,edges[1],normal)]
		var rim := int(segment[1])
		TerrainCliffRelief.emit(m,p0,p1,normals[0],normals[1],float(segment[0])*STEP,float(rim)*STEP,
			terrace_biome(m,mid-normal*TERRACE_PROBE,rim),rim==int(top))
	var facing := Vector3(normal.x,0.0,normal.y)
	var tone: Color = surface[1].darkened(0.08)
	var along := p1-p0
	var by_x := absf(along.x)>=absf(along.y)
	# Walls darken toward their foot so wall and ground faces separate.
	var foot_tone := tone.darkened(WALL_FOOT_SHADE)
	var height := y1-y0
	var built_tone := Color.WHITE.darkened(0.08)
	var built_foot := built_tone.darkened(WALL_FOOT_SHADE)
	for segment: Array in flat:
		var s0 := float(segment[0])*STEP
		var s1 := float(segment[1])*STEP
		var part := [Vector3(p0.x,s1,p0.y),Vector3(p1.x,s1,p1.y),Vector3(p1.x,s0,p1.y),Vector3(p0.x,s0,p0.y)]
		var built: bool = str(segment[2]).begins_with("mside:")
		for tri: Array in [[part[0],part[1],part[2]],[part[0],part[2],part[3]]]:
			var uvs := []
			var colors := []
			for point: Vector3 in tri:
				uvs.append(Vector2((point.x if by_x else point.z)/CELL,(y1-point.y)/CELL))
				# Same foot-to-top gradient as one whole quad would get.
				var t := clampf((point.y-y0)/maxf(height,0.001),0.0,1.0)
				colors.append(built_foot.lerp(built_tone,t) if built else foot_tone.lerp(tone,t))
			m.emit_full(segment[2],tri,facing,tone,uvs,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],TerrainPresenter.TOP_TILE_METRES,false,colors)

## Biome of the terrace at `level` or above nearest to `point`: a smoothed
## wall can run over cells of the ground below it, whose biome is not the
## terrace's (a mountain wall took the meadow's rock).
static func terrace_biome(m: TerrainContourMesher, point: Vector2, level: int) -> String:
	var home := Vector2i(floori(point.x/CELL),floori(point.y/CELL))
	var info := m.fields.cell(home)
	if top_level(info)>=level: return str(info.get("biome","grass"))
	var found := str(info.get("biome","grass"))
	var nearest := INF
	for dy in range(-1,2):
		for dx in range(-1,2):
			var at := home+Vector2i(dx,dy)
			var other := m.fields.cell(at)
			if top_level(other)<level: continue
			var distance := ((Vector2(at)+Vector2(0.5,0.5))*CELL).distance_squared_to(point)
			if distance<nearest:
				nearest = distance
				found = str(other.get("biome","grass"))
	return found

## Highest level of a generator cell (a ramp's upper end).
static func top_level(info: Dictionary) -> int:
	return int(info.level)+(int(info.get("rise",0)) if info.get("kind","")=="ramp" else 0)

## Share of the rock relief that shows at a wall end `p` (outward normal
## `n`) of rock at form size `scale` topped at `level`: none where the
## terrace behind breaks in rock of another form size (the columns would
## not join), none on edited ground and full from EDIT_CLEARANCE metres
## away from it, so rock never reaches into dug, raised or built columns and
## ends flat where their walls continue it. Neighbouring pieces get the same
## at a shared end.
static func relief_at(m: TerrainContourMesher, p: Vector2, n: Vector2, level: int, scale: float) -> float:
	if not is_equal_approx(TerrainCliffRelief.scale_of(terrace_biome(m,p-n*TERRACE_PROBE,level)),scale): return 0.0
	var cell := Vector2i(floori(p.x/CELL),floori(p.y/CELL))
	var falls := _fall_clearance(m,p) if m.stream_zone.has(cell) else 1.0
	if not m.fields.edited_cells.has(cell): return falls
	var reach := ceili(EDIT_CLEARANCE/COLUMN)
	var home := Vector2i(floori(p.x/COLUMN),floori(p.y/COLUMN))
	var nearest := EDIT_CLEARANCE
	for dy in range(-reach,reach+1):
		for dx in range(-reach,reach+1):
			var at := home+Vector2i(dx,dy)
			if not m.fields.columns.has(at) or not m.fields.changed(at): continue
			var low := Vector2(at)*COLUMN
			nearest = minf(nearest,Vector2(maxf(maxf(low.x-p.x,0.0),p.x-low.x-COLUMN),maxf(maxf(low.y-p.y,0.0),p.y-low.y-COLUMN)).length())
	return minf(nearest/EDIT_CLEARANCE,falls)

## 0 at a stream falling over a wall near `p`, 1 from FALL_CLEARANCE beyond
## the water's edge (stream cells carry their outflow cells, "out").
static func _fall_clearance(m: TerrainContourMesher, p: Vector2) -> float:
	var home := Vector2i(floori(p.x/CELL),floori(p.y/CELL))
	var nearest := FALL_CLEARANCE
	for dy in range(-1,2):
		for dx in range(-1,2):
			var at := home+Vector2i(dx,dy)
			var cell := m.fields.cell(at)
			for next: Vector2i in cell.get("out",{}):
				if int(m.fields.cell(next).level)>=int(cell.level): continue
				var fall := TerrainContourStream.crossing(at,next)
				nearest = minf(nearest,maxf(p.distance_to(fall)-TerrainContourStream.FALL_HALF_WIDTH,0.0))
	return nearest/FALL_CLEARANCE

## [[from step, to step, surface key], ...] of a wall from `bottom` to `top`
## at `mid`, bottom up: the built column on either side that reaches the
## wall's top gives its layers ("mside:<id>"). Near edits (`edited`), steps
## outside the natural wall at this place were dug (or raised without a
## material): they show what digging there yields (user 2026-09-29, "soil"):
## the biome's earth, sand or snow near the surface ("mside:<id>",
## MaterialRegistry.natural), and rock (`natural`) where that is stone.
## Every other step is `natural`.
static func segments(m: TerrainContourMesher, mid: Vector2, normal: Vector2, bottom: int, top: int, natural: String, edited: bool) -> Array:
	var edit: Variant = null
	for side: float in [-0.25,0.25]:
		var probe := mid+normal*side
		var candidate: Variant = m.fields.columns.get(Vector2i(floori(probe.x/COLUMN),floori(probe.y/COLUMN)))
		if candidate!=null and (candidate as Vector3i).x>=top and ((candidate as Vector3i).y>>LAYER_SHIFT)!=0: edit = candidate
	if edit==null and not edited: return [[bottom,top,natural]]
	var low := int(m.fields.natural_at(mid+normal*NATURAL_PROBE).level)
	var high := int(m.fields.natural_at(mid-normal*NATURAL_PROBE).level)
	var biome := terrace_biome(m,mid-normal*TERRACE_PROBE,high)
	var result := []
	for step in range(bottom+1,top+1):
		var key := natural if edit==null else step_key(edit,step,natural)
		if key==natural and edited and (step<=low or step>high):
			var material := MaterialRegistry.natural(biome,high,step)
			if material!="stone": key = "mside:"+material
		if not result.is_empty() and result[-1][2]==key: result[-1][1] = step
		else: result.append([step-1,step,key])
	return result

## Outward normal where a threshold field crosses a triangle edge ([i, t]:
## from corner i toward the next): minus the field gradients at both corners
## (`gradients`, per corner), blended. Both triangles of an edge get the
## same, so rock walls meet without cracks; `fallback` if it vanishes.
static func edge_normal(gradients: Array, edge: Array, fallback: Vector2) -> Vector2:
	var i: int = edge[0]
	var slope := (gradients[i] as Vector2).lerp(gradients[(i+1)%gradients.size()],float(edge[1]))
	return -slope.normalized() if slope.length_squared()>EPSILON*EPSILON else fallback

## Gradient of threshold field `level` at a sample (central differences).
static func gradient(m: TerrainContourMesher, sample: Dictionary, level: int) -> Vector2:
	var point: Vector2 = sample.point
	var index := Vector2i(roundi(point.x*FINE/CELL),roundi(point.y*FINE/CELL))
	return Vector2(m.fields.g(m.fields.sample_at(index+Vector2i(1,0)),level)-m.fields.g(m.fields.sample_at(index-Vector2i(1,0)),level),
		m.fields.g(m.fields.sample_at(index+Vector2i(0,1)),level)-m.fields.g(m.fields.sample_at(index-Vector2i(0,1)),level))

## Surface key of the step (step-1..step) of an edited column.
static func step_key(edit: Vector3i, step: int, natural: String) -> String:
	var packed := edit.y>>LAYER_SHIFT
	var first := packed&MATERIAL_MASK
	var first_count := (packed>>COUNT_SHIFT)&255
	var second := (packed>>SECOND_SHIFT)&MATERIAL_MASK
	var second_count := (packed>>SECOND_COUNT_SHIFT)&255
	if step>edit.x: return natural
	if first>0 and step>edit.x-first_count: return "mside:"+MaterialRegistry.id_of(first)
	if second>0 and step>edit.x-first_count-second_count: return "mside:"+MaterialRegistry.id_of(second)
	return natural

## Contour smoothing can leave a thin intermediate ledge at the foot (or lip)
## of a cliff; each of its walls alone is a climbable step. Probe the real
## ground a little way out on both sides: a total drop of CLIFF_LEVELS across
## that span makes every wall in it a railed cliff wall.
static func cliff_across(m: TerrainContourMesher, mid: Vector2, normal: Vector2) -> bool:
	var low := int(m.fields.evaluate(mid+normal*LEDGE_PROBE).level)
	var high := int(m.fields.evaluate(mid-normal*LEDGE_PROBE).level)
	return high-low>=CLIFF_LEVELS
