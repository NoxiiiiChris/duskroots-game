class_name RiftweaveStrip
extends Control
## The tree shrunk to a strip on the detail page (plan progression.md §6.2,
## user 2026-10-14; the approved mockup tools/ui_concepts/riftweave/
## detail_mockups_r12.py strip()): the live world with the figure at the left,
## the core under its feet, the world darkening in steps into the bed's soil,
## where the focused node's strand runs as a root, lit as far as its last
## grown node and growing there texel by texel, with its nodes, their names
## (runes where no root reaches), the focus, and the hints for changing the
## strand and going back up (the device's input icons). Redrawn when the
## state, the focus or the input device changes, and on the beat while a root grows.

const HEIGHT := 256.0
## The live world shows at the left as far as this, and the figure's feet stand here.
const WORLD_WIDTH := 336.0
const FEET := Vector2(168.0,150.0)
## How much of the world is left in each step toward the soil, and the steps' width.
const FADE_SHARES := [0.82,0.62,0.42,0.24,0.1]
const FADE_STEP := 14.0
## The solid world ends this far below the feet.
const FADE_BELOW := 8.0
const STRAND_Y := 200.0
const NODE_X0 := 420.0
const NODE_DX := 168.0
const NAME_DROP := 46.0
const NAME_SIZE := 16
const RUNE_ZOOM := 2
const RUNE_LETTERS := 9
const TITLE_AT := Vector2(24.0,30.0)
const TITLE_SIZE := 24
## The hints end here, the strand's left of the way back.
const HINT_AT := Vector2(1416.0,32.0)
const HINT_SIZE := 16
const GREY := Color8(120,126,140)
const DOT := "  ·  "

var art: RiftweaveArt
var tree: RiftweaveTree
var nodes: RiftweaveNodes
var progress: RiftweaveProgress
var focus := ""
var branch := 0
## node id -> share of its root grown (a root still growing)
var growing: Dictionary = {}
## branch -> its nodes in order along the strip, sorted once
var _strands: Array = []
## The soil's bands round the world, [rect, soil's share], laid out once.
var _bands: Array = []
## The strand's root, lit in the element's colour and dark.
var _lit: Texture2D
var _dark: Texture2D
var _words := Control.new()

func configure(source: RiftweaveArt, data: RiftweaveTree, sockets: RiftweaveNodes) -> void:
	art = source
	tree = data
	nodes = sockets
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(RiftweaveFraming.LAYOUT.x,HEIGHT)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_words.size = size
	_words.draw.connect(_draw_words)
	add_child(_words)
	_strands.clear()
	for index in tree.branches.size(): _strands.append(_sorted(index))
	_bands = _laid_bands()
	for element: String in RiftFx.STYLES: art.turned("root_vein",RiftFx.STYLES[element].core)
	_dark = art.turned("root")

## The focused node `id`'s strand (a seam's first branch); the core shows the first strand.
func show_state(state: RiftweaveProgress, id: String, shares := {}) -> void:
	progress = state
	focus = id
	growing = shares
	branch = int(tree.branches_of(id)[0]) if tree.has_node_id(id) else 0
	_lit = art.turned("root_vein",RiftFx.STYLES.get(state.element,RiftFx.STYLES[""]).core)
	redraw()

func set_focus(id: String) -> void:
	if id==focus or progress==null: return
	show_state(progress,id,growing)

func redraw() -> void:
	queue_redraw()
	_words.queue_redraw()

## Only the roots' growth (beat by beat); the words stay.
func show_growth(shares: Dictionary) -> void:
	growing = shares
	queue_redraw()

## The strand's nodes in order along the strip: by ring, then by their angle.
func strand() -> Array:
	return _strands[branch] if branch>=0 and branch<_strands.size() else []

func node_at(index: int) -> Vector2:
	return Vector2(NODE_X0+index*NODE_DX,STRAND_Y)

## The strand's node beside `id` in `direction` (-1 left, +1 right), staying at
## the ends; a node off the strand (a seam) stands before its ring's first node.
func beside(id: String, direction: int) -> String:
	var ids := strand()
	if ids.is_empty(): return id
	var index := ids.find(id)
	if index>=0: return ids[clampi(index+direction,0,ids.size()-1)]
	var ring := float(tree.node(id).get("ring",0)) if tree.has_node_id(id) else 0.0
	var after := 0
	for other: String in ids:
		if float(tree.node(other).ring)<ring: after += 1
	return ids[clampi(after if direction>0 else after-1,0,ids.size()-1)]

## The strand's node under `point` (the strip's own units), or "" for none.
func under(point: Vector2) -> String:
	var ids := strand()
	for i in ids.size():
		if node_at(i).distance_to(point)<=RiftweaveFocus.REACH: return ids[i]
	return ""

## How far the strand's root is lit: to the last grown node, and a growing
## node's share of the way from there to it.
func lit_until() -> float:
	var ids := strand()
	var grown := FEET.x
	for i in ids.size():
		if progress.rank(ids[i])>0 and not growing.has(ids[i]): grown = maxf(grown,node_at(i).x)
	var out := grown
	for i in ids.size():
		if progress.rank(ids[i])>0 and growing.has(ids[i]): out = maxf(out,lerpf(grown,node_at(i).x,float(growing[ids[i]])))
	return out

## The soil's bands: where nothing of the world is left (right of the steps and
## below them), and each step an L round the solid world, the soil showing as
## much as the world fades; none overlaps another, clipped to the strip.
func fade_bands() -> Array:
	return _bands

func _sorted(index: int) -> Array:
	var out: Array = []
	for id: String in tree.nodes:
		var node := tree.node(id)
		if node.kind!=RiftweaveTree.SEAM and int(node.branch)==index: out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool:
		var ra := float(tree.node(a).get("ring",0))
		var rb := float(tree.node(b).get("ring",0))
		if ra!=rb: return ra<rb
		return float(tree.node(a).get("local",0))<float(tree.node(b).get("local",0)))
	return out

func _draw() -> void:
	if art==null or progress==null or _lit==null or _dark==null: return
	_soil()
	var ids := strand()
	var lit_end := lit_until()
	var x := FEET.x
	var length := _dark.get_width()*RiftweaveArt.TEXEL   # the lit and the dark piece are as long
	while x<size.x:   # whole pieces, the last lit one cut at a whole texel
		var cut := clampf(floorf((lit_end-x)/RiftweaveArt.TEXEL)*RiftweaveArt.TEXEL,0.0,length)
		if cut>0.0: _piece(_lit,x,0.0,cut)
		if cut<length: _piece(_dark,x,cut,length)
		x += length
	nodes.draw_core(self,Vector2(FEET.x,STRAND_Y),false,false)
	for i in ids.size():
		nodes.draw_socket(self,ids[i],node_at(i),ids[i]==focus)
		if progress.node_state(ids[i])==RiftweaveProgress.State.DORMANT:   # runes are pixel art: drawn here, not with the words
			var label := RiftweaveTree.text(tree.node(ids[i]).name,TranslationServer.get_locale())
			RiftweaveTexts.runes(self,art,node_at(i)+Vector2(0,NAME_DROP),label.substr(0,RUNE_LETTERS),RUNE_ZOOM,GREY)
	_hints(self,null,TranslationServer.get_locale())

## The part of root `piece` from `from` to `to` (canvas units along it), its start at `x`.
func _piece(piece: Texture2D, x: float, from: float, to: float) -> void:
	var thick := piece.get_height()*RiftweaveArt.TEXEL
	var source := Rect2(from/RiftweaveArt.TEXEL,0.0,(to-from)/RiftweaveArt.TEXEL,piece.get_height())
	draw_texture_rect_region(piece,Rect2(x+from,STRAND_Y-floorf(thick*0.5),to-from,thick),source)

## The bed's soil behind the strip (ring III's layer round the strand, like the
## mockup), leaving the world at the left in steps.
func _soil() -> void:
	var bed: Texture2D = art.textures.bed
	var top := soil_top()
	for band: Array in _bands:
		var inside: Rect2 = band[0]
		var source := Rect2(inside.position/RiftweaveArt.TEXEL+Vector2(0,top),inside.size/RiftweaveArt.TEXEL)
		draw_texture_rect_region(bed,inside,source,Color(1,1,1,band[1]))

func _laid_bands() -> Array:
	var solid := Vector2(WORLD_WIDTH-FADE_SHARES.size()*FADE_STEP,FEET.y+FADE_BELOW)
	var reach := solid+Vector2.ONE*FADE_SHARES.size()*FADE_STEP
	var laid := [[Rect2(reach.x,0,size.x,HEIGHT),1.0],[Rect2(0,reach.y,reach.x,HEIGHT),1.0]]
	for i in FADE_SHARES.size():
		var soil := 1.0-float(FADE_SHARES[i])
		laid.append([Rect2(solid.x+i*FADE_STEP,0,FADE_STEP,solid.y+i*FADE_STEP),soil])
		laid.append([Rect2(0,solid.y+i*FADE_STEP,solid.x+(i+1)*FADE_STEP,FADE_STEP),soil])
	var out: Array = []
	for band: Array in laid:
		var inside: Rect2 = (band[0] as Rect2).intersection(Rect2(Vector2.ZERO,size))
		if inside.size.x>0.0 and inside.size.y>0.0: out.append([inside,band[1]])
	return out

## "[Q][E] Strang  ·  [↑] zurück zum Baum", ending at HINT_AT: the icons on
## `pixels`, the words on `words` (one pass gives one of them).
func _hints(pixels: CanvasItem, words: CanvasItem, language: String) -> void:
	var back := RiftweaveKeys.hint(pixels,words,HINT_AT,"up",RiftweaveTree.text(tree.strings.get("STRIP_TREE"),language),HINT_SIZE,GREY,1.0)
	var dot := DuskrootTypography.SCREEN_REGULAR.get_string_size(DOT,HORIZONTAL_ALIGNMENT_LEFT,-1,HINT_SIZE).x
	if words!=null: RiftweaveTexts.write(words,HINT_AT-Vector2(back+dot,0),DOT,HINT_SIZE,GREY,false)
	RiftweaveKeys.hint(pixels,words,HINT_AT-Vector2(back+dot,0),"strand",RiftweaveTree.text(tree.strings.get("STRIP_STRAND"),language),HINT_SIZE,GREY,1.0)

## The bed's texel row at the strip's top: ring III's layer's middle meets the strand.
func soil_top() -> float:
	var lines: Array = art.bed.get("lines",[0,0,0])
	return floorf((float(lines[1])+float(lines[2]))*0.5-STRAND_Y/RiftweaveArt.TEXEL)

func _draw_words() -> void:
	if progress==null: return
	var language := TranslationServer.get_locale()
	var title := RiftweaveTree.text(tree.title,language)+DOT+RiftweaveTree.text(tree.branches[branch].name,language)
	RiftweaveTexts.write(_words,TITLE_AT,title,TITLE_SIZE,RiftweaveArt.PALE,true)
	_hints(null,_words,language)
	var ids := strand()
	for i in ids.size():
		if progress.node_state(ids[i])==RiftweaveProgress.State.DORMANT: continue   # in runes, on the strip itself
		var label := RiftweaveTree.text(tree.node(ids[i]).name,language)
		RiftweaveTexts.write(_words,node_at(i)+Vector2(0,NAME_DROP),label,NAME_SIZE,RiftweaveArt.PALE if ids[i]==focus else GREY,ids[i]==focus,0.5)
