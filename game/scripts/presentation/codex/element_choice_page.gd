class_name ElementChoicePage
extends CodexPage
## The element choice as a codex page (A4.95): the Rissgeflecht core in the
## chosen element's colour with its symbol, the element's name and line, the
## base elements' symbols in a row to pick from, and the confirm button. Presentation only: the choice is validated
## where the world is opened (DuskrootWorld.choose_player_element). Used for
## a new world and for a world that has no element yet; A5 reuses it when a
## player first joins another player's world.

signal confirmed(element: String)

const ELEMENT_KEYS := {"nature":"ELEMENT_NATURE","earth":"ELEMENT_EARTH","water":"ELEMENT_WATER",
	"flame":"ELEMENT_FLAME","frost":"ELEMENT_FROST"}

var element := ""
var core: RiftCore
var _name: Label
var _line: Label
var _rows := {}

func _init(heading_text: String = "", confirm_text: String = "", chosen: String = "", width: int = CodexPage.DEFAULT_WIDTH) -> void:
	super._init(width)
	heading(heading_text)
	core = RiftCore.new()
	core.name = "RiftCore"
	add(core)
	_name = line("",INK_DARK)
	_name.name = "ElementName"
	_line = line("",INK_DIM)
	_line.name = "ElementLine"
	_rows = symbol_row(Entity.BASE_ELEMENTS,choose)
	for id: String in _rows: (_rows[id] as Control).name = "Element_"+id
	spacer()
	var confirm := button(confirm_text,func() -> void: confirmed.emit(element))
	confirm.name = "ElementConfirm"
	choose(chosen if _rows.has(chosen) else Entity.BASE_ELEMENTS[0])

func choose(id: String) -> void:
	if not _rows.has(id): return
	element = id
	core.colour = ElementMatrix.palette(id).hud
	core.symbol = ElementSymbols.texture(id,ElementSymbols.STYLE_ELEMENT,ElementSymbols.SIZE_SMALL)
	_name.text = DuskrootLocale.t(ELEMENT_KEYS[id])
	_line.text = DuskrootLocale.t(ELEMENT_KEYS[id]+"_LINE")
	for other: String in _rows: (_rows[other] as CodexPage.InkSymbol).marked = other==id
