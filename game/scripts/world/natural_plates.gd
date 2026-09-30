class_name NaturalPlates
extends RefCounted
## Natural rock forms (A4.5, alpha-plan §7.2; user 2026-09-28: the natural
## terrain has almost no cliffs over 1.5 m, so the forms bring their own
## rock): outcrop walls with a ledge, outcrop walls with an overhanging top
## edge, rock arches of two pillars and a bridge, and floating islands in the
## magic biome, all as structure-layer plates with the FLAG_NATURAL origin
## and the soft look. The terrain stays as it is. Pure and deterministic
## from the world seed and the natural field, so nothing is stored until a
## chunk is changed (StructureLayer then keeps its plates in the file).
##
## Frequency (user 2026-09-28, "occasionally"): about one form per 60 x 60 m,
## twice as often in the stone and snow biomes; islands stay rare. Anchors
## sit one per GRID x GRID columns; a form is kept only if no nearby form
## with a lower roll overlaps it (decided from rolls alone, so every chunk
## agrees without touching the terrain field). Every column of a form is a
## stack: one step of the biome's ground material on top (yields it back)
## over stone.

const GRID := 8
## Chance per anchor cell: one form per ~120 x 120 columns (60 m).
const FORM_CHANCE := 64.0/14400.0
const ROCKY := ["stone","snow","ash"]
## Islands per magic anchor cell (about one per 120 x 120 m of magic ground).
const ISLAND_CHANCE := 64.0/57600.0
## Room a hanging part keeps above the ground under it (steps).
const HEADROOM := 4
## No form within this many metres of the spawn point.
const SPAWN_CLEAR := 24.0
const DIRECTIONS := [Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
## Anchor cells this far around a chunk can reach into it (forms span at
## most 12 columns from their anchor, plus the overlap margin).
const REACH_CELLS := 3

## The natural plates of one structure chunk: {Vector3i(x, bottom, z):
## Vector4i(material, thickness, group, flags)}. `spawn` in metres (x, z).
static func chunk(natural: TerrainNaturalField, seed: int, owner: Vector2i, spawn: Vector2 = Vector2(INF,INF)) -> Dictionary:
	var size := StructureLayer.CHUNK_COLUMNS
	var low := owner*size
	var high := low+Vector2i(size,size)
	var cell_low := Vector2i(floori(float(low.x)/GRID),floori(float(low.y)/GRID))-Vector2i(REACH_CELLS,REACH_CELLS)
	var cell_high := Vector2i(floori(float(high.x-1)/GRID),floori(float(high.y-1)/GRID))+Vector2i(REACH_CELLS,REACH_CELLS)
	var result := {}
	for cz in range(cell_low.y,cell_high.y+1):
		for cx in range(cell_low.x,cell_high.x+1):
			var form := _form(natural,seed,Vector2i(cx,cz),spawn)
			if form.is_empty() or not _box_meets(form.box,low,high) or _beaten(natural,seed,form,spawn): continue
			_build(natural,form,low,high,result)
	return result

## The form an anchor cell holds, from rolls only (the biome is looked up
## for the few cells whose roll could pass): {kind, anchor, d, roll, box
## [low, high) in columns, sizes...} or {}.
static func _form(natural: TerrainNaturalField, seed: int, cell: Vector2i, spawn: Vector2) -> Dictionary:
	var roll := _roll(seed,cell,1)
	if roll>=FORM_CHANCE*2.0: return {}
	var anchor := cell*GRID+Vector2i(int(_roll(seed,cell,2)*GRID),int(_roll(seed,cell,3)*GRID))
	if (Vector2(anchor)+Vector2(0.5,0.5)).distance_to(spawn/TerrainEdits.COLUMN_METRES)<SPAWN_CLEAR/TerrainEdits.COLUMN_METRES: return {}
	var biome := natural.biome(anchor)
	var form := {"anchor":anchor,"roll":roll,"d":DIRECTIONS[int(_roll(seed,cell,4)*4.0)%4],"cell":cell}
	if biome=="magic" and roll<ISLAND_CHANCE:
		form["kind"] = "island"
		form["radius"] = 2+int(_roll(seed,cell,5)*3.0)
		form["lift"] = 16+int(_roll(seed,cell,6)*9.0)
	else:
		if roll>=FORM_CHANCE*(2.0 if biome in ROCKY else 1.0): return {}
		var pick := _roll(seed,cell,7)
		form["kind"] = "ledge" if pick<0.4 else ("overhang" if pick<0.75 else "arch")
		form["length"] = 6+int(_roll(seed,cell,8)*5.0)
		form["depth"] = 2+int(_roll(seed,cell,9)*2.0)
		form["height"] = 10+int(_roll(seed,cell,10)*5.0)
		form["span"] = 3+int(_roll(seed,cell,11)*3.0)
	form["box"] = _box(form)
	return form

## Columns [low, high) a form covers (its own frame: along `a` = across the
## front direction `d`, the body behind the front line).
static func _box(form: Dictionary) -> Rect2i:
	var anchor: Vector2i = form.anchor
	if form.kind=="island":
		var r: int = form.radius
		return Rect2i(anchor-Vector2i(r,r),Vector2i(r*2+1,r*2+1))
	var cells: Array[Vector2i] = []
	for part: Array in _parts(form): cells.append(part[0])
	var rect := Rect2i(cells[0],Vector2i.ONE)
	for cell: Vector2i in cells: rect = rect.expand(cell).expand(cell+Vector2i.ONE)
	return rect

static func _box_meets(box: Rect2i, low: Vector2i, high: Vector2i) -> bool:
	return box.intersects(Rect2i(low,high-low))

## True when a nearby form with a lower roll (or the same roll and a lower
## cell) overlaps this one, grown by two columns.
static func _beaten(natural: TerrainNaturalField, seed: int, form: Dictionary, spawn: Vector2) -> bool:
	var home: Vector2i = form.cell
	var grown: Rect2i = (form.box as Rect2i).grow(2)
	for dz in range(-REACH_CELLS,REACH_CELLS+1):
		for dx in range(-REACH_CELLS,REACH_CELLS+1):
			if dx==0 and dz==0: continue
			var cell := home+Vector2i(dx,dz)
			var roll := _roll(seed,cell,1)
			if roll>float(form.roll) or (roll==float(form.roll) and (cell.y>home.y or (cell.y==home.y and cell.x>home.x))): continue
			var other := _form(natural,seed,cell,spawn)
			if not other.is_empty() and grown.intersects(other.box): return true
	return false

## The columns of a wall-type form: [[column, part], ...] with part "body",
## "ledge", "lip1", "lip2", "pillar" or "bridge".
static func _parts(form: Dictionary) -> Array:
	var anchor: Vector2i = form.anchor
	var d: Vector2i = form.d
	var a := Vector2i(-d.y,d.x)
	var result := []
	match str(form.kind):
		"ledge","overhang":
			var length: int = form.length
			for t in range(length):
				for s in range(int(form.depth)): result.append([anchor+a*t-d*s,"body"])
				if form.kind=="ledge":
					# The shelf leaves the wall's ends free.
					if t>0 and t<length-1: result.append([anchor+a*t+d,"ledge"])
				else:
					result.append([anchor+a*t+d,"lip1"])
					if t>0 and t<length-1: result.append([anchor+a*t+d*2,"lip2"])
		"arch":
			var span: int = form.span
			for t in range(span+4):
				for s in range(2): result.append([anchor+a*t-d*s,"pillar" if t<2 or t>=span+2 else "bridge"])
	return result

## Stacks of one form inside [low, high).
static func _build(natural: TerrainNaturalField, form: Dictionary, low: Vector2i, high: Vector2i, into: Dictionary) -> void:
	var anchor: Vector2i = form.anchor
	var base := natural.column(anchor).x
	var group := -1-int(float(form.roll)/(FORM_CHANCE*2.0)*1000000000.0)
	if form.kind=="island":
		var radius := float(form.radius)+0.35
		var top := base+int(form.lift)
		if top>TerrainEdits.MAX_HEIGHT-1: return
		for dz in range(-int(form.radius),int(form.radius)+1):
			for dx in range(-int(form.radius),int(form.radius)+1):
				var distance := Vector2(dx,dz).length()
				if distance>radius: continue
				var thickness := clampi(2+roundi((1.0-distance/radius)*5.0),2,7)
				_stack(natural,anchor+Vector2i(dx,dz),top-thickness,top,group,low,high,into,"magic")
		return
	var top := base+int(form.height)
	if top>TerrainEdits.MAX_HEIGHT-1: return
	var ledge := base+6+((int(form.height)-10)>>1)
	for part: Array in _parts(form):
		var column: Vector2i = part[0]
		match str(part[1]):
			"body","pillar": _stack(natural,column,-2147483648,top,group,low,high,into)
			"ledge": _stack(natural,column,ledge-2,ledge,group,low,high,into)
			"lip1": _stack(natural,column,top-3,top,group,low,high,into)
			"lip2": _stack(natural,column,top-2,top,group,low,high,into)
			"bridge": _stack(natural,column,top-3,top,group,low,high,into)

## One column of rock from `bottom` (the ground for standing parts) to
## `top`: the biome's ground material as the top step, stone below (in
## plates of at most MAX_THICKNESS). Hanging parts keep HEADROOM over the
## ground; nothing stands in lake water.
static func _stack(natural: TerrainNaturalField, column: Vector2i, bottom: int, top: int, group: int, low: Vector2i, high: Vector2i, into: Dictionary, biome: String = "") -> void:
	if column.x<low.x or column.y<low.y or column.x>=high.x or column.y>=high.y: return
	var ground := natural.column(column)
	if ground.y!=TerrainEdits.NO_WATER: return
	var from := bottom
	if bottom==-2147483648: from = ground.x
	elif bottom<ground.x+HEADROOM: return
	if top-from<2: return
	var material: String = MaterialRegistry.BIOME_MATERIAL.get(biome if not biome.is_empty() else natural.biome(column),"stone")
	into[Vector3i(column.x,top-1,column.y)] = StructureLayer.make_plate(MaterialRegistry.index_of(material),1,group,true,true)
	var at := from
	while at<top-1:
		var thickness := mini(top-1-at,StructureLayer.MAX_THICKNESS)
		into[Vector3i(column.x,at,column.y)] = StructureLayer.make_plate(MaterialRegistry.index_of("stone"),thickness,group,true,true)
		at += thickness

## A deterministic number in [0, 1) per seed, cell and purpose.
static func _roll(seed: int, at: Vector2i, salt: int) -> float:
	var n := (seed*1103515245+at.x*374761393+at.y*668265263+salt*2246822519)&0xffffffff
	n = ((n^(n>>13))*1274126177)&0xffffffff
	n = (n^(n>>16))&0xffffffff
	return float(n)/4294967296.0
