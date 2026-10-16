class_name RiftweaveArt
extends RefCounted
## The Rissgeflecht's art v1 (game/assets/runtime/ui/riftweave/v1, written by
## tools/riftweave/export.py): six textures and their tables, loaded once when
## the app builds its UI, so the screen's first opening reads no file (plan
## performance.md §8 rule 5). Also the root layer's fill rule (the export's
## root_preview.fills_for) and every segment's start along its roots, for the
## travelling pulse. Read-only after loading; a missing piece leaves it invalid.

const FOLDER := "res://assets/runtime/ui/riftweave/v1/"
const TEXTURES := ["roots","roots_mask","bed","slate","panel_veins_mask","parts"]
const TABLES := ["roots","bed","life","parts","panel_veins"]
## Canvas units per texel of the root layer, the bed and its life (roots.json
## states it too; loading fails when the two differ).
const TEXEL := 2.0
## Beats of every loop of the page's life (the sample's).
const LOOP := 40
## A texel is pale (tinted) above this in every channel, white (kept) above the other.
const TINT_PALE := 150.0/255.0
const TINT_WHITE := 245.0/255.0
## The page's ink and pale (the mockups').
const INK := Color8(10,13,20)
const PALE := Color8(232,222,196)
## The rune disc as pixels: AbilityDisc's rune disc at one pixel per art pixel
## (its fill, a bronze ring inset by its inset, an unlit gem in the middle).
const DISC := 48
const RUNE_RING := Vector2(20.0,22.0)    # the ring's inner and outer radius
const RUNE_GEM := 7.0                     # the gem's reach from the middle (a diamond)
const RUNE_GEM_RIM := 5.5
## An open node's ring round its socket: outer ink, element, inner ink (radii).
const OPEN_RING := [33.0,32.0,30.0]
## A frame's face: as drawn, cut out, or the panel's slate (nine()); the
## slate's lightness is measured against this frame's face.
const FACE_OWN := "own"
const FACE_CLEAR := "clear"
const FACE_SLATE := "slate"
const SLATE_GROUND := "slab"
## The pages' accent (stage and level lines, a lit stage gem; user 2026-10-15):
## this far from the element's light tone toward its middle one, the mockups' green for nature.
const ACCENT_MIX := 0.5

var valid := false
var textures: Dictionary = {}
var roots: Dictionary = {}
var bed: Dictionary = {}
var life: Dictionary = {}
var parts: Dictionary = {}
var panel_veins: Dictionary = {}
## segment id -> its length in texels, and its start along its roots
var span: Dictionary = {}
var start: Dictionary = {}
var _regions: Dictionary = {}
var _tinted: Dictionary = {}
var _images: Dictionary = {}
var _parts_image: Image

static func load_default() -> RiftweaveArt:
	var art := RiftweaveArt.new()
	art.valid = art._load()
	if not art.valid: push_warning("RiftweaveArt: %s is incomplete" % FOLDER)
	return art

## The atlas region of sprite `id` (empty when unknown), read once at loading.
func region(id: String) -> Rect2:
	return _regions.get(id,Rect2())

## Sprite `id` with its pale texels in `colour` (a lit stage gem, an active
## lens; the mockups' tint), made once per sprite and colour, never in play.
func tinted(id: String, colour: Color) -> Texture2D:
	var key := id+"|"+colour.to_html()
	if _tinted.has(key): return _tinted[key]
	var source := region(id)
	if source.size==Vector2.ZERO: return null
	if _parts_image==null: _parts_image = (textures.parts as Texture2D).get_image()
	var image := _parts_image.get_region(Rect2i(source))
	for y in image.get_height():
		for x in image.get_width():
			var texel := image.get_pixel(x,y)
			if texel.a>0.0 and minf(texel.r,minf(texel.g,texel.b))>TINT_PALE and not (texel.r>TINT_WHITE and texel.g>TINT_WHITE and texel.b>TINT_WHITE):
				image.set_pixel(x,y,Color(colour,texel.a))
	_tinted[key] = ImageTexture.create_from_image(image)
	return _tinted[key]

## Sprite `id` turned a quarter counterclockwise like the mockups' (the strip's root runs across), its
## pale texels in `colour` when one is given (a lit vein); made once each.
func turned(id: String, colour: Variant = null) -> Texture2D:
	var key: String = "turned|"+id+"|"+((colour as Color).to_html() if colour is Color else "")
	if _tinted.has(key): return _tinted[key]
	var source: Texture2D = tinted(id,colour) if colour is Color else null
	var image: Image
	if source!=null:
		image = source.get_image().duplicate() as Image   # never turn the tinted picture's own image
	else:
		var rect := region(id)
		if rect.size==Vector2.ZERO: return null
		if _parts_image==null: _parts_image = (textures.parts as Texture2D).get_image()
		image = _parts_image.get_region(Rect2i(rect))
	image.rotate_90(COUNTERCLOCKWISE)
	_tinted[key] = ImageTexture.create_from_image(image)
	return _tinted[key]

## Frame `name` (slab, plaque, tablet, card: their compact nine-slice sources
## and corners in parts.json) at `texels` size: corners kept, edges and face
## tiled in whole runs, never stretched (the mockups' nine()). Its `face`:
## FACE_OWN as drawn, FACE_CLEAR cut out so the panel's face shows through,
## FACE_SLATE the panel's slate, lighter by as much as the frame's own face
## was (user 2026-10-14, rough faces). Made once per frame, size and face,
## ahead of any opening; drawn at two canvas units per texel.
func nine(name: String, texels: Vector2i, face := FACE_OWN) -> Texture2D:
	var key := "nine|%s|%s|%s" % [name,texels,face]
	if _tinted.has(key): return _tinted[key]
	var whole := _nine_source(name)
	if whole==null: return null
	var corner := int(parts.frames[name].get("corner",0))
	var size := Vector2i(maxi(texels.x,corner*2+1),maxi(texels.y,corner*2+1))
	var out: Image
	match face:
		FACE_CLEAR:
			out = _tiled_nine(_cleared(name),corner,size)
		FACE_SLATE:
			var stone := slate_image(face_brightness(name)/maxf(face_brightness(SLATE_GROUND),1.0))
			var outline := _tiled_nine(whole,corner,size)
			out = Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
			out.blit_rect_mask(repeated(stone,size),outline,Rect2i(Vector2i.ZERO,size),Vector2i.ZERO)   # the slate only inside the frame's own outline
			out.blend_rect(_tiled_nine(_cleared(name),corner,size),Rect2i(Vector2i.ZERO,size),Vector2i.ZERO)
		_:
			out = _tiled_nine(whole,corner,size)
	_tinted[key] = ImageTexture.create_from_image(out)
	return _tinted[key]

## The mean brightness (0..255) of frame `name`'s face tones, the colours
## inside its corners (the mockups' brightness()).
func face_brightness(name: String) -> float:
	var tones := _face_tones(name)
	var total := 0.0
	for tone: Color in tones: total += tone.r8+tone.g8+tone.b8
	return total/(3.0*maxi(tones.size(),1))

## `image` repeated from the top left to `size`.
static func repeated(image: Image, size: Vector2i) -> Image:
	var out := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	for y in range(0,size.y,image.get_height()):
		for x in range(0,size.x,image.get_width()):
			out.blit_rect(image,Rect2i(0,0,mini(image.get_width(),size.x-x),mini(image.get_height(),size.y-y)),Vector2i(x,y))
	return out

## The slate as an image (its texture's texels), `lift` times as bright; made once per lift.
func slate_image(lift := 1.0) -> Image:
	var key := "slate|%s" % lift
	if _images.has(key): return _images[key]
	var out := (textures.slate as Texture2D).get_image().duplicate() as Image   # an editor build hands out its cached image itself
	out.convert(Image.FORMAT_RGBA8)
	if not is_equal_approx(lift,1.0):
		for y in out.get_height():
			for x in out.get_width():
				var texel := out.get_pixel(x,y)
				out.set_pixel(x,y,Color(minf(texel.r*lift,1.0),minf(texel.g*lift,1.0),minf(texel.b*lift,1.0),texel.a))
	_images[key] = out
	return out

func _nine_source(name: String) -> Image:
	var source := region(name+"_nine")
	var layout: Variant = parts.get("frames",{}).get(name)
	if source.size==Vector2.ZERO or not layout is Dictionary or (layout as Dictionary).is_empty(): return null
	if _parts_image==null: _parts_image = (textures.parts as Texture2D).get_image()
	return _parts_image.get_region(Rect2i(source))

## Frame `name`'s distinct face tones (made once).
func _face_tones(name: String) -> Dictionary:
	var key := "tones|"+name
	if _images.has(key): return _images[key]
	var whole := _nine_source(name)
	var tones := {}
	if whole!=null:
		var corner := int(parts.frames[name].get("corner",0))
		for y in range(corner,whole.get_height()-corner):
			for x in range(corner,whole.get_width()-corner): tones[whole.get_pixel(x,y)] = true
	_images[key] = tones
	return tones

## Frame `name`'s source with its face tones made clear (made once).
func _cleared(name: String) -> Image:
	var key := "cleared|"+name
	if _images.has(key): return _images[key]
	var out := _nine_source(name)   # a region: already the frame's own copy
	var tones := _face_tones(name)
	for y in out.get_height():
		for x in out.get_width():
			if tones.has(out.get_pixel(x,y)): out.set_pixel(x,y,Color(0,0,0,0))
	_images[key] = out
	return out

## A compact nine-slice source tiled to `size`: corners, edges and face repeated in whole runs.
static func _tiled_nine(whole: Image, corner: int, size: Vector2i) -> Image:
	var out := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	var spans := [[0,corner,0],[corner,whole.get_width()-corner*2,1],[whole.get_width()-corner,corner,2]]
	var rows := [[0,corner,0],[corner,whole.get_height()-corner*2,1],[whole.get_height()-corner,corner,2]]
	for column: Array in spans:
		for row: Array in rows:
			var piece := Rect2i(column[0],row[0],column[1],row[1])
			var from := Vector2i(_nine_start(column[2],corner,size.x),_nine_start(row[2],corner,size.y))
			var to := Vector2i(_nine_start(column[2]+1,corner,size.x),_nine_start(row[2]+1,corner,size.y))
			for y in range(from.y,to.y,piece.size.y):
				for x in range(from.x,to.x,piece.size.x):
					out.blit_rect(whole,Rect2i(piece.position,Vector2i(mini(piece.size.x,to.x-x),mini(piece.size.y,to.y-y))),Vector2i(x,y))
	return out

## Where part `part` of a nine-slice (0 corner, 1 run, 2 corner, 3 the end) starts along `length`.
static func _nine_start(part: int, corner: int, length: int) -> int:
	return [0,corner,length-corner,length][part]

## The rune disc of a node no root reaches, in whole pixels (made once).
func rune_disc() -> Texture2D:
	if _tinted.has("rune_disc"): return _tinted["rune_disc"]
	var image := Image.create(DISC,DISC,false,Image.FORMAT_RGBA8)
	var middle := Vector2(DISC,DISC)*0.5
	for y in DISC:
		for x in DISC:
			var away := Vector2(x+0.5,y+0.5)-middle
			var reach := away.length()
			if reach>DISC*0.5: continue
			var colour := AbilityDisc.RUNE_FILL
			if reach>=RUNE_RING.x and reach<RUNE_RING.y: colour = RiftToolHud.BRONZE_DARK
			var diamond := absf(away.x)+absf(away.y)
			if diamond<=RUNE_GEM: colour = RiftToolHud.BRONZE_DARK if diamond>RUNE_GEM_RIM else RiftToolHud.GEM_OFF
			image.set_pixel(x,y,colour)
	_tinted["rune_disc"] = ImageTexture.create_from_image(image)
	return _tinted["rune_disc"]

## A disc of the page's ink `diameter` texels across, in whole texels (made
## once per size): the ground of the imprint's seal.
func ink_disc(diameter: int) -> Texture2D:
	var key := "ink_disc|%d" % diameter
	if _tinted.has(key): return _tinted[key]
	var image := Image.create(diameter,diameter,false,Image.FORMAT_RGBA8)
	var middle := Vector2(diameter,diameter)*0.5
	for y in diameter:
		for x in diameter:
			if (Vector2(x+0.5,y+0.5)-middle).length()<=diameter*0.5: image.set_pixel(x,y,INK)
	_tinted[key] = ImageTexture.create_from_image(image)
	return _tinted[key]

## The ring round an open node's socket in `colour`, in whole pixels (made once per colour).
func open_ring(colour: Color) -> Texture2D:
	var key := "open_ring|"+colour.to_html()
	if _tinted.has(key): return _tinted[key]
	var side := int(OPEN_RING[0])*2+1
	var image := Image.create(side,side,false,Image.FORMAT_RGBA8)
	var middle := Vector2(side,side)*0.5
	for y in side:
		for x in side:
			var reach := (Vector2(x+0.5,y+0.5)-middle).length()
			if reach<=OPEN_RING[2] or (reach>OPEN_RING[1] and reach<=OPEN_RING[0]): image.set_pixel(x,y,INK)
			elif reach<=OPEN_RING[1]: image.set_pixel(x,y,colour)
	_tinted[key] = ImageTexture.create_from_image(image)
	return _tinted[key]

## The accent of `element` (RiftFx.STYLES; no element: the neutral style's).
static func accent(element: String) -> Color:
	var style: Dictionary = RiftFx.STYLES.get(element,RiftFx.STYLES[""])
	return (style.core as Color).lerp(style.mid,ACCENT_MIX)

## Where socket `id` sits on the root layer, in texels.
func socket(id: String) -> Vector2:
	var at: Variant = roots.get("sockets",{}).get(id)
	return Vector2(at[0],at[1]) if at is Array and at.size()==2 else Vector2(-1,-1)

## Fill 0..1 per segment id: a root between two set sockets is full; a growing
## node's roots (`growing`: node id -> share 0..1) as far as its share. A
## shared segment takes the most.
func fills(progress: RiftweaveProgress, growing := {}) -> Dictionary:
	var out := {}
	for root: Dictionary in roots.get("roots",[]):
		var parent := String(root.from)
		var node := String(root.to).get_slice(":",0)
		if progress.rank(parent)<=0: continue
		var part: float = growing[node] if growing.has(node) else (1.0 if progress.rank(node)>0 else 0.0)
		if part<=0.0: continue
		var reach := part*float(root.texels)
		var along := 0.0
		for segment: Variant in root.segments:
			var length: float = span.get(int(segment),1.0)
			out[int(segment)] = maxf(out.get(int(segment),0.0),clampf((reach-along)/length,0.0,1.0))
			along += length
	return out

func _load() -> bool:
	for id: String in TEXTURES:
		var path := FOLDER+id+".png"
		var texture: Variant = load(path) if ResourceLoader.exists(path) else null
		if not texture is Texture2D: return false
		textures[id] = texture
	for id: String in TABLES:
		var path := FOLDER+id+".json"
		var table: Variant = load(path) if ResourceLoader.exists(path) else null
		if not table is JSON or not table.data is Dictionary: return false
		set(id,table.data)
	if not is_equal_approx(float(roots.get("screen_pixels_per_texel",0)),TEXEL): return false
	var sprites: Variant = parts.get("sprites")
	if not sprites is Dictionary: return false
	for id: String in sprites:
		var rect: Variant = sprites[id]
		if rect is Array and rect.size()==4: _regions[id] = Rect2(rect[0],rect[1],rect[2],rect[3])
	for segment: Variant in roots.get("segments",[]):
		if segment is Dictionary: span[int(segment.id)] = float(segment.texels)
	for root: Variant in roots.get("roots",[]):
		if not root is Dictionary: return false
		var along := 0.0
		for segment: Variant in root.get("segments",[]):
			start[int(segment)] = maxf(start.get(int(segment),0.0),along)
			along += span.get(int(segment),0.0)
	return not span.is_empty() and not _regions.is_empty()
