class_name FrameReader
extends RefCounted
## Hands every shader of a creature sprite the frame the sprite shows, through
## the one texel reader (dr_frame_texel.gdshaderinc,
## SpriteAnimationSystem.read_frame; performance package 6s, 2026-10-16): a
## frame of its own, or a sheet's SheetFrame, which has no texture of its own.
## One per sprite, held by its owner. It follows the sprite's own signals
## (frame, animation, frames changed), so a kind needs no hook of its own
## whether it plays its clips or sets each pose; the shaders are handed a frame
## only when it changes.
##
## Fail-safe (shared by every kind): a material whose shader does not read
## through the reader is refused with a warning, never handed a frame it
## cannot show. SpriteSunShadow checks every creature sprite that shows a
## sheet's frame and heals one whose body was not handed it (its guard).

const READER_UNIFORM := "frame_reader"
const TEXEL_UNIFORM := "texel_size"

## Shader -> the names of its uniforms (read once per shader).
static var _uniforms := {}

var sprite: AnimatedSprite3D
var _materials: Array[ShaderMaterial] = []
## Material -> whether its shader also takes the texel size (a halo pass).
var _sized := {}
var _shown: Texture2D

## A reader of `on_sprite`'s frames; add the materials that show them.
static func attach(on_sprite: AnimatedSprite3D) -> FrameReader:
	var reader := FrameReader.new()
	reader.sprite = on_sprite
	on_sprite.frame_changed.connect(reader.refresh)
	on_sprite.animation_changed.connect(reader.refresh)
	on_sprite.sprite_frames_changed.connect(reader.refresh)
	reader.refresh()
	return reader

## Whether `shader` reads its frame through dr_frame_texel.gdshaderinc.
static func reads(shader: Shader) -> bool:
	return _uniform_names(shader).has(READER_UNIFORM)

## Whether `shader` declares the uniform `uniform_name`.
static func takes(shader: Shader, uniform_name: String) -> bool:
	return _uniform_names(shader).has(uniform_name)

static func _uniform_names(shader: Shader) -> PackedStringArray:
	if shader==null: return PackedStringArray()
	if not _uniforms.has(shader):
		var names := PackedStringArray()
		for entry: Dictionary in shader.get_shader_uniform_list(): names.append(str(entry.name))
		_uniforms[shader] = names
	return _uniforms[shader]

## `material` is handed every frame shown from now on (at once with the one
## shown now). False, with a warning, when its shader does not read through
## the reader.
func add(material: ShaderMaterial) -> bool:
	if material==null: return false
	if _materials.has(material): return true
	if not reads(material.shader):
		push_warning("FrameReader: the shader of a material of %s does not read through dr_frame_texel; it is not handed frames" % _sprite_name())
		return false
	_materials.append(material)
	_sized[material] = _uniform_names(material.shader).has(TEXEL_UNIFORM)
	_hand(material,_shown)
	return true

## Stops following the sprite and hands nothing more (a look released).
func detach() -> void:
	if is_instance_valid(sprite):
		for changed: Signal in [sprite.frame_changed,sprite.animation_changed,sprite.sprite_frames_changed]:
			if changed.is_connected(refresh): changed.disconnect(refresh)
	_materials.clear()
	_sized.clear()
	_shown = null

func remove(material: ShaderMaterial) -> void:
	_materials.erase(material)
	_sized.erase(material)

func has(material: ShaderMaterial) -> bool:
	return _materials.has(material)

## The frame the sprite shows now (null: none).
func shown() -> Texture2D:
	return _shown

## Hands the materials the sprite's frame when it is another than before.
func refresh() -> void:
	var texture := shown_by(sprite)
	if texture==_shown: return
	_shown = texture
	for material: ShaderMaterial in _materials: _hand(material,texture)

## The frame `of_sprite` shows (null: none).
static func shown_by(of_sprite: AnimatedSprite3D) -> Texture2D:
	if not is_instance_valid(of_sprite): return null
	var frames := of_sprite.sprite_frames
	if frames==null or not frames.has_animation(of_sprite.animation) or of_sprite.frame>=frames.get_frame_count(of_sprite.animation): return null
	return frames.get_frame_texture(of_sprite.animation,of_sprite.frame)

func _hand(material: ShaderMaterial, texture: Texture2D) -> void:
	if texture==null: return
	# A strip's cell is read in its strip's texels (read_frame), an atlas-less one not at all.
	var cell := texture as AtlasTexture
	if cell!=null and cell.atlas==null: return
	SpriteAnimationSystem.read_frame(material,texture)
	var texels: Texture2D = cell.atlas if cell!=null else texture
	if _sized.get(material,false): material.set_shader_parameter(TEXEL_UNIFORM,Vector2.ONE/texels.get_size())

func _sprite_name() -> String:
	return str(sprite.get_path()) if is_instance_valid(sprite) and sprite.is_inside_tree() else "a sprite"
