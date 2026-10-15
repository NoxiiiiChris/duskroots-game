class_name RiftweaveDetail
extends Control
## The Rissgeflecht's detail page (plan progression.md §6.2, user 2026-10-14;
## the approved mockups tools/ui_concepts/riftweave/detail_mockups_r12.py): the
## tree as a strip across the top with the live world at its left, and below
## it the page's dark ground, where the focused node's panel lies. Built once
## with the app's UI and shown instead of the scrolling page at the detail
## stop; hidden, it draws nothing.

## The mockups' ground under the strip.
const GROUND := Color8(8,10,16)

var strip := RiftweaveStrip.new()

func configure(art: RiftweaveArt, tree: RiftweaveTree, nodes: RiftweaveNodes) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = RiftweaveFraming.LAYOUT
	strip.name = "Strip"
	strip.configure(art,tree,nodes)
	add_child(strip)

## The focused node `id`'s strand in the player's state (`growing`: node id ->
## share of a root still growing).
func show_state(progress: RiftweaveProgress, id: String, growing := {}) -> void:
	strip.show_state(progress,id,growing)

## Only the roots' growth, beat by beat.
func show_growth(growing: Dictionary) -> void:
	strip.show_growth(growing)

## The focus on `id`; nothing is redrawn while it stays (the mouse moves on a node).
func set_focus(id: String) -> void:
	strip.set_focus(id)

## The node of the strand next to the focus in `direction` (-1 left, +1 right).
func beside(id: String, direction: int) -> String:
	return strip.beside(id,direction)

## The strand's node under `pointer` (in the viewport), or "" for none.
func under(pointer: Vector2) -> String:
	return strip.under(strip.get_global_transform_with_canvas().affine_inverse()*pointer)

func _draw() -> void:
	draw_rect(Rect2(0.0,strip.size.y,size.x,size.y-strip.size.y),GROUND)
