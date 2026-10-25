class_name LightningRibbons
extends RefCounted
## Lightning strips as one mesh of indexed ribbons (ults, Documentation/plan/
## ults.md): the vertex layout of SpellLightning's ribbons for the rift
## lightning shader (UV.x along, UV.y signed metres across the middle, UV2
## the strip's kind and half width there, COLOR.a its brightness), built
## with two vertices per point. A strip turns across the view (camera-facing);
## a ring or a strip marked flat lies on the ground and turns across it (a
## glowing crack). Each point turns across the mean of its two pieces, so a
## ribbon has no gaps at its kinks.
##
## A Builder takes strips a few at a time (a figure's beat is built over the
## frames of the beat before it, FigureLightning) and makes the mesh at the
## end; `build` does it in one go.

## The strip key that lays it flat on the ground.
const FLAT := "flat"
## The strip key with its half widths, one a point (SpellLightning's look: a
## living width and a halo's reach, spells improvement package 3); without it
## the width runs from its start's to its end's, wavering when it wavers.
const HALVES := "halves"

## A mesh built up from strips added in parts, relative to `origin`, seen along `facing`.
class Builder extends RefCounted:
	var facing := Vector3.BACK
	var origin := Vector3.ZERO
	var random: RandomNumberGenerator
	var positions := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var order := PackedInt32Array()

	func _init(view: Vector3, at: Vector3, draws: RandomNumberGenerator) -> void:
		facing = view
		origin = at
		random = draws

	## Adds `strips` (SpellLightning._strip dictionaries; a strip that wavers
	## draws its widths from the builder's random). The arrays are written as
	## locals the builder lets go of meanwhile (a member's element written
	## costs about twice as much, a shared local copies itself first).
	func add(strips: Array) -> void:
		var vertices := positions.size()
		var indices := order.size()
		for strip: Dictionary in strips:
			var count := (strip.points as PackedVector3Array).size()
			if count<2: continue
			vertices += count*2
			indices += (count-1)*6
		if vertices==positions.size(): return
		var v := positions.size()
		var i := order.size()
		var at_positions := positions
		var at_colours := colours
		var at_uvs := uvs
		var at_uv2s := uv2s
		var at_order := order
		var view := facing
		var from := origin
		var draws := random
		positions = PackedVector3Array()
		colours = PackedColorArray()
		uvs = PackedVector2Array()
		uv2s = PackedVector2Array()
		order = PackedInt32Array()
		at_positions.resize(vertices)
		at_colours.resize(vertices)
		at_uvs.resize(vertices)
		at_uv2s.resize(vertices)
		at_order.resize(indices)
		for strip: Dictionary in strips:
			var points: PackedVector3Array = strip.points
			var count := points.size()
			if count<2: continue
			var kind := float(strip.kind)
			var shade := Color(1.0,1.0,1.0,float(strip.bright))
			var halves: PackedFloat32Array = strip.get(HALVES,PackedFloat32Array())
			var given := halves.size()==count
			var wavers := bool(strip.wavers) and not given
			var flat := int(strip.kind)==SpellLightning.Strip.RING or bool(strip.get(FLAT,false))
			var normal := Vector3.UP if flat else view
			var first := v
			for index in range(count):
				var across := (points[mini(index+1,count-1)]-points[maxi(index-1,0)]).cross(normal)
				across = across.normalized() if across.length_squared()>0.0000001 else Vector3.UP
				var u := float(index)/float(count-1)
				var half := halves[index] if given else lerpf(float(strip.from),float(strip.to),u)*0.5
				if wavers: half *= 1.0+draws.randf_range(-SpellLightning.WAVER,SpellLightning.WAVER)
				var at := points[index]-from
				at_positions[v] = at-across*half
				at_positions[v+1] = at+across*half
				at_colours[v] = shade
				at_colours[v+1] = shade
				at_uvs[v] = Vector2(u,-half)
				at_uvs[v+1] = Vector2(u,half)
				at_uv2s[v] = Vector2(kind,half)
				at_uv2s[v+1] = Vector2(kind,half)
				v += 2
			for index in range(count-1):
				var a := first+index*2
				at_order[i] = a
				at_order[i+1] = a+2
				at_order[i+2] = a+3
				at_order[i+3] = a
				at_order[i+4] = a+3
				at_order[i+5] = a+1
				i += 6
		positions = at_positions
		colours = at_colours
		uvs = at_uvs
		uv2s = at_uv2s
		order = at_order

	## The mesh of what was added (null when nothing was).
	func mesh() -> ArrayMesh:
		if positions.is_empty(): return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		arrays[Mesh.ARRAY_INDEX] = order
		var built := ArrayMesh.new()
		built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return built

## The strips relative to `origin`, seen along `facing`, in one go; `random`
## wavers the widths of strips that waver. Null when there is nothing to draw.
static func build(strips: Array, facing: Vector3, origin: Vector3, random: RandomNumberGenerator) -> ArrayMesh:
	var builder := Builder.new(facing,origin,random)
	builder.add(strips)
	return builder.mesh()
