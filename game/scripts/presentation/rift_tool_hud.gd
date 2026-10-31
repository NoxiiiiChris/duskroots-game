class_name RiftToolHud
extends Control
## Rift-tool overlays that are not part of the mode wheel (ModeWheelHud holds
## the selection, status, cost and matter): the stroke's live dimensions
## beside the focus crystal, the base toast and the Ancient lore card. Drawn
## in native pixels and scaled like the HUD; also the shared colours of the
## rift-tool UI.
## UI pass (2026-09-26): icons and frames from the user's generated sheets
## (RiftUiArt, 24 px icons), text crisp at screen resolution with an outline.

const ACCENT := Color("e1c682")
const IDLE := Color("cec8b2")
const DIM := Color("a09a86")
## Bright gold of the chosen entry.
const SELECT := Color("ffd76a")
const TEAL := Color("1f8c8c")
const GOLD := Color("e8b45a")
const BRONZE := Color("c88a4a")
const BRONZE_DARK := Color("825a30")
const WARN := Color("ffb49a")
## Core of a gem that is not lit.
const GEM_OFF := Color("1a2030")
## Stroke dimensions: offset (native px) from the focus crystal.
const EXTENT_OFFSET := Vector2(12,-16)

var tool: RiftTool
## Physical pixels per HUD unit (the tool layer cancels the engine's stretch).
var _pixel := 2.0
## The player's size for this segment (1.0 = 100 %; user 2026-10-16,
## through HudScaleSettingsAdapter).
var hud_size := 1.0
## Whether the canvas may hold a picture (package 8 H6: the overlay redraws
## while it shows something and once more to clear, not every frame); set
## while hidden, so the first frame shown again clears what it still holds.
var _drawn := true

func configure(owner_tool: RiftTool) -> void:
	tool = owner_tool
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(Control.PRESET_FULL_RECT)

## Whether the tool belongs to the open world: a tool outside the tree is a
## parked or closing world's (ModeWheelHud.live), and nothing of it is drawn.
func live() -> bool:
	return tool!=null and is_instance_valid(tool) and tool.is_inside_tree()

func _process(_delta: float) -> void:
	visible = live() and (tool.visible or not tool.lore_card.is_empty())
	if not visible:
		_drawn = true
		return
	var pixel := DuskrootUiScale.segment_scale(DuskrootUiScale.render_size(get_viewport()),hud_size)
	var shows := _shows()
	if shows or _drawn or pixel!=_pixel: queue_redraw()
	_pixel = pixel
	_drawn = shows

## True while the overlay has something to draw: the stroke's extent, the
## lore card or the base toast (each moves or fades every frame).
func _shows() -> bool:
	if not tool.lore_card.is_empty(): return true
	if tool.visible and _extent_shown(): return true
	var base: BaseController = tool.app.get("base") if tool.visible and tool.app!=null else null
	return base!=null and not base.toast.is_empty()

func _extent_shown() -> bool:
	return tool.terrain_mode() and tool.using and not tool.path.is_empty() and (tool.digging() or BuildCatalogue.is_cell(tool.entry) or tool.build=="fence")

func _text(at: Vector2, value: String, align: int, width: float, size: float, colour: Color, font: Font = DuskrootTypography.SCREEN_REGULAR) -> void:
	RiftUiArt.text(self,font,at,value,align,width,size,colour,float(_pixel))

func _draw() -> void:
	if not live(): return
	var p := float(_pixel)
	var screen := Vector2(DuskrootUiScale.render_size(get_viewport()))/p
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	var font := DuskrootTypography.SCREEN_REGULAR
	if not tool.visible:
		# Tool put away: only a lore card (read at an Ancient trace).
		_draw_lore(font,screen)
		return
	if _extent_shown(): _draw_extent()
	_draw_lore(font,screen)
	_draw_toast(screen)

## A4.5 QOL (user 2026-09-28): the stroke's live width x depth next to the
## focus crystal (a row of blocks or a fence; Graben its length and slope).
func _draw_extent() -> void:
	var camera: Camera3D = tool.app.camera
	var anchor: Vector3 = tool.focus.global_position
	if camera==null or camera.is_position_behind(anchor): return
	var size := Vector2(tool.strokes.stroke_extent())*TerrainEdits.COLUMN_METRES
	var text := "%s × %s m" % [DuskrootLocale.decimal(size.x,1),DuskrootLocale.decimal(size.y,1)]
	if tool.digging():
		# Graben: the corridor's length and its slope (a chamber: its size).
		if not tool.digger.chamber(): text = "%s m · %s" % [DuskrootLocale.decimal(tool.digger.length_metres(),1),tool.digger.slope_text()]
	var at := camera.unproject_position(anchor)*DuskrootUiScale.stretch_of(get_viewport())/_pixel+EXTENT_OFFSET
	_text(at,text,HORIZONTAL_ALIGNMENT_LEFT,0,9,ACCENT,DuskrootTypography.SCREEN_BOLD)

## A4: a short base note (home, respawn) at the top, fading out.
func _draw_toast(screen: Vector2) -> void:
	var base: BaseController = tool.app.get("base") if tool.app!=null else null
	if base==null or base.toast.is_empty(): return
	var alpha := clampf(base.toast_time*2.0,0.0,1.0)
	var home := base.toast==DuskrootLocale.t("BASE_HOME")
	if home: RiftUiArt.icon(self,"home",Vector2(screen.x*0.5,34),RiftUiArt.ICON,Color(1,1,1,alpha),true)
	_text(Vector2(0,58 if home else 40),base.toast,HORIZONTAL_ALIGNMENT_CENTER,screen.x,10,Color(ACCENT,alpha),DuskrootTypography.SCREEN_BOLD)

## Ancient lore card (A3 teaser): glyph, title and one tier-1 line, top
## centre, fading out over its last second.
const LORE_WIDTH := 260
func _draw_lore(font: Font, screen: Vector2) -> void:
	if tool.lore_card.is_empty(): return
	var ancient: String = tool.lore_card.ancient
	var force := str(AncientRegistry.data(ancient).get("force",""))
	var look := RiftFx.style(force)
	var alpha := clampf(float(tool.lore_card.time),0.0,1.0)
	var key := "ANCIENT_"+ancient.to_upper()
	var line := DuskrootLocale.t(key+"_LINE_%d" % int(tool.lore_card.line))
	var lines := _wrap(font,line,LORE_WIDTH-52,8.5,float(_pixel))
	var height := 30+lines.size()*12+8
	var at := Vector2(floorf((screen.x-LORE_WIDTH)*0.5),24)
	RiftUiArt.frame(self,"panel",Rect2(at,Vector2(LORE_WIDTH,height)))
	RiftUiArt.icon(self,"element_"+force,at+Vector2(22,21),RiftUiArt.ICON,Color(1,1,1,alpha))
	_text(at+Vector2(42,20),DuskrootLocale.t(key+"_TITLE"),HORIZONTAL_ALIGNMENT_LEFT,0,10,Color(look.core.lerp(ACCENT,0.5),alpha),DuskrootTypography.SCREEN_BOLD)
	for index in range(lines.size()):
		_text(at+Vector2(42,34+index*12),lines[index],HORIZONTAL_ALIGNMENT_LEFT,0,8.5,Color(IDLE,alpha))

## Greedy word wrap (native width, native font size).
static func _wrap(font: Font, text: String, width: float, size: float, scale: float) -> PackedStringArray:
	var result := PackedStringArray()
	var current := ""
	for word: String in text.split(" "):
		var next := word if current.is_empty() else current+" "+word
		if RiftUiArt.text_width(font,next,size,scale)>width and not current.is_empty():
			result.append(current)
			current = word
		else:
			current = next
	if not current.is_empty(): result.append(current)
	return result
