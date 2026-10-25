class_name InteractPrompt
extends Node3D
## The hint over something the player can use (a Moosling to tame, a door, a
## chest, a rift gate, an Ancient's trace): the icon of the input bound to
## `interact`, the same one the settings show for it (InputIcons), for the
## device used last (keyboard and mouse, or the connected pad). Nothing is
## written beside it (user 2026-10-11). An input without an icon shows its
## settings label instead, as the settings' text cap does.
## It moves on the world's beat (user 2026-10-14): it pops in when it
## appears, bobs a texel and is pressed now and then (a texel below its rest,
## darker), in whole texels of a whole number of screen pixels each.
## The key sits inside a small speech bubble (user 2026-10-24,
## Documentation/plan/speech-bubbles.md §4): the bubble pops and bobs with
## it, the key alone sinks when pressed. Without bubble art (BubbleArt) the
## key shows alone, as before.

const ACTION := "interact"
## World metres per texel of the icon (user 2026-10-14: 1.4 times the old
## 0.03 m; a 16 px key stands about 0.7 m tall), snapped to whole screen
## pixels under the game's camera (DamageNumbers.texel_metres).
const PIXEL_SIZE := 0.042
## It bobs a texel up for BOB_BEATS and down for as many; every PRESS_BEATS
## (1.6 s) it is pressed for the last PRESS_HOLD of them: PRESS_DEPTH texels
## under its rest and darkened to PRESS_SHADE.
const BOB_BEATS := 4
const BOB_TEXELS := 1
const PRESS_BEATS := 16
const PRESS_HOLD := 2
const PRESS_DEPTH := 1
const PRESS_SHADE := Color(0.72,0.72,0.72)
## Appearing, it pops in a step a beat: its texel at these shares of its
## size (each still whole pixels), then at its own.
const POP_STEPS: Array[float] = [0.5,1.25]
const BEAT_MS := PlayerStride.BEAT_S*1000.0
const LABEL_FONT_SIZE := 64
const LABEL_PIXEL_SIZE := 0.0112
const LABEL_OUTLINE := 12
const LABEL_COLOUR := Color("f6e7b8")
## Texels between the bubble's outline and the key (x, y).
const KEY_PAD := Vector2i(3,2)
const BUBBLE_PRIORITY := Material.RENDER_PRIORITY_MAX-2

var icon: Sprite3D
var label: Label3D
## The bubble round the key, and its art (null: the key shows alone).
var bubble: Sprite3D
var bubble_art: BubbleArt
var _shown := ""
## The beat it last appeared on, and what its motion was set to last.
var _appeared := 0
var _placed := Vector3(-1.0,-1.0,-1.0)

func _init() -> void:
	bubble_art = BubbleArt.shared()
	bubble = Sprite3D.new()
	bubble.name = "Bubble"
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bubble.no_depth_test = true
	bubble.render_priority = BUBBLE_PRIORITY
	bubble.shaded = false
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.visible = false
	add_child(bubble)
	icon = Sprite3D.new()
	icon.name = "Icon"
	icon.pixel_size = PIXEL_SIZE
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	icon.no_depth_test = true
	# Drawn after every see-through layer of the world (a rift gate's tear lies
	# as an overlay on its ground and covered the key, user 2026-10-17), as the
	# damage numbers are; a number, no new look.
	icon.render_priority = Material.RENDER_PRIORITY_MAX
	icon.shaded = false
	icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(icon)
	label = Label3D.new()
	label.name = "Label"
	label.font = DuskrootTypography.LORE_BOLD
	label.font_size = LABEL_FONT_SIZE
	label.pixel_size = LABEL_PIXEL_SIZE
	label.outline_size = LABEL_OUTLINE
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = Material.RENDER_PRIORITY_MAX
	label.outline_render_priority = Material.RENDER_PRIORITY_MAX-1
	label.modulate = LABEL_COLOUR
	label.visible = false
	add_child(label)
	visible = false

## The input shown: the first one bound to the action on `device`
## (HintLine.DEVICE_*), "" when none is bound there.
static func input_on(device: String) -> String:
	var inputs := InputIcons.action_inputs(ACTION,device==HintLine.DEVICE_PAD)
	return inputs[0] if not inputs.is_empty() else ""

func _input(event: InputEvent) -> void:
	HintLine.note_event(get_tree(),event)

func _notification(what: int) -> void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and is_visible_in_tree(): _appeared = beat_now()

## The world's beat now (shared by every prompt, so they move together).
static func beat_now() -> int:
	return floori(Time.get_ticks_msec()/BEAT_MS)

## Whether it is pressed on `beat`.
static func pressed(beat: int) -> bool:
	return posmod(beat,PRESS_BEATS)>=PRESS_BEATS-PRESS_HOLD

## Texels it stands over its rest on `beat` (under it while pressed).
static func lift(beat: int) -> int:
	if pressed(beat): return -PRESS_DEPTH
	return bob(beat)

## Texels its bob lifts it on `beat`, pressed or not (speech bubbles bob alike).
static func bob(beat: int) -> int:
	@warning_ignore("integer_division")
	return BOB_TEXELS if posmod(beat/BOB_BEATS,2)==0 else 0

## The share of its size `since` beats after it appeared.
static func pop_share(since: int) -> float:
	return POP_STEPS[since] if since>=0 and since<POP_STEPS.size() else 1.0

## Metres per texel at `share` of its size: a whole number of screen pixels
## (at least one) where there is a game camera.
static func texel_at(share: float, pixels_per_metre: float) -> float:
	var texel := DamageNumbers.texel_metres(pixels_per_metre,PIXEL_SIZE)
	if pixels_per_metre<=0.0 or not is_finite(pixels_per_metre): return texel*share
	return maxf(1.0,roundf(texel*pixels_per_metre*share))/pixels_per_metre

## Its look on `beat` on a screen showing a metre as `pixels_per_metre`
## pixels (0: no game camera, plain sizes): the size of a pop, the lift and
## the press. Only a change is written.
func place(beat: int, pixels_per_metre: float) -> void:
	var size := texel_at(pop_share(beat-_appeared),pixels_per_metre)
	var next := Vector3(size,float(lift(beat)),1.0 if pressed(beat) else 0.0)
	if next==_placed: return
	_placed = next
	icon.pixel_size = size
	icon.offset.y = next.y
	_place_bubble(size,float(bob(beat)))
	icon.modulate = PRESS_SHADE if pressed(beat) else Color.WHITE
	label.pixel_size = LABEL_PIXEL_SIZE*size/PIXEL_SIZE
	label.offset.y = next.y*size/label.pixel_size
	label.modulate = LABEL_COLOUR*PRESS_SHADE if pressed(beat) else LABEL_COLOUR

func _process(_delta: float) -> void:
	if not is_visible_in_tree(): return
	var input := input_on(HintLine.device)
	# A device without a binding keeps showing the other one's.
	if input.is_empty(): input = input_on(HintLine.DEVICE_PAD if HintLine.device==HintLine.DEVICE_KEYBOARD else HintLine.DEVICE_KEYBOARD)
	var key := "%s|%s" % [input,InputIcons.connected_pad() if input.begins_with("joy_") else ""]
	if key!=_shown:
		_shown = key
		show_input(input)
	# Placed after the input is shown, so a bubble grown round a new key never
	# stands a frame unplaced.
	place(beat_now(),DamageNumbers.pixels_per_metre(get_viewport()))

## Shows `input` as its icon, or as its settings label where it has none.
func show_input(input: String) -> void:
	var texture := InputIcons.texture(input) if not input.is_empty() else null
	icon.texture = texture
	icon.visible = texture!=null
	label.visible = texture==null and not input.is_empty()
	if label.visible: label.text = SettingsSchema.input_label(input)
	_wrap_bubble()

## The bubble's body round what shows: the key icon, or its label measured
## in the bubble's texels; none without art or without anything shown.
func _wrap_bubble() -> void:
	var inside := Vector2i.ZERO
	if icon.visible: inside = Vector2i(icon.texture.get_width(),icon.texture.get_height())
	elif label.visible:
		var text := label.font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,LABEL_FONT_SIZE)*LABEL_PIXEL_SIZE/PIXEL_SIZE
		inside = Vector2i(ceili(text.x),ceili(text.y))
	bubble.visible = bubble_art!=null and inside!=Vector2i.ZERO
	if not bubble.visible: return
	bubble.texture = bubble_art.body_texture(inside+2*KEY_PAD+Vector2i(2,2))
	_placed = Vector3(-1.0,-1.0,-1.0)

## The bubble at the key's texel size, its body centred on the key (its tail
## hangs below), lifted by the bob alone.
func _place_bubble(size: float, rise: float) -> void:
	if not bubble.visible: return
	bubble.pixel_size = size
	bubble.offset.y = -bubble_art.tail_below()*0.5+rise
