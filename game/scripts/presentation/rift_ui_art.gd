class_name RiftUiArt
extends RefCounted
## Art and text helpers of the rift-tool UI (A3 UI pass, 2026-09-26): the
## user's generated sheets, sliced by tools/slice_rift_tool_ui.py into
## game/art/2d/ui/rift_tool/ (icons in 24 px pixel, 40 px and 24 px detail
## sizes, 9-slice frames), and crisp text.
## The UI draws in native pixels scaled by the HUD factor (nearest), but text
## is drawn at full screen resolution with a dark outline: small vector text
## scaled up as pixels was hard to read (user feedback).

const ROOT := "res://art/2d/ui/rift_tool/"
const OUTLINE := Color(0.02,0.03,0.06,0.92)
## 9-slice margins (native px, horizontal x vertical) per frame piece: the
## corner ornaments must lie fully inside the margins, else the tiled centre
## repeats ornament fragments as stray dots.
const MARGINS := {"slot_normal":Vector2(4,4),"slot_selected":Vector2(5,8),"slot_locked":Vector2(4,4),
	"ingredient_slot":Vector2(4,4),"button_normal":Vector2(5,4),"button_active":Vector2(5,4),"panel":Vector2(12,12),
	"row_highlight":Vector2(8,4),"separator":Vector2(7,0)}
static var _textures := {}
static var _boxes := {}

## Icons taken from the user's icon library (art/2d/ui/library): the A4
## building blocks, and brick (user decision 2026-09-27: block_clay_brick).
const LIBRARY := "res://art/2d/ui/library/"
const LIBRARY_ICONS := {"mat_brick":"block_clay_brick","mat_planks":"block_planks","mat_birch_planks":"block_birch_planks",
	"mat_dark_planks":"block_dark_planks","mat_cobblestone":"block_cobblestone","mat_stone_brick":"block_stone_brick",
	"mat_sandstone":"block_sandstone","mat_crystal_grass":"block_crystal_grass","mat_crystal_stone":"block_crystal_stone",
	"mat_ember_stone":"block_ember_ore","mat_obsidian":"block_void_obsidian"}

static func tex(name: String) -> Texture2D:
	if not _textures.has(name):
		var base := name.trim_suffix("_hd").trim_suffix("_sm")
		var path := ROOT+name+".png"
		if LIBRARY_ICONS.has(base): path = LIBRARY+str(LIBRARY_ICONS[base])+name.trim_prefix(base)+".png"
		_textures[name] = load(path) if ResourceLoader.exists(path) else null
	return _textures[name]

## A 9-slice box of a frame piece (drawn with draw_style_box).
static func box(name: String) -> StyleBoxTexture:
	if _boxes.has(name): return _boxes[name]
	var style := StyleBoxTexture.new()
	style.texture = tex(name)
	var margin: Vector2 = MARGINS.get(name,Vector2(4,4))
	for side: int in [SIDE_LEFT,SIDE_RIGHT]: style.set_texture_margin(side,margin.x)
	for side: int in [SIDE_TOP,SIDE_BOTTOM]: style.set_texture_margin(side,margin.y)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	_boxes[name] = style
	return style

## Frame fill: the transparent sheet (2026-09-27) has hollow frames, so the
## inside is filled here (dark, slightly translucent, like the old sheet).
const FILL := Color(0.05,0.07,0.12,0.9)
## Fills the inside of frame piece `name`, then draws the frame over it.
static func frame(canvas: CanvasItem, name: String, rect: Rect2, fill: Color = FILL) -> void:
	var margin: Vector2 = MARGINS.get(name,Vector2(4,4))
	var inset := Vector2(minf(margin.x,2.0),minf(margin.y,2.0))
	if name!="separator": canvas.draw_rect(Rect2(rect.position+inset,rect.size-inset*2.0),fill)
	canvas.draw_style_box(box(name),rect)

## Detail icons are drawn one texel per screen pixel: 40 px ("_hd") at
## ICON native units, 24 px ("_sm") at SMALL native units (HUD scale 2).
const ICON := 20.0
const SMALL := 12.0

## Draws icon `name` centred on `centre` (native px) at `size` native units.
static func icon(canvas: CanvasItem, name: String, centre: Vector2, size: float = ICON, modulate: Color = Color.WHITE) -> void:
	var texture := tex(name+("_hd" if size>SMALL else "_sm"))
	if texture==null: texture = tex(name)
	if texture==null: return
	canvas.draw_texture_rect(texture,Rect2(centre-Vector2(size,size)*0.5,Vector2(size,size)),false,modulate)

## Icon name of a material or element ingredient ("element:<id>").
static func ingredient(id: String) -> String:
	return "element_"+MaterialRegistry.element_of(id) if MaterialRegistry.is_element(id) else "mat_"+id

## Crisp outlined text. `at`, `width` and `size` are native pixels of a
## canvas drawn at `scale`; the text itself renders at screen resolution.
static func text(canvas: CanvasItem, font: Font, at: Vector2, value: String, align: int, width: float, size: float, colour: Color, scale: float) -> void:
	canvas.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	var px := maxi(8,roundi(size*scale))
	var outline := Color(OUTLINE,OUTLINE.a*colour.a)
	canvas.draw_string_outline(font,at*scale,value,align,width*scale if width>0.0 else -1.0,px,maxi(2,roundi(scale*1.5)),outline)
	canvas.draw_string(font,at*scale,value,align,width*scale if width>0.0 else -1.0,px,colour)
	canvas.draw_set_transform(Vector2.ZERO,0.0,Vector2(scale,scale))

## Width in native pixels of `value` at native `size`.
static func text_width(font: Font, value: String, size: float, scale: float) -> float:
	return font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(8,roundi(size*scale))).x/scale
