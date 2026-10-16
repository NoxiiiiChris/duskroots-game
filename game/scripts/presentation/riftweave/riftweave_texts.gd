class_name RiftweaveTexts
extends Control
## The Rissgeflecht's words on the page (plan progression.md §6.2): the title,
## beside the figure the core's element and rank, the free points and one line
## for the focused node (name, stage and what can be done; a rune node shows
## its hint, a sealed one the deed it waits for), and the strands' names. The
## crisp screen font, never pixel art, filtered linearly on the scaled canvas.
## Texts come only from the tree's data and the UI table. Redrawn when the
## state or the focus changes. Local origin: the root layer's top left texel.

const Typography := preload("res://scripts/presentation/duskroot_typography.gd")
## The title at the page's top left (the root layer begins RiftweavePage.GROUND below it).
const TITLE_AT := Vector2(24.0,20.0-RiftweavePage.GROUND)
const TITLE_SIZE := 30
## The block beside the figure: offset from the core, line height, sizes.
const BLOCK := Vector2(60.0,-96.0)
const LINE := 28.0
const HEAD_SIZE := 24
const LINE_SIZE := 18
## A strand's name beside its first node.
const NAME_OFFSET := Vector2(42.0,-30.0)
const NAME_SIZE := 18
const OUTLINE := 4
## Every size the screen's words are drawn at (page, strip, panel and its
## sides, input lines), each with and without OUTLINE. Their glyphs are
## rastered at the app's start (warm), never at a first opening (6f reading
## 2026-10-16: the first detail page rastered 356 glyphs in a 22 ms frame).
const SIZES := [15,16,17,18,19,20,21,22,24,28,30]
## What the code fills into the tree's texts besides words: digits, decimal
## marks and signs, and the brackets of an input shown by its label.
const FILLED := "0123456789,.:/+-%[]"
## The size the texts are shaped at to find their glyphs (a glyph's index is the same at every size).
const SHAPE_SIZE := 16
## The rune script's spacing in glyph pixels (the codex pixel font's).
const RUNE_GAP := 1.0
const RUNE_SPACE := 3.0
const INK := RiftweaveArt.INK
const PALE := RiftweaveArt.PALE
const ROMAN := ["","I","II","III","IV","V","VI"]

## Whether the screen font's glyphs are rastered (once per app; the font's cache is shared).
static var _warm := false

var art: RiftweaveArt
var tree: RiftweaveTree
var progress: RiftweaveProgress
var focus := RiftweaveTree.CORE
var _accent := PALE

## Rasters the glyphs of every text the screen draws into the screen font's
## cache, both weights, every size of SIZES with and without OUTLINE, once
## per app, with the app's UI: a first draw of the words finds them. The texts
## are `source`'s, the elements' names, the marks the pages put between words
## and FILLED; shaping them finds the glyphs a character alone does not
## (ligatures). A character the font lacks has no glyph to raster.
static func warm(source: RiftweaveTree) -> void:
	if _warm: return
	_warm = true
	var texts := PackedStringArray([FILLED,RiftweavePanel.DOT,RiftweaveStrip.DOT,RiftweaveSides.ARROW,RiftweaveSides.QUOTE])
	texts.append_array(PackedStringArray(ROMAN))
	for element: String in RiftFx.STYLES:
		if not element.is_empty() and element!=RiftFx.OUT_OF_REACH: texts.append(DuskrootLocale.t("ELEMENT_"+element.to_upper()))
	for value: Variant in [source.title,source.branches,source.nodes,source.spells,source.forms,source.lenses,source.core_ranks,source.spell_levels,source.strings]:
		_collect(value,texts)
	var text := " ".join(texts)
	var server := TextServerManager.get_primary_interface()
	for font: Font in [Typography.SCREEN_REGULAR,Typography.SCREEN_BOLD]:
		var shaped := server.create_shaped_text()
		server.shaped_text_add_string(shaped,text,font.get_rids(),SHAPE_SIZE)
		var glyphs := {}   # font RID -> {glyph index: true}
		for glyph: Dictionary in server.shaped_text_get_glyphs(shaped):
			if int(glyph.index)>0 and (glyph.font_rid as RID).is_valid():   # a missing character keeps its code point and no font
				(glyphs.get_or_add(glyph.font_rid,{}) as Dictionary)[int(glyph.index)] = true
		server.free_rid(shaped)
		for rid: RID in glyphs:
			for size: int in SIZES:
				for outline: int in [0,OUTLINE]:
					for index: int in glyphs[rid]: server.font_render_glyph(rid,Vector2i(size,outline),index)

## Every string inside `value` (the tree's nested texts) appended to `into`.
static func _collect(value: Variant, into: PackedStringArray) -> void:
	match typeof(value):
		TYPE_STRING: into.append(value)
		TYPE_DICTIONARY:
			for key: Variant in value: _collect(value[key],into)
		TYPE_ARRAY:
			for item: Variant in value: _collect(item,into)

func configure(source: RiftweaveArt, nodes: RiftweaveTree) -> void:
	art = source
	tree = nodes
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func show_state(state: RiftweaveProgress) -> void:
	progress = state
	_accent = RiftweaveArt.accent(state.element)
	queue_redraw()

func set_focus(id: String) -> void:
	if id==focus: return
	focus = id
	queue_redraw()

func _draw() -> void:
	if art==null or progress==null: return
	var language := TranslationServer.get_locale()
	write(self,TITLE_AT,RiftweaveTree.text(tree.title,language),TITLE_SIZE,PALE,true)
	var core := art.socket(RiftweaveTree.CORE)*RiftweaveArt.TEXEL
	var element := DuskrootLocale.t("ELEMENT_"+progress.element.to_upper()) if not progress.element.is_empty() else ""
	var rank: String = ROMAN[clampi(progress.core_rank(),0,ROMAN.size()-1)]
	write(self,core+BLOCK,_fill(tree.strings.get("CORE_RANK"),{"element":element,"rank":rank}),HEAD_SIZE,PALE,true)
	write(self,core+BLOCK+Vector2(0,LINE),_fill(tree.strings.get("FREE"),{"free":progress.free}),LINE_SIZE,_accent,false)
	write(self,core+BLOCK+Vector2(0,LINE*2),focus_line(language),LINE_SIZE,PALE,false)
	for index in tree.branches.size():
		var first := _first_node(index)
		if first.is_empty(): continue
		write(self,art.socket(first)*RiftweaveArt.TEXEL+NAME_OFFSET,RiftweaveTree.text(tree.branches[index].name,language),NAME_SIZE,PALE,true)

## The one line for the focused node (user 2026-10-15): name · stage · what can be done.
func focus_line(language: String) -> String:
	if focus==RiftweaveTree.CORE: return RiftweaveTree.text(tree.title,language)
	var node := tree.node(focus)
	match progress.node_state(focus):
		RiftweaveProgress.State.DORMANT:
			return "%s: %s" % [RiftweaveTree.text(tree.strings.get("HINT"),language),RiftweaveTree.text(node.hint,language)]
		RiftweaveProgress.State.SEALED:
			var closed: Dictionary = progress.closed_rings(focus)[0]
			return "%s %s" % [_fill(tree.strings.get("DEED"),{"ring":ROMAN[int(closed.ring)]}),RiftweaveTree.text(tree.deed(int(closed.branch),int(closed.ring)),language)]
	var parts := [RiftweaveTree.text(node.name,language),_fill(tree.strings.get("STAGE"),{"rank":progress.rank(focus),"stages":tree.stages(focus)})]
	if progress.can_take(focus): parts.append(RiftweaveTree.text(tree.strings.get("TAKE"),language))
	return "  ·  ".join(parts)

func _fill(value: Variant, fields: Dictionary) -> String:
	return RiftweaveTree.text(value,TranslationServer.get_locale()).format(fields)

## The strand's node on the first ring.
func _first_node(index: int) -> String:
	for id: String in tree.nodes:
		var node := tree.node(id)
		if node.kind!=RiftweaveTree.SEAM and int(node.branch)==index and tree.ring_of(id)==1: return id
	return ""

## `value` in the screen font on `canvas`, its line's middle on `at`; `anchor`
## 0 starts it at `at`, 0.5 centres it, 1 ends it there.
static func write(canvas: CanvasItem, at: Vector2, value: String, size: int, colour: Color, bold: bool, anchor := 0.0) -> void:
	if value.is_empty(): return
	var font: Font = Typography.SCREEN_BOLD if bold else Typography.SCREEN_REGULAR
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x if anchor!=0.0 else 0.0
	var base := (at+Vector2(-width*anchor,font.get_ascent(size)*0.5)).round()   # whole pixels keep the glyphs crisp
	canvas.draw_string_outline(font,base,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,OUTLINE,INK)
	canvas.draw_string(font,base,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,colour)

## `value` in the codex's pixel runes on `canvas` (the prototype's rule: upper
## case, ß as SS, a letter or digit takes rune code % count; a space or a mark
## leaves a narrow gap), `zoom` canvas units per glyph pixel, its middle on
## `at` when `centred`, else its top left.
static func runes(canvas: CanvasItem, art: RiftweaveArt, at: Vector2, value: String, zoom: int, colour: Color, centred := true) -> void:
	var text := value.to_upper().replace("ß","SS")
	var count := int(art.parts.get("rune_count",0))
	if count<=0: return
	var glyph := art.region("rune_0").size
	var pen := at
	if centred: pen -= Vector2(rune_width(art,value,1),glyph.y)*zoom*0.5
	pen = pen.round()
	for letter: String in text:
		if _is_rune(letter):
			var source := art.region("rune_%d" % (letter.unicode_at(0)%count))
			canvas.draw_texture_rect_region(art.textures.parts,Rect2(pen,source.size*zoom),source,colour)
		pen.x += ((glyph.x if _is_rune(letter) else RUNE_SPACE)+RUNE_GAP)*zoom

## How wide `value` runs in runes at one canvas unit per glyph pixel.
static func rune_width(art: RiftweaveArt, value: String, zoom: int) -> float:
	var glyph := art.region("rune_0").size
	var width := 0.0
	for letter: String in value.to_upper().replace("ß","SS"):
		width += (glyph.x if _is_rune(letter) else RUNE_SPACE)+RUNE_GAP
	return maxf(width-RUNE_GAP,0.0)*zoom

static func _is_rune(letter: String) -> bool:
	return letter.to_lower()!=letter.to_upper() or letter.is_valid_int()
