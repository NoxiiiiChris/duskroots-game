class_name TerrainContourWalls
extends RefCounted
## The walls of TerrainContourMesher's triangles (split out of the mesher,
## A4.7 2026-09-29): where a threshold field crosses a triangle, its
## collision (a climbable step or a railed cliff wall) and its look (natural
## rock from 0.5 m through TerrainCliffRelief, built layers, dug steps and
## low edges as flat faces), coincident walls merged, rock flattened next to
## edits. Static helpers on a mesher; pure data.

## The sample slots read here (TerrainSample).
const S_POINT := TerrainSample.POINT
const S_EDITED := TerrainSample.EDITED
const S_LEVEL := TerrainSample.LEVEL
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
## Natural rock is flat wherever water pours over it
## (TerrainContourStream.pours) and full this far (m) beside the falling
## water, read at FALL_PROBES points to each side (user 2026-09-30: falls as
## wide as their stream).
const FALL_CLEARANCE := 1.2
const FALL_PROBES := 4
## How far (m) out and in from a wall the natural ground is read (dug or
## natural steps), and behind it the terrace (biome, rock set).
const NATURAL_PROBE := 0.25
const TERRACE_PROBE := 0.3
## Rail height (m) above a cliff wall's top; how far out on both sides
## cliff_across reads the ground (m).
const RAIL := 1.2
const LEDGE_PROBE := 0.6
## A drop ends in deep water when it stands this far (m) out from the wall's
## foot: where a body lands that walks off the edge.
const DEEP_PROBES: Array[float] = [0.5,1.5]

## The walls of a triangle, bottom up: [field index, bottom, top] (levels)
## per band boundary. Every wall keeps its own collision. Walls whose lines
## coincide (within MERGE_METRES: the band between them has no width, as
## where an edit meets a cliff or nested levels share an edge) show as one
## wall on the lowest line, so the rock runs from the real foot to the real
## rim with one fringe instead of stacked walls.
## The mouths of hollows behind a wall are cut out of both
## (TerrainHollowMesh.cut, A4.8 tunnels).
## `ground`: lowest level in this triangle (see collision).
## `corners`: the triangle's samples (the field normals of natural rock).
static func build(m: TerrainContourMesher, polygon: Array, walls: Array, ground: float, corners: Array) -> void:
	var run := {}
	for wall: Array in walls:
		var line := crossing(polygon,int(wall[0]))
		if line.is_empty(): continue
		for part: Array in TerrainHollowMesh.cut(m,line,float(wall[1]),float(wall[2])): collision(m,line,part[0],part[1],ground)
		# A fall hangs from its own wall's top, also where the walls above it
		# show as one (a bank standing right on the lip).
		if m.stream_zone.has(Vector2i(floori(line.mid.x/CELL),floori(line.mid.y/CELL))): TerrainContourStream.fall(m,line,int(wall[2]))
		if not run.is_empty() and coincide(run.line,line):
			run.top = float(wall[2])
			continue
		if not run.is_empty(): _looks(m,run,corners)
		run = {"line":line,"bottom":float(wall[1]),"top":float(wall[2]),"level":int(wall[2])}
	if not run.is_empty(): _looks(m,run,corners)

## The look of a run of coincident walls, mouths left open.
static func _looks(m: TerrainContourMesher, run: Dictionary, corners: Array) -> void:
	for part: Array in TerrainHollowMesh.cut(m,run.line,run.bottom,run.top): look(m,run.line,part[0],part[1],run.level,corners)

## Where field `index` crosses the triangle: {p0, p1 (x, z), edges ([i, t]
## per end: from corner i toward the next), normal (toward the low side),
## mid}, or {} when it does not.
static func crossing(polygon: Array, index: int) -> Dictionary:
	var ends := []
	var edges := []
	var high_side := Vector2.ZERO
	var low_side := Vector2.ZERO
	var positives := 0
	var count := polygon.size()
	for i in range(count):
		var a: Array = polygon[i]
		var b: Array = polygon[(i+1)%count]
		var va := float(a[index])
		var vb := float(b[index])
		if va>=0.0:
			high_side += Vector2(a[0],a[1])
			positives += 1
		else: low_side += Vector2(a[0],a[1])
		if (va>=0.0)!=(vb>=0.0):
			var t := va/(va-vb)
			ends.append(Vector2(lerpf(a[0],b[0],t),lerpf(a[1],b[1],t)))
			edges.append([i,t])
	if ends.size()!=2 or ends[0].distance_to(ends[1])<0.001: return {}
	var along: Vector2 = ends[1]-ends[0]
	var normal := Vector2(-along.y,along.x).normalized()
	var mid: Vector2 = (ends[0]+ends[1])*0.5
	# Face the low side: from where the field is positive toward where it is
	# not (the corners themselves, which also tells a hard edit's wall, whose
	# line runs through its high corners).
	if normal.dot(high_side/positives-low_side/(count-positives))>0.0: normal = -normal
	return {"p0":ends[0],"p1":ends[1],"edges":edges,"normal":normal,"mid":mid}

## True when two wall lines of a triangle run within MERGE_METRES.
static func coincide(a: Dictionary, b: Dictionary) -> bool:
	var a0: Vector2 = a.p0
	var a1: Vector2 = a.p1
	return (a0.distance_to(b.p0)<=MERGE_METRES and a1.distance_to(b.p1)<=MERGE_METRES) or \
		(a0.distance_to(b.p1)<=MERGE_METRES and a1.distance_to(b.p0)<=MERGE_METRES)

## Collision of one wall from `bottom` to `top` (levels): a climbable step
## face, or from CLIFF_LEVELS a cliff wall with a rail above it. A cliff is
## judged by the whole drop from `ground` (the triangle's lowest level), so
## a thin ledge inside a cliff never makes it climbable. A step dug, raised
## or built by the player is judged alone, the same in every direction (user
## 2026-10-08): up to 0.5 m walked, up to 1.0 m jumped, a wall from
## CLIFF_LEVELS in one piece, so a way out can be dug anywhere.
## The rail holds only from below (CliffRails): it goes to the rails of the
## side its cliff drops toward. Where the drop ends in deep water it goes to
## the closed rails, a wall for everybody until deep water opens.
static func collision(m: TerrainContourMesher, line: Dictionary, bottom: float, top: float, ground: float) -> void:
	var p0: Vector2 = line.p0
	var p1: Vector2 = line.p1
	var y0 := bottom*STEP
	var y1 := top*STEP
	var quad := [Vector3(p0.x,y1,p0.y),Vector3(p1.x,y1,p1.y),Vector3(p1.x,y0,p1.y),Vector3(p0.x,y0,p0.y)]
	var faces := PackedVector3Array([quad[3],quad[0],quad[1],quad[3],quad[1],quad[2]])
	if top-minf(bottom,ground)<CLIFF_LEVELS and (dug(m,line.mid,line.normal) or not cliff_across(m,line.mid,line.normal)):
		m.piece.steps.append_array(faces)
		return
	m.piece.walls.append_array(faces)
	var rim := [quad[0]+Vector3.UP*RAIL,quad[1]+Vector3.UP*RAIL]
	var rail := PackedVector3Array([quad[0],rim[0],rim[1],quad[0],rim[1],quad[1]])
	var held := CliffRails.CLOSED if deep_below(m,line.mid,line.normal) else CliffRails.side_of(line.normal)
	var rails: PackedVector3Array = m.piece.rails[held]
	rails.append_array(rail)
	m.piece.rails[held] = rails

## A cell's or a chunk's rails: CliffRails.SETS empty face lists.
static func rail_sets() -> Array:
	var sets := []
	for _held in range(CliffRails.SETS): sets.append(PackedVector3Array())
	return sets

## True when the ground on either side of a wall at `mid` (low side along
## `normal`) is the player's: a column that was dug, raised or built.
static func dug(m: TerrainContourMesher, mid: Vector2, normal: Vector2) -> bool:
	if not m.fields.edited_cells.has(Vector2i(floori(mid.x/CELL),floori(mid.y/CELL))): return false
	for side: float in [-NATURAL_PROBE,NATURAL_PROBE]:
		var probe := mid+normal*side
		var column := Vector2i(floori(probe.x/COLUMN),floori(probe.y/COLUMN))
		if m.fields.columns.has(column) and m.fields.changed(column): return true
	return false

## True when a body that walks off the wall at `mid` (low side along
## `normal`) lands in deep water.
static func deep_below(m: TerrainContourMesher, mid: Vector2, normal: Vector2) -> bool:
	for reach: float in DEEP_PROBES:
		var foot := mid+normal*reach
		if str(m.fields.cell(Vector2i(floori(foot.x/CELL),floori(foot.y/CELL))).get("kind",""))=="water_deep": return true
	return false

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
	var biome := terrace_biome(m,mid-normal*TERRACE_PROBE,int(top))
	var surface := TerrainPresenter._surface(biome)
	var key := "side:"+TerrainPresenter._side_set(str(surface[0]))
	var edited := false
	for corner: Array in corners:
		if corner[S_EDITED]: edited = true
	# Every natural run from 0.5 m is rock; the rest stays flat.
	var flat := []
	var normals := []
	for segment: Array in segments(m,mid,normal,int(bottom),int(top),key,edited):
		if segment[2]!=key or not TerrainCliffRelief.applies(float(segment[0]),float(segment[1])):
			flat.append(segment)
			continue
		if normals.is_empty():
			var gradients := []
			for corner: Array in corners: gradients.append(gradient(m,corner,level))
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
		var soil: bool = str(segment[2]).begins_with(TerrainHollowMesh.GROUND_KEY)
		var built: bool = soil or str(segment[2]).begins_with("mside:")
		for tri: Array in [[part[0],part[1],part[2]],[part[0],part[2],part[3]]]:
			var uvs := []
			var colors := []
			for point: Vector3 in tri:
				var across := point.x if by_x else point.z
				uvs.append(Vector2(across,-point.y)/TerrainPresenter.TOP_TILE_METRES if soil else Vector2(across/CELL,(y1-point.y)/CELL))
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
	if int(info.level)>=level: return str(info.get("biome","grass"))
	var found := str(info.get("biome","grass"))
	var nearest := INF
	for dy in range(-1,2):
		for dx in range(-1,2):
			var at := home+Vector2i(dx,dy)
			var other := m.fields.cell(at)
			if int(other.level)<level: continue
			var distance := ((Vector2(at)+Vector2(0.5,0.5))*CELL).distance_squared_to(point)
			if distance<nearest:
				nearest = distance
				found = str(other.get("biome","grass"))
	return found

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
	var falls := _fall_clearance(m,p,n,level) if m.stream_zone.has(cell) else 1.0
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

## 0 where water pours over the top (`level`) of a wall at `p` (outward
## normal `n`; TerrainContourStream.pours, where a sheet falls), rising to 1
## at FALL_CLEARANCE along the wall beside it.
static func _fall_clearance(m: TerrainContourMesher, p: Vector2, n: Vector2, level: int) -> float:
	if TerrainContourStream.pours(m,p,n,level): return 0.0
	var along := Vector2(-n.y,n.x)
	for k in range(1,FALL_PROBES+1):
		var d := FALL_CLEARANCE*float(k)/float(FALL_PROBES)
		if TerrainContourStream.pours(m,p+along*d,n,level) or TerrainContourStream.pours(m,p-along*d,n,level): return d/FALL_CLEARANCE
	return 1.0

## [[from step, to step, surface key], ...] of a wall from `bottom` to `top`
## at `mid`, bottom up: the built column on either side that reaches the
## wall's top gives its layers ("mside:<id>"). Near edits (`edited`), steps
## outside the natural wall at this place were dug (or raised without a
## material): they show the material that lies there (user 2026-09-29 and
## 2026-10-10): the biome's earth, sand or snow near the surface in that
## material's ground texture, which runs on without a seam
## (TerrainHollowMesh.GROUND_KEY, as a tunnel's walls), and the mountains'
## rock (`natural`) where that is stone. Every other step is `natural`.
static func segments(m: TerrainContourMesher, mid: Vector2, normal: Vector2, bottom: int, top: int, natural: String, edited: bool) -> Array:
	var edit: Variant = null
	for side: float in [-0.25,0.25]:
		var probe := mid+normal*side
		var candidate: Variant = m.fields.columns.get(Vector2i(floori(probe.x/COLUMN),floori(probe.y/COLUMN)))
		if candidate!=null and (candidate as Vector3i).x>=top and ((candidate as Vector3i).y>>LAYER_SHIFT)!=0: edit = candidate
	if edit==null and not edited: return [[bottom,top,natural]]
	var low := int(m.fields.natural_at(mid+normal*NATURAL_PROBE)[S_LEVEL])
	var high := int(m.fields.natural_at(mid-normal*NATURAL_PROBE)[S_LEVEL])
	var biome := terrace_biome(m,mid-normal*TERRACE_PROBE,high)
	var result := []
	for step in range(bottom+1,top+1):
		var key := natural if edit==null else step_key(edit,step,natural)
		if key==natural and edited and (step<=low or step>high):
			var material := MaterialRegistry.natural(biome,high,step)
			if material!="stone": key = TerrainHollowMesh.GROUND_KEY+material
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
static func gradient(m: TerrainContourMesher, sample: Array, level: int) -> Vector2:
	var point: Vector2 = sample[S_POINT]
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
	var high := mid-normal*LEDGE_PROBE
	var low := mid+normal*LEDGE_PROBE
	# Most walls stand in ground whose cells span less than a cliff.
	if m.fields.level_span(high,low)<CLIFF_LEVELS: return false
	return m.fields.level_of(high)-m.fields.level_of(low)>=CLIFF_LEVELS
