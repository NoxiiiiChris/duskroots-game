class_name InkPlanet
extends Control
## A world's planet on a codex page (A4.95): a small PlanetPreview rendered
## at its own resolution inside an ink ring with a dot at each quarter. It
## can also hold a preview from outside, shown smaller than it renders: the
## new-world page shows the very planet that later flies to the loading
## screen (release() hands it back).

const DEFAULT_PIXELS := 64
## Ring distance from the planet's edge, and the free edge round the ring.
const RING_GAP := 3
const EDGE := 2
const QUARTERS := 4
const GAP_HALF_ANGLE := 0.09
const RING_STEP := 0.02
const DOT := 2

var preview: PlanetPreview
var planet_pixels := DEFAULT_PIXELS
var _world: WorldDescriptor

func _init(pixels: int = DEFAULT_PIXELS, shared: PlanetPreview = null) -> void:
	planet_pixels = pixels
	var side := planet_pixels+2*(RING_GAP+EDGE)
	custom_minimum_size = Vector2(side,side)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview = shared
	if preview==null:
		preview = PlanetPreview.new()
		preview.name = "PlanetPreview"
		preview.set_resolution(planet_pixels)
	elif preview.get_parent()!=null:
		preview.get_parent().remove_child(preview)
	preview.position = planet_rect().position
	preview.size = planet_rect().size
	add_child(preview)

## Where the planet sits inside this control.
func planet_rect() -> Rect2:
	return Rect2(Vector2.ONE*(RING_GAP+EDGE),Vector2.ONE*planet_pixels)

## Lets the planet go (not freed); the ring stays empty.
func release() -> PlanetPreview:
	var planet := preview
	preview = null
	if planet!=null and planet.get_parent()==self: remove_child(planet)
	return planet

## The planet builds its textures inside the tree: a world set earlier shows
## as soon as the page is mounted.
func show_world(descriptor: WorldDescriptor) -> void:
	_world = descriptor
	if is_inside_tree() and preview!=null: preview.show_world(descriptor)

func _ready() -> void:
	if _world!=null and preview!=null: preview.show_world(_world)

func _draw() -> void:
	var centre := custom_minimum_size*0.5
	var radius := planet_pixels*0.5+RING_GAP
	var angle := 0.0
	while angle<TAU:
		var in_gap := false
		for quarter in range(QUARTERS+1):
			if absf(angle-quarter*TAU/QUARTERS)<GAP_HALF_ANGLE: in_gap = true
		if not in_gap: draw_rect(Rect2(floorf(centre.x+cos(angle)*radius),floorf(centre.y+sin(angle)*radius),1,1),CodexPage.INK)
		angle += RING_STEP
	for quarter in range(QUARTERS):
		var at := centre+Vector2.from_angle(quarter*TAU/QUARTERS)*radius
		draw_rect(Rect2(roundf(at.x)-1,roundf(at.y)-1,DOT,DOT),CodexPage.INK)
