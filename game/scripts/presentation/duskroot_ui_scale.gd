class_name DuskrootUiScale
extends RefCounted
## All sizes are physical pixels unless explicitly named native.
const MARGIN := 16
const PANEL_WIDTH := 560
const CONTROL_HEIGHT := 44
## Every HUD segment grows by one step for every ART_ROWS rows of the screen
## (user 2026-10-14: 1080p 2, 1664 rows 3, 2160p 4), times the player's size
## for the segment (user 2026-10-16, the HUD group of the graphics settings)
## in half steps: a half step makes some art pixels a pixel wider than
## others, the price of the 25 % steps. A segment never goes below `least`
## (user 2026-10-16: no art pixel smaller than a screen pixel).
const ART_ROWS := 540
const HALF := 2.0
## The vitals panel's art has two texels per HUD unit.
const VITALS_STEP := 2

## The screen's steps at `size` (1.0 = 100 %), in half steps, at least
## `least`. The vitals take it as pixels per texel, the tool layer's
## segments as pixels per HUD unit.
static func segment_scale(screen: Vector2i, size: float = 1.0, least: float = 1.0) -> float:
	var base := maxi(1,floori(float(screen.y)/ART_ROWS))
	var wanted := size if is_finite(size) and size>0.0 else 1.0
	return maxf(least,roundf(HALF*base*wanted)/HALF)

## Physical pixels per logical canvas unit: turns the viewport's positions
## (unproject_position, the mouse) into those of a layer apply_layer() set.
static func stretch_of(viewport: Viewport) -> float:
	var stretch := viewport.get_stretch_transform().get_scale().x
	return stretch if stretch>0.0 else 1.0

## Pixels per HUD unit of the player's vitals panel and plaque at `size`:
## 1080p 4 at 100 %, 3 at 75 %, a screen 1664 rows high 6, 2160p 8. A panel
## `width` units wide steps down until it fits between the side margins
## (never below a pixel per texel).
static func vitals_scale(screen: Vector2i, width: float, margin: int = MARGIN, size: float = 1.0) -> int:
	var scale := roundi(VITALS_STEP*segment_scale(screen,size))
	while scale>VITALS_STEP and width*scale+margin*2>screen.x: scale = maxi(VITALS_STEP,scale-VITALS_STEP)
	return scale

static func gui_scale(screen: Vector2i) -> int:
	# Full HD uses 2x, UHD 4x. Keep at least a 960x540 logical GUI canvas.
	return maxi(1,int(floor(minf(screen.x/960.0,screen.y/540.0))))

static func gui_canvas(screen: Vector2i) -> Vector2i:
	return Vector2i(Vector2(screen)/gui_scale(screen))

static func render_size(viewport: Viewport) -> Vector2i:
	# Fullscreen window dimensions can include letterbox space. The drawable
	# canvas, not the OS window, defines placement and usable GUI area.
	return Vector2i((viewport.get_visible_rect().size*viewport.get_stretch_transform().get_scale()).round())

static func apply_layer(layer: CanvasLayer, viewport: Viewport, scale_factor: int = 1) -> void:
	# Cancel engine stretch, then apply the requested integer physical scale.
	var stretch := viewport.get_stretch_transform().get_scale()
	layer.scale = Vector2.ONE * scale_factor / stretch

static func panel_width(screen: Vector2i, preferred: int = PANEL_WIDTH) -> int:
	return mini(preferred,maxi(1,screen.x-MARGIN*2))

static func center(panel: Control, screen: Vector2i) -> void:
	panel.position = ((Vector2(screen)-panel.size)*0.5).round().max(Vector2(MARGIN,MARGIN))

static func readable_controls(node: Node) -> void:
	# Apply once after construction, including dynamic panels and popups.
	if node is Control:
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if node is Label or node is Button or node is LineEdit or node is TextEdit:
			node.add_theme_font_size_override("font_size",maxi(18,node.get_theme_font_size("font_size")))
		if node is Button or node is LineEdit or node is SpinBox or node is Range:
			node.custom_minimum_size.y = maxf(CONTROL_HEIGHT,node.custom_minimum_size.y)
	for child in node.get_children():
		readable_controls(child)
