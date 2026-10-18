class_name WorldPieces
extends RefCounted
## A4.8 (user 2026-10-16: everything drawn in the world goes with the cave
## view and the Riss-Sog): the materials of small things standing in the
## world that had a StandardMaterial3D or a sprite's own material (a rift
## remnant's shards and rune, a cave find's shards, a prop's decal, nest and
## lying quad). They draw as before and go with the views as one piece at
## their node's place (dr_world_piece.gdshaderinc).

const UNSHADED := preload("res://art/shaders/world/dr_world_piece.gdshader")
const LIT := preload("res://art/shaders/world/dr_world_piece_lit.gdshader")
## A prop's ground pieces are lit like the ground: no specular gleam.
const GROUND_SPECULAR := 0.0

## A piece's material showing `texture` (white without one) in `tint`.
static func material(texture: Texture2D, lit: bool, tint: Color = Color.WHITE) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = LIT if lit else UNSHADED
	if texture!=null: made.set_shader_parameter(&"texture_albedo",texture)
	made.set_shader_parameter(&"albedo",tint)
	return made

## A prop's ground piece (decal, nest, lying quad): lit, without specular,
## `region` the part of its atlas it shows (uv offset, uv scale).
static func ground(texture: Texture2D, tint: Color = Color.WHITE, region := Rect2(0.0,0.0,1.0,1.0)) -> ShaderMaterial:
	var made := material(texture,true,tint)
	made.set_shader_parameter(&"specular",GROUND_SPECULAR)
	made.set_shader_parameter(&"uv1_offset",region.position)
	made.set_shader_parameter(&"uv1_scale",region.size)
	return made

## Draws `sprite` (a still texture, its alpha cut) as a world piece: its
## texture, modulate and billboard go to the material, which overrides the
## sprite's own (a Sprite3D hands its texture to its own material only).
static func dress(sprite: Sprite3D) -> void:
	var made := material(sprite.texture,sprite.shaded)
	made.set_shader_parameter(&"billboard",sprite.billboard==BaseMaterial3D.BILLBOARD_ENABLED)
	made.set_shader_parameter(&"vertex_colour",true)
	sprite.material_override = made
