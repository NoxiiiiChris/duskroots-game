extends Node3D

const Catalog := preload("res://scripts/assets/asset_loader.gd")
const CharacterLight := preload("res://scripts/presentation/character_light.gd")
var visual: AnimatedSprite3D
var character_light: Node3D
var category := ""
var asset_id := ""
func configure(asset_category: String, id: String) -> bool:
	category = asset_category
	asset_id = id
	if not Catalog.asset_exists(category,asset_id):
		return false
	if character_light==null:
		character_light = CharacterLight.new()
		character_light.name = "ActorLight"
		add_child(character_light)
	var frames := Catalog.sprite_frames(category,asset_id)
	if frames.get_animation_names().is_empty():
		return false
	if visual!=null:
		remove_child(visual)
		visual.queue_free()
	visual = AnimatedSprite3D.new()
	visual.sprite_frames = frames
	if frames.has_animation("idle"):
		visual.animation = "idle"
	elif frames.has_animation("idle_front"):
		visual.animation = "idle_front"
	elif frames.has_animation("idle_side"):
		visual.animation = "idle_side"
	else:
		visual.animation = frames.get_animation_names()[0]
	visual.play()
	var target_height := 1.8
	if category=="animals":
		target_height = 1.65
	elif category=="creatures":
		var group := str(Catalog.entry(category,asset_id).get("group",""))
		target_height = 2.1 if group=="dino" else (2.0 if group=="horse" else 1.8)
	character_light.configure(target_height,0.40 if category=="animals" else 0.46)
	visual.pixel_size = Catalog.render_pixel_size(category,asset_id,target_height)
	visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	Catalog.apply_pivot(visual,category,asset_id)
	add_child(visual)
	return true

func play_state(state: String) -> bool:
	if visual==null or not visual.sprite_frames.has_animation(state):
		return false
	visual.play(state)
	return true
