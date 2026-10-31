class_name FishPicture
extends RefCounted
## What a data fish (FishBody on the data path) shows, in place of the sprite a
## fish node has (fish-manager.md package 3, 2c): the same fields FishFlock
## reads off a sprite, under the sprite's names, with its frames and its pivot
## per facing from the export's template (FishExport), and the pose and the
## facing the body shows changed as Fish._show_pose and Fish._show_turn change
## the node's sprite: an animation is `<clip>_<facing>` and only when the
## frames have it, a pose is the paused frame (the frame setter clamps to the
## animation's last), and a turn keeps the frame on the new facing's animation.
## No node, no draw: the flock draws it. An aim reads its figure by the same names
## (CombatAim.figure_rect), the sprite's settings from the export's template.

var sprite_frames: SpriteFrames
var animation: StringName = &""
var frame := 0
var offset := Vector2.ZERO
var pixel_size := 0.0
var scale := CardinalFacing.UPRIGHT_SCALE
var position := Vector3.ZERO
var visible := true
## The depth radius of its body (the sphere radius), which the flock's data
## texture carries for the fish.
var depth_radius := 0.0

## The sprite's local transform (no turn: its scale and its place).
var transform: Transform3D:
	get: return Transform3D(Basis.from_scale(scale),position)

## The sprite's world place and basis (no turn: its body's place and its scale).
var global_position: Vector3:
	get: return _body.global_position+position
var global_basis: Basis:
	get: return Basis.from_scale(scale)
## The template's settings: no flip, its centring and billboard.
var flip_h: bool:
	get: return _shared.sprite.flip_h
var flip_v: bool:
	get: return _shared.sprite.flip_v
var centered: bool:
	get: return _shared.sprite.centered
var billboard: int:
	get: return _shared.sprite.billboard

var _shared: FishExport
var _body: FishBody

## The picture of `body` for the export `shared`: its frames, the animation and
## frame its template starts on, the pivot of the body's facing, its pixel size
## and its depth radius; it takes the body's pose and facing from then on.
static func attach(body: FishBody, shared: FishExport, pixel: float, radius: float) -> FishPicture:
	var made := FishPicture.new()
	made._shared = shared
	made._body = body
	made.sprite_frames = shared.frames()
	made.animation = shared.sprite.animation
	made.frame = shared.sprite.frame
	made.pixel_size = pixel
	made.depth_radius = radius
	made.offset = shared.offset_of(body.facing)
	body.picture = made
	body.posed = made.show_pose
	body.turned = made.show_turn
	return made

## Holds `pose` of `clip` for the body's facing.
func show_pose(clip: String, pose: int) -> void:
	var shown := StringName(clip+"_"+_body.facing)
	if sprite_frames==null or not sprite_frames.has_animation(shown): return
	animation = shown
	frame = _clamped(pose)

## The body's new facing on its pivot and its animation, on the same frame.
func show_turn() -> void:
	offset = _shared.offset_of(_body.facing)
	var clip := _body.shown_clip()
	if clip.is_empty() or sprite_frames==null: return
	var turned := StringName(clip+"_"+_body.facing)
	if not sprite_frames.has_animation(turned): return
	animation = turned
	frame = _clamped(frame)

## Whether it is seen, as a sprite in the tree answers.
func is_visible_in_tree() -> bool:
	return _body.is_shown()

## The frame it shows (FrameReader.shown_by's rule), null without one.
func shown() -> Texture2D:
	if sprite_frames==null or not sprite_frames.has_animation(animation) or frame>=sprite_frames.get_frame_count(animation): return null
	return sprite_frames.get_frame_texture(animation,frame)

## `index` held to the animation's frames, as the sprite's frame setter does.
func _clamped(index: int) -> int:
	return clampi(index,0,maxi(sprite_frames.get_frame_count(animation)-1,0))
