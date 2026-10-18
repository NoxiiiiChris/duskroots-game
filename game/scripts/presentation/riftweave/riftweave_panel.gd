class_name RiftweavePanel
extends Control
## The detail page's panel (plan progression.md §6.2, user 2026-10-14 and
## 2026-10-15; the approved mockups tools/ui_concepts/riftweave/
## detail_mockups_r12.py): the focused node on a slab of three columns, at the
## left its medallion with name, stages and the button, beside it the sides'
## columns (RiftweaveSides). A node with stages, a keystone and a seam turn to
## a back for what matters less; a node no root reaches has one side. The turn
## runs about the upright axis at the world's beat, its content squashed with
## it, every width whole texels; the face changes at the edge. Three layers:
## the stone's face (RiftweaveFace: slate, fields, relief, light, veins,
## spores), the pixels of frame and content, the words on a linear child; the
## last two walk the same layout, only when the state, the focus, the side or
## the input device changes. Local origin: the slab's top left.

## Where the panel lies on the detail page and how large it is (the mockups').
const AT := Vector2(20.0,270.0)
const SIZE := Vector2(1400.0,614.0)
## Canvas units per art pixel of the medallion, the gems and the parts: the page's texel.
const ZOOM := int(RiftweaveArt.TEXEL)
## The columns' left edges and widths.
const LEFT := 40.0
const MID := 390.0
const RIGHT := 910.0
const MID_W := 480.0
const RIGHT_W := 450.0
## The frames every side may lay, made once: key -> [frame, size in canvas
## units, its face]. The slab is cut out over the stone's face; plaques and
## cards take the slate as their face, the tablets keep theirs (user 2026-10-14).
const FRAMES := {
	"slab":["slab",SIZE,RiftweaveArt.FACE_CLEAR],
	"name":["plaque",Vector2(300.0,64.0),RiftweaveArt.FACE_SLATE],
	"button":["card",Vector2(300.0,56.0),RiftweaveArt.FACE_SLATE],
	"stage":["plaque",Vector2(MID_W,104.0),RiftweaveArt.FACE_SLATE],
	"level":["plaque",Vector2(MID_W,46.0),RiftweaveArt.FACE_SLATE],
	"spell":["card",Vector2(MID_W,200.0),RiftweaveArt.FACE_SLATE],
	"lore":["tablet",Vector2(MID_W,230.0),RiftweaveArt.FACE_OWN],
	"lore_wide":["tablet",Vector2(RIGHT+RIGHT_W-MID,230.0),RiftweaveArt.FACE_OWN],
	"hint":["tablet",Vector2(RIGHT_W,140.0),RiftweaveArt.FACE_OWN],
	"rune_lore":["tablet",Vector2(MID_W,150.0),RiftweaveArt.FACE_OWN],
}
## The medallion column: its middle, the medallion, the name plaque and its
## line, the kind line, the gems, the stage line, the button card and its
## line, the line to the other side (the mockups' places).
const MEDAL_X := LEFT+150.0
const MEDAL_Y := 126.0
const NAME_TOP := 206.0
const NAME_Y := 238.0
const NAME_SIZE := 28
const KIND_Y := 292.0
const GEMS_Y := 332.0
const GEM_DX := 38.0
const STAGE_Y := 368.0
const BUTTON_TOP := 406.0
const BUTTON_Y := 434.0
const TURN_Y := 492.0
const NO_ROOT_Y := 374.0
const LINE_SIZE := 18
const SMALL_SIZE := 16
## A rune name's glyph pixels: large while it is short, a step smaller beyond.
const RUNE_TITLE := 4
const RUNE_TITLE_LETTERS := 9
## A heading's size, colour (the sockets' lit bronze) and an unlit one's.
const HEADING_SIZE := 20
const BRONZE := Color8(229,196,96)
const BRONZE_DIM := Color8(178,126,63)
const GREY := Color8(120,126,140)
const DIM_TEXT := Color8(84,90,104)
const DOT := "  ·  "
## Lines of running text: their gap, and the gap of rune lines.
const WRAP_GAP := 6.0
const RUNE_LINE_GAP := 8.0
## A frame or a gem of a node no root reaches is this bright.
const RUNE_LIGHT := 0.7
## The panel's width share per beat of a turn; the face changes at SWAP. A
## width is a whole number of TURN_GRAIN (even texels keep its middle on the
## grid) and never falls below TURN_MIN.
const TURN := [0.62,0.28,0.04,0.28,0.62]
const SWAP := 2
const TURN_GRAIN := RiftweaveArt.TEXEL*2.0
const TURN_MIN := 24.0
## Where a click turns the panel or works the button (half sizes round their lines).
const CLICK_HALF := Vector2(150.0,16.0)

var art: RiftweaveArt
var tree: RiftweaveTree
var nodes: RiftweaveNodes
var progress: RiftweaveProgress
var focus := ""
var back := false
var accent := RiftweaveArt.PALE
## The beat of a running turn (-1: none).
var turn_step := -1
## The pass under way: the canvas the pixels go on, or the one the words go on.
var pixels: CanvasItem
var words: CanvasItem
var language := ""
var _frames: Dictionary = {}
var _face := RiftweaveFace.new()
var _content := Control.new()
var _words := Control.new()

func configure(source: RiftweaveArt, data: RiftweaveTree, sockets: RiftweaveNodes) -> void:
	art = source
	tree = data
	nodes = sockets
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = AT
	size = SIZE
	pivot_offset = SIZE*0.5
	_face.configure(art,tree)
	add_child(_face)
	for layer: Control in [_content,_words]:   # every layer spans the panel: its rect is its visibility rect
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.size = SIZE
		add_child(layer)
	_words.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_content.draw.connect(_draw_content)
	_words.draw.connect(_draw_words)
	for key: String in FRAMES:   # every frame of every side, ahead of any opening
		var made := art.nine(FRAMES[key][0],Vector2i((FRAMES[key][1] as Vector2)/RiftweaveArt.TEXEL),FRAMES[key][2])
		if made!=null: _frames[key] = made
	for element: String in RiftFx.STYLES: art.tinted("gem_full",RiftweaveArt.accent(element))
	art.ink_disc(RiftweaveSides.SEAL_INK)
	RiftweaveKeys.warm()

## The focused node `id` in the player's state; a new node shows its front.
func show_state(state: RiftweaveProgress, id: String) -> void:
	progress = state
	accent = RiftweaveArt.accent(state.element)
	if id!=focus:
		focus = id
		back = false
		_rest()
	if tree.has_node_id(id): _face.show_strand(state.element,int(tree.branches_of(id)[0]))
	redraw()

func redraw() -> void:
	_content.queue_redraw()
	_words.queue_redraw()

## One beat of the stone's life: the veins' pulse, the spores.
func live(beat: int) -> void:
	_face.step(beat)

## The front, at rest.
func front() -> void:
	if not back and not turning(): return
	back = false
	_rest()
	redraw()

## A node no root reaches has one side, and the core none.
func one_sided() -> bool:
	return not tree.has_node_id(focus) or progress==null or progress.node_state(focus)==RiftweaveProgress.State.DORMANT

## Starts a turn to the other side; false when the panel has one side or turns already.
func turn() -> bool:
	if one_sided() or turning(): return false
	turn_step = 0
	_squash()
	return true

func turning() -> bool:
	return turn_step>=0

## One beat of a running turn.
func step() -> void:
	if not turning(): return
	turn_step += 1
	if turn_step>=TURN.size(): _rest()
	else: _squash()

## What a click at `point` (in the viewport) does on the panel: TURN on the
## line to the other side, TAKE or REFUND on the button, NONE elsewhere.
func act_at(point: Vector2) -> RiftweaveInput.Act:
	if progress==null or one_sided() or turning(): return RiftweaveInput.Act.NONE
	var local := get_global_transform_with_canvas().affine_inverse()*point
	if Rect2(Vector2(MEDAL_X,TURN_Y)-CLICK_HALF,CLICK_HALF*2.0).has_point(local): return RiftweaveInput.Act.TURN
	if progress.node_state(focus)==RiftweaveProgress.State.SEALED: return RiftweaveInput.Act.NONE
	if Rect2(Vector2(LEFT,BUTTON_TOP),FRAMES["button"][1] as Vector2).has_point(local):
		return RiftweaveInput.Act.REFUND if _full() else RiftweaveInput.Act.TAKE
	return RiftweaveInput.Act.NONE

func _squash() -> void:
	if turn_step==SWAP:
		back = not back
		redraw()
	var width := maxf(roundf(SIZE.x*float(TURN[turn_step])/TURN_GRAIN)*TURN_GRAIN,TURN_MIN)
	scale = Vector2(width/SIZE.x,1.0)

func _rest() -> void:
	turn_step = -1
	scale = Vector2.ONE

func _draw_content() -> void:
	pixels = _content
	words = null
	_lay()

func _draw_words() -> void:
	pixels = null
	words = _words
	_lay()

func _lay() -> void:
	if art==null or progress==null or not tree.has_node_id(focus): return
	language = TranslationServer.get_locale()
	frame("slab",Vector2.ZERO)
	_medallion_column()
	RiftweaveSides.lay(self)

func _medallion_column() -> void:
	var node := tree.node(focus)
	var state := progress.node_state(focus)
	var dormant := state==RiftweaveProgress.State.DORMANT
	var name_text := t(node.get("name"))
	medallion(focus,Vector2(MEDAL_X,MEDAL_Y),ZOOM)
	frame("name",Vector2(LEFT,NAME_TOP))
	if dormant:
		runes(Vector2(MEDAL_X,NAME_Y),name_text,RUNE_TITLE if name_text.length()<RUNE_TITLE_LETTERS else RUNE_TITLE-1,GREY,true)
	else:
		middle(Vector2(MEDAL_X,NAME_Y),name_text,NAME_SIZE,RiftweaveArt.PALE,true,0.5)
	middle(Vector2(MEDAL_X,KIND_Y),_kind_line(),SMALL_SIZE,GREY,false,0.5)
	gems(Vector2(MEDAL_X,GEMS_Y),tree.stages(focus),progress.rank(focus))
	if dormant:
		middle(Vector2(MEDAL_X,NO_ROOT_Y),s("NO_ROOT"),LINE_SIZE-1,GREY,false,0.5)
		return
	middle(Vector2(MEDAL_X,STAGE_Y),s("STAGE",{"rank":progress.rank(focus),"stages":tree.stages(focus)}),LINE_SIZE,accent,false,0.5)
	frame("button",Vector2(LEFT,BUTTON_TOP))
	if state==RiftweaveProgress.State.SEALED:
		middle(Vector2(MEDAL_X,BUTTON_Y),s("RING_CLOSED"),LINE_SIZE,GREY,true,0.5)
	elif _full():
		key_hint(Vector2(MEDAL_X,BUTTON_Y),"refund",s("TAKE_BACK"),LINE_SIZE,RiftweaveArt.PALE,0.5,true)
	else:
		key_hint(Vector2(MEDAL_X,BUTTON_Y),"take",s("TAKE"),LINE_SIZE,RiftweaveArt.PALE if progress.can_take(focus) else GREY,0.5,true)
	key_hint(Vector2(MEDAL_X,TURN_Y),"turn",s("TO_FRONT" if back else "TO_BACK"),SMALL_SIZE,GREY,0.5)

func _full() -> bool:
	return progress.rank(focus)>=tree.stages(focus)

## "<strand> · Ring <n> · <kind>"; a seam names both strands.
func _kind_line() -> String:
	var names: Array = []
	for index: Variant in tree.branches_of(focus): names.append(t(tree.branches[int(index)].get("name")))
	var ring: String = RiftweaveTexts.ROMAN[clampi(tree.ring_of(focus),0,RiftweaveTexts.ROMAN.size()-1)]
	return " / ".join(names)+DOT+s("RING_N",{"ring":ring})+DOT+s("KIND_"+String(tree.node(focus).get("kind","node")))

# ---- drawing, for both passes ------------------------------------------------

## A text of the data in the screen's language.
func t(value: Variant) -> String:
	return RiftweaveTree.text(value,language)

## A string of the tree's table, its fields filled.
func s(key: String, fields := {}) -> String:
	return t(tree.strings.get(key)).format(fields)

## Frame `key` of FRAMES with its top left at `at`.
func frame(key: String, at: Vector2, light := 1.0) -> void:
	if pixels!=null and _frames.has(key):
		var picture: Texture2D = _frames[key]
		pixels.draw_texture_rect(picture,Rect2(at,picture.get_size()*RiftweaveArt.TEXEL),false,Color(light,light,light))

## Atlas sprite `id` centred on `at`, `zoom` canvas units per art pixel.
func part(id: String, at: Vector2, zoom: int, light := 1.0) -> void:
	var source := art.region(id)
	if pixels==null or source.size==Vector2.ZERO: return
	var extent := source.size*zoom
	pixels.draw_texture_rect_region(art.textures.parts,Rect2((at-(extent*0.5).floor()).round(),extent),source,Color(light,light,light))

## A stage gem at ZOOM centred on `at`, lit in the element's colour when `full`.
func gem(full: bool, at: Vector2, light := 1.0) -> void:
	if pixels==null: return
	if not full:
		part("gem_empty",at,ZOOM,light)
		return
	var picture := art.tinted("gem_full",accent)
	if picture==null: return
	var extent := picture.get_size()*ZOOM
	pixels.draw_texture_rect(picture,Rect2((at-(extent*0.5).floor()).round(),extent),false,Color(light,light,light))

## `total` gems in a row round `at`, the first `done` lit.
func gems(at: Vector2, total: int, done: int, light := 1.0) -> void:
	for i in total: gem(i<done,Vector2(roundf(at.x+(i-(total-1)*0.5)*GEM_DX),at.y),light)

## Node `id`'s medallion (RiftweaveNodes.draw_medallion) centred on `at`.
func medallion(id: String, at: Vector2, zoom: int, outline := RiftweaveNodes.FRAME_OWN) -> void:
	if pixels!=null: nodes.draw_medallion(pixels,id,at,zoom,outline)

func heading(at: Vector2, value: String, lit := true) -> void:
	line(at,value,HEADING_SIZE,BRONZE if lit else GREY)

## A line of text whose top left is `at` (its ascender's top, like the mockups').
func line(at: Vector2, value: String, size: int, colour: Color, bold := true, anchor := 0.0) -> void:
	middle(at+Vector2(0,_font(bold).get_ascent(size)*0.5),value,size,colour,bold,anchor)

## A line of text whose middle lies on `at`.
func middle(at: Vector2, value: String, size: int, colour: Color, bold := true, anchor := 0.0) -> void:
	if words!=null: RiftweaveTexts.write(words,at,value,size,colour,bold,anchor)

## An input hint (RiftweaveKeys) whose middle lies on `at`.
func key_hint(at: Vector2, name: String, word: String, size: int, colour: Color, anchor := 0.0, bold := false) -> void:
	RiftweaveKeys.hint(pixels,words,at,name,word,size,colour,anchor,bold)

## Text broken to `width` from its top left `at`; returns the y below it.
func wrapped(at: Vector2, value: String, size: int, width: float, colour := RiftweaveArt.PALE, bold := false) -> float:
	var font := _font(bold)
	var y := at.y
	var run := ""
	for word: String in value.split(" ",false):
		var trial := (run+" "+word).strip_edges()
		if not run.is_empty() and font.get_string_size(trial,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
			line(Vector2(at.x,y),run,size,colour,bold)
			y += size+WRAP_GAP
			run = word
		else:
			run = trial
	if not run.is_empty():
		line(Vector2(at.x,y),run,size,colour,bold)
		y += size+WRAP_GAP
	return y

## `value` in pixel runes, `zoom` canvas units per glyph pixel, from its top left
## `at` or, `centred`, round it.
func runes(at: Vector2, value: String, zoom: int, colour: Color, centred := false) -> void:
	if pixels!=null: RiftweaveTexts.runes(pixels,art,at,value,zoom,colour,centred)

## Runes broken to `width` from their top left `at`, ZOOM canvas units per
## glyph pixel (the mockups' running runes); returns the y below them.
func rune_lines(at: Vector2, value: String, width: float, colour: Color) -> float:
	var zoom := ZOOM
	var tall := art.region("rune_0").size.y*zoom+RUNE_LINE_GAP
	var y := at.y
	var run := ""
	for word: String in value.split(" ",false):
		var trial := (run+" "+word).strip_edges()
		if not run.is_empty() and RiftweaveTexts.rune_width(art,trial,zoom)>width:
			runes(Vector2(at.x,y),run,zoom,colour)
			y += tall
			run = word
		else:
			run = trial
	if not run.is_empty():
		runes(Vector2(at.x,y),run,zoom,colour)
		y += tall
	return y

static func _font(bold: bool) -> Font:
	return DuskrootTypography.SCREEN_BOLD if bold else DuskrootTypography.SCREEN_REGULAR
