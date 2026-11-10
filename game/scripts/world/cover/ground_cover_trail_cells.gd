class_name GroundCoverTrailCells
extends RefCounted
## The cells of the ground layers' trail (GroundCoverTrail; user 2026-11-01:
## every ground pixel a real cell, the way Noita's world is made of its
## pixels): what a print does to them and how they come to rest and close
## again, on plain bytes without the scene, so a worker runs it
## (GroundCoverTrailTick) and a test reads it.
##
## A cell is one texel of the tops' screen-aligned grid (TerrainTexel), so a
## print is drawn in the ground's own pixels. Two bytes a cell: its height
## over the layer's own surface in steps of 1 / UNITS_PER_METRE (REST where
## nothing touched it; world matter's mass unit, world-matter.md section 3)
## and its state (its Matter in MATTER_MASK, its Grain above; OFF: ground
## without a layer). A tile's cells are kept as bytes row by row; a region
## is a rectangle of cells a tick works on, with bytes of its own.
##
## A print presses its cells down to a flat floor with a short wall; what it
## pressed out is partly packed away, partly laid round it as a rim, the
## rest thrown (the particles). Then the cells slide: a step between two
## neighbours steeper than the higher one's matter holds gives half of what
## is too much to the lower one, unit for unit, so nothing is lost: a
## print's wall slumps in loose sand and stands in packed snow. Left alone,
## a print closes again (user 2026-09-29: tracks drift shut): tile by tile
## its cells go back toward their rest, cell by cell, and a tile at rest
## again is given up.
##
## Prints lie only where the layer does: a cell of ground without it (a
## hole, paving, water, other ground; OFF in its state) takes no print and
## nothing is laid or slides onto it (the tick marks them).
##
## Presentation only (world-matter.md G1: walking moves no mass): nothing
## here is saved, sent or read by the simulation.

## What a cell is made of (its state's low bits); NONE: never touched.
enum Matter {NONE,SNOW,SAND,ASH}
## How a cell's matter lies (its state above the matter): as the layer lay
## it, thrown up loose (a rim, what slid), pressed by a step, pressed hard.
enum Grain {SETTLED,LOOSE,PACKED,HARD}

const BYTES := 2
## The map is cut into tiles of TILE x TILE cells (GroundCoverTrail).
const TILE := 64
## Sliding is noted block by block of this many cells a side (relax).
const BLOCK := 16
## close: a cell's chance of one more unit is out of CHANCES, drawn from its
## place and the tick by an integer hash (the place's and the tick's
## multipliers and the shift down to its mixed bits): another draw every
## tick, or the cells drawn low once would never close.
const CHANCES := 256
const HASH_STEP := 2654435761
const HASH_SALT_STEP := 40503
const HASH_SHIFT := 16
## An untouched cell's height byte, and the highest.
const REST := 128
const TOP := 255
const UNITS_PER_METRE := 128.0
const MATTER_MASK := 3
const GRAIN_SHIFT := 2
const STATES := 16
## A cell's state on ground that carries no layer.
const OFF := 128
## The grid as TerrainTexel.centre unfolds it: a cell (u, v) lies at
## x = U_METRES * (u + 0.5) + V_METRES * (v + 0.5),
## z = V_METRES * (v + 0.5) - U_METRES * (u + 0.5).
const U_METRES := 0.5/(TerrainTexel.TEXELS*TerrainTexel.HALF_ROOT)
const V_METRES := 0.5/(TerrainTexel.TEXELS*TerrainTexel.HALF_ROOT*TerrainTexel.SQUASH)
## Cells a metre on the ground reaches at most along u and along v.
const CELLS_U := TerrainTexel.TEXELS
const CELLS_V := TerrainTexel.TEXELS*TerrainTexel.SQUASH
## What a print does in a matter (look values, picked on captures): the
## shares (of SHARES) of what it presses out that are packed away ("pack")
## and laid round it as a rim ("rim"; the rest is thrown), how far the rim
## reaches past the print ("rim_reach", a share of its radius) and the share
## of its radius its floor is flat over ("floor").
const SHARES := 256
const RULES := {
	Matter.SNOW:{"pack":140,"rim":90,"rim_reach":0.45,"floor":0.6},
	Matter.SAND:{"pack":20,"rim":200,"rim_reach":0.6,"floor":0.35},
	Matter.ASH:{"pack":60,"rim":110,"rim_reach":0.5,"floor":0.4},
}
## The steepest step (units) a cell holds toward its neighbour along u, per
## matter and Grain (look values): settled snow stands steep and packed snow
## nearly upright, sand and ash run out flat. Along v a cell is 1 / SQUASH as
## deep, so it holds that much more (_talus).
const TALUS := {
	Matter.SNOW:[11,3,24,127],
	Matter.SAND:[3,2,4,8],
	Matter.ASH:[2,2,3,6],
}
## A rim's weight falls from RIM_WEIGHT at the print's edge to 1 at its own.
const RIM_WEIGHT := 256

static var _talus_u := _talus(1.0)
static var _talus_v := _talus(1.0/TerrainTexel.SQUASH)

## The cell of world ground point (x, z).
static func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(TerrainTexel.texel(x,z))

## The cells a stamp can touch, its rim included.
static func stamp_rect(stamp: Dictionary) -> Rect2i:
	var rule: Dictionary = RULES[stamp.matter]
	var reach := maxf(stamp.across,stamp.along)*(1.0+float(rule.rim_reach))
	var half := Vector2i(ceili(reach*CELLS_U)+1,ceili(reach*CELLS_V)+1)
	return Rect2i(cell_of(stamp.x,stamp.z)-half,half*2+Vector2i.ONE)

## Presses a stamp {x, z, across, along (the oval's half axes, m), dir (the
## way walked, a unit vector on the ground), units (its depth), matter} into
## a region (`bytes` over `rect`), where the layer lies: its cells go down
## to its floor (a deeper
## one is kept), their matter is packed, and the rim's share of what was
## pressed out is laid on the ring round it, loose, to the unit: a full
## cell passes its share on to the ring's later cells, and what finds no
## room there is thrown with the rest. No rim is laid into a print (a cell
## under its rest): a row of prints that overlap is a clean furrow, its rim
## along its sides and before it. {removed, laid}: the units pressed out and
## the units laid on the rim.
static func press(bytes: PackedByteArray, rect: Rect2i, stamp: Dictionary) -> Dictionary:
	var area := stamp_rect(stamp).intersection(rect)
	if not area.has_area(): return {"removed":0,"laid":0}
	var matter: int = stamp.matter
	var rule: Dictionary = RULES[matter]
	var across: float = stamp.across
	var along: float = stamp.along
	var dir: Vector2 = stamp.dir
	var side := Vector2(-dir.y,dir.x)
	var units := mini(int(stamp.units),REST)
	var flat := float(rule.floor)*float(rule.floor)
	var rim_edge := (1.0+float(rule.rim_reach))*(1.0+float(rule.rim_reach))
	# A cell's place in the print, a across and b along it (1 at its edge):
	# both run evenly over the grid.
	var a_u := (side.x-side.y)*U_METRES/across
	var a_v := (side.x+side.y)*V_METRES/across
	var a_0 := (a_u+a_v)*0.5-(side.x*float(stamp.x)+side.y*float(stamp.z))/across
	var b_u := (dir.x-dir.y)*U_METRES/along
	var b_v := (dir.x+dir.y)*V_METRES/along
	var b_0 := (b_u+b_v)*0.5-(dir.x*float(stamp.x)+dir.y*float(stamp.z))/along
	var packed := matter | (Grain.PACKED<<GRAIN_SHIFT)
	var loose := matter | (Grain.LOOSE<<GRAIN_SHIFT)
	var removed := 0
	var ring := 0
	for v in range(area.position.y,area.end.y):
		var row := (v-rect.position.y)*rect.size.x-rect.position.x
		for u in range(area.position.x,area.end.x):
			var a := a_0+a_u*u+a_v*v
			var b := b_0+b_u*u+b_v*v
			var r := a*a+b*b
			if r>=rim_edge: continue
			var at := (row+u)*BYTES
			if bytes[at+1]>=OFF: continue
			if r>=1.0:
				if bytes[at]>=REST: ring += _rim_weight(r,rim_edge)
				continue
			var target := REST-roundi(units*(1.0 if r<=flat else (1.0-r)/(1.0-flat)))
			if target>=bytes[at]: continue
			removed += bytes[at]-target
			bytes[at] = target
			bytes[at+1] = maxi(bytes[at+1] & ~MATTER_MASK,Grain.PACKED<<GRAIN_SHIFT) | matter
	var rim := removed*int(rule.rim)/SHARES
	var laid := 0
	if rim<=0 or ring<=0: return {"removed":removed,"laid":0}
	var passed := 0
	for v in range(area.position.y,area.end.y):
		var row := (v-rect.position.y)*rect.size.x-rect.position.x
		for u in range(area.position.x,area.end.x):
			var a := a_0+a_u*u+a_v*v
			var b := b_0+b_u*u+b_v*v
			var r := a*a+b*b
			if r<1.0 or r>=rim_edge: continue
			var at := (row+u)*BYTES
			if bytes[at+1]>=OFF or bytes[at]<REST: continue
			passed += _rim_weight(r,rim_edge)
			# What the ring is owed up to here less what it got: a full
			# cell's share goes on to the next ones.
			var give := mini(rim*passed/ring-laid,TOP-bytes[at])
			if give<=0: continue
			bytes[at] += give
			bytes[at+1] = loose
			laid += give
	return {"removed":removed,"laid":laid}

## One pass of sliding over a region of `width` x `height` cells, from its
## last cell backwards when `flip` (the passes alternate, so nothing drifts
## one way). The cells that changed, as one rectangle (in the region) for
## each block of BLOCK x BLOCK cells with a change in it: what still slides
## at the two ends of a row of prints stays two small rectangles. Empty at
## rest.
static func relax(bytes: PackedByteArray, width: int, height: int, flip: bool) -> Array[Rect2i]:
	var talus_u := _talus_u
	var talus_v := _talus_v
	var row_bytes := width*BYTES
	var across := (width+BLOCK-1)/BLOCK
	# Per block: the lowest and highest changed cell (u, v, u, v); none: -1.
	var marks := PackedInt32Array()
	marks.resize(across*((height+BLOCK-1)/BLOCK)*4)
	marks.fill(-1)
	for row in range(height):
		var v := height-1-row if flip else row
		var base := v*row_bytes
		var below := v+1<height
		for column in range(width):
			var u := width-1-column if flip else column
			var at := base+u*BYTES
			if u+1<width and bytes[at]!=bytes[at+BYTES] and _slide(bytes,at,at+BYTES,talus_u):
				_mark(marks,across,u,v)
				_mark(marks,across,u+1,v)
			if below and bytes[at]!=bytes[at+row_bytes] and _slide(bytes,at,at+row_bytes,talus_v):
				_mark(marks,across,u,v)
				_mark(marks,across,u,v+1)
	var moved: Array[Rect2i] = []
	for at in range(0,marks.size(),4):
		if marks[at]>=0: moved.append(Rect2i(marks[at],marks[at+1],marks[at+2]-marks[at]+1,marks[at+3]-marks[at+1]+1))
	return moved

## Lets a tile's cells close by `seconds` of `rates` (units a second per
## Matter): each cell away from its rest goes that far toward it, a share
## of a unit as its chance of one more (drawn from its place and `salt`, so
## a print closes cell by cell, not as one step), and is untouched again
## once it is there. (the cells that changed, the cells still away from
## their rest).
static func close(bytes: PackedByteArray, rates: PackedFloat32Array, seconds: float, salt: int) -> Vector2i:
	var whole := PackedInt32Array()
	var chance := PackedInt32Array()
	for rate: float in rates:
		var units := rate*seconds
		whole.append(int(units))
		chance.append(int((units-floorf(units))*CHANCES))
	var moved := 0
	var left := 0
	for at in range(0,bytes.size(),BYTES):
		var height := bytes[at]
		if height==REST: continue
		var matter := bytes[at+1] & MATTER_MASK
		var units := whole[matter]
		if chance[matter]>0 and ((((at+1)*HASH_STEP ^ salt*HASH_SALT_STEP)>>HASH_SHIFT)%CHANCES)<chance[matter]: units += 1
		if units>0:
			height = mini(height+units,REST) if height<REST else maxi(height-units,REST)
			bytes[at] = height
			moved += 1
		if height==REST: bytes[at+1] = Matter.NONE
		else: left += 1
	return Vector2i(moved,left)

## The cells of a tile.
static func tile_rect(address: Vector2i) -> Rect2i:
	return Rect2i(address*TILE,Vector2i(TILE,TILE))

## The tile a cell lies in.
static func tile_of(at: Vector2i) -> Vector2i:
	return Vector2i(floori(float(at.x)/TILE),floori(float(at.y)/TILE))

## Untouched cells, `width` x `height` of them.
static func blank(width: int, height: int) -> Image:
	var image := Image.create_empty(width,height,false,Image.FORMAT_RG8)
	image.fill(Color(byte(REST),0.0,0.0))
	return image

## A byte as a channel value that survives set_pixel's and fill's truncation
## to 8 bits exactly (a quarter step above the byte).
static func byte(value: int) -> float:
	return (value+0.25)/255.0

## The rectangle round two (one without area does not count).
static func join(first: Rect2i, second: Rect2i) -> Rect2i:
	if not first.has_area(): return second
	return first.merge(second) if second.has_area() else first

## What a region's cells hold over (below: negative) their rest (units).
static func volume(bytes: PackedByteArray) -> int:
	var total := 0
	for at in range(0,bytes.size(),BYTES): total += bytes[at]-REST
	return total

## Notes cell (u, v) as changed in its block's entry of `marks` (relax).
static func _mark(marks: PackedInt32Array, across: int, u: int, v: int) -> void:
	var at := (v/BLOCK*across+u/BLOCK)*4
	if marks[at]<0:
		marks[at] = u
		marks[at+1] = v
		marks[at+2] = u
		marks[at+3] = v
		return
	marks[at] = mini(marks[at],u)
	marks[at+1] = mini(marks[at+1],v)
	marks[at+2] = maxi(marks[at+2],u)
	marks[at+3] = maxi(marks[at+3],v)

## A ring cell's weight at r (its distance from the print's middle,
## squared; 1 at the print's edge, `rim_edge` at the rim's).
static func _rim_weight(r: float, rim_edge: float) -> int:
	return int((rim_edge-r)/(rim_edge-1.0)*float(RIM_WEIGHT-1))+1

## The higher of two neighbouring cells gives to the lower one where the
## step between them is steeper than its matter holds (`talus` by state):
## half of what is too much, and never more than the one has or the other
## has room for, so no unit is lost; never onto ground without a layer.
## What slid lies loose, but on pressed
## ground it sticks: a print's floor stays pressed (a floor turned loose
## would run flat cell by cell and keep every print sliding for seconds).
## True when units moved.
static func _slide(bytes: PackedByteArray, first: int, second: int, talus: PackedByteArray) -> bool:
	if (bytes[first+1] | bytes[second+1])>=OFF: return false
	var giver := first
	var taker := second
	var step := bytes[first]-bytes[second]
	if step<0:
		giver = second
		taker = first
		step = -step
	var state := bytes[giver+1]
	if (state & MATTER_MASK)==Matter.NONE:
		# Untouched ground beside a print: of the print's matter, settled.
		state = bytes[taker+1] & MATTER_MASK
		if state==Matter.NONE: return false
	var limit := talus[state]
	if step<=limit: return false
	var move := mini((step-limit+1)>>1,mini(bytes[giver],TOP-bytes[taker]))
	if move<=0: return false
	bytes[giver] -= move
	bytes[taker] += move
	bytes[giver+1] = state
	if (bytes[taker+1]>>GRAIN_SHIFT)<Grain.PACKED: bytes[taker+1] = (state & MATTER_MASK) | (Grain.LOOSE<<GRAIN_SHIFT)
	return true

## TALUS as a table by state, its steps stretched by `stretch`.
static func _talus(stretch: float) -> PackedByteArray:
	var table := PackedByteArray()
	table.resize(STATES)
	table.fill(TOP)
	for matter: int in TALUS:
		var steps: Array = TALUS[matter]
		for grain in range(steps.size()): table[matter | (grain<<GRAIN_SHIFT)] = mini(roundi(float(steps[grain])*stretch),TOP)
	return table
