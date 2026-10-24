class_name GroundCoverZones
extends RefCounted
## How tall the standing cover grows where (W4 looks, 2026-10-23, under the
## user's review on captures, tests/capture_cover_looks.gd). A style's
## "meadow" lays zones of short, middling and high cover over the land from
## a low-frequency field with soft borders; its "transition" thins and
## lowers the cover toward what it gives way to: terrace edges and dug or
## raised columns (the height grid's gaps), rocks and trunks (the props'
## solids), ponds and the water model's water, and bare ground. Both give a
## lean that slides a tuft's pick along its kind's heights (lowest first)
## and decide its tall share and how many tufts grow. Pure functions of the
## world position and the quadrant's plan, so neighbouring quadrants agree.
##
## "meadow": {"metres": field scale, "low"/"high": the field values where
## the short zone ends and the high zone starts, "blend": the per-tuft
## jitter of the borders, "tall": [tall share in the short zone, in the
## high zone]}. "transition": {"metres": how far before what it gives way
## to the cover thins, "keep": the share of tufts still growing right at
## it, "toward": which of TOWARD it gives way to (all without it; the
## swamp's reeds grow to the water's edge, user 2026-09-29)}.

## The meadow field: value noise over "metres" plus a finer octave of this
## weight and scale.
const MEADOW_DETAIL := 0.3
const MEADOW_DETAIL_SCALE := 0.35
const MEADOW_SALT := 79
const MEADOW_DETAIL_SALT := 83
## Per-tuft hash salts: the meadow border's jitter, the thinning.
const BORDER_SALT := 89
const THIN_SALT := 97
## A tuft in a meadow picks among this share of its kind's variants, slid
## up the heights by the lean.
const PICK_WINDOW := 0.5
## What a transition can give way to: terrace edges and dug or raised
## columns, rocks and trunks, water, bare ground.
const TOWARD := ["edges","rocks","water","bare"]
## The open map: the distance (m) to what the cover gives way to, a
## chamfer distance on a raster of this cell.
const OPEN_CELL := 0.25
const DIAGONAL := 1.41421356

## The meadow's lean at (x, z) (0 the short zone ... 1 the high one, its
## borders blended by `jitter`, a tuft's hash in [0, 1)); -1 without one.
static func meadow(style: Dictionary, x: float, z: float, jitter: float, corners: Dictionary, details: Dictionary) -> float:
	if not style.has("meadow"): return -1.0
	var spec: Dictionary = style.meadow
	var metres := float(spec.metres)
	var field := (1.0-MEADOW_DETAIL)*GroundCover._noise(x,z,metres,MEADOW_SALT,corners)+MEADOW_DETAIL*GroundCover._noise(x,z,metres*MEADOW_DETAIL_SCALE,MEADOW_DETAIL_SALT,details)
	field += (jitter-0.5)*float(spec.blend)
	return clampf((field-float(spec.low))/maxf(float(spec.high)-float(spec.low),GroundCover.SUPPORT_EPSILON),0.0,1.0)

## A meadow's tall share at `lean`.
static func tall_share(style: Dictionary, lean: float) -> float:
	var tall: Array = style.meadow.tall
	return lerpf(float(tall[0]),float(tall[1]),lean)

## The variant of a kind with `count` variants a tuft picks (`pick` in
## [0, 1)): any without a lean (-1), else the PICK_WINDOW share slid up by
## it; `open` (open_at) lowers the pick toward what the cover gives way to.
static func pick_variant(count: int, pick: float, lean: float, open: float) -> int:
	var low := 0.0
	var high := 1.0
	if lean>=0.0:
		low = lean*(1.0-PICK_WINDOW)
		high = low+PICK_WINDOW
	return clampi(floori(lerpf(low,high,pick)*open*count),0,count-1)

## Whether a tuft `open` (open_at) from what the cover gives way to grows
## (`thin` its thinning hash in [0, 1)).
static func grows(style: Dictionary, open: float, thin: float) -> bool:
	if open>=1.0 or not style.has("transition"): return true
	return thin<lerpf(float(style.transition.keep),1.0,open)

## The open map of a quadrant for a style (GroundCoverBuild.plan): the
## distance (m) from every raster cell to the nearest ground its transition
## gives way to, out to its metres past the quadrant. {from, cells,
## distance}; empty without a transition.
static func open_map(plan: Dictionary, style: Dictionary) -> Dictionary:
	if not style.has("transition"): return {}
	var metres := float(style.transition.metres)
	var toward: Array = style.transition.get("toward",TOWARD)
	var origin: Vector2 = plan.origin
	var size: float = plan.size
	var offset: Vector3 = plan.offset
	var ground: Dictionary = plan.grid
	var support: PackedByteArray = plan.support
	var cells := ceili((size+2.0*metres)/OPEN_CELL)
	var from := origin-Vector2.ONE*metres
	# The props' solids sorted over the whole raster: a rock past the
	# quadrant thins the cover inside it too.
	var span := float(ceili(size+2.0*metres))
	var solids := GroundCoverProps.buckets(from-Vector2(offset.x,offset.z),span,plan.solids,[],[])
	var distance := PackedFloat32Array()
	distance.resize(cells*cells)
	for j in range(cells):
		for i in range(cells):
			var x := from.x+(i+0.5)*OPEN_CELL
			var z := from.y+(j+0.5)*OPEN_CELL
			var bucket: Array = solids[GroundCoverProps.bucket_of(from,span,x,z)]
			distance[j*cells+i] = 0.0 if _gives_way(plan,toward,origin,size,offset,ground,support,bucket[0],x,z) else INF
	_chamfer(distance,cells)
	return {"from":from,"cells":cells,"distance":distance}

## True where the cover gives way at (x, z), of `toward` (TOWARD): no
## ground or a steep one (a terrace edge, a dug or raised column: the
## height grid's gaps), a prop's solid (a rock, a trunk; `solids` those
## reaching its raster bucket), a pond or the water model's water, bare
## ground. Read from the quadrant's own nodes and
## cells only (GroundCover.height_in, _cell_at), as the tufts: the grid's
## rim changes with every neighbour that arrives and is no part of the
## signature (GroundCoverInputs), so an edge just past the quadrant thins
## only the neighbour's side.
static func _gives_way(plan: Dictionary, toward: Array, origin: Vector2, size: float, offset: Vector3, ground: Dictionary, support: PackedByteArray, solids: Array, x: float, z: float) -> bool:
	if toward.has("edges") and (is_nan(GroundCover.height_in(ground,origin,size,x,z,support)) or not _held(ground,support,origin,size,x,z)): return true
	if toward.has("water") and (GroundCoverClear.in_pool(plan.pools,x,z) or (plan.liquid as Dictionary).has(TerrainEdits.column_at(x,z))): return true
	if toward.has("rocks") and GroundCoverProps.inside_solid(solids,Vector3(x-offset.x,0.0,z-offset.z)): return true
	return toward.has("bare") and GroundCoverClear.bare(plan.natural,GroundCover._cell_at(plan.bare_cells,origin,size,x,z),x,z)

## Whether the column at (x, z) holds the cover (its node in `support`; an
## edited column does not, though the supported heights run over it), the
## quadrant's own nodes only (clamped, as height_in).
static func _held(ground: Dictionary, support: PackedByteArray, origin: Vector2, size: float, x: float, z: float) -> bool:
	var step: float = ground.step
	var first: Vector2 = ground.first
	var nodes: int = ground.nodes
	var half := step*0.5
	# A node is its column's centre: the column of (x, z) is the nearest one.
	var i := clampi(floori((clampf(x,origin.x+half,origin.x+size-half)-first.x)/step+0.5),0,nodes-1)
	var j := clampi(floori((clampf(z,origin.y+half,origin.y+size-half)-first.y)/step+0.5),0,nodes-1)
	return support[j*nodes+i]==1

## Two-pass chamfer distance (1 and DIAGONAL cells) in place, in metres.
static func _chamfer(distance: PackedFloat32Array, cells: int) -> void:
	var straight := OPEN_CELL
	var diagonal := OPEN_CELL*DIAGONAL
	for j in range(cells):
		for i in range(cells):
			var at := j*cells+i
			var best := distance[at]
			if i>0: best = minf(best,distance[at-1]+straight)
			if j>0:
				best = minf(best,distance[at-cells]+straight)
				if i>0: best = minf(best,distance[at-cells-1]+diagonal)
				if i<cells-1: best = minf(best,distance[at-cells+1]+diagonal)
			distance[at] = best
	for j in range(cells-1,-1,-1):
		for i in range(cells-1,-1,-1):
			var at := j*cells+i
			var best := distance[at]
			if i<cells-1: best = minf(best,distance[at+1]+straight)
			if j<cells-1:
				best = minf(best,distance[at+cells]+straight)
				if i<cells-1: best = minf(best,distance[at+cells+1]+diagonal)
				if i>0: best = minf(best,distance[at+cells-1]+diagonal)
			distance[at] = best

## How open (x, z) lies for a style: 0 at what the cover gives way to, 1
## from its transition's metres on (and without a transition or a map).
static func open_at(style: Dictionary, map: Dictionary, x: float, z: float) -> float:
	if map.is_empty() or not style.has("transition"): return 1.0
	var cells: int = map.cells
	var from: Vector2 = map.from
	var i := clampi(floori((x-from.x)/OPEN_CELL),0,cells-1)
	var j := clampi(floori((z-from.y)/OPEN_CELL),0,cells-1)
	return clampf(float((map.distance as PackedFloat32Array)[j*cells+i])/float(style.transition.metres),0.0,1.0)
