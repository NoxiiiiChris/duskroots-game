extends RefCounted
## Rift entrance mockup (A4.8 caves, review only, shared by the capture
## stages): a tear of rift energy projected onto a stage's terrain meshes
## (fixtures/rift_entrance_mock.gdshader as their overlay), its light and the
## crystal chips that hang over a broken-ground rift. A rift is
## {origin: Vector3, along: Vector3, normal: Vector3, size: Vector2 (half
## length, half width, m), seed: float}; `normal` is UP for a rift lying on
## the ground and the wall's normal for one on a cliff.

const SHADER_PATH := "res://tests/fixtures/rift_entrance_mock.gdshader"
## Rifts one overlay can draw (the shader's array size).
const MAX_RIFTS := 4
## Looks (the shader's `look`).
const LOOK_FLAT := 0
const LOOK_DEPTH := 1
const LOOK_BROKEN := 2
## The rift's light: this far off its surface, its range and its energy by
## day and by night.
const LIGHT_OUT := 0.7
const LIGHT_RANGE := 4.5
const LIGHT_DAY := 0.45
const LIGHT_NIGHT := 1.7
const LIGHT_COLOUR := Color("5ad8c8")
## Chips over a broken-ground rift: [share of the half length along the
## tear, height over the ground (m), radius (m)].
const CHIPS := [[-0.6,0.5,0.11],[-0.18,1.0,0.16],[0.22,0.45,0.09],[0.55,0.8,0.13],[0.02,0.3,0.07]]
const CHIP_TALL := 1.7

## Tone shares of the deep below an element's edge tone.
const DEEP_SHARE := 0.6
const ABYSS_SHARE := 0.28

## The overlay material that draws `rifts` in `look`, in the tones of
## `element` (RiftFx.STYLES; "": the teal base energy).
static func material(rifts: Array, look: int, element: String = "") -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = load(SHADER_PATH)
	var style := RiftFx.style(element)
	var core: Color = style.core
	var mid: Color = style.mid
	var edge: Color = style.edge
	result.set_shader_parameter("rim_color",core)
	result.set_shader_parameter("light_color",core.lerp(mid,0.5))
	result.set_shader_parameter("mid_color",mid)
	result.set_shader_parameter("low_color",mid.lerp(edge,0.5))
	result.set_shader_parameter("edge_color",edge)
	result.set_shader_parameter("deep_color",Color(edge.r*DEEP_SHARE,edge.g*DEEP_SHARE,edge.b*DEEP_SHARE))
	result.set_shader_parameter("abyss_color",Color(edge.r*ABYSS_SHARE,edge.g*ABYSS_SHARE,edge.b*ABYSS_SHARE))
	var origins := PackedVector3Array()
	var alongs := PackedVector3Array()
	var normals := PackedVector3Array()
	var sizes := PackedVector2Array()
	var seeds := PackedFloat32Array()
	for index in range(MAX_RIFTS):
		var rift: Dictionary = rifts[index] if index<rifts.size() else {"origin":Vector3.ZERO,"along":Vector3.RIGHT,"normal":Vector3.UP,"size":Vector2.ZERO,"seed":0.0}
		var normal: Vector3 = (rift.normal as Vector3).normalized()
		var along: Vector3 = rift.along
		origins.append(rift.origin)
		normals.append(normal)
		alongs.append((along-normal*along.dot(normal)).normalized())
		sizes.append(rift.size)
		seeds.append(float(rift.seed))
	result.set_shader_parameter("rift_count",mini(rifts.size(),MAX_RIFTS))
	result.set_shader_parameter("rift_origin",origins)
	result.set_shader_parameter("rift_along",alongs)
	result.set_shader_parameter("rift_normal",normals)
	result.set_shader_parameter("rift_size",sizes)
	result.set_shader_parameter("rift_seed",seeds)
	result.set_shader_parameter("look",look)
	return result

## Lays `overlay` over every mesh under `stage`.
static func cover(stage: Node, overlay: Material) -> void:
	for child: Node in stage.get_children():
		if child is MeshInstance3D: (child as MeshInstance3D).material_overlay = overlay

## One light per rift, in front of its surface.
static func lights(stage: Node3D, rifts: Array) -> Array:
	var result := []
	for rift: Dictionary in rifts:
		var light := OmniLight3D.new()
		light.light_color = LIGHT_COLOUR
		light.omni_range = LIGHT_RANGE
		light.shadow_enabled = false
		light.position = (rift.origin as Vector3)+(rift.normal as Vector3).normalized()*LIGHT_OUT
		stage.add_child(light)
		result.append(light)
	return result

static func set_night(lights_of: Array, night: float, element: String = "") -> void:
	for light: OmniLight3D in lights_of:
		light.light_energy = lerpf(LIGHT_DAY,LIGHT_NIGHT,night)
		light.light_color = RiftFx.style(element).mid

## Crystal chips of the base rift energy hanging over a lying rift.
static func chips(stage: Node3D, rift: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RiftChips"
	var look := ShaderMaterial.new()
	look.shader = RiftFx.FOCUS_SHADER
	var style := RiftFx.style("")
	for key: String in ["core","mid","edge"]: look.set_shader_parameter(key,style[key])
	var along: Vector3 = (rift.along as Vector3).normalized()
	for chip: Array in CHIPS:
		var shape := MeshInstance3D.new()
		shape.mesh = RiftFx.octahedron(float(chip[2]),float(chip[2])*CHIP_TALL)
		shape.material_override = look
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shape.position = (rift.origin as Vector3)+along*float(chip[0])*float((rift.size as Vector2).x)+Vector3.UP*float(chip[1])
		shape.rotation = Vector3(0.0,float(chip[0])*5.0,float(chip[1])*0.6)
		root.add_child(shape)
	stage.add_child(root)
	return root
