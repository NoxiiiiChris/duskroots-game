class_name SheetFrame
extends Texture2D
## A creature frame read from a sheet page (performance package 6s): drawn as
## a quad of the frame's whole canvas, exactly as a frame of its own is drawn,
## while every shader of the creature reads its texels from `page` through the
## one texel reader (dr_frame_texel.gdshaderinc,
## SpriteAnimationSystem.read_frame). A cropped AtlasTexture is drawn as a quad
## of its region only: its float UVs pick other texels at texel boundaries and
## its shadow twin rasterises differently (measured 2026-10-16, Documentation/
## plan/performance.md, package 6s). It has no texture of its own (no RID): a
## sprite showing it draws nothing without a material that reads it.

## The sheet page its texels lie on.
var page: Texture2D
## The region of `page` it shows.
var region := Rect2i()
## Where that region lies on the canvas.
var at := Vector2i()
## The frame's canvas (library.json frame_size).
var canvas := Vector2i.ONE
## A coded page's palette (256 x 1, CreatureSheets.palettes): the frame's colours; null on a page of colours.
var palette: Texture2D
## Whether that page's upper codes are pixels lit from inside (dr_frame_lit_gain).
var lit := false

func _init(on_page: Texture2D = null, page_region := Rect2i(), on_canvas := Vector2i(), canvas_size := Vector2i.ONE, page_palette: Texture2D = null, page_lit: bool = false) -> void:
	page = on_page
	region = page_region
	at = on_canvas
	canvas = canvas_size
	palette = page_palette
	lit = page_lit

func _get_width() -> int:
	return canvas.x

func _get_height() -> int:
	return canvas.y

func _has_alpha() -> bool:
	return true
