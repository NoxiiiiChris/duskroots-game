class_name BuildSpace
extends RefCounted
## The one occupancy query of building (A4.8 part 8, build-rework.md §2.6):
## what is solid on a 0.5 m column, in 0.25 m steps, as runs [bottom, top)
## from low to high (top exclusive, touching runs joined):
##   * the ground: the terrain from far below up to its top, with its hollow
##     spans (tunnels, niches) cut out: a span [floor, ceiling] is air from
##     `floor` up to `ceiling` (TerrainHollows);
##   * the plates (blocks are plates two steps thick, half blocks one);
##   * the solid pieces (doors, cores, chests ...; StructureLayer.KINDS).
## `runs` holds the ground and the plates (the surfaces pieces and strokes
## stand on), `solid` adds the solid pieces. It reads the world as it is, or,
## with overrides, the state a step would leave (WorldUndo checks the state
## it would bring back). Pure data, no scene: runs headless on a server.

const NO_CEILING := TerrainEdits.MAX_HEIGHT+1
const NO_FLOOR := TerrainEdits.MIN_HEIGHT-1

var layer: StructureLayer
var terrain: TerrainEditAuthority
## A cave world lies under rock everywhere (StructureAuthority.underground).
var underground := false
## Overrides of a prospective state: column -> height; column -> spans;
## column -> {bottom: Vector4i, or null when the plate is gone}; piece ids
## hidden; column -> pieces added there.
var _heights := {}
var _spans := {}
var _plates := {}
var _pieces_gone := {}
var _pieces_added := {}

static func of(source: StructureLayer, terrain_authority: TerrainEditAuthority) -> BuildSpace:
	if source==null or terrain_authority==null: return null
	var space := BuildSpace.new()
	space.layer = source
	space.terrain = terrain_authority
	return space

## A view of the same world without overrides yet (fill it with the
## override_* calls to read a prospective state).
func prospect() -> BuildSpace:
	var view := BuildSpace.of(layer,terrain)
	view.underground = underground
	return view

func override_height(column: Vector2i, top: int) -> void:
	_heights[column] = top

func override_spans(column: Vector2i, held: PackedInt32Array) -> void:
	_spans[column] = held

## `value` null: the plate at `bottom` is gone in this state.
func override_plate(column: Vector2i, bottom: int, value: Variant) -> void:
	if not _plates.has(column): _plates[column] = {}
	_plates[column][bottom] = value

## `value` empty: the piece is gone in this state; else it stands as given.
func override_piece(id: String, value: Dictionary) -> void:
	_pieces_gone[id] = true
	for column: Vector2i in _pieces_added:
		var kept: Array[Dictionary] = []
		for other: Dictionary in _pieces_added[column]:
			if str(other.id)!=id: kept.append(other)
		_pieces_added[column] = kept
	if value.is_empty(): return
	for column: Vector2i in StructureLayer.piece_footprint(value):
		if not _pieces_added.has(column):
			var none: Array[Dictionary] = []
			_pieces_added[column] = none
		(_pieces_added[column] as Array[Dictionary]).append(value)

# --- The stores, overrides first ------------------------------------------------

func height(column: Vector2i) -> int:
	return int(_heights[column]) if _heights.has(column) else terrain.height(column)

func spans(column: Vector2i) -> PackedInt32Array:
	return _spans[column] if _spans.has(column) else terrain.hollows.spans(column)

## Bottom steps of the plates on a column, low to high.
func plate_levels(column: Vector2i) -> Array[int]:
	var result: Array[int] = []
	var changed: Dictionary = _plates.get(column,{})
	for bottom: int in layer.plate_levels(column):
		if not changed.has(bottom): result.append(bottom)
	for bottom: int in changed:
		if changed[bottom]!=null: result.append(bottom)
	result.sort()
	return result

func plate(column: Vector2i, bottom: int) -> Vector4i:
	var changed: Dictionary = _plates.get(column,{})
	if changed.has(bottom) and changed[bottom]!=null: return changed[bottom]
	return layer.plate(column,bottom)

func pieces_at(column: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Dictionary in layer.pieces_at(column):
		if not _pieces_gone.has(str(value.id)): result.append(value)
	if _pieces_added.has(column): result.append_array(_pieces_added[column])
	return result

# --- Queries ------------------------------------------------------------------------

## The ground's solid runs: the terrain run with the hollow spans cut out.
func ground_runs(column: Vector2i) -> Array[Vector2i]:
	var top := height(column)
	var result: Array[Vector2i] = []
	var bottom := NO_FLOOR
	var held := spans(column)
	for i in range(0,held.size(),2):
		var air_floor := mini(held[i],top)
		if air_floor>bottom: result.append(Vector2i(bottom,air_floor))
		bottom = maxi(bottom,held[i+1])
	if top>bottom: result.append(Vector2i(bottom,top))
	return result

## The ground and the plates, joined: what strokes and pieces stand on.
func runs(column: Vector2i) -> Array[Vector2i]:
	var spans_in := ground_runs(column)
	for bottom: int in plate_levels(column): spans_in.append(Vector2i(bottom,bottom+plate(column,bottom).y))
	return _joined(spans_in)

## The runs and the solid pieces, joined: what a new block may not enter.
func solid(column: Vector2i) -> Array[Vector2i]:
	var spans_in := runs(column)
	for value: Dictionary in pieces_at(column):
		if StructureLayer.KINDS[value.kind].solid: spans_in.append(StructureLayer.piece_span(value,column))
	return _joined(spans_in)

## True when steps [low, high) of a column overlap the ground (its hollows
## are air): a piece or plate may not reach into it.
func in_ground(column: Vector2i, low: int, high: int) -> bool:
	for run: Vector2i in ground_runs(column):
		if low<run.y and high>run.x: return true
	return false

## The bottom of the lowest ground run reaching above step `at` (the rock
## over a hollow), `at` itself when `at` lies in the ground, or NO_CEILING.
func ground_ceiling(column: Vector2i, at: int) -> int:
	for run: Vector2i in ground_runs(column):
		if run.y>at: return maxi(run.x,at)
	return NO_CEILING

## True when steps [low, high) of a column touch nothing solid.
func air(column: Vector2i, low: int, high: int) -> bool:
	for run: Vector2i in solid(column):
		if low<run.y and high>run.x: return false
	return true

## What a stroke or piece on surface step `level` meets on a column (the
## answer StructureAuthority.surface gave from its runs, now with hollows):
## {top: the top of the run holding step level - 1, else of the highest run
## below `level`; gap: true in the second case; run; ceiling: the bottom of
## the next run above it (NO_CEILING if none); terrain: true when `top` is a
## surface of the ground itself (its top or a hollow's floor, no plate on)}.
func surface(column: Vector2i, level: int) -> Dictionary:
	var all := runs(column)
	var index := -1
	var gap := true
	for i in range(all.size()):
		if all[i].x<=level-1 and level-1<all[i].y:
			index = i
			gap = false
			break
		if all[i].y<level: index = i
	var run: Vector2i = all[maxi(index,0)]
	var above := all[index+1].x if index+1<all.size() else NO_CEILING
	return {"top":run.y,"gap":gap,"run":run,"ceiling":above,"terrain":_ground_top(column,run.y)}

## The top of the highest solid run ending at or below step `at` (the floor
## under it), or NO_FLOOR.
func floor_below(column: Vector2i, at: int) -> int:
	var result := NO_FLOOR
	for run: Vector2i in solid(column):
		if run.y<=at: result = run.y
	return result

## The bottom of the lowest solid run starting above step `at`, or NO_CEILING.
func ceiling_above(column: Vector2i, at: int) -> int:
	for run: Vector2i in solid(column):
		if run.x>at: return run.x
	return NO_CEILING

## True when the level ending at step `at` of a column lies under rock: in a
## cave world, or inside a hollow span (ground above it).
func under_rock(column: Vector2i, at: int) -> bool:
	return underground or in_hollow(column,at)

## True when the level ending at step `at` of a column lies inside one of its
## hollow spans (a tunnel, a niche), cave or not.
func in_hollow(column: Vector2i, at: int) -> bool:
	var held := spans(column)
	for i in range(0,held.size(),2):
		if at>held[i] and at<=held[i+1]: return true
	return false

func _ground_top(column: Vector2i, top: int) -> bool:
	for run: Vector2i in ground_runs(column):
		if run.y==top: return true
	return false

## True when one of `runs` is solid across step `at` (from it upward).
static func covers(runs: Array[Vector2i], at: int) -> bool:
	for run: Vector2i in runs:
		if run.x<=at and run.y>at: return true
	return false

## The steps from `from` upward where runs of both `a` and `b` are solid.
static func common(a: Array[Vector2i], b: Array[Vector2i], from: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for one: Vector2i in a:
		for other: Vector2i in b:
			var bottom := maxi(from,maxi(one.x,other.x))
			var top := mini(one.y,other.y)
			if top>bottom: result.append(Vector2i(bottom,top))
	return result

## The parts of the runs `a` that no run of `b` covers.
static func minus(a: Array[Vector2i], b: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for run: Vector2i in a:
		var parts: Array[Vector2i] = [run]
		for cover: Vector2i in b:
			var next: Array[Vector2i] = []
			for part: Vector2i in parts:
				if cover.y<=part.x or cover.x>=part.y:
					next.append(part)
					continue
				if cover.x>part.x: next.append(Vector2i(part.x,cover.x))
				if cover.y<part.y: next.append(Vector2i(cover.y,part.y))
			parts = next
		result.append_array(parts)
	return result

static func _joined(spans_in: Array[Vector2i]) -> Array[Vector2i]:
	spans_in.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x<b.x)
	var result: Array[Vector2i] = []
	for span: Vector2i in spans_in:
		if not result.is_empty() and span.x<=result[-1].y: result[-1] = Vector2i(result[-1].x,maxi(result[-1].y,span.y))
		else: result.append(span)
	return result
