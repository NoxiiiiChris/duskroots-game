class_name DamageNumbers
extends Node3D
## Damage numbers for the whole client (user decision 2026-10-08): small pixel
## digits in the world that rise over whoever loses or gains health. One call
## per damage source, nothing else to wire: hurt() for damage, heal() for
## healing; nodes without an app reference find the presenter with
## DamageNumbers.of(). Presentation only: it reads the target's position and
## owns no gameplay state.
##
## Each number is one Sprite3D from a fixed pool (a billboard with the stars'
## nearest filter, no depth test and the top render priority, so terrain,
## cliffs and the depth view never hide it). The digits are a fine 5x7 bitmap
## font baked with a thin dark outline into an ImageTexture, cached per text
## and colour (user 2026-10-08: fine pixel digits, no box round them). A
## number rises in whole steps (RISE_TEXELS every STEP_SECONDS, no
## interpolation) and vanishes after LIFETIME_SECONDS without fading.
##
## Colours (user 2026-10-08): what a player loses is the red of the health
## bar, whatever hit them; what a creature loses carries the element's colour
## (neutral warm white without one); healing is green. Steady damage (lava, burn) is
## summed per target and element and healing per target, and each bundle shows
## as one number at the target's head when its window ends, so damage over
## time never spams.

const GROUP := &"damage_numbers"
## Fixed sprite pool; when every sprite is busy the oldest number is reused.
const POOL_SIZE := 24
## Metres per texel of a digit at the game's zoom: a number stands about a
## sixth as high as the player's figure (a figure's own texel would leave a
## digit a few screen pixels high). On screen a texel is always a whole
## number of pixels (texel_metres), so the digits are never stretched
## unevenly (user 2026-10-08).
const TEXEL_METRES := 0.045
## A number starts this far (m) above its target's head.
const HEAD_GAP := 0.25
## A number lives this long (s) and rises RISE_TEXELS every STEP_SECONDS.
const LIFETIME_SECONDS := 0.9
const STEP_SECONDS := 0.1
const RISE_TEXELS := 1
## Steady damage and healing are summed per target and shown once per window (s).
const STEADY_WINDOW_SECONDS := 0.5
const HEAL_WINDOW_SECONDS := 1.0
## The largest amount shown (keeps the baked texture small).
const MAX_SHOWN := 99999
## Baked textures kept at most; the cache starts over beyond that.
const CACHE_LIMIT := 256
const DAMAGE_SIGN := "-"
const HEAL_SIGN := "+"

## The 5x7 bitmap font: seven rows per glyph, the left column is the highest bit.
const GLYPH_WIDTH := 5
const GLYPH_HEIGHT := 7
## Blank texels between two glyphs, and the outline round every lit texel
## (its four neighbours: thin, the corners stay open).
const GLYPH_GAP := 1
const OUTLINE := 1
const GLYPHS := {
	"0": [0b01110,0b10001,0b10011,0b10101,0b11001,0b10001,0b01110],
	"1": [0b00100,0b01100,0b00100,0b00100,0b00100,0b00100,0b01110],
	"2": [0b01110,0b10001,0b00001,0b00010,0b00100,0b01000,0b11111],
	"3": [0b11110,0b00001,0b00001,0b01110,0b00001,0b00001,0b11110],
	"4": [0b00010,0b00110,0b01010,0b10010,0b11111,0b00010,0b00010],
	"5": [0b11111,0b10000,0b11110,0b00001,0b00001,0b10001,0b01110],
	"6": [0b00110,0b01000,0b10000,0b11110,0b10001,0b10001,0b01110],
	"7": [0b11111,0b00001,0b00010,0b00100,0b01000,0b01000,0b01000],
	"8": [0b01110,0b10001,0b10001,0b01110,0b10001,0b10001,0b01110],
	"9": [0b01110,0b10001,0b10001,0b01111,0b00001,0b00010,0b01100],
	"-": [0b00000,0b00000,0b00000,0b11111,0b00000,0b00000,0b00000],
	"+": [0b00000,0b00100,0b00100,0b11111,0b00100,0b00100,0b00000],
}

## Damage to a creature without an element (or an unknown one).
const NEUTRAL_FILL := Color("fff4d6")
const HEAL_FILL := Color("8fe07a")
const OUTLINE_COLOUR := Color("15131f")

## Baked textures by text and colours.
static var _textures: Dictionary = {}

## Switch of the settings menu (general/damage_numbers). Off: nothing is
## shown, numbers on screen and pending bundles are dropped.
var enabled: bool = true:
	set(value):
		enabled = value
		if not value: _clear()

var _slots: Array[Slot] = []
## Pending bundles by target (and element): Bundle.
var _steady: Dictionary = {}
var _heals: Dictionary = {}

## One pooled sprite and the number it shows.
class Slot extends RefCounted:
	var sprite: Sprite3D
	var busy := false
	## Seconds since the number appeared, and where it started.
	var age := 0.0
	var origin := Vector3.ZERO

## Damage or healing summed until its window ends.
class Bundle extends RefCounted:
	var target_id := 0
	var head := 0.0
	var amount := 0.0
	var element := ""
	var on_player := false
	var left := 0.0

func _init() -> void:
	name = "DamageNumbers"

func _ready() -> void:
	add_to_group(GROUP)

## The presenter of the scene tree `node` lives in, or null (tests, tools).
static func of(node: Node) -> DamageNumbers:
	if node==null or not node.is_inside_tree(): return null
	return node.get_tree().get_first_node_in_group(GROUP) as DamageNumbers

## A creature lost health (Entity.damaged, bound to its body and its height):
## nothing without a presenter (stages, tests).
static func on_creature(amount: float, element: String, steady: bool, target: Node3D, head: float) -> void:
	var numbers := of(target)
	if numbers!=null: numbers.hurt(target,head,amount,element,false,steady)

## `target` loses `amount` health: a number rises from `head` metres above its
## position. `element` colours it, `on_player` outlines it red. A `steady`
## source (lava, burn) is summed with the same target's and element's other
## steady hits and shown once per STEADY_WINDOW_SECONDS.
func hurt(target: Node3D, head: float, amount: float, element: String = "", on_player: bool = false, steady: bool = false) -> void:
	if not _accepts(target,amount): return
	if steady:
		_bundle(_steady,"%d|%s" % [target.get_instance_id(),element],STEADY_WINDOW_SECONDS,target,head,amount,element,on_player)
		return
	_show(_head_position(target,head),text_of(amount,false),fill_colour(element,on_player),target.global_position)

## `target` gains `amount` health: healing is summed per target and shown once
## per HEAL_WINDOW_SECONDS.
func heal(target: Node3D, head: float, amount: float) -> void:
	if not _accepts(target,amount): return
	_bundle(_heals,str(target.get_instance_id()),HEAL_WINDOW_SECONDS,target,head,amount,"",false)

## "-N" for damage, "+N" for healing; N is the amount rounded up, at least 1.
static func text_of(amount: float, healing: bool) -> String:
	var whole := 1 if is_nan(amount) else maxi(1,ceili(clampf(amount,0.0,float(MAX_SHOWN))))
	return "%s%d" % [HEAL_SIGN if healing else DAMAGE_SIGN,whole]

## Colour of a damage number: the health bar's red for what a player loses,
## else the element's colour, neutral without one.
static func fill_colour(element: String, on_player: bool = false) -> Color:
	if on_player: return DuskrootHud.BAR_COLOURS[0]
	var tint: Color = Entity.ELEMENT_TINTS.get(element,NEUTRAL_FILL)
	return tint

## Metres per texel on a screen that shows a metre as `pixels_per_metre`
## pixels: the nearest whole number of pixels to `wanted` (TEXEL_METRES for
## a digit), at least one (`wanted` itself without a screen: tests, tools).
## The interact prompt's icon snaps the same way.
static func texel_metres(pixels_per_metre: float, wanted: float = TEXEL_METRES) -> float:
	if not is_finite(pixels_per_metre) or pixels_per_metre<=0.0: return wanted
	return maxf(1.0,roundf(wanted*pixels_per_metre))/pixels_per_metre

## Screen pixels per world metre under `viewport`'s orthographic camera (the
## pixels the world is drawn in over the side the camera's size spans), 0
## without one.
static func pixels_per_metre(viewport: Viewport) -> float:
	var camera: Camera3D = viewport.get_camera_3d() if viewport!=null else null
	if camera==null or camera.projection!=Camera3D.PROJECTION_ORTHOGONAL or camera.size<=0.0: return 0.0
	var drawn: Vector2 = viewport.get_texture().get_size()
	return (drawn.x if camera.keep_aspect==Camera3D.KEEP_WIDTH else drawn.y)/camera.size

## Metres a number of `texel` metres per texel has risen `age` seconds after
## it appeared (whole steps).
static func rise_metres(age: float, texel: float = TEXEL_METRES) -> float:
	return float(int(age/STEP_SECONDS)*RISE_TEXELS)*texel

## The text in the bitmap font on a transparent ground: fill texels, and the
## dark outline texels beside, above and below them. Characters without a
## glyph stay blank.
static func bake(text: String, fill: Color) -> Image:
	var count := text.length()
	var width := count*GLYPH_WIDTH+maxi(0,count-1)*GLYPH_GAP+2*OUTLINE
	var image := Image.create_empty(width,GLYPH_HEIGHT+2*OUTLINE,false,Image.FORMAT_RGBA8)
	var pen := OUTLINE
	for character: String in text:
		var rows: Array = GLYPHS.get(character,[])
		for row in range(rows.size()):
			for column in range(GLYPH_WIDTH):
				var lit := ((int(rows[row])>>(GLYPH_WIDTH-1-column))&1)==1
				if lit: image.set_pixel(pen+column,OUTLINE+row,fill)
		pen += GLYPH_WIDTH+GLYPH_GAP
	var ring: Array[Vector2i] = []
	for y in range(image.get_height()):
		for x in range(width):
			if image.get_pixel(x,y).a>0.0: continue
			if _touches_fill(image,x,y): ring.append(Vector2i(x,y))
	for texel: Vector2i in ring: image.set_pixelv(texel,OUTLINE_COLOUR)
	return image

## The baked texture of a text in a colour (cached).
static func texture_of(text: String, fill: Color) -> ImageTexture:
	var key := "%s|%s" % [text,fill.to_html()]
	var cached: ImageTexture = _textures.get(key)
	if cached!=null: return cached
	if _textures.size()>=CACHE_LIMIT: _textures.clear()
	var texture := ImageTexture.create_from_image(bake(text,fill))
	_textures[key] = texture
	return texture

static func _touches_fill(image: Image, x: int, y: int) -> bool:
	for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var at := Vector2i(x,y)+step*OUTLINE
		if at.x<0 or at.y<0 or at.x>=image.get_width() or at.y>=image.get_height(): continue
		if image.get_pixelv(at).a>0.0: return true
	return false

func _process(delta: float) -> void:
	var texel := _texel()
	for slot: Slot in _slots:
		if not slot.busy: continue
		slot.age += delta
		if slot.age>=LIFETIME_SECONDS:
			slot.busy = false
			slot.sprite.visible = false
		else:
			_place(slot,texel)
	_flush(_steady,delta,false)
	_flush(_heals,delta,true)

func _accepts(target: Node3D, amount: float) -> bool:
	return enabled and target!=null and target.is_inside_tree() and is_finite(amount) and amount>0.0

static func _head_position(target: Node3D, head: float) -> Vector3:
	return target.global_position+Vector3.UP*(head+HEAD_GAP)

func _bundle(book: Dictionary, key: String, window: float, target: Node3D, head: float, amount: float, element: String, on_player: bool) -> void:
	var bundle: Bundle = book.get(key)
	if bundle==null:
		bundle = Bundle.new()
		bundle.target_id = target.get_instance_id()
		bundle.element = element
		bundle.left = window
		book[key] = bundle
	bundle.amount += amount
	bundle.head = head
	bundle.on_player = on_player

## Counts the windows down; a bundle that is due shows once at its target's
## current head, a target freed meanwhile is skipped.
func _flush(book: Dictionary, delta: float, healing: bool) -> void:
	for key: String in book.keys():
		var bundle: Bundle = book[key]
		bundle.left -= delta
		if bundle.left>0.0: continue
		book.erase(key)
		var target := instance_from_id(bundle.target_id) as Node3D
		if target==null or not target.is_inside_tree(): continue
		var at := _head_position(target,bundle.head)
		if healing: _show(at,text_of(bundle.amount,true),HEAL_FILL,target.global_position)
		else: _show(at,text_of(bundle.amount,false),fill_colour(bundle.element,bundle.on_player),target.global_position)

## `foot`: the target's place, the ground the number goes with in the
## cave view and the Riss-Sog (CutawayPieces).
func _show(at: Vector3, text: String, fill: Color, foot: Vector3) -> void:
	var slot := _take_slot()
	CutawayPieces.place(slot.sprite,foot)
	slot.busy = true
	slot.age = 0.0
	slot.origin = at
	slot.sprite.texture = texture_of(text,fill)
	slot.sprite.visible = true
	_place(slot,_texel())

## The digit texel on this screen: whole pixels under the game's
## orthographic camera, the plain size without one.
func _texel() -> float:
	return texel_metres(pixels_per_metre(get_viewport() if is_inside_tree() else null))

func _place(slot: Slot, texel: float) -> void:
	slot.sprite.pixel_size = texel
	slot.sprite.position = slot.origin+Vector3.UP*rise_metres(slot.age,texel)

## A free sprite, a new one while the pool is not full, else the oldest number's.
func _take_slot() -> Slot:
	var oldest: Slot = null
	for slot: Slot in _slots:
		if not slot.busy: return slot
		if oldest==null or slot.age>oldest.age: oldest = slot
	if _slots.size()>=POOL_SIZE: return oldest
	var created := Slot.new()
	var sprite := Sprite3D.new()
	sprite.name = "Number%d" % _slots.size()
	sprite.top_level = true
	sprite.pixel_size = TEXEL_METRES
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = false
	# Blended (not alpha-cut): only the transparent pass honours the render
	# priority that draws the digits over the world; the texels are fully
	# opaque or fully clear, so the edges stay hard.
	sprite.no_depth_test = true
	sprite.render_priority = Material.RENDER_PRIORITY_MAX
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.visible = false
	add_child(sprite)
	CutawayPieces.follow(sprite)
	created.sprite = sprite
	_slots.append(created)
	return created

## Off: numbers on screen and pending bundles go.
func _clear() -> void:
	_steady.clear()
	_heals.clear()
	for slot: Slot in _slots:
		slot.busy = false
		slot.sprite.visible = false
