class_name SpriteSunShadow
extends AnimatedSprite3D
## Real sun/moon shadow for an animated creature sprite (user decision
## 2026-09-23: props, mobs and animals all cast the sun shadow, no blobs).
## A camera-facing billboard would turn toward the light in the shadow pass
## and darken half of its own visible sprite. This invisible twin
## (shadows only) instead faces the fixed camera yaw like the sprite, copies
## its current frame every frame and is sheared downstream along the light
## ray, so the ground gets the creature's silhouette from the feet up and the
## sprite stays clean.

## Current light travel direction; the app updates it with the sun/moon.
static var light_travel := Vector3(0.5,-0.7,0.5).normalized()
## Caster shear along the light ray per metre of height. Moving points along
## the ray keeps their ground shadow, so the shadow stays attached at the feet
## while the twin no longer overlaps the visible sprite.
const CASTER_SHEAR := 0.25
## The twin read through the frame reader (read_frames).
const READER_SHADER := preload("res://art/shaders/character/dr_sprite_shadow_twin.gdshader")
var source: AnimatedSprite3D
## The twin's own frame reader (read_frames).
var _reader: FrameReader
## The source's, when the guard had to hand its body the frames.
var _healed: FrameReader
## The source's frame the guard last looked at, and whether it noted a body
## that cannot show a sheet's frame.
var _guarded: Texture2D
var _noted := false

## `reading`: the twin reads through the frame reader from its first frame
## (read_frames before its first sync; a look that shows sheets).
static func attach(sprite: AnimatedSprite3D, reading: bool = false) -> SpriteSunShadow:
	var twin := SpriteSunShadow.new()
	twin.name = "SunShadow"
	twin.source = sprite
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	twin.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	twin.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	twin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.get_parent().add_child(twin)
	if reading: twin.read_frames()
	twin.sync()
	return twin

## The twin casts the frame its sprite's shaders read (dr_frame_texel.gdshaderinc,
## its own FrameReader) instead of its own copy of the sprite's texture: a
## creature that shows sheets (SheetFrame, no texture of its own) needs it.
func read_frames() -> ShaderMaterial:
	if _reader!=null: return material_override as ShaderMaterial
	var material := ShaderMaterial.new()
	material.shader = READER_SHADER
	material_override = material
	_reader = FrameReader.attach(self)
	_reader.add(material)
	return material

func _source_name() -> String:
	return str(source.get_path()) if source.is_inside_tree() else str(source.name)

func reads_frames() -> bool:
	return _reader!=null

## Guard for every creature that casts this shadow (fail-safe, performance
## package 6s): a sprite showing a sheet's frame must have it read, or its body
## draws nothing and its twin a square. The twin then reads through the reader;
## a body whose shaders can read but were not handed the frame are handed it
## from here on (noted once); a body that cannot is an error, noted once.
func _guard() -> void:
	var shown := FrameReader.shown_by(source)
	if shown==_guarded: return
	_guarded = shown
	if not shown is SheetFrame: return
	if _reader==null:
		push_warning("SpriteSunShadow: %s shows a sheet's frame; its shadow twin reads it through the frame reader from now on" % _source_name())
		read_frames()
	var body := source.material_override as ShaderMaterial
	if body!=null and body.get_shader_parameter(FrameReader.READER_UNIFORM)==true: return
	if _healed==null and body!=null and FrameReader.reads(body.shader):
		push_warning("SpriteSunShadow: %s shows a sheet's frame its body was not handed; it is handed through a FrameReader from now on" % _source_name())
		_healed = FrameReader.attach(source)
		_healed.add(body)
		if body.next_pass is ShaderMaterial and FrameReader.reads((body.next_pass as ShaderMaterial).shader): _healed.add(body.next_pass as ShaderMaterial)
		return
	if _healed==null and not _noted:
		_noted = true
		push_error("SpriteSunShadow: %s shows a sheet's frame but its body cannot read it (a released export of a kind whose shaders do not read through dr_frame_texel)" % _source_name())

func _process(_delta: float) -> void:
	sync()

func sync() -> void:
	if not is_instance_valid(source):
		queue_free()
		return
	if sprite_frames!=source.sprite_frames: sprite_frames = source.sprite_frames
	pixel_size = source.pixel_size
	centered = source.centered
	offset = source.offset
	flip_h = source.flip_h
	visible = source.visible
	if sprite_frames!=null and sprite_frames.has_animation(source.animation):
		if animation!=source.animation: animation = source.animation
		frame = source.frame
	_guard()
	var yaw := Basis(Vector3.UP,CardinalFacing.SCREEN_YAW)
	var size := source.scale
	transform = Transform3D(Basis(yaw.x*size.x,(Vector3.UP+light_travel*CASTER_SHEAR)*size.y,yaw.z*size.z),source.position)
