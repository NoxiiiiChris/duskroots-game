class_name HudClockPlaque
extends Control
## The plaque of day, time, heading and coordinates in a corner of its own
## (user 2026-10-11: top right). The plaque is panel art at one texel per HUD
## unit, its three symbols stand at one texel per screen pixel; the text is
## drawn crisp like the wheel's. Presentation only.

## The plaque in HUD units (its art's size).
const SIZE := Vector2(114,38)
const ROW_ONE := 17.0
const ROW_TWO := 29.0
const SYMBOL_X := 12.0
const TEXT_X := 19.0
const HEADING_SYMBOL_X := 90.0
const HEADING_X := 96.0
## A symbol's centre lies this far above its row's baseline.
const SYMBOL_RISE := 3.5
const TEXT_SIZE := 8.0
## The frame's width on the right (HUD units).
const FIELD_EDGE := 5.0
const PAPER := Color("f3ead2")

var pixel := 2
var time_text := ""
var heading_text := ""
var place_text := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

## Sets the three texts; redraws only when one changed.
func show_texts(time: String, heading: String, place: String) -> void:
	if time==time_text and heading==heading_text and place==place_text: return
	time_text = time
	heading_text = heading
	place_text = place
	queue_redraw()

func _draw() -> void:
	var p := float(pixel)
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var plaque := HudParts.part(HudParts.PLAQUE)
	if plaque!=null: draw_texture_rect(plaque,Rect2(Vector2.ZERO,Vector2(plaque.get_size())),false)
	_symbol(HudParts.SYMBOL_CLOCK,Vector2(SYMBOL_X,ROW_ONE-SYMBOL_RISE),p)
	_symbol(HudParts.SYMBOL_COMPASS,Vector2(HEADING_SYMBOL_X,ROW_ONE-SYMBOL_RISE),p)
	_symbol(HudParts.SYMBOL_PLACE,Vector2(SYMBOL_X,ROW_TWO-SYMBOL_RISE),p)
	var font := DuskrootTypography.SCREEN_REGULAR
	RiftUiArt.text(self,font,Vector2(TEXT_X,ROW_ONE),time_text,HORIZONTAL_ALIGNMENT_LEFT,-1.0,TEXT_SIZE,PAPER,p)
	RiftUiArt.text(self,DuskrootTypography.SCREEN_BOLD,Vector2(HEADING_X,ROW_ONE),heading_text,HORIZONTAL_ALIGNMENT_LEFT,-1.0,TEXT_SIZE,RiftToolHud.GOLD,p)
	# The coordinates never leave the plaque's field.
	RiftUiArt.text(self,font,Vector2(TEXT_X,ROW_TWO),place_text,HORIZONTAL_ALIGNMENT_LEFT,SIZE.x-TEXT_X-FIELD_EDGE,TEXT_SIZE,PAPER,p)

func _symbol(name: String, centre: Vector2, p: float) -> void:
	var symbol := HudParts.part(name)
	if symbol==null: return
	var extent := Vector2(symbol.get_size())*WheelChain.TEXEL
	draw_texture_rect(symbol,Rect2(((centre-extent*0.5)*p).round()/p,extent),false)
