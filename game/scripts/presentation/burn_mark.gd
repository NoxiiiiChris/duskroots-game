class_name BurnMark
extends MeshInstance3D
## A burn mark on the ground under an impact (ults, Documentation/plan/
## ults.md; user 2026-10-20: the Dragon-Storm chars the ground under its
## glowing cracks, the mark fades after seconds; presentation only, never
## saved). A box over the ground draws dr_fx_burn_mark, which chars the
## ground it finds in it from the depth texture (no Decal node in GL
## Compatibility); it holds for HOLD_SHARE of its time, then fades texel by
## texel and goes (user 2026-10-21: this dissolve stays beside the rule of no
## see-through dithering: nothing turns see-through). Its age runs in the
## world's time (an ult's slow motion slows it with the world).

const SHADER := preload("res://art/shaders/fx/dr_fx_burn_mark.gdshader")
## The box's height (m): how far above and below its ground it chars (a
## terrace step, never the land over a tunnel's roof).
const HEIGHT_M := 1.6
## The share of its time it holds before it fades.
const HOLD_SHARE := 0.6

var seconds := 1.0
var _age := 0.0
var _material := ShaderMaterial.new()

## A mark `radius` m round `ground` (world), going after `lasting` s, under `parent`.
static func at(parent: Node3D, ground: Vector3, radius: float, lasting: float) -> BurnMark:
	var mark := BurnMark.new()
	mark.name = "BurnMark"
	mark.seconds = maxf(lasting,0.01)
	mark.top_level = true
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mark.mesh = box
	mark._material.shader = SHADER
	mark._material.set_shader_parameter("texel",1.0/TerrainTexel.TEXELS)
	mark._material.set_shader_parameter("piece_foot",ground)
	mark.material_override = mark._material
	parent.add_child(mark)
	mark.global_transform = Transform3D(Basis.from_scale(Vector3(radius*2.0,HEIGHT_M,radius*2.0)),ground)
	return mark

func _process(delta: float) -> void:
	_age += delta
	var hold := seconds*HOLD_SHARE
	_material.set_shader_parameter("life",1.0-clampf((_age-hold)/maxf(seconds-hold,0.01),0.0,1.0))
	if _age>=seconds: queue_free()
