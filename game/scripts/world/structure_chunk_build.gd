class_name StructureChunkBuild
extends RefCounted
## One structure chunk built in bounded steps through the world's jobs (A4.8
## part 8, build-rework.md §2.9, performance rule 7): its plates, its pieces,
## the cut's caps over its columns and its merged meshes' surfaces go one by
## one into a root outside the tree, each step until its slice of the frame
## is spent (one item at least), and the finished root comes in whole
## (StructurePresenter._swap): its visuals and its collision together. What
## it builds from is taken when it is asked for: an edit of the chunk asks
## for a new build, which discards this one.

## A step's slice of the frame (µs): a third of the jobs' budget in play
## (WorldJobs.FRAME_BUDGET_USEC), so the frame's other jobs still run.
const SLICE_USEC := WorldJobs.FRAME_BUDGET_USEC/3
## The node of a chunk's caps (StructurePresenter.recap swaps it alone).
const CAPS_NODE := "CutCaps"
## A chunk's root keeps the cut it was built to (its caps follow that cut).
const CUT_META := &"cut"

## Builds that swap in together, then `apply` (a new cut: its chunks and its
## shader globals change in one frame). A build holds its batch, the batch
## none of its builds.
class Batch:
	extends RefCounted
	## The chunks it rebuilds (a newer batch takes those of an open one over).
	var chunks: Array[Vector2i] = []
	## Its builds not finished yet.
	var pending := 0
	var apply := Callable()
	## False once it swapped in or a newer cut closed it.
	var open := true

enum Stage {PLATES, ROWS, PIECES, CAPS, SURFACES, DONE}

var view: StructurePresenter
var chunk: Vector2i
var key: String
var batch: Batch
## Finished, waiting for the rest of its batch.
var parked := false
## Held back until a door's swing has played (StructurePresenter._swung).
var held := false
## The chunk's new root, outside the tree until it swaps in.
var root: Node3D
var _body: StaticBody3D
var _solid: StaticBody3D
var _boxes := StructureBoxes.new()
var _rows := PlateLook.Pass.new()
## The plates' collision rows, taken once the plates are in.
var _row_order: Array = []
var _plates: Dictionary
var _order: Array
var _pieces: Array[Dictionary]
## The cut its caps follow and the columns they may stand on ([first, last]).
var _cut: Dictionary
var _span: Array[Vector2i]
var _cap_surfaces := {}
var _cap_memo := {}
## The surfaces left to commit: [true for the caps, material key].
var _commits: Array[Array] = []
var _mesh: ArrayMesh
var _caps: ArrayMesh
var _stage := Stage.PLATES
var _cursor := 0

static func create(owner: StructurePresenter, at: Vector2i, chunk_key: String, together: Batch) -> StructureChunkBuild:
	var build := StructureChunkBuild.new()
	build.view = owner
	build.chunk = at
	build.key = chunk_key
	build.batch = together
	var layer := owner.world.structures
	build._plates = layer.plates_in(at)
	build._order = build._plates.keys()
	build._pieces = layer.pieces_in(at)
	build._cut = owner.cutaway.cut
	build._span = StructureCutaway.cap_span(build._cut,at)
	build.root = StructurePresenter.new_root(at,chunk_key)
	build.root.set_meta(CUT_META,build._cut)
	# Plates are walked on (mobs through MobFooting); pieces also block mobs.
	build._body = _new_body(build.root,"Body",PhysicsLayers.STRUCTURES,at)
	build._solid = _new_body(build.root,"Pieces",PhysicsLayers.STRUCTURES|PhysicsLayers.PIECES,at)
	return build

static func _new_body(parent: Node3D, body_name: String, layer: int, at: Vector2i) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = layer
	body.collision_mask = 0
	body.set_meta("structure_chunk",at)
	parent.add_child(body)
	return body

## Builds items until `slice_usec` is spent (one at least); true once the
## root is complete.
func step(slice_usec: int) -> bool:
	var started := Time.get_ticks_usec()
	while _stage!=Stage.DONE:
		_advance()
		if Time.get_ticks_usec()-started>=slice_usec: break
	return _stage==Stage.DONE

## True once the root is complete.
func done() -> bool:
	return _stage==Stage.DONE

## True when the chunk holds nothing to draw or collide with.
func empty() -> bool:
	return _order.is_empty() and _pieces.is_empty() and _caps==null

## True once it has read the ground for caps of its own: a terrain swap
## since leaves them stale.
func read_caps() -> bool:
	return not _span.is_empty() and (_stage>Stage.CAPS or (_stage==Stage.CAPS and _cursor>0))

## One item of the stage it stands at: a plate, a row of the plates'
## collision, a piece, a row of caps, a surface; or the step to the next
## stage.
func _advance() -> void:
	var layer := view.world.structures
	match _stage:
		Stage.PLATES:
			if _cursor>=_order.size():
				_next(Stage.ROWS)
				_row_order = _rows.rows.keys()
				return
			var at: Vector3i = _order[_cursor]
			_cursor += 1
			if _plates.has(at): view.plate_look.plate(_rows,_boxes,_body,at,_plates[at],layer)
		Stage.ROWS:
			if _cursor>=_row_order.size():
				_next(Stage.PIECES)
				return
			PlateLook.collide_row(_rows,_body,_row_order[_cursor])
			_cursor += 1
		Stage.PIECES:
			if _cursor>=_pieces.size():
				_next(Stage.CAPS)
				return
			view.piece_view.build(root,_solid,_boxes,_pieces[_cursor],layer)
			_cursor += 1
		Stage.CAPS:
			if _span.is_empty() or _span[0].y+_cursor>_span[1].y:
				_begin_surfaces()
				return
			var z := _span[0].y+_cursor
			_cursor += 1
			var row := StructureCutaway.caps_in(_cut,view.world.builds.space,Vector2i(_span[0].x,z),Vector2i(_span[1].x,z),_cap_memo)
			StructureCutaway.draw_caps(row,_cut,view.world.authority,_cap_surfaces)
		Stage.SURFACES:
			if _cursor>=_commits.size():
				_attach()
				return
			var commit: Array = _commits[_cursor]
			_cursor += 1
			if commit[0]: StructureCutaway.commit_cap(_caps,_cap_surfaces,commit[1])
			else: _boxes.commit_into(_mesh,commit[1])

func _next(stage: Stage) -> void:
	_stage = stage
	_cursor = 0

func _begin_surfaces() -> void:
	_next(Stage.SURFACES)
	if not _boxes.surfaces.is_empty(): _mesh = ArrayMesh.new()
	if not _cap_surfaces.is_empty(): _caps = ArrayMesh.new()
	for name: String in _boxes.surfaces: _commits.append([false,name])
	for name: String in _cap_surfaces: _commits.append([true,name])

## The merged meshes join the root: the boxes' and the caps'.
func _attach() -> void:
	_next(Stage.DONE)
	for part: Array in [[_mesh,"Mesh"],[_caps,CAPS_NODE]]:
		if part[0]==null: continue
		var instance := MeshInstance3D.new()
		instance.name = part[1]
		instance.mesh = part[0]
		root.add_child(instance)
