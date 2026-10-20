extends SceneTree
## FrameReader and the shadow twin's guard (performance package 6s,
## 2026-10-16), the shared way every creature's shaders are handed the frame
## its sprite shows:
##  - a material is handed the frame shown at once and every new one when the
##    sprite's frame, animation or frames change, whether it plays or is posed;
##    a halo pass also its texel size; a removed one no more;
##  - a material whose shader does not read through dr_frame_texel is refused;
##  - a sprite showing a sheet's frame whose body was not handed it is healed
##    by its shadow twin's guard (twin and body read through the reader), and
##    one whose body cannot read it is noted.
## Headless: Godot --headless --path game --script res://tests/test_frame_reader.gd

const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
const CANVAS := Vector2i(16,12)

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: "+message)
		print("FAIL: "+message)

func _texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_empty(CANVAS.x,CANVAS.y,false,Image.FORMAT_RGBA8))

## Two clips: "own" of two frames of their own, "sheet" of two cells of one page.
func _frames(page: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("own")
	frames.add_frame("own",_texture())
	frames.add_frame("own",_texture())
	frames.add_animation("sheet")
	frames.add_frame("sheet",SheetFrame.new(page,Rect2i(0,0,4,3),Vector2i(2,2),CANVAS))
	frames.add_frame("sheet",SheetFrame.new(page,Rect2i(4,0,5,3),Vector2i(6,1),CANVAS))
	return frames

func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

## Whether `material` was handed `shown` (SpriteAnimationSystem.read_frame).
static func _holds(material: ShaderMaterial, shown: Texture2D) -> bool:
	var sheet := shown as SheetFrame
	return material.get_shader_parameter("frame_reader")==true and material.get_shader_parameter("frame_texture")==(sheet.page if sheet!=null else shown) \
		and material.get_shader_parameter("frame_page_origin")==(sheet.region.position-sheet.at if sheet!=null else Vector2i.ZERO)

func _sprite(page: Texture2D) -> AnimatedSprite3D:
	var holder := Node3D.new()
	root.add_child(holder)
	var sprite := AnimatedSprite3D.new()
	holder.add_child(sprite)
	sprite.sprite_frames = _frames(page)
	sprite.animation = "own"
	return sprite

## A strip's cells (the Elementals' layered exports, creature-architecture.md
## 10.2.3): handed on the sampler path in the strip's texels, an atlas-less
## one not at all, and every move between a cell, a sheet's frame and a frame
## of its own hands the reader's switch with it.
func _cells(page: Texture2D) -> void:
	var strip := ImageTexture.create_from_image(Image.create_empty(40,10,false,Image.FORMAT_RGBA8))
	var sprite := _sprite(page)
	sprite.sprite_frames.add_animation("cells")
	sprite.sprite_frames.add_frame("cells",SpriteAnimationSystem.cropped_frame(strip,Rect2(0,0,6,5),Vector2(3,4),Vector2(CANVAS)))
	sprite.sprite_frames.add_frame("cells",SpriteAnimationSystem.cropped_frame(strip,Rect2(9,0,7,6),Vector2(2,1),Vector2(CANVAS)))
	sprite.sprite_frames.add_frame("cells",AtlasTexture.new())
	var reader := FrameReader.attach(sprite)
	var body := _material(RAMP_SHADER)
	var halo := _material(HALO_SHADER)
	reader.add(body)
	reader.add(halo)
	sprite.animation = "sheet"
	check(_holds(body,FrameReader.shown_by(sprite)),"a sheet's frame first")
	sprite.animation = "cells"
	var first := FrameReader.shown_by(sprite)
	check(body.get_shader_parameter("frame_reader")==false and body.get_shader_parameter("frame_texture")==first and halo.get_shader_parameter("frame_texture")==first,
		"a strip's cell is handed on the sampler path, the reader switched off")
	check(halo.get_shader_parameter("texel_size")==Vector2.ONE/Vector2(40.0,10.0),"a halo is handed the strip's texel size, not the canvas'")
	sprite.frame = 1
	check(body.get_shader_parameter("frame_texture")==FrameReader.shown_by(sprite),"the next cell is handed when the frame changes")
	var held: Variant = body.get_shader_parameter("frame_texture")
	sprite.frame = 2
	check(body.get_shader_parameter("frame_texture")==held and body.get_shader_parameter("frame_reader")==false,"an atlas-less cell hands nothing")
	sprite.animation = "own"
	check(_holds(body,FrameReader.shown_by(sprite)) and halo.get_shader_parameter("texel_size")==Vector2.ONE/Vector2(CANVAS),"a frame of its own after a cell switches the reader on again")
	var direct := _material(RAMP_SHADER)
	SpriteAnimationSystem.read_frame(direct,AtlasTexture.new())
	check(direct.get_shader_parameter("frame_texture")==null and direct.get_shader_parameter("frame_reader")==null,"read_frame hands an atlas-less cell nothing")

func run() -> void:
	var page := ImageTexture.create_from_image(Image.create_empty(32,8,false,Image.FORMAT_RGBA8))
	var sprite := _sprite(page)
	var reader := FrameReader.attach(sprite)
	var body := _material(RAMP_SHADER)
	var halo := _material(HALO_SHADER)
	check(reader.add(body) and reader.add(halo),"the ramp and halo shaders read through the reader")
	var own := sprite.sprite_frames.get_frame_texture("own",0)
	check(_holds(body,own) and _holds(halo,own),"a material is handed the frame shown when it is added")
	check(halo.get_shader_parameter("texel_size")==Vector2.ONE/Vector2(CANVAS),"a halo pass is handed its texel size")
	sprite.frame = 1
	check(_holds(body,sprite.sprite_frames.get_frame_texture("own",1)),"a new frame is handed when the frame changes")
	sprite.animation = "sheet"
	sprite.frame = 1
	var cell := sprite.sprite_frames.get_frame_texture("sheet",1) as SheetFrame
	check(_holds(body,cell) and _holds(halo,cell) and body.get_shader_parameter("frame_cell")==Vector4i(6,1,5,3),"a sheet's frame is handed with its page and cell when the animation changes")
	sprite.play("own")
	var first := sprite.sprite_frames.get_frame_texture("own",0)
	check(_holds(body,first),"a playing sprite's frame is handed")
	reader.remove(halo)
	sprite.pause()
	sprite.frame = 1
	check(_holds(body,sprite.sprite_frames.get_frame_texture("own",1)) and _holds(halo,first),"a removed material is handed no more")
	sprite.sprite_frames = _frames(page)
	check(_holds(body,FrameReader.shown_by(sprite)),"new frames are handed when the sprite's frames change")
	var plain := Shader.new()
	plain.code = "shader_type spatial;\nuniform sampler2D frame_texture;\nvoid fragment() { ALBEDO = texture(frame_texture, UV).rgb; }\n"
	check(not reader.add(_material(plain)),"a shader that does not read through the reader is refused")
	_cells(page)

	# The guard: a body that can read but was never handed the frame is healed.
	var forgotten := _sprite(page)
	var forgotten_body := _material(RAMP_SHADER)
	forgotten.material_override = forgotten_body
	var twin := SpriteSunShadow.attach(forgotten)
	check(not twin.reads_frames(),"a twin of a sprite showing frames of its own keeps its own copy")
	forgotten.animation = "sheet"
	twin.sync()
	var shown := FrameReader.shown_by(forgotten)
	check(twin.reads_frames() and _holds(twin.material_override as ShaderMaterial,shown),"a twin whose sprite shows a sheet's frame reads it through the reader")
	check(_holds(forgotten_body,shown),"a body that was not handed the sheet's frame is handed it by the guard")
	forgotten.frame = 1
	twin.sync()
	check(_holds(forgotten_body,FrameReader.shown_by(forgotten)),"the healed body is handed every frame after")
	# A body that cannot read it is noted, once.
	var blind := _sprite(page)
	blind.material_override = _material(plain)
	var blind_twin := SpriteSunShadow.attach(blind)
	blind.animation = "sheet"
	print("EXPECTED ERROR: SpriteSunShadow: ")
	blind_twin.sync()
	check(blind_twin._noted and blind_twin.reads_frames(),"a body that cannot read a sheet's frame is noted and its twin still reads it")
	print("FRAME READER: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
