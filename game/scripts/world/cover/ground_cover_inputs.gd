class_name GroundCoverInputs
extends RefCounted
## What a quadrant's cover is built from that a neighbour chunk's arrival can
## change, and its signature (2026-10-10). Everything else GroundCover.build
## reads is the world's own data, whose changes queue their quadrants
## themselves. While the signature stays equal, a rebuild for a neighbour's
## sake would build the same cover, so GroundCoverField skips it.
##
## Whatever the build reads through the resident chunks belongs in here: a
## read that is left out keeps a border quadrant as it was built before its
## neighbour came (found by review, 2026-10-11: the pools and the bare bands
## were missing).

## The inputs of the quadrant at `origin`:
##   * grid: the height grid (GroundCover.heights), GRID_PAD metres past the
##     quadrant, so samples near its edge (a layer's taper and normals) read
##     real ground and both neighbours compute the same shared edge;
##   * near: the props near it (GroundCoverProps.props_near);
##   * paving: it keeps tufts, rims and layers off its whole footprint; a
##     layer ends one grid step outside it, so its stepped edge lies on the
##     ground (GRID_PAD covers the layer's padded grid plus that step);
##   * cells: its own 2 m ground cells (covered set, tint), which no
##     neighbour changes, read once here for the build;
##   * pools: the ponds and puddles that reach into it or lie in a tuft's
##     view, of every resident chunk that close;
##   * bare_cells: its cells' bare ground, whose edge band reads the levels of
##     the cells round each cell, across the chunk's border.
## `grid`: the height grid when the caller read it already (GroundCoverQueue
## reads it a band of rows per job).
static func read(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float, grid: Dictionary = {}) -> Dictionary:
	var from := origin-Vector2.ONE*GroundCover.GRID_PAD
	var span := size+2.0*GroundCover.GRID_PAD
	var cells := GroundCover._ground_cells(world,origin,size)
	var view := 0.0
	for cell: Variant in cells:
		if cell!=null: view = maxf(view,GroundCover.cover_height(cell[0])*GroundCoverClear.POOL_VIEW)
	return {"grid":grid if not grid.is_empty() else GroundCover.heights(world,body,origin,size),"near":GroundCoverProps.props_near(world,origin,size),
		"paving":GroundCoverProps.paving(world.get_tree(),body,from,span),"cells":cells,
		"pools":GroundCoverClear.pools_near(world,origin,size,view),"bare_cells":GroundCoverClear.bare_cells(world,origin,size)}

## A hash of `inputs` (of a quadrant of `size` m). Only a layer reads the
## grid's padded rim (and, through the columns it tapers to, the cells past
## the quadrant: they come with the rim's ground); tufts root inside the
## quadrant on its own nodes (GroundCover.height_in), so without a layer the
## rim is left out (it changes with every neighbour that arrives).
static func signature(size: float, inputs: Dictionary) -> int:
	var grid: PackedFloat32Array = inputs.grid.heights
	var layered := false
	for cell: Variant in inputs.cells:
		if cell!=null and GroundCover.has_layer(cell[0]): layered = true
	var ground := grid
	if not layered:
		var nodes: int = inputs.grid.nodes
		var inner := GroundCover.inner_nodes(size)
		ground = PackedFloat32Array()
		for row in range(inner.x,inner.x+inner.y): ground.append_array(grid.slice(row*nodes+inner.x,row*nodes+inner.x+inner.y))
	var props := PackedStringArray()
	for prop: Node3D in inputs.near: props.append("%s %s" % [prop.get_meta("prop_id"),prop.global_transform])
	props.sort()
	var paved := PackedStringArray()
	for solid: Array in inputs.paving: paved.append(str(solid[0]))
	paved.sort()
	var pools := PackedStringArray()
	for pool: Dictionary in inputs.pools: pools.append(str(pool))
	pools.sort()
	return hash([ground.to_byte_array(),props,paved,pools,str(inputs.bare_cells)])
