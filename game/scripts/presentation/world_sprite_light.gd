class_name WorldSpriteLight
extends Node
## World-sprite lighting (user request 2026-09-26): every lit mob, animal or
## sprite prop is lit like the terrain it stands on (ground normal, see
## art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc). Never use
## SpriteBase3D.shaded for world sprites: its camera-facing normal catches almost
## no sun and leaves the sprite dark and grey next to the terrain.
##
## attach() puts the generic lit shader (or a creature shader that includes the
## same lighting) on the sprite and keeps its current frame in `frame_texture`.

const GENERIC_SHADER := preload("res://art/shaders/character/dr_character_world_sprite.gdshader")

var sprite: SpriteBase3D
var material: ShaderMaterial

static func attach(target: SpriteBase3D, shader: Shader = GENERIC_SHADER) -> WorldSpriteLight:
	var light := WorldSpriteLight.new()
	light.name = "WorldSpriteLight"
	light.sprite = target
	light.material = ShaderMaterial.new()
	light.material.shader = shader
	target.shaded = false
	target.material_override = light.material
	target.add_child(light)
	light.sync()
	return light

func _process(_delta: float) -> void:
	sync()

func sync() -> void:
	if not is_instance_valid(sprite): return
	var texture: Texture2D = null
	if sprite is AnimatedSprite3D:
		var animated := sprite as AnimatedSprite3D
		if animated.sprite_frames!=null and animated.sprite_frames.has_animation(animated.animation):
			texture = animated.sprite_frames.get_frame_texture(animated.animation,animated.frame)
	elif sprite is Sprite3D:
		texture = (sprite as Sprite3D).texture
	if texture!=null:
		material.set_shader_parameter("frame_texture",texture)
	material.set_shader_parameter("modulate",sprite.modulate)

## True when a sprite material is lit like the ground (its shader, or an included
## file, applies DR_SPRITE_WORLD_NORMAL). Used by the regression tests.
static func lit_like_ground(material: Material) -> bool:
	var shader_material := material as ShaderMaterial
	if shader_material==null or shader_material.shader==null: return false
	var code := shader_material.shader.code
	return code.contains("DR_SPRITE_WORLD_NORMAL") and code.contains("dr_lighting_sprite_world.gdshaderinc")
