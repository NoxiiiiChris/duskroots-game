class_name FaceAnchor
extends RefCounted
## One address for a face (A4.8 part 8, build-rework.md §2.1): a ray hit read
## once into the column behind the face, the face (up, down or a side), its
## band [low, high) in steps, what it belongs to (the ground, a plate, a
## piece) and the air cell a block placed on it starts in. Preview, cost and
## intent read the same anchor; the authorities re-derive everything it
## implies (air, support, protection, reach, costs) and never trust it.
## Pure data over a BuildSpace (the world as it is), headless.
##
## A top places on it and breaks [top - 2, top); a ceiling hangs a block
## under it and breaks [bottom, bottom + 2); a side face places beside it at
## its band, whose 0.5 m bands count up from the face's bottom (the floor on
## its air side), the top band whole where the face allows (the concept's
## rule, tools/ui_concepts/build_rework/stage.js). A shaped plate's face whose
## air side lies in its own column (a stair's riser, a slope) is that cell's
## top; every other face is judged by its normal. The ground's collision
## follows contours, not the stored column top (Codex 2026-10-25): a natural
## wall lies inside its columns, so a wall hit belongs to the rock column
## behind it with air in front (`_wall`, 2026-10-27), a drawn riser the stored
## ground does not hold as a wall reads as the top nearest the hit, and a
## ground hit takes the run of its column within CONTOUR_SLACK steps, else
## there is no anchor.

enum Face {UP, DOWN, SIDE}

const GROUND := "ground"
const PLATE := "plate"
const PIECE := "piece"
## A hit whose normal rises less than this is a side face (RiftToolDig's rule).
const WALL_NORMAL_Y := 0.7
## Steps a ground hit may lie off its column's run.
const CONTOUR_SLACK := 2
## A natural wall's rock is looked for among the columns round the hit's
## (their offsets: its 3 x 3 and the column two behind it, set per hit) and
## its open side among a column's 8 neighbours toward the ray.
const AROUND: Array[Vector2i] = [Vector2i(0,0),Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]
## How much a rock's open side turned away from the face's normal counts
## against it (m per unit of 1 - alignment), beside its distance to the hit.
const ALIGN_WEIGHT := 0.25
## Steps a break takes, a block's height.
const BAND := BuildCatalogue.BLOCK_STEPS
const NO_RUN := Vector2i(1,0)

var column := Vector2i.ZERO
var face := Face.UP
## A side face's outward direction: a StructureLayer.DIRS index (-1 else).
var side := -1
var band := Vector2i.ZERO
var owner := GROUND
## The piece (id) or plate (key x, bottom, z) the face belongs to.
var piece := ""
var plate := Vector3i.ZERO
var air_column := Vector2i.ZERO
var air_bottom := 0
var point := Vector3.ZERO
var normal := Vector3.UP

## The anchor of a hit at `point` with `normal` on what `owner` names (the
## collider: GROUND, PLATE or PIECE); null where the hit matches nothing of
## the column.
static func of_hit(space: BuildSpace, hit_point: Vector3, hit_normal: Vector3, hit_owner: String) -> FaceAnchor:
	var anchor := FaceAnchor.new()
	anchor.point = hit_point
	anchor.normal = hit_normal
	anchor.owner = hit_owner
	var inside := hit_point-hit_normal*RiftTool.AIM_INSET
	var outside := hit_point+hit_normal*RiftTool.AIM_INSET
	anchor.column = TerrainEdits.column_at(inside.x,inside.z)
	var step_in := floori(inside.y/TerrainEdits.STEP_METRES)
	var hit_step := roundi(hit_point.y/TerrainEdits.STEP_METRES)
	# A face is judged by its normal. Only a shaped plate's riser or slope may
	# face into its own column and still be that cell's top: a natural wall
	# lies anywhere inside its columns (TerrainContourWalls.crossing), so the
	# same column on both sides proves nothing for the ground (2026-10-27).
	var own_column := TerrainEdits.column_at(outside.x,outside.z)==anchor.column
	if hit_normal.y>WALL_NORMAL_Y or own_column and hit_normal.y>=-WALL_NORMAL_Y and anchor._shaped(space,step_in): anchor.face = Face.UP
	elif hit_normal.y< -WALL_NORMAL_Y: anchor.face = Face.DOWN
	else:
		anchor.face = Face.SIDE
		anchor.side = dir_of(Vector2(hit_normal.x,hit_normal.z))
	if anchor.face==Face.SIDE and anchor.owner==GROUND:
		var across := Vector2(hit_normal.x,hit_normal.z)
		if anchor._wall(space,step_in,hit_step,across): return anchor
		# A drawn step the stored ground does not hold as a wall (the contour's
		# smoothing draws a stored step as small risers): the top nearest the
		# hit, of its column or the ones before and behind it.
		anchor.face = Face.UP
		anchor.side = -1
		anchor._nearest_top(space,step_in,hit_step,StructureLayer.DIRS[dir_of(across)])
	var run := anchor._run(space,step_in,hit_step)
	if run==NO_RUN and anchor.owner==GROUND: run = anchor._edge_run(space,step_in,hit_step)
	if run==NO_RUN: return null
	match anchor.face:
		Face.UP:
			anchor.band = Vector2i(maxi(run.x,run.y-BAND),run.y)
			anchor.air_column = anchor.column
			anchor.air_bottom = run.y
		Face.DOWN:
			anchor.band = Vector2i(run.x,mini(run.x+BAND,run.y))
			anchor.air_column = anchor.column
			anchor.air_bottom = run.x
		Face.SIDE: anchor._side(space,run,step_in,StructureLayer.DIRS[anchor.side])
	return anchor

## The StructureLayer.DIRS index nearest `direction` (x, z) by its dominant axis.
static func dir_of(direction: Vector2) -> int:
	if absf(direction.x)>=absf(direction.y): return 0 if direction.x>=0.0 else 2
	return 1 if direction.y>=0.0 else 3

## The direction a stair step or slope placed at `cell` rises: away from the
## figure at `feet` (build-rework.md §2.3, the concept's facing).
static func away(feet: Vector3, cell: Vector2i) -> int:
	var middle := (Vector2(cell)+Vector2(0.5,0.5))*TerrainEdits.COLUMN_METRES
	return dir_of(middle-Vector2(feet.x,feet.z))

## The bottom of a cell `thickness` steps thick placed on this face: on a top
## or beside a side face at the air cell, under a ceiling hanging from it.
func place_bottom(thickness: int) -> int:
	return air_bottom-thickness if face==Face.DOWN else air_bottom

## A short key of what the anchor names (tests and their messages; the
## frame's own checks compare `same`).
func key() -> String:
	return "%s|%d|%d|%s|%s|%s|%d" % [column,face,side,band,owner,air_column,air_bottom]

## True when `other` names the same face as this one (field by field, no key
## built: the preview and the hold ask it every frame).
func same(other: FaceAnchor) -> bool:
	if other==self: return true
	return other!=null and column==other.column and face==other.face and side==other.side and band==other.band and owner==other.owner \
		and piece==other.piece and plate==other.plate and air_column==other.air_column and air_bottom==other.air_bottom

## True when `a` and `b` name the same face or are both none.
static func alike(a: FaceAnchor, b: FaceAnchor) -> bool:
	return b==null if a==null else a.same(b)

## A natural wall's rock and open side (2026-10-27): the wall lies anywhere
## inside its columns and the contour's smoothing may draw it up to a column
## off its stored step, so the rock is a column round the hit's (its 3 x 3 or
## the one two behind it) that holds the hit with air beside it toward the
## ray at the band; a slanted wall may cut a rock column's corner, its air
## cell then lies diagonally before it. Of several, the one nearest the hit
## with its open side turned most like the face wins. A column whose run
## holds the hit comes first, then one within the contour's slack. False
## when none fits.
func _wall(space: BuildSpace, step_in: int, hit_step: int, across: Vector2) -> bool:
	var home := column
	var major := dir_of(across)
	var facing := across.normalized()
	var spots := AROUND.duplicate()
	spots.append(-StructureLayer.DIRS[major]*2)
	for strict: bool in [true,false]:
		var best := INF
		var chosen := Vector2i.ZERO
		var chosen_front := Vector2i.ZERO
		var chosen_run := NO_RUN
		for offset: Vector2i in spots:
			var rock := home+offset
			var run := _rock(space,rock,major,step_in,hit_step,strict)
			if run==NO_RUN: continue
			var near := _distance(Vector2(point.x,point.z),rock)
			if near>=best: continue
			for front: Vector2i in AROUND:
				var align := Vector2(front).normalized().dot(facing) if front!=Vector2i.ZERO else 0.0
				if align<=0.0: continue
				var score := near+ALIGN_WEIGHT*(1.0-align)
				if score>=best or _diagonal_open(space,run,step_in,front,facing) or not _side(space,run,step_in,front): continue
				best = score
				chosen = rock
				chosen_front = front
				chosen_run = run
		if chosen_run!=NO_RUN:
			column = chosen
			side = dir_of(Vector2(chosen_front))
			_side(space,chosen_run,step_in,chosen_front)
			return true
	column = home
	return false

## True for a diagonal `front` one of whose two sides toward the ray
## (`facing`) is open at the band: then that side is the face. A diagonal air
## cell counts only where the rock closes them (a slanted wall cutting the
## column's corner), so the block placed there touches rock face to face and
## is held (the sweep of 2026-10-27 found diagonal cells chosen beside an
## open side: refused as unsupported, the ghost apart from the outlined cell).
func _diagonal_open(space: BuildSpace, run: Vector2i, step_in: int, front: Vector2i, facing: Vector2) -> bool:
	if front.x==0 or front.y==0: return false
	for side_front: Vector2i in [Vector2i(front.x,0),Vector2i(0,front.y)]:
		if Vector2(side_front).dot(facing)>0.0 and _side(space,run,step_in,side_front): return true
	return false

## A ground hit on a column's edge whose own column has no run near it (a
## top drawn to the column's border, found by the look sweep 2026-10-27: the
## hit read as the lower column beside it, so it named nothing): the run of
## a column round it whose square the hit touches, that column then the
## anchor's; NO_RUN where none fits.
func _edge_run(space: BuildSpace, step_in: int, hit_step: int) -> Vector2i:
	var home := column
	for offset: Vector2i in AROUND:
		if offset==Vector2i.ZERO or _distance(Vector2(point.x,point.z),home+offset)>RiftTool.AIM_INSET: continue
		column = home+offset
		var run := _run(space,step_in,hit_step)
		if run!=NO_RUN: return run
	column = home
	return NO_RUN

## The distance (m, x and z) from `at` to the square of `column`.
static func _distance(at: Vector2, of: Vector2i) -> float:
	var low := Vector2(of)*TerrainEdits.COLUMN_METRES
	var high := low+Vector2.ONE*TerrainEdits.COLUMN_METRES
	return at.distance_to(at.clamp(low,high))

## Takes the column (this one, the one `front` before it or behind it) whose
## top lies nearest the hit; this one when none lies within the slack.
func _nearest_top(space: BuildSpace, step_in: int, hit_step: int, front: Vector2i) -> void:
	var home := column
	var best := home
	var miss := CONTOUR_SLACK+1
	for candidate: Vector2i in [home,home+front,home-front]:
		column = candidate
		var run := _run(space,step_in,hit_step)
		if run!=NO_RUN and absi(run.y-hit_step)<miss:
			miss = absi(run.y-hit_step)
			best = candidate
	column = best

## Takes `rock` as the wall's column facing `toward`: its run that holds the
## hit (`strict`) or lies within the contour's slack, else NO_RUN.
func _rock(space: BuildSpace, rock: Vector2i, toward: int, step_in: int, hit_step: int, strict: bool) -> Vector2i:
	column = rock
	side = toward
	var run := _run(space,step_in,hit_step)
	if strict and (step_in<run.x or step_in>=run.y): return NO_RUN
	return run

## A side face's air cell (the column `front` away) and band on `run` at
## step `at`: the band counted up from the floor on its air side. True when
## that cell is air.
func _side(space: BuildSpace, run: Vector2i, at_step: int, front: Vector2i) -> bool:
	air_column = column+front
	var at := clampi(at_step,run.x,run.y-1)
	var bottom := mini(maxi(run.x,space.floor_below(air_column,at+1)),at)
	var low := bottom+BAND*floori(float(at-bottom)/BAND)
	low = maxi(bottom,mini(run.y-BAND,low))
	band = Vector2i(low,mini(low+BAND,run.y))
	air_bottom = low
	return space.air(air_column,low,low+1)

## Whether a plate holding step `at` of the column carries a block shape (a
## stair step's riser, a slope), read before the face is known.
func _shaped(space: BuildSpace, at: int) -> bool:
	if owner!=PLATE: return false
	for bottom: int in space.plate_levels(column):
		var value := space.plate(column,bottom)
		if at>=bottom and at<bottom+value.y: return StructureLayer.shape_of(value)!=StructureLayer.SHAPE_NONE
	return false

## The run of the column the face belongs to, by its owner: a piece's span,
## a plate's steps, a ground run; NO_RUN where none matches.
func _run(space: BuildSpace, step_in: int, hit_step: int) -> Vector2i:
	match owner:
		PIECE:
			for offset: Vector2i in [Vector2i.ZERO,Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]:
				for value: Dictionary in space.pieces_at(column+offset):
					if not StructureLayer.KINDS.has(value.kind): continue
					var span := StructureLayer.piece_span(value,column+offset)
					if step_in>=span.x and step_in<maxi(span.y,span.x+1):
						piece = str(value.id)
						column += offset
						return Vector2i(span.x,maxi(span.y,span.x+1))
			return NO_RUN
		PLATE:
			for bottom: int in space.plate_levels(column):
				var value := space.plate(column,bottom)
				if step_in>=bottom and step_in<bottom+value.y:
					plate = Vector3i(column.x,bottom,column.y)
					return Vector2i(bottom,bottom+value.y)
			return NO_RUN
	var best := NO_RUN
	var miss := CONTOUR_SLACK+1
	for run: Vector2i in space.ground_runs(column):
		var off := 0
		match face:
			Face.UP: off = absi(run.y-hit_step) if step_in<run.x or step_in>=run.y else 0
			Face.DOWN: off = absi(run.x-hit_step) if step_in<run.x or step_in>=run.y else 0
			_: off = maxi(run.x-step_in,step_in-(run.y-1)) if step_in<run.x or step_in>=run.y else 0
		if off<miss:
			miss = off
			best = run
	return best
