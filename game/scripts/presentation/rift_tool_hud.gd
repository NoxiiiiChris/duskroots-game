class_name RiftToolHud
extends Control
## Rift-tool UI (A2, hybrid, mockup C): a compact mode strip at the bottom
## centre, always visible, and a small brush radial at the cursor while the
## radial button (RMB / LT) is held. Drawn in native pixels and scaled like
## the HUD; HUD colours, gem and pixel font.

const GEM := preload("res://art/2d/ui/hq_v3/cap_left.png")
const ACCENT := Color("e1c682")
const IDLE := Color("cec8b2")
const DIM := Color("6e6e66")
const PANEL := Color(0.07,0.08,0.12,0.86)
const FRAME := Color("5a5040")
const SLOT := 22
const GAP := 3
const RADIUS := 40.0
## Radial options clockwise from the top.
const OPTIONS := ["line","area","body","style","smaller","larger"]
const MODE_KEYS := ["TOOL_MODE_SHAPE","TOOL_MODE_DISSOLVE","TOOL_MODE_FIGHT","TOOL_MODE_ELEMENT","TOOL_MODE_BIND"]
const OPTION_KEYS := {"line":"TOOL_FORM_LINE","area":"TOOL_FORM_AREA","body":"TOOL_FORM_BODY","smaller":"TOOL_SMALLER","larger":"TOOL_LARGER"}

var tool: RiftTool
var _pixel := 2
var _radial_centre := Vector2.ZERO
var _was_open := false

func configure(owner_tool: RiftTool) -> void:
	tool = owner_tool
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	visible = tool!=null and is_instance_valid(tool) and tool.visible
	if not visible: return
	var screen := get_viewport_rect().size
	_pixel = DuskrootUiScale.hud_scale(Vector2i(screen))
	if tool.radial_open and not _was_open:
		_radial_centre = get_viewport().get_mouse_position() if not tool._pad else _reticle_screen()
	_was_open = tool.radial_open
	queue_redraw()

func _reticle_screen() -> Vector2:
	var camera := get_viewport().get_camera_3d()
	return camera.unproject_position(tool.target_point) if camera!=null else get_viewport_rect().size*0.5

## The radial option the pointer or right stick points at, or "".
func radial_choice() -> String:
	var offset: Vector2
	if tool._pad:
		offset = Vector2(Input.get_joy_axis(0,JOY_AXIS_RIGHT_X),Input.get_joy_axis(0,JOY_AXIS_RIGHT_Y))*RADIUS*_pixel
	else:
		offset = get_viewport().get_mouse_position()-_radial_centre
	if offset.length()<8.0*_pixel: return ""
	var angle := fposmod(offset.angle()+PI*0.5+PI/OPTIONS.size(),TAU)
	return OPTIONS[int(angle/(TAU/OPTIONS.size()))%OPTIONS.size()]

func _draw() -> void:
	if tool==null: return
	var p := float(_pixel)
	var screen := get_viewport_rect().size/p
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var font := DuskrootTypography.SCREEN_REGULAR
	# Mode strip.
	var width := RiftTool.MODES.size()*SLOT+(RiftTool.MODES.size()-1)*GAP
	var origin := Vector2(floorf((screen.x-width)*0.5),screen.y-SLOT-8)
	for index in range(RiftTool.MODES.size()):
		var at := origin+Vector2(index*(SLOT+GAP),0)
		var selected := index==tool.mode
		var locked: bool = RiftTool.MODES[index] not in RiftTool.LIVE
		draw_rect(Rect2(at,Vector2(SLOT,SLOT)),PANEL)
		draw_rect(Rect2(at,Vector2(SLOT,SLOT)),ACCENT if selected else FRAME,false,1.0)
		_icon(RiftTool.MODES[index],at+Vector2(SLOT,SLOT)*0.5,ACCENT if selected else (DIM if locked else IDLE))
		draw_string(font,at+Vector2(2,8),str(index+1),HORIZONTAL_ALIGNMENT_LEFT,-1,8,DIM)
		if selected: draw_texture(GEM,at+Vector2(SLOT*0.5-6,-15))
	var mode_name := DuskrootLocale.t(MODE_KEYS[tool.mode])
	draw_string(font,Vector2(0,origin.y-22),mode_name,HORIZONTAL_ALIGNMENT_CENTER,screen.x,11,ACCENT)
	if tool.current_mode() in ["shape","dissolve"]:
		var status := "%s · %d · %s" % [DuskrootLocale.t(OPTION_KEYS[tool.current_form()]),tool.size,DuskrootLocale.t("TOOL_STYLE_"+tool.style.to_upper())]
		if tool.current_form()=="body": status += " · %s %.2f m" % [DuskrootLocale.t("TOOL_HEIGHT"),tool.body_steps*TerrainEdits.STEP_METRES]
		draw_string(font,Vector2(0,origin.y-10),status,HORIZONTAL_ALIGNMENT_CENTER,screen.x,9,IDLE)
	if not tool.message.is_empty():
		draw_string(font,Vector2(0,origin.y-36),tool.message,HORIZONTAL_ALIGNMENT_CENTER,screen.x,10,Color("ffb49a"))
	if tool.radial_open: _draw_radial(font)

func _draw_radial(font: Font) -> void:
	var centre := _radial_centre/float(_pixel)
	draw_circle(centre,RADIUS+16.0,PANEL)
	draw_arc(centre,RADIUS+16.0,0.0,TAU,48,FRAME,1.0)
	var choice := radial_choice()
	for index in range(OPTIONS.size()):
		var option: String = OPTIONS[index]
		var angle := -PI*0.5+TAU*index/OPTIONS.size()
		var at := centre+Vector2(cos(angle),sin(angle))*RADIUS
		var active := (option=="line" and tool.form==0) or (option=="area" and tool.form==1) or (option=="body" and tool.form==2)
		var text := DuskrootLocale.t("TOOL_STYLE_"+tool.style.to_upper()) if option=="style" else DuskrootLocale.t(OPTION_KEYS[option])
		var colour := ACCENT if option==choice else (IDLE if active else DIM)
		draw_string(font,at+Vector2(-30,4),text,HORIZONTAL_ALIGNMENT_CENTER,60,10,colour)
		if option==choice: draw_texture(GEM,at+Vector2(-38,-8))
	draw_string(font,centre+Vector2(-12,4),str(tool.size),HORIZONTAL_ALIGNMENT_CENTER,24,12,ACCENT)

## Tiny pixel glyphs per mode.
func _icon(mode: String, c: Vector2, colour: Color) -> void:
	match mode:
		"shape":
			draw_rect(Rect2(c+Vector2(-5,0),Vector2(10,5)),colour)
			draw_rect(Rect2(c+Vector2(-2,-5),Vector2(5,4)),colour)
		"dissolve":
			for dot: Vector2 in [Vector2(-5,-3),Vector2(-1,-5),Vector2(3,-2),Vector2(-3,1),Vector2(2,3),Vector2(-5,4)]:
				draw_rect(Rect2(c+dot,Vector2(2,2)),colour)
		"fight":
			draw_arc(c,6.0,deg_to_rad(200),deg_to_rad(340),8,colour,2.0)
			draw_line(c+Vector2(-4,4),c+Vector2(4,-4),colour,1.0)
		"element":
			draw_polyline(PackedVector2Array([c+Vector2(0,-5),c+Vector2(4,3),c+Vector2(-4,3),c+Vector2(0,-5)]),colour,1.0)
		_:
			draw_arc(c,5.0,0.0,TAU,12,colour,1.0)
			draw_arc(c,2.5,0.0,TAU,8,colour,1.0)
