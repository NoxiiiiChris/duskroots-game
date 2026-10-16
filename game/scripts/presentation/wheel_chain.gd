class_name WheelChain
extends RefCounted
## The bronze parts of the mode wheel's medallion chain (user 2026-10-11,
## mockup A): every disc sits in a socket, the chosen one in a notched gold
## one, the mode's disc in the hub frame and a layer's half disc in a small
## socket. The parts are pixel art of
## `assets/runtime/ui/mode_wheel/v1` (tools/ability_icons/dial_parts.py), one
## texel per screen pixel at HUD scale 2 like the discs they frame. A missing
## part fails closed: nothing is drawn.

const FOLDER := "res://assets/runtime/ui/mode_wheel/v1/"
const SOCKET := "socket"
const CHOSEN := "chosen"
const HUB := "hub"
const SMALL := "small"
## HUD units per texel.
const TEXEL := 0.5
## Outer radius of a socket and of a small socket (HUD units), for what is
## laid out around them.
const SOCKET_RADIUS := 15.0
const SMALL_RADIUS := 8.75
## A link between two sockets and between two small ones: its edge in texels
## and the colour of its outline.
const LINK := 7
const SMALL_LINK := 5
const LINK_EDGE := Color("10141e")
## Edge of a layer's half disc.
const SMALL_DISC := 12.0

static var _parts: Dictionary = {}
static var _halves: Dictionary = {}

## Part `name` as a texture, or null.
static func part(name: String) -> Texture2D:
	if not _parts.has(name):
		var path := FOLDER+name+".png"
		_parts[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _parts[name]

## Draws part `name` centred on `at` with `alpha`, on whole screen pixels,
## enlarged by `scale` with the disc it frames.
static func draw(canvas: CanvasItem, name: String, at: Vector2, pixel: float, alpha: float, scale: float = 1.0) -> void:
	var texture := part(name)
	if texture==null or alpha<=0.0: return
	var extent := Vector2(texture.get_size())*TEXEL*scale
	var corner := ((at-extent*0.5)*float(pixel)).round()/float(pixel)
	canvas.draw_texture_rect(texture,Rect2(corner,extent),false,Color(1,1,1,alpha))

## Draws a link of the chain centred on `at`: a square bronze stud of `size`
## texels with a dark edge, lit from above (the sockets it joins lie over it;
## nothing lies under a chain, user 2026-10-11).
static func link(canvas: CanvasItem, at: Vector2, size: int, alpha: float) -> void:
	if alpha<=0.0: return
	var corner := ((at/TEXEL).round()-Vector2.ONE*floorf(size*0.5))*TEXEL
	var inner := float(size-2)*TEXEL
	canvas.draw_rect(Rect2(corner,Vector2.ONE*size*TEXEL),Color(LINK_EDGE,alpha))
	canvas.draw_rect(Rect2(corner+Vector2.ONE*TEXEL,Vector2(inner,inner)),Color(RiftToolHud.BRONZE,alpha))
	canvas.draw_rect(Rect2(corner+Vector2.ONE*TEXEL,Vector2(inner,TEXEL)),Color(RiftToolHud.GOLD,alpha))
	canvas.draw_rect(Rect2(corner+Vector2(TEXEL,inner),Vector2(inner,TEXEL)),Color(RiftToolHud.BRONZE_DARK,alpha))

## Draws disc `picture` (an icon of AbilityIcons) at half its size centred on
## `at`: averaged down once, so that no pixel row is dropped.
static func draw_half(canvas: CanvasItem, picture: Texture2D, at: Vector2, pixel: float, alpha: float) -> void:
	if picture==null or alpha<=0.0: return
	var key := picture.get_instance_id()
	if not _halves.has(key): _halves[key] = _half(picture)
	var small: Texture2D = _halves[key]
	if small==null: return
	var corner := ((at-Vector2(SMALL_DISC,SMALL_DISC)*0.5)*float(pixel)).round()/float(pixel)
	canvas.draw_texture_rect(small,Rect2(corner,Vector2(SMALL_DISC,SMALL_DISC)),false,Color(1,1,1,alpha))

static func _half(picture: Texture2D) -> Texture2D:
	var image := picture.get_image()
	if image==null: return null
	if image.is_compressed(): image.decompress()
	@warning_ignore("integer_division")
	image.resize(image.get_width()/2,image.get_height()/2,Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(image)
