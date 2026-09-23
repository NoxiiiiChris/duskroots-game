class_name DuskrootUiScale
extends RefCounted
## All sizes are physical pixels unless explicitly named native.
const HUD_DESIGN := Vector2i(212,100)
const MARGIN := 16
const PANEL_WIDTH := 560
const CONTROL_HEIGHT := 44

static func hud_scale(screen: Vector2i) -> int:
	return 2 if screen.x >= 640 and screen.y >= 400 else 1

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
