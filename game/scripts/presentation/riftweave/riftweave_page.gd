class_name RiftweavePage
extends Control
## The Rissgeflecht's scrolling page (plan progression.md §6.2): the root
## layer's top left lies GROUND canvas units below the page's top, where the
## live world meets the soil; on it the bed with its life, the roots, the
## drawn light, the sockets, the sealed sockets and the words, in that order.
## Built once with the app's UI; the screen moves it by its scroll and hands
## it each beat, the state and the focus.

## Canvas units from the page's top to the root layer's top (the sample's).
const GROUND := 250.0

var art: RiftweaveArt
var bed := RiftweaveBed.new()
var roots := RiftweaveRoots.new()
var light := RiftweaveLight.new()
var nodes := RiftweaveNodes.new()
var seals := RiftweaveSeals.new()
var texts := RiftweaveTexts.new()

func configure(source: RiftweaveArt, tree: RiftweaveTree) -> void:
	art = source
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bed.configure(art)
	roots.configure(art)
	seals.configure(art)
	light.configure(art,seals)
	nodes.configure(art,tree)
	texts.configure(art,tree)
	for layer: Control in [bed,roots,light,nodes,seals,texts]:
		layer.position = Vector2(0,GROUND)
		# A Control's own rect is its visibility rect: a layer of no size whose
		# corner leaves the screen (the deep scrolls it up) would draw nothing.
		layer.size = roots.size
		add_child(layer)
	size = Vector2(roots.size.x,GROUND+roots.size.y)

## The player's state: which roots are grown (`growing`: node id -> share of
## a root still growing), the element's colours, the light, the sockets and the words.
func show_state(progress: RiftweaveProgress, growing := {}) -> void:
	roots.colour(progress.element)
	roots.set_fills(art.fills(progress,growing))
	light.show_state(progress)
	nodes.show_state(progress)
	texts.show_state(progress)

## Only the roots' fills (growing roots, beat by beat).
func show_growth(progress: RiftweaveProgress, growing: Dictionary) -> void:
	roots.set_fills(art.fills(progress,growing))

func set_focus(id: String) -> void:
	nodes.set_focus(id)
	texts.set_focus(id)

func step(beat: int) -> void:
	bed.step(beat)
	roots.step(beat)
	light.step(beat)
	seals.step(beat)
