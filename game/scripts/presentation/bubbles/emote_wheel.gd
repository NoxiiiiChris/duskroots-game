class_name EmoteWheel
extends Control
## The emote wheel (Documentation/plan/speech-bubbles.md §1, §4; user
## 2026-10-24): V tapped waves as before; V held past HOLD_SECONDS opens a
## small ring of the wheel's eight emotes (EmoteTable.wheel, clockwise from
## the top) round the screen's centre in the HUD's style; the place the mouse
## points at stands larger on a teal ring with its name (the player's
## language) under the hub; releasing V picks it, nothing when the mouse
## rests in the hub. The places show the bubbles' own art (BubbleArt):
## without it the wheel never opens and a held V waves on release. If V is
## let go unseen (a menu took the input) the wheel closes by itself. The
## pad's button comes with A5 (alpha plan: the open pad question).
## Presentation only: it answers what was picked; the app sends it.

const ACTION := "emote_wave"
## What a release returns for a tap.
const WAVE := "wave"
const HOLD_SECONDS := 0.3
## The ring (HUD units): the places' centres, the hub (a pointer inside picks
## nothing), the backing disc, texels of a place's art per HUD unit and of
## the picked one's.
const RING_RADIUS := 46.0
const HUB_RADIUS := 14.0
const DISC_RADIUS := 66.0
const PLACE_SCALE := 2.0
const PICKED_SCALE := 3.0
## The picked place's teal ring (HUD units) and the name under the hub.
const PICK_RING := 15.0
const RING_WIDTH := 1.5
const NAME_SIZE := 9.0
const NAME_WIDTH := 120.0
const NAME_DROP := 3.0
const FILL := Color(0.05,0.07,0.12,0.86)
const RIM := Color("f3ead2")
const ACCENT := Color("08979e")
const ARC_POINTS := 48
## The mode wheel's own sounds (user 2026-10-25): a tick as the pointer
## moves to another place, the mode sound when a release picks one.
const TICK_SOUND := &"sfx_ui_wheel_tick"
const PICK_SOUND := &"sfx_ui_wheel_mode"

var art: BubbleArt
## The emotes in the places, clockwise from the top.
var places: Array[String] = []
## Whether the greeting shows its moon (the app sets it by the world clock).
var night := false
## The player's size for the wheel's segment (HudScaleSettingsAdapter).
var hud_size := 1.0
var open := false
var picked := -1
var _held_since := -1.0
var _pixel := 2.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art = BubbleArt.shared()
	places = EmoteTable.wheel()
	visible = false

static func now() -> float:
	return Time.get_ticks_msec()/1000.0

## Whether the wheel can show: art for every place.
func can_open() -> bool:
	if art==null or places.is_empty(): return false
	for id: String in places:
		if not art.has_glyph(EmoteTable.glyph(id,false)) or not art.has_glyph(EmoteTable.glyph(id,true)): return false
	return true

## V went down at `at` (seconds).
func press(at: float = -1.0) -> void:
	_held_since = at if at>=0.0 else now()

## While V is held: the wheel opens once it is held HOLD_SECONDS (where it can).
func hold(at: float = -1.0) -> void:
	if _held_since<0.0 or open: return
	if (at if at>=0.0 else now())-_held_since>=HOLD_SECONDS and can_open():
		open = true
		picked = -1
		visible = true

## V let go: WAVE for a tap (or a hold where the wheel could not open), the
## picked emote's id, or "" (nothing picked, or V was not held).
func release(at: float = -1.0) -> String:
	if _held_since<0.0: return ""
	hold(at)
	var was_open := open
	var choice := picked
	cancel()
	if not was_open: return WAVE
	if choice<0 or choice>=places.size(): return ""
	_sound(PICK_SOUND)
	return places[choice]

## Closed without a pick.
func cancel() -> void:
	_held_since = -1.0
	open = false
	picked = -1
	visible = false

## The place a pointer `offset` HUD units from the hub points at (-1 in the
## hub): clockwise from the top.
func place_at(offset: Vector2) -> int:
	if places.is_empty() or offset.length()<HUB_RADIUS: return -1
	var share := fposmod(atan2(offset.x,-offset.y),TAU)/(TAU/places.size())
	return roundi(share)%places.size()

## The hub's centre for a drawable canvas of `render` physical pixels: the
## tool layer cancels the engine's stretch (DuskrootUiScale.apply_layer), so
## the wheel draws in physical pixels, not in its Control's logical size.
static func centre_of(render: Vector2i) -> Vector2:
	return (Vector2(render)*0.5).round()

## A logical viewport mouse position in the same physical pixels.
static func pointer_of(mouse: Vector2, stretch: float) -> Vector2:
	return mouse*stretch

## The place picked by `mouse` (logical) under `stretch` on a canvas of
## `render` physical pixels.
func pick_at(mouse: Vector2, stretch: float, render: Vector2i) -> int:
	return place_at((pointer_of(mouse,stretch)-centre_of(render))/_pixel)

## The direction of place `index` on screen (y down).
func direction(index: int) -> Vector2:
	var angle := TAU*float(index)/float(maxi(1,places.size()))
	return Vector2(sin(angle),-cos(angle))

func _process(_delta: float) -> void:
	if _held_since<0.0: return
	if not InputMap.has_action(ACTION) or not Input.is_action_pressed(ACTION):
		cancel()
		return
	hold()
	if not open: return
	_pixel = DuskrootUiScale.segment_scale(DuskrootUiScale.render_size(get_viewport()),hud_size,AbilityDisc.LEAST_PIXEL)
	var view := get_viewport()
	var before := picked
	picked = pick_at(view.get_mouse_position(),DuskrootUiScale.stretch_of(view),DuskrootUiScale.render_size(view))
	if picked!=before and picked>=0: _sound(TICK_SOUND)
	queue_redraw()

func _draw() -> void:
	if not open or art==null: return
	var centre := centre_of(DuskrootUiScale.render_size(get_viewport()))
	draw_circle(centre,DISC_RADIUS*_pixel,FILL)
	draw_arc(centre,DISC_RADIUS*_pixel,0.0,TAU,ARC_POINTS,RIM,RING_WIDTH*_pixel)
	draw_arc(centre,HUB_RADIUS*_pixel,0.0,TAU,ARC_POINTS,RIM,RING_WIDTH*_pixel)
	for index in range(places.size()):
		var at := centre+direction(index)*RING_RADIUS*_pixel
		var lifted := index==picked
		if lifted: draw_arc(at,PICK_RING*_pixel,0.0,TAU,ARC_POINTS,ACCENT,RING_WIDTH*_pixel)
		_place(places[index],at,maxi(1,roundi((PICKED_SCALE if lifted else PLACE_SCALE)*_pixel)))
	if picked>=0:
		var font: Font = DuskrootTypography.SCREEN_BOLD
		var name_px := roundi(NAME_SIZE*_pixel)
		var word := DuskrootLocale.t(EmoteTable.name_key(places[picked]))
		draw_string(font,Vector2(centre.x-NAME_WIDTH*0.5*_pixel,centre.y+(HUB_RADIUS+NAME_DROP)*_pixel+name_px),word,
			HORIZONTAL_ALIGNMENT_CENTER,NAME_WIDTH*_pixel,name_px,RIM)

func _sound(id: StringName) -> void:
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(id)

## The emote bubble with emote `id`'s glyph centred on `at`, `texel` screen
## pixels per art pixel.
func _place(id: String, at: Vector2, texel: int) -> void:
	var bubble := art.emote_rect
	var corner := (at-Vector2(bubble.size*texel)*0.5).round()
	draw_texture_rect_region(art.texture,Rect2(corner,Vector2(bubble.size*texel)),Rect2(bubble))
	var glyph_id := EmoteTable.glyph(id,night)
	var steps: Array = art.glyphs[glyph_id].grow
	var rect: Rect2i = steps[steps.size()-1]
	draw_texture_rect_region(art.texture,Rect2(corner+Vector2(art.glyph_corner()*texel),Vector2(rect.size*texel)),Rect2(rect))
