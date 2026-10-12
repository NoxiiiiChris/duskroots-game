class_name InteractPrompt
extends Node3D
## The hint over something the player can use (a Moosling to tame, a door, a
## chest, a rift gate, an Ancient's trace): the icon of the input bound to
## `interact`, the same one the settings show for it (InputIcons), for the
## device used last (keyboard and mouse, or the connected pad). Nothing is
## written beside it (user 2026-10-11). An input without an icon shows its
## settings label instead, as the settings' text cap does.

const ACTION := "interact"
## World metres per texel of the icon: a 16 px key stands about 0.5 m tall.
const PIXEL_SIZE := 0.03
const LABEL_FONT_SIZE := 64
const LABEL_PIXEL_SIZE := 0.008
const LABEL_OUTLINE := 12
const LABEL_COLOUR := Color("f6e7b8")

var icon: Sprite3D
var label: Label3D
var _shown := ""

func _init() -> void:
	icon = Sprite3D.new()
	icon.name = "Icon"
	icon.pixel_size = PIXEL_SIZE
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	icon.no_depth_test = true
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

func _process(_delta: float) -> void:
	if not is_visible_in_tree(): return
	var input := input_on(HintLine.device)
	# A device without a binding keeps showing the other one's.
	if input.is_empty(): input = input_on(HintLine.DEVICE_PAD if HintLine.device==HintLine.DEVICE_KEYBOARD else HintLine.DEVICE_KEYBOARD)
	var key := "%s|%s" % [input,InputIcons.connected_pad() if input.begins_with("joy_") else ""]
	if key==_shown: return
	_shown = key
	show_input(input)

## Shows `input` as its icon, or as its settings label where it has none.
func show_input(input: String) -> void:
	var texture := InputIcons.texture(input) if not input.is_empty() else null
	icon.texture = texture
	icon.visible = texture!=null
	label.visible = texture==null and not input.is_empty()
	if label.visible: label.text = SettingsSchema.input_label(input)
