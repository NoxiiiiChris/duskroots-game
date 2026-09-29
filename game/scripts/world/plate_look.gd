class_name PlateLook
extends RefCounted
## Plate look B of the structure layer (A4.5, split out of StructurePresenter).

const COLUMN := TerrainEdits.COLUMN_METRES
const STEP := TerrainEdits.STEP_METRES
const OUTLINE_WIDTH := 0.035

var view: StructurePresenter


## Plate look B (A4.5, alpha-plan §7.2 "stepped rock nose"): a soft plate
## rounds every convex corner of its outline (a quarter circle of half a
## column) and its underside steps back toward its support, one 0.25 m step
## per column it hangs out (at least one step stays); a hard plate stays a
## square box. Side faces are drawn only where no neighbouring plate or
## ground covers them, so stacked and joined plates read as one body with
## the stepped nose; the navy outline runs where the top meets no equal top.
## Collision follows the visible (stepped) body.
func build(boxes: StructureBoxes, body: StaticBody3D, plates: Dictionary, layer: StructureLayer) -> void:
	var spans := {}
	var rows := {}
	for key: Vector3i in plates:
		var span := _visible_span(layer,key,spans)
		var row := Vector3i(key.z,span.x,span.y-span.x)
		if not rows.has(row): rows[row] = []
		(rows[row] as Array).append(key.x)
		var drawn := _drawn(layer,key,spans)
		if drawn.y<=drawn.x: continue
		_plate_body(boxes,layer,key,plates[key],drawn,spans)
	# Collision: runs of equal visible slabs along x become one box.
	for row: Vector3i in rows:
		var xs: Array = rows[row]
		xs.sort()
		var start: int = xs[0]
		var last: int = xs[0]
		for index in range(1,xs.size()+1):
			var x: int = xs[index] if index<xs.size() else 2147483647
			if x==last+1:
				last = x
				continue
			var low := Vector3(start*COLUMN,row.y*STEP,row.x*COLUMN)
			var high := Vector3((last+1)*COLUMN,(row.y+row.z)*STEP,(row.x+1)*COLUMN)
			StructureBoxes.collide(body,low,high)
			start = x
			last = x

## Unit-cell corners in outline order; side k runs from corner k - 1 to k.
const CORNERS := [Vector2(1,0),Vector2(1,1),Vector2(0,1),Vector2(0,0)]
## Rounded corner radius (unit cell) and arc segments.
const ROUND := 0.5
const ARC := 3

func _plate_body(boxes: StructureBoxes, layer: StructureLayer, key: Vector3i, value: Vector4i, span: Vector2i, spans: Dictionary) -> void:
	var id := MaterialRegistry.id_of(value.x)
	var column := Vector2i(key.x,key.z)
	# The drawn top: the plate's own, or the cutaway's cut through it.
	var top := span.y
	var soft := StructureLayer.is_soft(value)
	# Natural plates (ledges, arches, islands) wear the terrain of their
	# biome: its pack top and cliff side (A4.5, like the mockup forms).
	var top_key := "top:"+id
	var side_key := "side:"+id
	if StructureLayer.is_natural(value):
		var surface := TerrainPresenter._surface(view.world.authority.natural.biome(column))
		var biome_set: String = surface[0]
		# The biome tone rides along (grove, forest, the dark ash fields).
		var tone: Color = surface[1]
		var tint := "" if tone==Color.WHITE else ":"+tone.to_html(false)
		side_key = "nside:"+TerrainPresenter._side_set(biome_set)+tint
		top_key = ("ntop:"+biome_set if id!="stone" else "ntop:stone")+tint
	var joined: Array[bool] = []
	var ground: Array[int] = []
	var covers: Array = []
	for side: Array in StructureBoxes.SIDES:
		var other: Vector2i = column+(side[0] as Vector2i)
		var taken: Array[Vector2i] = []
		var meets := false
		for bottom: int in layer.plate_levels(other):
			var near := _drawn(layer,Vector3i(other.x,bottom,other.y),spans)
			if near.y>near.x: taken.append(near)
			if near.y==top: meets = true
		joined.append(meets)
		ground.append(view.world.authority.height(other))
		covers.append(taken)
	var rounded: Array[bool] = []
	for k in range(4): rounded.append(soft and not joined[k] and not joined[(k+1)%4])
	# The outline: points with the tag of the edge that starts there (side k,
	# or 10 + k for the arc around corner k).
	var points: Array[Vector2] = []
	var tags: Array[int] = []
	for k in range(4):
		var from: Vector2 = CORNERS[(k+3)%4]
		var to: Vector2 = CORNERS[k]
		var along := to-from
		points.append(from+along*ROUND if rounded[(k+3)%4] else from)
		tags.append(k)
		if not rounded[k]: continue
		var next: Vector2 = (CORNERS[(k+1)%4] as Vector2)-to
		var centre := to-along*ROUND+next*ROUND
		for j in range(ARC):
			var angle := PI*0.5*float(j)/ARC
			points.append(centre+(-next*cos(angle)+along*sin(angle))*ROUND)
			tags.append(10+k)
	var origin := Vector2(key.x,key.z)*COLUMN
	var y_top := top*STEP
	var y_low := span.x*STEP
	var ring: Array[Vector2] = []
	for point: Vector2 in points: ring.append(origin+point*COLUMN)
	boxes.polygon(top_key,ring,y_top,Vector3.UP)
	boxes.polygon(side_key,ring,y_low,Vector3.DOWN)
	for index in range(ring.size()):
		var a: Vector2 = ring[index]
		var b: Vector2 = ring[(index+1)%ring.size()]
		var tag: int = tags[index]
		var hidden: Array = [Vector2i(-2147483647,ground[tag])] if tag<10 else [Vector2i(-2147483647,mini(ground[tag-10],ground[(tag-9)%4]))]
		if tag<10: hidden.append_array(covers[tag])
		for part: Vector2i in _uncovered(Vector2i(span.x,top),hidden):
			boxes.wall(side_key,a,b,part.x*STEP,part.y*STEP,origin+Vector2(COLUMN,COLUMN)*0.5)
		if tag>=10 or not joined[tag]: boxes.strip(a,b,y_top+0.004,OUTLINE_WIDTH,origin+Vector2(COLUMN,COLUMN)*0.5)

## Steps [x, y) of `span` not covered by any of `covers`.
static func _uncovered(span: Vector2i, covers: Array) -> Array[Vector2i]:
	var parts: Array[Vector2i] = [span]
	for cover: Vector2i in covers:
		var next: Array[Vector2i] = []
		for part: Vector2i in parts:
			if cover.y<=part.x or cover.x>=part.y:
				next.append(part)
				continue
			if cover.x>part.x: next.append(Vector2i(part.x,cover.x))
			if cover.y<part.y: next.append(Vector2i(cover.y,part.y))
		parts = next
	return parts

## Visible steps [bottom, top) of a plate: a built soft plate's underside
## rises one step per column it hangs out past the first (at least one step
## stays); natural plates carry their stepped shape in their data.
func _visible_span(layer: StructureLayer, key: Vector3i, cache: Dictionary) -> Vector2i:
	if cache.has(key): return cache[key]
	var column := Vector2i(key.x,key.z)
	var value := layer.plate(column,key.y)
	var span := Vector2i(key.y,key.y+value.y)
	if StructureLayer.is_soft(value) and not StructureLayer.is_natural(value) and value.y>1:
		span.x += clampi(_overhang(layer,column,key.y)-1,0,value.y-1)
	cache[key] = span
	return span

## Columns a plate cell hangs out from its support: 0 resting on ground, a
## plate or a piece; 1 held by a wall or another plate from the side; else
## the nearest held cell of the same level plus the way to it (at most
## StructureAuthority.MAX_OVERHANG).
func _overhang(layer: StructureLayer, column: Vector2i, bottom: int) -> int:
	var best := StructureAuthority.MAX_OVERHANG
	var seen := {column:0}
	var queue: Array[Vector2i] = [column]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		var way: int = seen[cell]
		if way>=best: continue
		var held := _held_at(layer,cell,bottom)
		if held>=0: best = mini(best,way+held)
		for step: Vector2i in StructureAuthority.NEIGHBOURS:
			var next: Vector2i = cell+step
			if not seen.has(next) and layer.has_plate(next,bottom):
				seen[next] = way+1
				queue.append(next)
	return best

func _held_at(layer: StructureLayer, column: Vector2i, bottom: int) -> int:
	if view.world.authority.height(column)>=bottom or _plate_top_at(layer,column,bottom) or view.world.builds.piece_top(column)==bottom: return 0
	var top := bottom+layer.plate(column,bottom).y
	for step: Vector2i in StructureAuthority.NEIGHBOURS:
		var side: Vector2i = column+step
		if view.world.authority.height(side)>bottom: return 1
		for other: int in layer.plate_levels(side):
			if other!=bottom and other<top and other+layer.plate(side,other).y>bottom: return 1
	return -1

static func _plate_top_at(layer: StructureLayer, column: Vector2i, top: int) -> bool:
	for bottom: int in layer.plate_levels(column):
		if bottom+layer.plate(column,bottom).y==top: return true
	return false

## The drawn steps of a plate: its visible span, cut by the home cutaway
## (A4.5, 3A): over the room and its camera-side walls at floor + 1 m, over
## the room with all its walls at the ceiling of the player's floor (the far
## walls end there, floors above disappear). Collision stays whole.
func _drawn(layer: StructureLayer, key: Vector3i, spans: Dictionary) -> Vector2i:
	var span := _visible_span(layer,key,spans)
	var limit := view.cutaway.cut_top(Vector2i(key.x,key.z))
	return Vector2i(span.x,mini(span.y,limit))
