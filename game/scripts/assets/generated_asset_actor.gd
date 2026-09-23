class_name DuskrootsGeneratedAssetActor
extends Node3D

const Loader := preload("res://scripts/assets/asset_loader.gd")
const CharacterLight := preload("res://scripts/presentation/character_light.gd")
var visual: AnimatedSprite3D
var character_light: Node3D
var category := ""
var asset_id := ""

func configure(asset_category: String, id: String) -> bool:
	category = asset_category
	asset_id = id
	if not Loader.asset_exists(category,asset_id):
		return false
	if character_light==null:
		character_light = CharacterLight.new()
		character_light.name = "ActorLight"
		add_child(character_light)
	var frames := Loader.sprite_frames(category,asset_id)
	if frames.get_animation_names().is_empty():
		return false
	if visual!=null:
		remove_child(visual)
		visual.queue_free()
	visual = AnimatedSprite3D.new()
	visual.sprite_frames = frames
	visual.animation = "idle" if frames.has_animation("idle") else frames.get_animation_names()[0]
	visual.play()
	var target_height := float(Loader.entry(category,asset_id).get("target_height",4.2 if category=="characters" else 1.8))
	character_light.configure(target_height,0.46)
	visual.pixel_size = Loader.render_pixel_size(category,asset_id,target_height)
	visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	Loader.apply_pivot(visual,category,asset_id)
	add_child(visual)
	return true

func play_state(state: String) -> bool:
	if visual==null or not visual.sprite_frames.has_animation(state):
		return false
	visual.play(state)
	visual.set_frame_and_progress(0,0)
	return true

