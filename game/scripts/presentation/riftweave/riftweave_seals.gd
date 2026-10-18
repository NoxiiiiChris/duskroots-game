class_name RiftweaveSeals
extends Control
## The eight sealed sockets of the Ancients in the deep (plan progression.md
## §6.2), one glimmering after the other at the world's beat (frames of the
## art's atlas, derived from the sealed socket by the export). Drawn at one
## canvas unit per art pixel like every socket; redrawn on a beat.
## Local origin: the root layer's top left texel.

const LOOP := RiftweaveArt.LOOP
const PREFIX := "ancient."
const SEALS := 8
const FRAMES := ["sealed_glimmer_1","sealed_glimmer_2","sealed_glimmer_2","sealed_glimmer_1"]
const FRAME_BEATS := 2
const DELAY := 9                   # beats between two seals' glimmer
const SEALED := "sealed"

var art: RiftweaveArt
var beat := 0
var _places: Array[Vector2] = []

func configure(source: RiftweaveArt) -> void:
	art = source
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in SEALS:
		_places.append(art.socket(PREFIX+str(i))*RiftweaveArt.TEXEL)

## The sprite seal `index` shows at `at_beat`: a glimmer frame or the plain seal.
@warning_ignore("integer_division")
static func frame(index: int, at_beat: int) -> String:
	var at := (at_beat+index*DELAY)%LOOP/FRAME_BEATS
	return FRAMES[at] if at<FRAMES.size() else SEALED

## Where seal `index` sits, in canvas units from the root layer's top left.
func place(index: int) -> Vector2:
	return _places[index] if index>=0 and index<_places.size() else Vector2.ZERO

func step(next: int) -> void:
	beat = next
	queue_redraw()

func _draw() -> void:
	if art==null: return
	for i in _places.size():
		var source := art.region(frame(i,beat))
		if source.size!=Vector2.ZERO and _places[i].x>=0.0:   # a seal the art lacks stays away
			draw_texture_rect_region(art.textures.parts,Rect2((_places[i]-(source.size/2.0).floor()),source.size),source)
