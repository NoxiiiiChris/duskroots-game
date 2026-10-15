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
		image = source.get_image()
	else:
		var rect := region(id)
		if rect.size==Vector2.ZERO: return null
		if _parts_image==null: _parts_image = (textures.parts as Texture2D).get_image()
		image = _parts_image.get_region(Rect2i(rect))
	image.rotate_90(COUNTERCLOCKWISE)
	_tinted[key] = ImageTexture.create_from_image(image)
	return _tinted[key]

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
