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

static func attach(sprite: AnimatedSprite3D) -> SpriteSunShadow:
	var twin := SpriteSunShadow.new()
	twin.name = "SunShadow"
	twin.source = sprite
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	twin.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	twin.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	twin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.get_parent().add_child(twin)
	twin.sync()
	return twin

## The twin casts the frame its sprite's shaders read (dr_frame_texel.gdshaderinc)
## instead of its own copy of the sprite's texture: a creature that shows
## sheets (SheetFrame, no texture of its own) needs it. The material returned is
## handed every frame shown (SpriteAnimationSystem.read_frame).
func read_frames() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = READER_SHADER
	material_override = material
	return material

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
	var yaw := Basis(Vector3.UP,CardinalFacing.SCREEN_YAW)
	var size := source.scale
	transform = Transform3D(Basis(yaw.x*size.x,(Vector3.UP+light_travel*CASTER_SHEAR)*size.y,yaw.z*size.z),source.position)
