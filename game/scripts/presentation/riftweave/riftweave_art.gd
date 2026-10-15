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

static func load_default() -> RiftweaveArt:
	var art := RiftweaveArt.new()
	art.valid = art._load()
	if not art.valid: push_warning("RiftweaveArt: %s is incomplete" % FOLDER)
	return art

## The atlas region of sprite `id` (empty when unknown), read once at loading.
func region(id: String) -> Rect2:
	return _regions.get(id,Rect2())

## Where socket `id` sits on the root layer, in texels.
func socket(id: String) -> Vector2:
	var at: Variant = roots.get("sockets",{}).get(id)
	return Vector2(at[0],at[1]) if at is Array and at.size()==2 else Vector2(-1,-1)

## Fill 0..1 per segment id: a root between two set sockets is full; the
## growing node's roots as far as `share`. A shared segment takes the most.
func fills(progress: RiftweaveProgress, growing := "", share := 1.0) -> Dictionary:
	var out := {}
	for root: Dictionary in roots.get("roots",[]):
		var parent := String(root.from)
		var node := String(root.to).get_slice(":",0)
		if progress.rank(parent)<=0: continue
		var part := 1.0 if progress.rank(node)>0 else (share if node==growing else 0.0)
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
