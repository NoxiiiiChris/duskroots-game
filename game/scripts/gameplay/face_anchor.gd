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
## rule, tools/ui_concepts/build_rework/stage.js). A face whose air side lies
## in its own column (a stair's riser, a slope) is that cell's top. The
## ground's collision follows contours, not the stored column top (Codex
## 2026-10-25): a ground hit takes the run of its column within
## CONTOUR_SLACK steps, else there is no anchor.

enum Face {UP, DOWN, SIDE}

const GROUND := "ground"
const PLATE := "plate"
const PIECE := "piece"
## A hit whose normal rises less than this is a side face (RiftToolDig's rule).
const WALL_NORMAL_Y := 0.7
## Steps a ground hit may lie off its column's run.
const CONTOUR_SLACK := 2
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
## The column's ground top (ground faces): a band reaching it is the top band.
var top := 0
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
	if hit_normal.y>WALL_NORMAL_Y or TerrainEdits.column_at(outside.x,outside.z)==anchor.column and hit_normal.y>=-WALL_NORMAL_Y: anchor.face = Face.UP
	elif hit_normal.y< -WALL_NORMAL_Y: anchor.face = Face.DOWN
	else:
		anchor.face = Face.SIDE
		anchor.side = dir_of(Vector2(hit_normal.x,hit_normal.z))
	var run := anchor._run(space,step_in,hit_step)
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
		Face.SIDE:
			anchor.air_column = anchor.column+StructureLayer.DIRS[anchor.side]
			var at := clampi(step_in,run.x,run.y-1)
			var bottom := mini(maxi(run.x,space.floor_below(anchor.air_column,at+1)),at)
			var low := bottom+BAND*floori(float(at-bottom)/BAND)
			low = maxi(bottom,mini(run.y-BAND,low))
			anchor.band = Vector2i(low,mini(low+BAND,run.y))
			anchor.air_bottom = low
	if anchor.owner==GROUND: anchor.top = space.height(anchor.column)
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

## True for a band of the ground's top (it lowers the column), false for one
## under the top (a niche, a hollow's floor or ceiling).
func top_band() -> bool:
	return owner==GROUND and face!=Face.DOWN and band.y>=top

## A short key of what the anchor names (previews rebuild on a change).
func key() -> String:
	return "%s|%d|%d|%s|%s|%s|%d" % [column,face,side,band,owner,air_column,air_bottom]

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
