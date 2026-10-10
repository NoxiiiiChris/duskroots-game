class_name GroundCoverInputs
extends RefCounted
## What a quadrant's cover is built from that a neighbour chunk's arrival can
## change, and its signature (2026-10-10). Everything else GroundCover.build
## reads is the world's own data, whose changes queue their quadrants
## themselves. While the signature stays equal, a rebuild for a neighbour's
## sake would build the same cover, so GroundCoverField skips it.

## The inputs of the quadrant at `origin`:
##   * grid: the heights, GRID_PAD metres past the quadrant, so samples near
##     its edge (a layer's taper and normals) read real ground and both
##     neighbours compute the same shared edge;
##   * near: the props near it (GroundCoverProps.props_near);
##   * paving: it keeps tufts, rims and layers off its whole footprint; a
##     layer ends one grid step outside it, so its stepped edge lies on the
##     ground (GRID_PAD covers the layer's padded grid plus that step).
static func read(world: GeneratedWorld, body: StaticBody3D, origin: Vector2, size: float) -> Dictionary:
	var from := origin-Vector2.ONE*GroundCover.GRID_PAD
	var span := size+2.0*GroundCover.GRID_PAD
	return {"grid":GroundCover.heights(world,body,from,span),"near":GroundCoverProps.props_near(world,origin,size),
		"paving":GroundCoverProps.paving(world.get_tree(),body,from,span)}

## A hash of `inputs`. Only a layer reads the grid's padded rim; tufts root
## inside the quadrant, so without a layer the rim is left out (it changes
## with every neighbour that arrives).
static func signature(world: GeneratedWorld, origin: Vector2, size: float, inputs: Dictionary) -> int:
	var grid: PackedFloat32Array = inputs.grid
	var layered := false
	for cell: Variant in GroundCover._ground_cells(world,origin,size):
		if cell!=null and GroundCover.has_layer(cell[0]): layered = true
	var ground := grid
	if not layered:
		var pad := int(GroundCover.GRID_PAD)
		var n := int(size)+2*pad+1
		ground = PackedFloat32Array()
		for row in range(pad,n-pad): ground.append_array(grid.slice(row*n+pad,row*n+n-pad))
	var props := PackedStringArray()
	for prop: Node3D in inputs.near: props.append("%s %s" % [prop.get_meta("prop_id"),prop.global_transform])
	props.sort()
	var paved := PackedStringArray()
	for solid: Array in inputs.paving: paved.append(str(solid[0]))
	paved.sort()
	return hash([ground.to_byte_array(),props,paved])
