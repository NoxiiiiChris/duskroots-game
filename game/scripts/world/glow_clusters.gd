class_name GlowClusters
extends RefCounted
## Clusters of touching light-casting blocks (A4.8 part 8, the Dämmerstein,
## MaterialRegistry.LIGHT_CASTING): blocks of one material that stand stacked
## or side by side with overlapping steps are one cluster. A cluster is lit by
## one light over the steps the home's cut leaves drawn (StructureChunkBuild,
## user 2026-10-23) and is one light island over its whole blocks
## (StructureAuthority.light_islands, user 2026-10-24). Pure data over a
## chunk's plates ({Vector3i(x, bottom, z): Vector4i(material, thickness,
## group, flags)}, StructureLayer.plates_in): the blocks a cluster may take
## are `pending` (key -> its steps [x, y)) and indexed by step in `cells`
## (Vector3i(x, step, z) -> key), so a block finds its neighbours in a few
## lookups however tall its column is.

## A column's four neighbours, where a cluster grows sideways.
const SIDES: Array[Vector2i] = [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]
## The blocks a cluster takes its neighbours from per item of a chunk build's
## step (performance rule 7: no item grows a whole cluster at once).
const GROW_BLOCKS := 16

## A cluster that grows a few blocks at a time.
class Growth:
	extends RefCounted
	## The light-casting material it takes.
	var material := MaterialRegistry.NONE
	## Its blocks and their steps in the order they were taken; the first
	## `grown` have taken their neighbours.
	var blocks: Array[Vector3i] = []
	var spans: Array[Vector2i] = []
	var grown := 0
	## The sum of its blocks' column centres (columns) and its highest step.
	var centres := Vector2.ZERO
	var top := TerrainEdits.MIN_HEIGHT

	func done() -> bool:
		return grown>=blocks.size()

	## {"material": int, "middle": Vector2 (columns: its blocks' centres
	## averaged), "top": int (its highest step), "size": int (blocks)}.
	func result() -> Dictionary:
		return {"material":material,"middle":centres/float(blocks.size()),"top":top,"size":blocks.size()}

## True when the plate `value` casts light.
static func casts(value: Vector4i) -> bool:
	return MaterialRegistry.casts_light(MaterialRegistry.id_of(value.x))

## Notes the block at `key` over its steps [steps.x, steps.y) as one a
## cluster may take.
static func note(key: Vector3i, steps: Vector2i, pending: Dictionary, cells: Dictionary) -> void:
	pending[key] = steps
	for step in range(steps.x,steps.y): cells[Vector3i(key.x,step,key.z)] = key

## The cluster of `first`, a pending block, before it has grown.
static func start(first: Vector3i, plates: Dictionary, pending: Dictionary) -> Growth:
	var growth := Growth.new()
	growth.material = (plates[first] as Vector4i).x
	_take(growth,first,pending)
	return growth

## Lets up to `count` more of the cluster's blocks take their neighbours; true
## once the cluster is whole.
static func advance(growth: Growth, plates: Dictionary, pending: Dictionary, cells: Dictionary, count: int) -> bool:
	for _block in range(count):
		if growth.done(): break
		var at := growth.blocks[growth.grown]
		var steps := growth.spans[growth.grown]
		growth.grown += 1
		# Stacked blocks touch at a face: the step over its top, the one under
		# its bottom.
		_meet(growth,Vector3i(at.x,steps.y,at.z),plates,pending,cells)
		_meet(growth,Vector3i(at.x,steps.x-1,at.z),plates,pending,cells)
		# Side by side their steps overlap.
		for side: Vector2i in SIDES:
			for step in range(steps.x,steps.y): _meet(growth,Vector3i(at.x+side.x,step,at.z+side.y),plates,pending,cells)
	return growth.done()

## Every cluster of the light-casting blocks among `plates`, over their whole
## steps.
static func all(plates: Dictionary) -> Array[Dictionary]:
	var pending := {}
	var cells := {}
	for key: Vector3i in plates:
		var value: Vector4i = plates[key]
		if casts(value): note(key,Vector2i(key.y,key.y+value.y),pending,cells)
	var result: Array[Dictionary] = []
	for key: Vector3i in pending.keys():
		if not pending.has(key): continue
		var growth := start(key,plates,pending)
		while not advance(growth,plates,pending,cells,GROW_BLOCKS): pass
		result.append(growth.result())
	return result

static func _meet(growth: Growth, cell: Vector3i, plates: Dictionary, pending: Dictionary, cells: Dictionary) -> void:
	var other: Variant = cells.get(cell)
	if other==null or not pending.has(other) or (plates[other] as Vector4i).x!=growth.material: return
	_take(growth,other,pending)

static func _take(growth: Growth, key: Vector3i, pending: Dictionary) -> void:
	var steps: Vector2i = pending[key]
	pending.erase(key)
	growth.blocks.append(key)
	growth.spans.append(steps)
	growth.centres += Vector2(key.x+0.5,key.z+0.5)
	growth.top = maxi(growth.top,steps.y)
