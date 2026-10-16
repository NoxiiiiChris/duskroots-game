class_name AbilityDisc
extends RefCounted
## One ability icon as the HUD shows it: the unchanged 48 px disc of
## AbilityIcons with its state drawn over it by the game, never as an art
## variant (Documentation/plan/ability-icons.md §2; mockup approved by the
## user 2026-10-11). Nothing drawn over a picture covers its centre. Measures
## are HUD units (two screen pixels at HUD scale 2); the canvas is already
## scaled by the HUD.

## READY: the picture as it is. LOCKED: dimmed, with the padlock. UNKNOWN: a
## rune disc instead of the picture. STARVED: dimmed, with a ring in the
## warning colour (not enough energy).
enum State {READY, LOCKED, UNKNOWN, STARVED}

## Edge of the disc: one texel per screen pixel at HUD scale 2.
const SIZE := 24.0
## Pixels per HUD unit at which a disc's texel (half a unit) is one screen
## pixel: no HUD that shows discs goes smaller (user 2026-10-16).
const LEAST_PIXEL := 2.0
## Width of the ring around a chosen or a starved disc.
const RING := 1.0
## Brightness of a picture that cannot be used right now.
const DIM := 0.45
## The cooldown veil: its colour and cover, the radius it leaves free around
## the picture's centre, and the steps it leaves in, clockwise from the top.
const VEIL := Color(0.05,0.07,0.12,0.72)
const VEIL_INNER := 6.5
const VEIL_STEPS := 8
const VEIL_STEP_POINTS := 4
## Rounding slack, so a time that lies on a beat is not counted as the next one.
const BEAT_SLACK := 0.000001
## The padlock of a locked disc, off its centre to the lower right.
const LOCK_ICON := "padlock"
const LOCK_OFFSET := Vector2(7.5,7.5)
## The rune disc: its fill, the inset of its bronze ring and its unlit gem.
const RUNE_FILL := Color("0d121f")
const RUNE_RING_INSET := 1.5
const RUNE_GEM := 3.5
const ARC_POINTS := 32

static var _glow: Texture2D

## The steps of the veil still closed while `left` of `total` seconds of a
## cooldown remain. Time moves on the world's beat, so the veil does too.
static func veil_steps(left: float, total: float) -> int:
	if left<=0.0 or total<=0.0: return 0
	var beats := minf(ceilf(left/PlayerStride.BEAT_S-BEAT_SLACK)*PlayerStride.BEAT_S,total)
	return clampi(ceili(beats/total*VEIL_STEPS-BEAT_SLACK),1,VEIL_STEPS)

## Draws `picture` centred on `at` with `alpha`: in `state`, with the ring of
## the chosen entry when `ring` is set and `veil` steps of a cooldown still
## closed. A missing picture draws nothing but the rune disc of UNKNOWN.
## `scale` enlarges the whole disc (the wheel's hub and its chosen entry).
static func draw(canvas: CanvasItem, picture: Texture2D, at: Vector2, pixel: float, alpha: float,
		state: State = State.READY, ring: bool = false, veil: int = 0, scale: float = 1.0) -> void:
	if alpha<=0.0 or (picture==null and state!=State.UNKNOWN): return
	var size := SIZE*scale
	# Pixel art: the disc stands on whole screen pixels.
	var corner := ((at-Vector2(size,size)*0.5)*float(pixel)).round()/float(pixel)
	var centre := corner+Vector2(size,size)*0.5
	if state==State.UNKNOWN:
		canvas.draw_circle(centre,size*0.5,Color(RUNE_FILL,alpha))
		canvas.draw_arc(centre,size*0.5-RUNE_RING_INSET,0.0,TAU,ARC_POINTS,Color(RiftToolHud.BRONZE_DARK,alpha),RING)
		RiftUiArt.gem(canvas,centre,RUNE_GEM*scale,Color(RiftToolHud.BRONZE_DARK,alpha),Color(RiftToolHud.GEM_OFF,alpha))
	else:
		var light := 1.0 if state==State.READY else DIM
		canvas.draw_texture_rect(picture,Rect2(corner,Vector2(size,size)),false,Color(light,light,light,alpha))
		if state==State.READY:
			for step in range(VEIL_STEPS-clampi(veil,0,VEIL_STEPS),VEIL_STEPS):
				canvas.draw_colored_polygon(_veil_step(centre,step,scale),Color(VEIL,VEIL.a*alpha))
		elif state==State.LOCKED:
			lock(canvas,centre+LOCK_OFFSET*scale,pixel,alpha)
	if state==State.STARVED or ring:
		var rim := RiftToolHud.WARN if state==State.STARVED else RiftToolHud.SELECT
		canvas.draw_arc(centre,(size+RING)*0.5,0.0,TAU,ARC_POINTS,Color(rim,alpha),RING)

## The glow around a hovered disc, centred on `at`: RiftUiArt's emphasised
## glow rings along the disc's outline (built once), drawn under the picture.
static func glow(canvas: CanvasItem, at: Vector2, pixel: float, alpha: float) -> void:
	var side := AbilityIcons.side()
	if side<=0 or alpha<=0.0: return
	if _glow==null:
		var mask := Image.create(side,side,false,Image.FORMAT_RGBA8)
		for y in range(side):
			for x in range(side):
				if Vector2(x+0.5-side*0.5,y+0.5-side*0.5).length()<=side*0.5: mask.set_pixel(x,y,RUNE_FILL)
		_glow = RiftUiArt.glowing(ImageTexture.create_from_image(mask),true)
	var extent := Vector2(_glow.get_size())*SIZE/float(side)
	var corner := ((at-extent*0.5)*float(pixel)).round()/float(pixel)
	canvas.draw_texture_rect(_glow,Rect2(corner,extent),false,Color(1,1,1,alpha))

## The small padlock of what cannot be picked, centred on `at`, on whole
## screen pixels (the atlas holds it centred in a cell of its own).
static func lock(canvas: CanvasItem, at: Vector2, pixel: float, alpha: float) -> void:
	var picture := AbilityIcons.texture(LOCK_ICON)
	if picture==null: return
	var corner := ((at-Vector2(SIZE,SIZE)*0.5)*float(pixel)).round()/float(pixel)
	canvas.draw_texture_rect(picture,Rect2(corner,Vector2(SIZE,SIZE)),false,Color(1,1,1,alpha))

## Step `step` of the veil (0 is the first after the top, clockwise): a piece
## of the disc's outer ring.
static func _veil_step(centre: Vector2, step: int, scale: float) -> PackedVector2Array:
	var from := -PI*0.5+TAU*float(step)/VEIL_STEPS
	var points := PackedVector2Array()
	for k in range(VEIL_STEP_POINTS+1):
		points.append(centre+Vector2.from_angle(from+TAU/VEIL_STEPS*float(k)/VEIL_STEP_POINTS)*SIZE*0.5*scale)
	for k in range(VEIL_STEP_POINTS,-1,-1):
		points.append(centre+Vector2.from_angle(from+TAU/VEIL_STEPS*float(k)/VEIL_STEP_POINTS)*VEIL_INNER*scale)
	return points
