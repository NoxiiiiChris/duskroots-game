class_name TerrainCliffRelief
extends RefCounted
## Natural rock on cliff walls (A4.7; rebuilt 2026-09-29 after the user's
## references, replacing rounded pillars that read as a plank fence). A
## natural wall of at least MIN_LEVELS (0.5 m; user 2026-09-29: the same rock
## on low edges, only shallower) that faces the camera is emitted as the rock
## of TerrainCliffRock: block faces between their joint lines, lit caps where
## a block stands out from the one above, a fringe of the top hanging over
## the rim, and a dark backing face behind the rock that closes every gap.
## Walls turning away from the camera fade flat. Collision stays the flat
## wall (TerrainContourWalls.collision).
##
## Each piece is pushed out along the smoothed field normal at its ends
## (TerrainContourWalls.edge_normal); with the world-anchored rock, the
## pieces of neighbouring triangles and chunks with the same foot and rim
## join exactly, also on bends. The relief flattens toward edited ground and
## where the rock's form size changes (TerrainContourWalls.relief_at): the
## blocks lie flat in the wall there, the backing and the fringe keep their
## offsets, so the rock ends closed next to a dug, raised or built wall.
## Faces carry their true normals; terrain_cliff.gdshader shades them in steps against the sun and continues
## the top's base texels over the rim (fringe) and onto the ledges.
## Pure data: safe on worker threads.

const SHADER := "res://scripts/world/terrain_cliff.gdshader"
## Surface key of all natural cliff rock (one material, sets per vertex).
const KEY := "cliff"
## Walls from 0.5 m get rock; below LOW_FULL metres the rock is shallower
## (down to LOW_MIN of its depth), 0.25 m steps keep their grass edge.
const MIN_LEVELS := 2
const LOW_FULL := 1.5
const LOW_MIN := 0.35
## Wall texels per metre (the tops' density, 256 px per 8 m;
## terrain_texel.gdshaderinc TERRAIN_TEXELS), and the tops' texel rows per
## texel of ground depth toward the camera (TERRAIN_SQUASH): cap rows count
## in the tops' rows.
const TEXELS := 32.0
const GROUND_ROWS := 0.70710678
## Fringe over the rim: out from the wall, above and below the rim (m).
const FRINGE_OUT := 0.03
const FRINGE_UP := 0.1
const FRINGE_DOWN := 0.22
## Back face behind the rock (m into the wall) and how far it reaches below
## the foot, under the lower ground's edge.
const BACK := -0.1
const BACK_BELOW := 0.25
## Rock fades out on walls turning away from the camera: dot of the wall
## normal with the camera's ground direction (CardinalFacing).
const FADE_FROM := 0.0
const FADE_TO := 0.3
## Pieces shorter than this across the screen stay flat (edge-on); spans and
## areas below these count as none.
const EDGE_ON := 0.01
const MIN_SPAN := 0.0001
const MIN_AREA := 0.00000001
## Face kinds (terrain_cliff.gdshader KIND_*) and the vertex code layout
## (its CODE, KIND_CODE, SET_CODE): UV.x = code * CODE + 0.5 + texels, code =
## kind + ROCK_CODE * rock set + COVER_CODE * cover set; UV.y = random *
## CODE + 0.5 + texels. Texel values stay within 0..TEXEL_LIMIT.
enum {CAP, FACE, FRINGE, BACKING, LEDGE}
const CODE := 256.0
const ROCK_CODE := 8
const COVER_CODE := 64
const TEXEL_LIMIT := 254.0
## Biome above the wall -> rock set and cover set.
const ROCK := {"grass":0,"grove":0,"forest":0,"stone":1,"snow":2,"ice":2,"desert":3,"beach":3,"water":3,"swamp":4,"magic":5,"ash":6}
const COVER := {"grass":1,"grove":1,"forest":1,"stone":6,"snow":2,"ice":2,"desert":3,"beach":3,"water":0,"swamp":4,"magic":5,"ash":0}
## Rock sets (earth under grass, mountain stone, frost, sandstone, bog,
## arcane, basalt): cap, lit, mid, dark, deep (terrain_cliff.gdshader TONES
## per set). Basalt (the ash fields, user 2026-10-04: the mountains' block
## form in basalt tones, no glowing joints): on screen it reads in
## the tones of the basalt props and Gaiathyr's basalt columns (the scene's
## light darkens dark tones more than light ones, so the palette is lighter
## than those sprites' colours).
const ROCK_TONES := [
	["d6d0c1","b0ab9e","8a857b","635f59","302e33"],
	["d3d0d8","adaab6","8a8794","625f6c","32303c"],
	["dce2ec","b1b8ca","8c93a8","636980","323648"],
	["f1dfbf","d4bc97","b09876","7f6c57","43382f"],
	["a8a47f","858162","686549","474533","25251d"],
	["c1b4e2","9888bf","76689e","524676","2a2146"],
	["908d9a","807e8c","6f6d7c","55535f","2a2933"],
]
## Cover sets (none, grass, snow, sand, swamp grass, magic grass, moss,
## stone ground, beach, ash ground: the stone tile greyed and without its
## moss, as terrain_top.gdshader shows the ash fields): the top tile they show (TerrainPresenter.TOP_SETS)
## and a shade on it, how many caps carry it, the fringe over the rim (0 none,
## 1 blades, 2 lumps).
const COVER_TILE := ["","grass","snow","desert","swamp","magic","grass","stone","beach","stone"]
const COVER_SHADE := [1.0,1.0,1.0,1.0,1.0,1.0,0.72,1.0,1.0,1.0]
const COVER_CHANCE := [0.0,0.55,0.9,0.5,0.55,0.45,0.18,0.0,0.0,0.0]
const FRINGE_STYLE := [0,1,2,0,1,1,0,0,0,0]
const ASH_COVER := 9
## Biome above the wall -> the cover set of its own ground: ledges (caps
## reaching LEDGE_METRES out, and every cap on the rim, as an overhang's top)
## show the ground of the terrace above in full (user 2026-09-29: the ledges
## looked glued on as bare rock plates).
const GROUND := {"grass":1,"grove":1,"forest":1,"stone":7,"snow":2,"ice":2,"desert":3,"beach":8,"water":3,"swamp":4,"magic":5,"ash":ASH_COVER}
const LEDGE_METRES := 0.3
static var _material: ShaderMaterial

## One wall piece being emitted: its base line from p0 (u0) to p1, the
## outward normals and fades at both ends, its foot.
class Wall:
	var mesher: TerrainContourMesher
	var p0 := Vector2.ZERO
	var along := Vector2.ZERO
	var n0 := Vector2.ZERO
	var n1 := Vector2.ZERO
	var u0 := 0.0
	var span := 1.0
	var fade0 := 1.0
	var fade1 := 1.0
	## The camera-facing part of the fades alone (backing and fringe).
	var view0 := 1.0
	var view1 := 1.0
	## Depth share of a low wall (1 from LOW_FULL up).
	var low := 1.0
	var bottom := 0.0
	var sets := 0
	## The code sets of its ledges (GROUND).
	var ground_sets := 0
	var tint := Color.WHITE
	var scale := 1.0

	func t_at(u: float) -> float:
		if absf(span)<TerrainCliffRelief.MIN_SPAN: return 0.0
		return clampf((u-u0)/span,0.0,1.0)

	## How much of the rock's depth shows at u (fade and low-wall share).
	func fade(u: float) -> float:
		return lerpf(fade0,fade1,t_at(u))*low

	## World point at wall coordinate u, height y, `depth` metres out along
	## the interpolated normal (faded).
	func point(u: float, y: float, depth: float) -> Vector3:
		return _out(u,y,depth*lerpf(fade0,fade1,t_at(u))*low)

	## World point at u, y, `depth` metres out, faded by the camera only:
	## where edits flatten the rock the backing and the fringe keep their
	## offsets, elsewhere they sit as before.
	func offset(u: float, y: float, depth: float) -> Vector3:
		return _out(u,y,depth*lerpf(view0,view1,t_at(u))*low)

	func _out(u: float, y: float, depth: float) -> Vector3:
		var t := t_at(u)
		var out := n0.lerp(n1,t).normalized()*depth
		var base := p0+along*t
		return Vector3(base.x+out.x,y,base.y+out.y)

## Whether a natural wall from level `bottom` to level `top` gets rock.
static func applies(bottom: float, top: float) -> bool:
	return top-bottom>=MIN_LEVELS

## Form size of the rock under a biome (TerrainCliffRock.SCALE per set).
static func scale_of(biome: String) -> float:
	return float(TerrainCliffRock.SCALE[int(ROCK.get(biome,0))])

## The shared cliff material (palettes as linear colours).
static func material() -> ShaderMaterial:
	if _material!=null: return _material
	var result := ShaderMaterial.new()
	TerrainCastShaders.give(result,load(SHADER))
	var rock := PackedVector3Array()
	for tones: Array in ROCK_TONES:
		for hex: String in tones:
			var colour := Color(hex).srgb_to_linear()
			rock.append(Vector3(colour.r,colour.g,colour.b))
	var slots := PackedInt32Array()
	for tile: String in COVER_TILE: slots.append(TerrainPresenter.TOP_SETS.find(tile))
	result.set_shader_parameter("rock_tones",rock)
	result.set_shader_parameter("ash_cover",ASH_COVER)
	result.set_shader_parameter("base_atlas",TerrainPresenter._atlas("top"))
	result.set_shader_parameter("atlas_slots",float(TerrainPresenter.TOP_SETS.size()))
	result.set_shader_parameter("tile_metres",TerrainPresenter.TOP_TILE_METRES)
	result.set_shader_parameter("cover_slot",slots)
	TerrainPresenter.moss_parameters(result)
	result.set_shader_parameter("cover_shade",PackedFloat32Array(COVER_SHADE))
	result.set_shader_parameter("cover_chance",PackedFloat32Array(COVER_CHANCE))
	result.set_shader_parameter("fringe_style",PackedInt32Array(FRINGE_STYLE))
	result.set_shader_parameter("fringe_up",FRINGE_UP)
	_material = result
	return result

## Emits one natural wall piece from p0 to p1 (x, z) between `bottom` and
## `top` (metres) into the mesher's current piece: n0/n1 are the outward
## field normals at its ends, `biome` the biome above the rock; `fringe`:
## the rock reaches the terrace top (not a built or dug band above it).
## `flat`: the blocks lie flat in the wall (a hollow's walls, A4.8 tunnels:
## no rock stands out into a corridor).
static func emit(mesher: TerrainContourMesher, p0: Vector2, p1: Vector2, n0: Vector2, n1: Vector2, bottom: float, top: float, biome: String, fringe: bool, flat: bool = false) -> void:
	var wall := Wall.new()
	wall.mesher = mesher
	wall.p0 = p0
	wall.along = p1-p0
	wall.n0 = n0
	wall.n1 = n1
	wall.u0 = _u(p0)
	wall.span = _u(p1)-wall.u0
	wall.bottom = bottom
	var rock_set := int(ROCK.get(biome,0))
	var cover := int(COVER.get(biome,0))
	wall.sets = rock_set*ROCK_CODE+cover*COVER_CODE
	wall.ground_sets = rock_set*ROCK_CODE+int(GROUND.get(biome,0))*COVER_CODE
	# The top's tint and level shade (terrain_top.gdshader), for the cover.
	var level := roundi(top/TerrainContourMesher.STEP)
	var shade := TerrainContourMesher.shade(level)
	wall.tint = (TerrainPresenter._surface(biome)[1] as Color)*Color.WHITE.darkened(shade)
	wall.low = clampf((top-bottom)/LOW_FULL,LOW_MIN,1.0)
	wall.scale = scale_of(biome)
	wall.view0 = _fade(n0)
	wall.view1 = _fade(n1)
	if absf(wall.span)<EDGE_ON or maxf(wall.view0,wall.view1)<=0.0:
		_face(wall,top,bottom,0.0,FACE)
		return
	wall.fade0 = 0.0 if flat else wall.view0*TerrainContourWalls.relief_at(mesher,p0,n0,level,wall.scale)
	wall.fade1 = 0.0 if flat else wall.view1*TerrainContourWalls.relief_at(mesher,p1,n1,level,wall.scale)
	var low := minf(wall.u0,wall.u0+wall.span)
	var high := maxf(wall.u0,wall.u0+wall.span)
	var mid := (p0+p1)*0.5
	var plain := mesher.stream_zone.has(Vector2i(floori(mid.x/TerrainContourMesher.CELL),floori(mid.y/TerrainContourMesher.CELL)))
	var k := TerrainCliffRock.column_at(low,wall.scale)
	while TerrainCliffRock.boundary(k,wall.scale)<high:
		var column := mesher.rock.column(k,bottom,top,wall.scale,plain)
		var ua := maxf(low,column.left)
		var ub := minf(high,column.right)
		if ub-ua>MIN_SPAN: _emit_column(wall,column,ua,ub)
		k += 1
	_face(wall,top,bottom-BACK_BELOW,BACK,BACKING)
	if fringe and int(FRINGE_STYLE[cover])!=0: _face(wall,top+FRINGE_UP,top-FRINGE_DOWN,FRINGE_OUT,FRINGE)

## Screen x of a ground point: the wall coordinate u.
static func _u(p: Vector2) -> float:
	return CardinalFacing.world_to_screen(Vector3(p.x,0.0,p.y)).x

static func _fade(normal: Vector2) -> float:
	var toward := CardinalFacing.screen_to_world(Vector2.DOWN)
	return smoothstep(FADE_FROM,FADE_TO,normal.dot(Vector2(toward.x,toward.z)))

## Breakpoints (u) of joint j between ua and ub: its kink, the bevel ends and
## ridges of the blocks below and above it and where their fronts cross (a
## cap turns into an overhang there).
static func _joint_line(column: TerrainCliffRock.Column, j: int, ua: float, ub: float) -> PackedFloat64Array:
	var us := PackedFloat64Array([ua,ub])
	if column.kinks[j]>ua and column.kinks[j]<ub: us.append(column.kinks[j])
	for b: int in [j-1,j]:
		if b<0 or b>=column.depths.size(): continue
		for r: float in [column.front_a[b],column.ridges[b],column.front_b[b]]:
			if r>ua and r<ub: us.append(r)
	us.sort()
	if j==0: return us
	var crossings := PackedFloat64Array()
	for i in range(us.size()-1):
		var da := column.depth(j-1,us[i],true)-column.depth(j,us[i],false)
		var db := column.depth(j-1,us[i+1],true)-column.depth(j,us[i+1],false)
		if da*db<0.0: crossings.append(us[i]+(us[i+1]-us[i])*da/(da-db))
	if not crossings.is_empty():
		us.append_array(crossings)
		us.sort()
	return us

static func _emit_column(wall: Wall, column: TerrainCliffRock.Column, ua: float, ub: float) -> void:
	var lines := []
	for j in range(column.heights.size()): lines.append(_joint_line(column,j,ua,ub))
	for b in range(column.depths.size()): _emit_block(wall,column,b,lines[b],lines[b+1],ua,ub)
	for j in range(1,column.heights.size()): _emit_caps(wall,column,j,lines[j])

## Block b's faces between its foot and top joint lines: left bevel, the
## two faces of its front (left and right of the ridge), right bevel, each a
## strip between the two lines.
static func _emit_block(wall: Wall, column: TerrainCliffRock.Column, b: int, below: PackedFloat64Array, above: PackedFloat64Array, ua: float, ub: float) -> void:
	var a := clampf(column.front_a[b],ua,ub)
	var r := clampf(column.ridges[b],ua,ub)
	var c := clampf(column.front_b[b],ua,ub)
	# [from, to, crevice side (-1 left, 1 right, 0 none)].
	var parts := [[ua,a,-1 if column.left_crevice else 0],[a,r,0],[r,c,0],[c,ub,1 if column.right_crevice else 0]]
	for part: Array in parts:
		var s: float = part[0]
		var e: float = part[1]
		if e-s<MIN_SPAN: continue
		var side: int = part[2]
		_strip(wall,_row(wall,column,b,b,below,s,e,side),_row(wall,column,b,b+1,above,s,e,side))

## Vertices of block b along joint j between s and e: [points, uvs, uv2s, u].
## `side`: the crevice the face runs into (-1 left, 1 right, 0 none), for
## the shader's dark joint line.
static func _row(wall: Wall, column: TerrainCliffRock.Column, b: int, j: int, line: PackedFloat64Array, s: float, e: float, side: int) -> Array:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var us := PackedFloat64Array()
	var code := float(wall.sets+FACE)*CODE+0.5
	var random := float(column.randoms[b])*CODE+0.5
	for u: float in line:
		if u<s-MIN_SPAN or u>e+MIN_SPAN: continue
		var y := column.joint_y(j,u)
		var depth := column.depth(b,u,j>b)
		points.append(wall.point(u,y,depth))
		var joint := TEXEL_LIMIT
		if side<0: joint = (u-column.left)*TEXELS
		elif side>0: joint = (column.right-u)*TEXELS
		var overhang := maxf(column.depth(b+1,u,false)-column.depth(b,u,true),0.0)*wall.fade(u)
		uvs.append(Vector2(code+_texels(column.joint_y(b+1,u)-y),random+clampf(joint,0.0,TEXEL_LIMIT)))
		uv2s.append(Vector2(y-wall.bottom,overhang))
		us.append(u)
	return [points,uvs,uv2s,us]

## Metres as texels within 0..TEXEL_LIMIT (the vertex code's range).
static func _texels(metres: float) -> float:
	return clampf(metres*TEXELS,0.0,TEXEL_LIMIT)

## Triangles between a lower and an upper vertex row over the same span.
static func _strip(wall: Wall, lower: Array, upper: Array) -> void:
	var low: PackedFloat64Array = lower[3]
	var up: PackedFloat64Array = upper[3]
	var i := 0
	var j := 0
	while i<low.size()-1 or j<up.size()-1:
		if i<low.size()-1 and (j>=up.size()-1 or low[i+1]<=up[j+1]):
			_triangle(wall,lower,i,lower,i+1,upper,j)
			i += 1
		else:
			_triangle(wall,lower,i,upper,j+1,upper,j)
			j += 1

## Caps on joint j where the block below stands out further than the one
## above: flat faces from the upper front out to the lower front; wide ones
## and those on the rim are ledges (the ground above). Their rows count in the
## tops' texel rows (GROUND_ROWS) from the front edge.
static func _emit_caps(wall: Wall, column: TerrainCliffRock.Column, j: int, line: PackedFloat64Array) -> void:
	var rim := j==column.heights.size()-1
	var random := float(column.randoms[j-1])*CODE+0.5
	for i in range(line.size()-1):
		var ends := [line[i],line[i+1]]
		var widest := 0.0
		for u: float in ends: widest = maxf(widest,column.depth(j-1,u,true)-column.depth(j,u,false))
		if widest<=MIN_SPAN: continue
		var code := float(wall.ground_sets+LEDGE if rim or widest>=LEDGE_METRES else wall.sets+CAP)*CODE+0.5
		# Front edge (the block below) first, then the back edge (above).
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var uv2s := PackedVector2Array()
		for side in range(2):
			for u: float in ends:
				var y := column.joint_y(j,u)
				var lower := column.depth(j-1,u,true)
				var reach := maxf(lower-column.depth(j,u,false),0.0)
				points.append(wall.point(u,y,lower-reach*float(side)))
				uvs.append(Vector2(code+_texels(reach*float(side)*wall.fade(u)*GROUND_ROWS),random+TEXEL_LIMIT))
				uv2s.append(Vector2(y-wall.bottom,0.0))
		var quad := [points,uvs,uv2s]
		_triangle(wall,quad,0,quad,1,quad,3)
		_triangle(wall,quad,0,quad,3,quad,2)

## One flat face along the whole piece from `upper` to `lower` (m), `depth`
## out of the wall (Wall.offset: not flattened by edits, so it stays behind
## or in front of flattened rock): the fringe, the back face, or a wall
## turned away.
static func _face(wall: Wall, upper: float, lower: float, depth: float, kind: int) -> void:
	var code := float(wall.sets+kind)*CODE+0.5
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	for y: float in [upper,lower]:
		for u: float in [wall.u0,wall.u0+wall.span]:
			points.append(wall.offset(u,y,depth))
			uvs.append(Vector2(code+_texels(upper-y),TEXEL_LIMIT+0.5))
			uv2s.append(Vector2(y-wall.bottom,0.0))
	var quad := [points,uvs,uv2s]
	_triangle(wall,quad,0,quad,1,quad,3)
	_triangle(wall,quad,0,quad,3,quad,2)

## One triangle of three vertices, each a row ([points, uvs, uv2s, ...]) and
## its index there; the normal from its geometry. No Arrays a triangle (the
## rock is a third of a cliff chunk's triangles).
static func _triangle(wall: Wall, row_a: Array, a: int, row_b: Array, b: int, row_c: Array, c: int) -> void:
	var p0: Vector3 = (row_a[0] as PackedVector3Array)[a]
	var p1: Vector3 = (row_b[0] as PackedVector3Array)[b]
	var p2: Vector3 = (row_c[0] as PackedVector3Array)[c]
	var normal := (p1-p0).cross(p2-p0)
	if normal.length_squared()<MIN_AREA: return
	normal = normal.normalized()
	var out := wall.n0.lerp(wall.n1,0.5)
	if normal.dot(Vector3(out.x,0.0,out.y))+normal.y<0.0: normal = -normal
	wall.mesher.emit_corners(KEY,p0,p1,p2,normal,(row_a[1] as PackedVector2Array)[a],(row_b[1] as PackedVector2Array)[b],(row_c[1] as PackedVector2Array)[c],
		(row_a[2] as PackedVector2Array)[a],(row_b[2] as PackedVector2Array)[b],(row_c[2] as PackedVector2Array)[c],wall.tint)
