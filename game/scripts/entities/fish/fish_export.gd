class_name FishExport
extends RefCounted
## What every data fish (FishBody) of one export shares (fish-manager.md
## package 3, 2c): the look a node fish binds on its own sprite, bound once on
## a hidden template sprite, so the export's passes (FishFlock makes its herd's
## materials from them) and its pivots are made once, never a material or a
## sprite for each fish. The template's offset for each facing is read from the
## look itself (CreatureLook.pivot), as a node fish's sprite takes it, and kept.

## The hidden template sprite's name.
const SPRITE_NAME := "FishTemplate"

## The look the export's fish wear (their `creature_look`; its sprite is the
## template) and the library it was bound on.
var look: CreatureLook
var library: Dictionary
var sprite: AnimatedSprite3D
var _offsets: Dictionary = {}     # facing -> Vector2

## The shared look of `library` (a load result) for the fish of `data`, its
## hidden template sprite a child of `parent`; `pixel_size` and `depth_radius`
## are the first fish's (the flock reads each fish's own). Null, the template
## freed, when the library cannot be shown (CreatureLook.bind says why).
static func create(parent: Node3D, with_library: Dictionary, pixel_size: float, depth_radius: float) -> FishExport:
	var made := FishExport.new()
	made.library = with_library
	made.look = CreatureLook.new(Fish.look_profile(with_library.get("data",{})))
	made.sprite = AnimatedSprite3D.new()
	made.sprite.name = SPRITE_NAME
	made.sprite.visible = false
	parent.add_child(made.sprite)
	if made.look.bind(parent,made.sprite,with_library,pixel_size,depth_radius): return made
	made.release()
	return null

## The sprite's offset for `facing`: the channel's pivot in that direction.
func offset_of(facing: String) -> Vector2:
	if not _offsets.has(facing):
		look.pivot(facing)
		_offsets[facing] = sprite.offset
	return _offsets[facing]

## The frames its fish show (shared by every fish of the export).
func frames() -> SpriteFrames:
	return sprite.sprite_frames

## Lets go of the look and frees the template.
func release() -> void:
	if look!=null: look.release()
	if is_instance_valid(sprite): sprite.queue_free()
	sprite = null
