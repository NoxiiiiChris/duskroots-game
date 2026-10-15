class_name HudVitalsArt
extends Control
## The drawn part of the player's vitals panel (user 2026-10-11, layout C):
## the portrait's hub frame, the chain to three vial sockets with their
## amounts, the name, level and experience, and the row of status effect
## icons. Drawn in HUD units at the panel's own whole-pixel scale
## (DuskrootUiScale.vitals_scale); the portrait and the vials' liquid, with the symbols etched in
## their glass, are shader surfaces under it (DuskrootHud). Presentation only:
## DuskrootHud hands it what to show.

## The panel in HUD units.
const SIZE := Vector2(212,102)
## The portrait: its hub frame at twice the wheel's size (one texel per HUD
## unit) and the face disc inside it.
const HUB_CENTRE := Vector2(31,44.5)
const HUB_SCALE := 2.0
const FACE := 48.0
## The vials: socket centres, the disc of liquid, the amount under each.
const VIAL_CENTRES := [Vector2(82,44),Vector2(117,44),Vector2(152,44)]
const VIAL := 24.0
const LINKS := [Vector2(64.5,44),Vector2(99.5,44),Vector2(134.5,44)]
const AMOUNT_BASELINE := 68.0
const AMOUNT_WIDTH := 34.0
const AMOUNT_SIZE := 8.0
const NAME_AT := Vector2(2,10)
const TEXT_SIZE := 9.0
const LEVEL_BASELINE := 86.0
## The experience bar (bars/v1, variant A, user 2026-10-15): its frame under
## the level at the sockets' texel (half a HUD unit); its liquid fill is a
## shader surface over the art (DuskrootHud, xp_fill_rect).
const XP_AT := Vector2(0,88)
const XP_TEXEL := WheelChain.TEXEL
const PAPER := Color("f3ead2")
## Status effects: free icons at one texel per HUD unit; the share of time
## gone darkens an icon from its top (user 2026-10-11).
const STATUS_AT := Vector2(70,75)
## An icon's cell is its step, so that no icon paints over its neighbour;
## effects beyond STATUS_SHOWN are counted behind the row ("+2").
const STATUS_STEP := 26.0
const STATUS_SHOWN := 5
const VEIL := Color(0.3,0.3,0.4)
const STACK_SIZE := 8.0

var pixel := 2
## The character's name; empty shows the placeholder until characters carry
## their own names (multiplayer package A5, user 2026-10-15).
var player_name := ""
var level := 1
var accent := PAPER
var amounts: Array[String] = ["","",""]
var _effects: Array[Dictionary] = []
var _effects_key: Array = []
## Running effects that found no place in the row.
var _more := 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

## Takes StatusEffects.shown(); redraws only when an icon, a veil row or a
## stack changes.
func show_effects(list: Array) -> void:
	var next: Array[Dictionary] = []
	var key: Array = []
	for effect: Dictionary in list:
		if next.size()>=STATUS_SHOWN: continue
		var gone := 1.0-clampf(float(effect.remaining)/maxf(float(effect.duration),StatusEffects.MIN_DURATION),0.0,1.0)
		var rows := floori(gone*HudParts.CELL)
		next.append({"id":str(effect.id),"rows":rows,"stacks":int(effect.get("stacks",1))})
		key.append([effect.id,rows,int(effect.get("stacks",1))])
	key.append(list.size())
	if key==_effects_key: return
	_effects_key = key
	_effects = next
	_more = maxi(0,list.size()-next.size())
	queue_redraw()

func shown_effects() -> Array[Dictionary]:
	return _effects

func hidden_effects() -> int:
	return _more

func _draw() -> void:
	var p := float(pixel)
	draw_set_transform(Vector2.ZERO,0.0,Vector2(p,p))
	for at: Vector2 in LINKS: WheelChain.link(self,at,WheelChain.LINK,1.0)
	WheelChain.draw(self,WheelChain.HUB,HUB_CENTRE,pixel,1.0,HUB_SCALE)
	for index in VIAL_CENTRES.size():
		var centre: Vector2 = VIAL_CENTRES[index]
		WheelChain.draw(self,WheelChain.SOCKET,centre,pixel,1.0)
		RiftUiArt.text(self,DuskrootTypography.SCREEN_BOLD,Vector2(centre.x-AMOUNT_WIDTH*0.5,AMOUNT_BASELINE),amounts[index],
			HORIZONTAL_ALIGNMENT_CENTER,AMOUNT_WIDTH,AMOUNT_SIZE,PAPER,p)
	RiftUiArt.text(self,DuskrootTypography.SCREEN_BOLD,NAME_AT,player_name if player_name!="" else DuskrootLocale.t("HUD_PLAYER_PLACEHOLDER"),HORIZONTAL_ALIGNMENT_LEFT,-1.0,TEXT_SIZE,PAPER,p)
	RiftUiArt.text(self,DuskrootTypography.SCREEN_BOLD,Vector2(0,LEVEL_BASELINE),DuskrootLocale.t("HUD_LEVEL") % level,HORIZONTAL_ALIGNMENT_CENTER,HUB_CENTRE.x*2.0,TEXT_SIZE,accent,p)
	var xp_frame := BarParts.part(BarParts.XP_FRAME)
	if xp_frame!=null: draw_texture_rect(xp_frame,Rect2(XP_AT,xp_frame.get_size()*XP_TEXEL),false)
	_draw_effects(p)

## Where the experience bar's liquid stands (HUD units), or an empty Rect2
## when its art is missing.
static func xp_fill_rect() -> Rect2:
	var track := BarParts.track(BarParts.XP)
	if track==Rect2i(): return Rect2()
	return Rect2(XP_AT+Vector2(track.position)*XP_TEXEL,Vector2(track.size)*XP_TEXEL)

func _draw_effects(p: float) -> void:
	var atlas := HudParts.part(HudParts.STATUS_ATLAS)
	if atlas==null: return
	var cell := float(HudParts.CELL)
	if _more>0:
		RiftUiArt.text(self,DuskrootTypography.SCREEN_BOLD,STATUS_AT+Vector2(STATUS_SHOWN*STATUS_STEP,cell*0.5+STACK_SIZE*0.5),"+%d" % _more,
			HORIZONTAL_ALIGNMENT_LEFT,-1.0,STACK_SIZE,PAPER,p)
	for index in _effects.size():
		var effect: Dictionary = _effects[index]
		var at := STATUS_AT+Vector2(index*STATUS_STEP,0)
		var region := HudParts.status_region(str(effect.id))
		var rows := float(effect.rows)
		# The veiled top and the clear rest, as two parts of the same icon.
		if rows>0.0: draw_texture_rect_region(atlas,Rect2(at,Vector2(cell,rows)),Rect2(region.position,Vector2(cell,rows)),VEIL)
		draw_texture_rect_region(atlas,Rect2(at+Vector2(0,rows),Vector2(cell,cell-rows)),Rect2(region.position+Vector2(0,rows),Vector2(cell,cell-rows)))
		if int(effect.stacks)>1:
			RiftUiArt.text(self,DuskrootTypography.SCREEN_BOLD,at+Vector2(cell-9.0,cell-1.0),str(int(effect.stacks)),HORIZONTAL_ALIGNMENT_RIGHT,8.0,STACK_SIZE,PAPER,p)
