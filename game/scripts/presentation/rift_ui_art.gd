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
const MARGINS := {
	"ingredient_slot":Vector2(4,4),"button_normal":Vector2(5,4),"button_active":Vector2(5,4),"panel":Vector2(12,12),
	"row_highlight":Vector2(8,4),"separator":Vector2(7,0)}
static var _textures := {}
static var _boxes := {}

## Icons taken from the user's icon library (art/2d/ui/library): the A4
## building blocks, and brick (user decision 2026-09-27: block_clay_brick).
const LIBRARY := "res://art/2d/ui/library/"
const A4 := "res://art/2d/ui/a4/"
const A45 := "res://art/2d/ui/a45/"
## Fragment-mob matter (basalt + the three ingredients), code placeholders
## (tools/fragment_ui_icons.py) until the user's icons are reviewed.
const FRAGMENT := "res://art/2d/ui/fragment/"
## The cave ores, code placeholders as well (tools/cave_ui_icons.py).
const CAVE := "res://art/2d/ui/cave/"
const LIBRARY_ICONS := {"mat_brick":"block_clay_brick","mat_planks":"block_planks","mat_birch_planks":"block_birch_planks",
	"mat_dark_planks":"block_dark_planks","mat_cobblestone":"block_cobblestone","mat_stone_brick":"block_stone_brick",
	"mat_sandstone":"block_sandstone","mat_crystal_grass":"block_crystal_grass","mat_crystal_stone":"block_crystal_stone",
	"mat_ember_stone":"block_ember_ore","mat_obsidian":"block_void_obsidian",
	# A4.5 placeholder until the GPT fibre icon is reviewed.
	"mat_fibre":"rope"}

static func tex(name: String) -> Texture2D:
	if not _textures.has(name):
		var base := name.trim_suffix("_hd").trim_suffix("_sm")
		var path := ROOT+name+".png"
		if LIBRARY_ICONS.has(base): path = LIBRARY+str(LIBRARY_ICONS[base])+name.trim_prefix(base)+".png"
		# A4 icons and artefacts (the user's sheets, tools/slice_a4_ui.py).
		elif not ResourceLoader.exists(path) and ResourceLoader.exists(A4+name+".png"): path = A4+name+".png"
		# A4.5 furnishing and comfort icons (placeholders until reviewed).
		elif not ResourceLoader.exists(path) and ResourceLoader.exists(A45+name+".png"): path = A45+name+".png"
		elif not ResourceLoader.exists(path) and ResourceLoader.exists(FRAGMENT+name+".png"): path = FRAGMENT+name+".png"
		elif not ResourceLoader.exists(path) and ResourceLoader.exists(CAVE+name+".png"): path = CAVE+name+".png"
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

## A diamond gem as the mode wheel shows them: a rim and a core half its size.
static func gem(canvas: CanvasItem, at: Vector2, radius: float, rim: Color, core: Color) -> void:
	for part: Array in [[radius,rim],[radius*0.5,core]]:
		var r: float = part[0]
		canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r),at+Vector2(r,0),at+Vector2(0,r),at+Vector2(-r,0)]),part[1] as Color)

## Detail icons are drawn one texel per screen pixel: 40 px ("_hd") at
## ICON native units, 24 px ("_sm") at SMALL native units (HUD scale 2).
const ICON := 20.0
const SMALL := 12.0

## Draws icon `name` centred on `centre` (native px) at `size` native units,
## with the subtle rift-teal glow outline (see `glowing`).
static func icon(canvas: CanvasItem, name: String, centre: Vector2, size: float = ICON, modulate: Color = Color.WHITE, emphasis: bool = false) -> void:
	if name.begins_with(ELEMENT_PREFIX) and ElementSymbols.has(name.trim_prefix(ELEMENT_PREFIX)):
		_element_symbol(canvas,name.trim_prefix(ELEMENT_PREFIX),centre,size,modulate,emphasis)
		return
	var texture := tex(name+("_hd" if size>SMALL else "_sm"))
	if texture==null: texture = tex(name)
	if texture==null: return
	var source := texture.get_width()
	var framed := glowing(texture,emphasis)
	var scale := size/float(source)
	var drawn := Vector2(framed.get_width(),framed.get_height())*scale
	canvas.draw_texture_rect(framed,Rect2(centre-drawn*0.5,drawn),false,modulate)

## An element is shown by its symbol (ElementSymbols, user 2026-10-09), the
## same one in the codex and the energy tree. It is pixel art: drawn at the
## whole number of screen pixels per texel nearest to `size`, on whole
## screen pixels, never stretched in between.
const ELEMENT_PREFIX := "element_"
const SCREEN_PER_UNIT := 2.0
static var _symbols := {}

static func _element_symbol(canvas: CanvasItem, element: String, centre: Vector2, size: float, modulate: Color, emphasis: bool) -> void:
	if not _symbols.has(element): _symbols[element] = _symbol_layers(element)
	var layers: Dictionary = _symbols[element]
	if layers.is_empty(): return
	var body: Texture2D = layers.body
	var framed := glowing(body,emphasis)
	var texel := maxf(1.0,roundf(size*SCREEN_PER_UNIT/body.get_width()))/SCREEN_PER_UNIT
	var drawn := Vector2(framed.get_size())*texel
	var corner := ((centre-drawn*0.5)*SCREEN_PER_UNIT).round()/SCREEN_PER_UNIT
	canvas.draw_texture_rect(framed,Rect2(corner,drawn),false,modulate)
	var motes: Texture2D = layers.motes
	canvas.draw_texture_rect(motes,Rect2(corner+Vector2.ONE*GLOW_PAD*texel,Vector2(motes.get_size())*texel),false,modulate)

## A symbol as two textures of its own: the body, which gets the glow, and
## its loose sparks (single texels with nothing beside them), drawn over it
## without one, so the glow follows the shape and not the sparks.
static func _symbol_layers(element: String) -> Dictionary:
	var source := ElementSymbols.texture(element)
	var image := source.get_image() if source!=null else null
	if image==null: return {}
	image.convert(Image.FORMAT_RGBA8)
	var body := image.duplicate() as Image
	var motes := Image.create(image.get_width(),image.get_height(),false,Image.FORMAT_RGBA8)
	var area := Rect2i(Vector2i.ZERO,image.get_size())
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x,y).a<0.5: continue
			var alone := true
			for dy in range(-1,2):
				for dx in range(-1,2):
					var near := Vector2i(x+dx,y+dy)
					if near!=Vector2i(x,y) and area.has_point(near) and image.get_pixel(near.x,near.y).a>=0.5: alone = false
			if not alone: continue
			motes.set_pixel(x,y,image.get_pixel(x,y))
			body.set_pixel(x,y,Color(0,0,0,0))
	return {"body":ImageTexture.create_from_image(body),"motes":ImageTexture.create_from_image(motes)}

## Icon glow outline (user 2026-09-27: "subtle but effective", rift teal):
## every icon gets GLOW_PAD transparent texels around it and rings of glow
## around its silhouette (GLOW_RINGS alphas, texel by texel outward); a
## hovered or selected icon gets the slightly thicker EMPHASIS_RINGS. It
## closes frayed or cut edges of generated art and unifies all icons. Baked
## once per texture and weight.
const GLOW := Color("8ff0e0")
const GLOW_RINGS := [0.47,0.18]
const EMPHASIS_RINGS := [0.8,0.45,0.16]
const GLOW_PAD := 3
static var _glowing := {}

static func glowing(texture: Texture2D, emphasis: bool = false) -> Texture2D:
	var key := "%s|%s" % [texture.resource_path if not texture.resource_path.is_empty() else str(texture.get_rid()),emphasis]
	if _glowing.has(key): return _glowing[key]
	var alphas: Array = EMPHASIS_RINGS if emphasis else GLOW_RINGS
	var image := texture.get_image()
	if image==null:
		_glowing[key] = texture
		return texture
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var w := image.get_width()+GLOW_PAD*2
	var h := image.get_height()+GLOW_PAD*2
	var padded := Image.create(w,h,false,Image.FORMAT_RGBA8)
	padded.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i(GLOW_PAD,GLOW_PAD))
	var solid := PackedByteArray()
	solid.resize(w*h)
	for y in range(h):
		for x in range(w): solid[y*w+x] = 1 if padded.get_pixel(x,y).a>=0.5 else 0
	var rings := PackedByteArray()
	rings.resize(w*h)
	for ring in range(1,alphas.size()+1):
		for y in range(h):
			for x in range(w):
				if solid[y*w+x] or rings[y*w+x]: continue
				var touches := false
				for dy in range(-1,2):
					for dx in range(-1,2):
						var nx := x+dx
						var ny := y+dy
						if nx<0 or ny<0 or nx>=w or ny>=h: continue
						var index := ny*w+nx
						if (ring==1 and solid[index]) or (ring>1 and rings[index]==ring-1): touches = true
				if touches: rings[y*w+x] = ring
	for y in range(h):
		for x in range(w):
			var ring := rings[y*w+x]
			if ring>0: padded.set_pixel(x,y,Color(GLOW,float(alphas[ring-1])))
	var result := ImageTexture.create_from_image(padded)
	_glowing[key] = result
	return result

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
