class_name RiftweavePage
extends Control
## The Rissgeflecht's scrolling page (plan progression.md §6.2): the root
## layer's top left lies GROUND canvas units below the page's top, where the
## live world meets the soil; on it the bed with its life, the roots, the
## drawn light and the sealed sockets, in that order. Built once with the
## app's UI; the screen moves it by its scroll and hands it each beat.

## Canvas units from the page's top to the root layer's top (the sample's).
const GROUND := 250.0

var art: RiftweaveArt
var bed := RiftweaveBed.new()
var roots := RiftweaveRoots.new()
var light := RiftweaveLight.new()
var seals := RiftweaveSeals.new()

func configure(source: RiftweaveArt) -> void:
	art = source
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bed.configure(art)
	roots.configure(art)
	seals.configure(art)
	light.configure(art,seals)
	for layer: Control in [bed,roots,light,seals]:
		layer.position = Vector2(0,GROUND)
		# A Control's own rect is its visibility rect: a layer of no size whose
		# corner leaves the screen (the deep scrolls it up) would draw nothing.
		layer.size = roots.size
		add_child(layer)
	size = Vector2(roots.size.x,GROUND+roots.size.y)

## The player's state: which roots are grown, the element's colours, the light.
func show_state(progress: RiftweaveProgress, growing := "", share := 1.0) -> void:
	roots.colour(progress.element)
	roots.set_fills(art.fills(progress,growing,share))
	light.show_state(progress)

func step(beat: int) -> void:
	bed.step(beat)
	roots.step(beat)
	light.step(beat)
	seals.step(beat)
