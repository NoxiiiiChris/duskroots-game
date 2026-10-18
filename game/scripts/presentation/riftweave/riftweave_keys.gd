class_name RiftweaveKeys
extends RefCounted
## The inputs the Rissgeflecht names on its pages, shown as the menus' hint
## lines show them (HintLine, InputIcons; user 2026-10-15): the icons of the
## device used last, keyboard and mouse or the pad, each followed by its word,
## at two canvas units per icon pixel like the page's art.
## An input without an icon shows its settings label instead. The icons are
## made with the app's UI (warm), so an opening reads no file.

## What the pages name -> the inputs per device (RiftweaveInput reads the same).
const INPUTS := {
	"take": {HintLine.DEVICE_KEYBOARD:["key:%d" % KEY_ENTER],HintLine.DEVICE_PAD:["joy_button:%d" % JOY_BUTTON_A]},
	"refund": {HintLine.DEVICE_KEYBOARD:["key:%d" % KEY_BACKSPACE],HintLine.DEVICE_PAD:["joy_button:%d" % JOY_BUTTON_X]},
	"turn": {HintLine.DEVICE_KEYBOARD:["key:%d" % KEY_SPACE],HintLine.DEVICE_PAD:["joy_button:%d" % JOY_BUTTON_Y]},
	"strand": {HintLine.DEVICE_KEYBOARD:["key:%d" % KEY_Q,"key:%d" % KEY_E],
		HintLine.DEVICE_PAD:["joy_button:%d" % JOY_BUTTON_LEFT_SHOULDER,"joy_button:%d" % JOY_BUTTON_RIGHT_SHOULDER]},
	"up": {HintLine.DEVICE_KEYBOARD:["key:%d" % KEY_UP],HintLine.DEVICE_PAD:["joy_button:%d" % JOY_BUTTON_DPAD_UP]},
}
const PADS := [InputIcons.PAD_XBOX,InputIcons.PAD_PLAYSTATION,InputIcons.PAD_SWITCH]
## Canvas units between two icons, and between the icons and the word (HintLine's).
const ICON_GAP := HintLine.ICON_GAP
const TEXT_GAP := HintLine.TEXT_GAP
const ZOOM := 2

## The pad family the icons show, read when the device is noted (not at every draw).
static var pad := ""
## The device the pages were last drawn for.
static var drawn := ""

## Every icon of every page on both devices and every pad family, made once.
static func warm() -> void:
	for name: String in INPUTS:
		for device: String in INPUTS[name]:
			for input: String in INPUTS[name][device]:
				if not input.begins_with("joy_"):
					InputIcons.texture(input)
					continue
				for pad: String in PADS: InputIcons.texture(input,InputIcons.STYLE_RUNE_STONE,InputIcons.VARIANT_NORMAL,pad)

## Reads the device used last, and the connected pad's family when the device
## changed or `fresh` asks (a page drawn anew); true when the pages must be
## drawn anew for them. Cheap while nothing changed: an input event's path.
static func follow(fresh := false) -> bool:
	if HintLine.device==drawn and not fresh: return false
	var family := InputIcons.connected_pad()
	var changed := HintLine.device!=drawn or family!=pad
	drawn = HintLine.device
	pad = family
	return changed

## The inputs of `name` on the device used last.
static func inputs(name: String) -> Array:
	return INPUTS.get(name,{}).get(HintLine.device,[])

static func icon(input: String) -> Texture2D:
	return InputIcons.texture(input,InputIcons.STYLE_RUNE_STONE,InputIcons.VARIANT_NORMAL,pad if input.begins_with("joy_") else "")

## One hint, `name`'s icons then `word`, its line's middle on `at`, `anchor` 0
## starting there, 0.5 centred, 1 ending there; the icons on `pixels`, the
## words on `words` (a pass gives one of them, both walk the same widths).
## Returns how wide it runs.
static func hint(pixels: CanvasItem, words: CanvasItem, at: Vector2, name: String, word: String, size: int, colour: Color, anchor := 0.0, bold := false) -> float:
	var shown := inputs(name)
	var font: Font = DuskrootTypography.SCREEN_BOLD if bold else DuskrootTypography.SCREEN_REGULAR
	var lead := ""
	var icons := 0.0
	for input: String in shown:
		var picture := icon(input)
		if picture==null: lead += "[%s] " % SettingsSchema.input_label(input)
		else: icons += picture.get_width()*ZOOM+(ICON_GAP if icons>0.0 else 0)
	var text := lead+word
	var ahead := icons+(TEXT_GAP if icons>0.0 else 0)   # where the word starts
	var width := ahead+font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var pen := Vector2(roundf(at.x-width*anchor),at.y)
	if pixels!=null:
		for input: String in shown:
			var picture := icon(input)
			if picture==null: continue
			var extent := picture.get_size()*ZOOM
			pixels.draw_texture_rect(picture,Rect2((pen-Vector2(0,extent.y*0.5)).round(),extent),false)
			pen.x += extent.x+ICON_GAP
	elif words!=null:
		RiftweaveTexts.write(words,Vector2(pen.x+ahead,at.y),text,size,colour,bold)
	return width
