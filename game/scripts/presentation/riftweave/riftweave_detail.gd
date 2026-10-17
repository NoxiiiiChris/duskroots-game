class_name RiftweaveDetail
extends Control
## The Rissgeflecht's detail page (plan progression.md §6.2, user 2026-10-14
## and 2026-10-15; the approved mockups tools/ui_concepts/riftweave/
## detail_mockups_r12.py): the tree as a strip across the top with the live
## world at its left, and below it on the page's dark ground the focused
## node's panel. Built once with the app's UI and shown instead of the
## scrolling page at the detail stop; hidden, it draws nothing.

## The mockups' ground under the strip.
const GROUND := Color8(8,10,16)

var strip := RiftweaveStrip.new()
var panel := RiftweavePanel.new()

func configure(art: RiftweaveArt, tree: RiftweaveTree, nodes: RiftweaveNodes) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = RiftweaveFraming.LAYOUT
	strip.name = "Strip"
	strip.configure(art,tree,nodes)
	add_child(strip)
	panel.name = "Panel"
	panel.configure(art,tree,nodes)
	add_child(panel)

## The focused node `id`'s strand and panel in the player's state (`growing`:
## node id -> share of a root still growing).
func show_state(progress: RiftweaveProgress, id: String, growing := {}) -> void:
	RiftweaveKeys.follow(true)
	strip.show_state(progress,id,growing)
	panel.show_state(progress,id)

## Only the roots' growth, beat by beat.
func show_growth(growing: Dictionary) -> void:
	strip.show_growth(growing)

## The focus on `id`; nothing is redrawn while it stays (the mouse moves on a node).
func set_focus(id: String) -> void:
	if id==strip.focus: return
	strip.set_focus(id)
	if panel.progress!=null: panel.show_state(panel.progress,id)

## The panel's front, at rest (the page is entered anew).
func front() -> void:
	panel.front()

## Turns the panel to its other side; false when it has one side or turns already.
func turn() -> bool:
	return panel.turn()

## One beat: a running turn steps on, the panel's stone lives.
func step(beat: int) -> void:
	panel.step()
	panel.live(beat)

## The input icons follow the device used last (any reader may have noted it,
## a world prompt before this page): redrawn only when it changed.
func follow_inputs() -> void:
	if not RiftweaveKeys.follow(): return
	strip.redraw()
	panel.redraw()

## The node of the strand next to the focus in `direction` (-1 left, +1 right).
func beside(id: String, direction: int) -> String:
	return strip.beside(id,direction)

## The strand's node under `pointer` (in the viewport), or "" for none.
func under(pointer: Vector2) -> String:
	return strip.under(strip.get_global_transform_with_canvas().affine_inverse()*pointer)

func _draw() -> void:
	draw_rect(Rect2(0.0,strip.size.y,size.x,size.y-strip.size.y),GROUND)
