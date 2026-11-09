class_name GroundCoverLayer
extends RefCounted
## A continuous ground layer per chunk quadrant (a style with "layer": snow,
## desert sand; user 2026-09-29: natural snow, not single humps). A grid
## mesh lifts the ground by the layer's depth: a base plus small hills from
## fractal value noise (fBm), thinning to nothing toward the layer's edge
## (other ground, water, edited columns, terrace edges), so it rests on the
## ground like drifted snow or sand. ground_layer.gdshader draws it with
## the prints of the trail's cells (GroundCoverTrail) in it. A style
## with tufts too (desert) roots them on the layer's surface (depth_at).
## Everything is a pure function of the world position, so neighbouring
## quadrants meet without a seam.

const SHADER := "res://scripts/world/cover/ground_layer.gdshader"
## Grid step (m).
const STEP := 0.25
## Depth: the style's "base_metres" plus hills of up to "hill_metres" whose
## largest scale is "hill_scale" (m); fBm octaves and the share each keeps
## of the one before.
const OCTAVES := 3
const PERSISTENCE := 0.5
const HILL_SALT := 71
## Hills rise from the base with this power of the noise (soft mounds,
## flat hollows).
const HILL_SHAPE := 1.6
## The layer thins over TAPER_STEPS grid steps inside its edge: the share
## of the vertex and its four neighbours that far away that carry the layer.
const TAPER_STEPS := 2
const TAPER_OFFSETS := [Vector2i.ZERO,Vector2i(TAPER_STEPS,0),Vector2i(-TAPER_STEPS,0),Vector2i(0,TAPER_STEPS),Vector2i(0,-TAPER_STEPS)]
## The surface grid reaches this many vertices past the quadrant on each
## side (the normals' central differences; depth_at relies on it).
const VERTEX_PAD := 1
## Whether a vertex carries the layer reads the grid squares round it: one
## more vertex past the taper's reach.
const SUPPORT_PAD := 1
## How far the padded grid reaches round the quadrant (m; the height grid,
## GroundCover.GRID_PAD, holds it).
const REACH := (TAPER_STEPS+VERTEX_PAD+SUPPORT_PAD)*STEP
## The mesh's node name after its set (the set's tufts carry the set's name).
const LAYER_NAME := "Layer"
## A fixed key light from the screen's upper left, a little in front.
const KEY_SCREEN := Vector2(-0.7,-0.5)
const KEY_UP := 1.4

## The layer's material (GroundCover.layer_material caches it per set).
static func material(texture_set: String, style: Dictionary, trail: GroundCoverTrail) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load(SHADER)
	result.set_shader_parameter("ground_tile",load(GroundCover.top_tile_path(texture_set)))
	result.set_shader_parameter("tile_metres",TerrainPresenter.TOP_TILE_METRES)
	result.set_shader_parameter("trail_cells",trail.cells)
	result.set_shader_parameter("trail_table",trail.table)
	result.set_shader_parameter("trail_tile",float(GroundCoverTrail.TILE))
	result.set_shader_parameter("trail_tiles",float(GroundCoverTrail.TILES))
	result.set_shader_parameter("trail_wrap_bias",float(GroundCoverTrail.WRAP_BIAS))
	result.set_shader_parameter("trail_rest",float(GroundCoverTrailCells.REST))
	result.set_shader_parameter("trail_units",GroundCoverTrailCells.UNITS_PER_METRE)
	result.set_shader_parameter("trail_pressed",float(GroundCoverTrailCells.Grain.PACKED<<GroundCoverTrailCells.GRAIN_SHIFT))
	result.set_shader_parameter("trail_states",float(GroundCoverTrailCells.STATES))
	var key := CardinalFacing.screen_to_world(KEY_SCREEN)+Vector3.UP*KEY_UP
	result.set_shader_parameter("key_dir",key.normalized())
	GroundCover.set_actor_parameters(result)
	for key_name: String in style.get("layer_shader",{}): result.set_shader_parameter(key_name,style.layer_shader[key_name])
	return result

## The layer's surface over one quadrant: `ground` its height grid
## (GroundCover.heights), `covered` the set of columns where this set's
## layer lies (as far as the height grid reaches), `blocked` (x, z, ground
## height) -> true where a structure stands or a prop's paving lies (no
## layer there at all: its depth is 0, so the layer runs down to the ground
## against the structure's side or the paving's rim; an invalid Callable
## when none is near, asked only where the layer could lie).
## The layer lies only on ground that holds it (2026-10-23: it floated over
## dug columns): a grid square holds it on a covered column with ground at
## its four corners, a vertex carries it only where all four squares round
## it hold it (and nothing blocks it), and its depth tapers inside, to none
## at the last such vertex. A dug or raised column, water, a pool or a
## terrace edge so cuts the layer out (every corner of a square over it is
## bare, so build draws no triangle there), and the edge's heights come
## from the covered columns' own nodes (GroundCover.height_at's support),
## not from the hole's floor beside them.
## The grid is padded by TAPER_STEPS (the taper reads the layer mask there),
## one vertex for the mask's squares and one for the normals' central
## differences, so neighbouring quadrants compute the same shared edge.
## {origin, count, span, heights, depths} over the grid padded by one
## vertex, null when no layer lies there.
static func surface(style: Dictionary, origin: Vector2, size: float, ground: Dictionary, covered: Dictionary, blocked: Callable) -> Variant:
	var base := float(style.base_metres)
	var hills := float(style.hill_metres)
	var scale := float(style.hill_scale)
	var count := int(size/STEP)+1
	var pad := TAPER_STEPS+VERTEX_PAD+SUPPORT_PAD
	assert(GroundCover.GRID_PAD>=REACH+GroundCover.GRID_STEP*0.5,"the height grid holds the layer's padded grid")
	var wide := count+2*pad
	var support := GroundCover.node_support(ground,func(column: Vector2i) -> bool: return covered.has(column))
	var ground_at := PackedFloat32Array()
	ground_at.resize(wide*wide)
	for j in range(wide):
		for i in range(wide): ground_at[j*wide+i] = GroundCover.height_at(ground,origin.x+(i-pad)*STEP,origin.y+(j-pad)*STEP,support)
	# The squares that hold the layer.
	var squares := wide-1
	var holds := PackedByteArray()
	holds.resize(squares*squares)
	for j in range(squares):
		for i in range(squares):
			var at := j*wide+i
			var whole := not (is_nan(ground_at[at]) or is_nan(ground_at[at+1]) or is_nan(ground_at[at+wide]) or is_nan(ground_at[at+wide+1]))
			holds[j*squares+i] = 1 if whole and covered.has(TerrainEdits.column_at(origin.x+(i-pad+0.5)*STEP,origin.y+(j-pad+0.5)*STEP)) else 0
	# The vertices that carry it (the outermost ring stays bare).
	var mask := PackedByteArray()
	mask.resize(wide*wide)
	mask.fill(0)
	for j in range(1,wide-1):
		for i in range(1,wide-1):
			var square := (j-1)*squares+i-1
			if holds[square]==0 or holds[square+1]==0 or holds[square+squares]==0 or holds[square+squares+1]==0: continue
			if blocked.is_valid() and bool(blocked.call(origin.x+(i-pad)*STEP,origin.y+(j-pad)*STEP,ground_at[j*wide+i])): continue
			mask[j*wide+i] = 1
	# Depth on the grid padded by VERTEX_PAD (normals).
	var span := count+2*VERTEX_PAD
	var hill_noise := _fbm_grid(origin-Vector2.ONE*STEP*VERTEX_PAD,span,scale)
	var heights := PackedFloat32Array()
	var depths := PackedFloat32Array()
	var any := false
	for j in range(-VERTEX_PAD,count+VERTEX_PAD):
		for i in range(-VERTEX_PAD,count+VERTEX_PAD):
			var at := (j+pad)*wide+i+pad
			heights.append(ground_at[at])
			var depth := 0.0
			if mask[at]==1:
				var hits := 0
				for step: Vector2i in TAPER_OFFSETS: hits += mask[at+step.y*wide+step.x]
				depth = float(hits)/TAPER_OFFSETS.size()*(base+hills*pow(hill_noise[(j+VERTEX_PAD)*span+i+VERTEX_PAD],HILL_SHAPE))
			depths.append(depth)
			any = any or depth>0.0
	if not any: return null
	return {"origin":origin,"count":count,"span":span,"heights":heights,"depths":depths}

## The layer's depth (m) at world (x, z) inside its quadrant (bilinear).
static func depth_at(layer: Dictionary, x: float, z: float) -> float:
	var span: int = layer.span
	var depths: PackedFloat32Array = layer.depths
	var fx := (x-(layer.origin as Vector2).x)/STEP+VERTEX_PAD
	var fz := (z-(layer.origin as Vector2).y)/STEP+VERTEX_PAD
	var i := clampi(floori(fx),0,span-2)
	var j := clampi(floori(fz),0,span-2)
	var tx := clampf(fx-i,0.0,1.0)
	var tz := clampf(fz-j,0.0,1.0)
	var at := j*span+i
	return lerpf(lerpf(depths[at],depths[at+1],tx),lerpf(depths[at+span],depths[at+span+1],tx),tz)

## The layer's surface height at world (x, z) inside its quadrant: its
## ground plus depth (bilinear), `ground` plus depth_at where a corner has
## no ground (a tuft rooted on the layer stands on what build draws).
static func top_at(layer: Dictionary, x: float, z: float, ground: float) -> float:
	var span: int = layer.span
	var heights: PackedFloat32Array = layer.heights
	var depths: PackedFloat32Array = layer.depths
	var fx := (x-(layer.origin as Vector2).x)/STEP+VERTEX_PAD
	var fz := (z-(layer.origin as Vector2).y)/STEP+VERTEX_PAD
	var i := clampi(floori(fx),0,span-2)
	var j := clampi(floori(fz),0,span-2)
	var tx := clampf(fx-i,0.0,1.0)
	var tz := clampf(fz-j,0.0,1.0)
	var at := j*span+i
	for corner: int in [at,at+1,at+span,at+span+1]:
		if is_nan(heights[corner]): return ground+depth_at(layer,x,z)
	return lerpf(lerpf(heights[at]+depths[at],heights[at+1]+depths[at+1],tx),lerpf(heights[at+span]+depths[at+span],heights[at+span+1]+depths[at+span+1],tx),tz)

## The layer's mesh from its `layer` surface over a quadrant of `size` m
## (chunk space, `offset` the chunk body's position), shaded by the props'
## baked contact shadows (GroundCoverProps buckets of the quadrant); null
## when no triangle carries the layer.
static func build(texture_set: String, layer: Dictionary, size: float, offset: Vector3, buckets: Array) -> MeshInstance3D:
	var made := mesh_arrays(layer,size,offset,buckets)
	return null if made.is_empty() else mesh_node(texture_set,made)

## The arrays of the layer's mesh (build): plain data from the surface and
## the buckets, so a worker makes them (GroundCoverBuild.grow, 2026-10-27:
## up to 1.7 ms of a quadrant's finish on the main thread); empty when no
## triangle carries the layer.
static func mesh_arrays(layer: Dictionary, size: float, offset: Vector3, buckets: Array) -> Array:
	var origin: Vector2 = layer.origin
	var count: int = layer.count
	var span: int = layer.span
	var heights: PackedFloat32Array = layer.heights
	var depths: PackedFloat32Array = layer.depths
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var index_of := PackedInt32Array()
	index_of.resize(count*count)
	for k in range(count*count):
		index_of[k] = -1
		var at := (k/count+VERTEX_PAD)*span+k%count+VERTEX_PAD
		if is_nan(heights[at]): continue
		var local := Vector3(origin.x+(k%count)*STEP-offset.x,heights[at]+depths[at]-offset.y,origin.y+(k/count)*STEP-offset.z)
		index_of[k] = vertices.size()
		vertices.append(local)
		uvs.append(Vector2(depths[at],0.0))
		var bucket: Array = buckets[GroundCoverProps.bucket_of(origin,size,local.x+offset.x,local.z+offset.z)]
		var baked := GroundCoverProps.contact_shade(bucket[2],Vector3(local.x,heights[at]-offset.y,local.z))
		colours.append(Color(baked,baked,baked,1.0))
		normals.append(_normal(heights,depths,span,at))
	for j in range(count-1):
		for i in range(count-1):
			var a := index_of[j*count+i]
			var b := index_of[j*count+i+1]
			var c := index_of[(j+1)*count+i]
			var d := index_of[(j+1)*count+i+1]
			if a<0 or b<0 or c<0 or d<0: continue
			# Depth is kept in UV.x: no triangle where all four corners are bare.
			if uvs[a].x+uvs[b].x+uvs[c].x+uvs[d].x<=0.0: continue
			indices.append_array([a,b,c,b,d,c])
	if indices.is_empty(): return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays

## The layer's node from its mesh arrays (mesh_arrays; the main thread: the
## mesh goes to the renderer).
static func mesh_node(texture_set: String, arrays: Array) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node := MeshInstance3D.new()
	node.name = texture_set+LAYER_NAME
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## Smooth normal of the layer's surface at padded grid index `at` (central
## differences over the padded grid; a missing neighbour counts as level).
static func _normal(heights: PackedFloat32Array, depths: PackedFloat32Array, span: int, at: int) -> Vector3:
	var here := heights[at]+depths[at]
	var dx := (_top(heights,depths,at+1,here)-_top(heights,depths,at-1,here))/(2.0*STEP)
	var dz := (_top(heights,depths,at+span,here)-_top(heights,depths,at-span,here))/(2.0*STEP)
	return Vector3(-dx,1.0,-dz).normalized()

## The layer's surface height at padded index `at`, `fallback` without
## ground there.
static func _top(heights: PackedFloat32Array, depths: PackedFloat32Array, at: int, fallback: float) -> float:
	return fallback if is_nan(heights[at]) else heights[at]+depths[at]

## Fractal value noise in [0, 1) on a `span` x `span` grid of STEP from
## `from`: OCTAVES octaves from `metres` down, each the value noise of
## GroundCover._noise (same lattice hash and smoothstep), its lattice values
## computed once per octave.
static func _fbm_grid(from: Vector2, span: int, metres: float) -> PackedFloat32Array:
	var total := PackedFloat32Array()
	total.resize(span*span)
	total.fill(0.0)
	var weight := 1.0
	var sum := 0.0
	var cell := metres
	for octave in range(OCTAVES):
		var salt := HILL_SALT+octave
		var low := Vector2i(floori(from.x/cell),floori(from.y/cell))
		var reach := floori((from.x+(span-1)*STEP)/cell)-low.x+2
		var reach_z := floori((from.y+(span-1)*STEP)/cell)-low.y+2
		var lattice := PackedFloat32Array()
		lattice.resize(reach*reach_z)
		for lz in range(reach_z):
			for lx in range(reach): lattice[lz*reach+lx] = GroundCover._hash(low.x+lx,low.y+lz,salt)
		for j in range(span):
			var fz := (from.y+j*STEP)/cell
			var iz := floori(fz)
			var tz := fz-iz
			tz = tz*tz*(3.0-2.0*tz)
			var row := (iz-low.y)*reach
			for i in range(span):
				var fx := (from.x+i*STEP)/cell
				var ix := floori(fx)
				var tx := fx-ix
				tx = tx*tx*(3.0-2.0*tx)
				var at := row+ix-low.x
				var top := lerpf(lattice[at],lattice[at+1],tx)
				var bottom := lerpf(lattice[at+reach],lattice[at+reach+1],tx)
				total[j*span+i] += weight*lerpf(top,bottom,tz)
		sum += weight
		weight *= PERSISTENCE
		cell *= 0.5
	for k in range(total.size()): total[k] /= sum
	return total
