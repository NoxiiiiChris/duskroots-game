class_name LightningRibbons
extends RefCounted
## Lightning strips as one mesh of indexed ribbons (ults, Documentation/plan/
## ults.md): the vertex layout of SpellLightning's ribbons for the rift
## lightning shader (UV.x along, UV.y signed metres across the middle, UV2
## the strip's kind and half width there, COLOR.a its brightness), built
## with two vertices per point and the arrays sized first and filled by
## index, for figures and bursts of thousands of points a beat. A strip
## turns across the view (camera-facing); a ring or a strip marked flat lies
## on the ground and turns across it (a glowing crack). Each point turns
## across the mean of its two pieces, so a ribbon has no gaps at its kinks.

## The strip key that lays it flat on the ground.
const FLAT := "flat"

## The strips (SpellLightning._strip dictionaries) relative to `origin`, seen
## along `facing`; `random` wavers the widths of strips that waver. Null when
## there is nothing to draw.
static func build(strips: Array, facing: Vector3, origin: Vector3, random: RandomNumberGenerator) -> ArrayMesh:
	var vertices := 0
	var indices := 0
	for strip: Dictionary in strips:
		var count := (strip.points as PackedVector3Array).size()
		if count<2: continue
		vertices += count*2
		indices += (count-1)*6
	if vertices==0: return null
	var positions := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var order := PackedInt32Array()
	positions.resize(vertices)
	colours.resize(vertices)
	uvs.resize(vertices)
	uv2s.resize(vertices)
	order.resize(indices)
	var v := 0
	var i := 0
	for strip: Dictionary in strips:
		var points: PackedVector3Array = strip.points
		var count := points.size()
		if count<2: continue
		var kind := float(strip.kind)
		var shade := Color(1.0,1.0,1.0,float(strip.bright))
		var wavers := bool(strip.wavers)
		var flat := int(strip.kind)==SpellLightning.Strip.RING or bool(strip.get(FLAT,false))
		var normal := Vector3.UP if flat else facing
		var first := v
		for index in range(count):
			var across := (points[mini(index+1,count-1)]-points[maxi(index-1,0)]).cross(normal)
			across = across.normalized() if across.length_squared()>0.0000001 else Vector3.UP
			var u := float(index)/float(count-1)
			var half := lerpf(float(strip.from),float(strip.to),u)*0.5
			if wavers: half *= 1.0+random.randf_range(-SpellLightning.WAVER,SpellLightning.WAVER)
			var at := points[index]-origin
			positions[v] = at-across*half
			positions[v+1] = at+across*half
			colours[v] = shade
			colours[v+1] = shade
			uvs[v] = Vector2(u,-half)
			uvs[v+1] = Vector2(u,half)
			uv2s[v] = Vector2(kind,half)
			uv2s[v+1] = Vector2(kind,half)
			v += 2
		for index in range(count-1):
			var a := first+index*2
			order[i] = a
			order[i+1] = a+2
			order[i+2] = a+3
			order[i+3] = a
			order[i+4] = a+3
			order[i+5] = a+1
			i += 6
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
