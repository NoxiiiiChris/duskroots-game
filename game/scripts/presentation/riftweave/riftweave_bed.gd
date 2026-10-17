class_name RiftweaveBed
extends Control
## The soil under the Rissgeflecht (plan progression.md §6.2; the approved
## sample tools/ui_concepts/riftweave/bed_sample.py): below the figure's feet
## the live world darkens into the soil in steps, then the drawn bed, and its
## life, all at the world's beat: stones breathe, crystals twinkle in the deep,
## spores drift up, a beetle walks and a worm crawls. Sprites of the art's
## atlas, drawn at two canvas units per texel; redrawn only on a beat. The
## spores sit at seeded places inside the sample's area (not the sample's own).
## Local origin: the root layer's top left texel.

const LOOP := RiftweaveArt.LOOP
## Below the feet the world darkens over this many canvas units, in bands.
const FADE := 62.0
const FADE_SHARES := [0.18,0.36,0.54,0.72,0.88]
const FADE_BAND := 10.0
const FADE_FIRST := 12.0           # canvas units below the root layer's top where the first band starts
## The bed texel whose colour the bands darken into (the sample's).
const SOIL_TEXEL := Vector2i(300,40)
const STONE_BEATS := 12
const STONE_DELAY := 7
const GLINT_FRAMES := ["glint_1","glint_2","glint_1"]
const GLINT_FRAME_BEATS := 2
const GLINT_DELAY := 11
const SPORES := 14
const SPORE_SEED := 7
const SPORE_GONE := 6              # beats a spore is away before it starts again
const SPORE_RISE := 3              # beats per texel a spore rises
const SPORE_FRAMES := ["spore_1","spore_2"]
const SPORE_FRAME_BEATS := 8
const BEETLE_FRAMES := ["beetle_1","beetle_2"]
const BEETLE_FRAME_BEATS := 2      # also beats per texel the beetle walks
const WORM_FRAMES := ["worm_1","worm_2"]
const WORM_FRAME_BEATS := 5
const WORM_CRAWL := 8              # beats per texel the worm moves

var art: RiftweaveArt
var beat := 0
var _soil := Color.BLACK
var _spores: Array[Vector3i] = []

func configure(source: RiftweaveArt) -> void:
	art = source
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bed: Texture2D = art.textures.bed
	size = Vector2(bed.get_size())*RiftweaveArt.TEXEL
	var image := bed.get_image()
	if image!=null: _soil = image.get_pixelv(SOIL_TEXEL)
	var area: Dictionary = art.life.get("spores",{})
	var random := RandomNumberGenerator.new()
	random.seed = SPORE_SEED
	for i in SPORES:   # the sample's ranges: the right and bottom ends excluded
		_spores.append(Vector3i(random.randi_range(int(area.get("left",0)),int(area.get("right",1))-1),
			random.randi_range(int(area.get("top",0)),int(area.get("bottom",1))-1),random.randi_range(0,LOOP-1)))

func step(next: int) -> void:
	beat = next
	queue_redraw()

@warning_ignore("integer_division")
func _draw() -> void:
	if art==null: return
	var bed: Texture2D = art.textures.bed
	var texel := RiftweaveArt.TEXEL
	for i in FADE_SHARES.size():
		var top := FADE_FIRST+i*FADE_BAND
		var height := (FADE-top) if i==FADE_SHARES.size()-1 else FADE_BAND
		draw_rect(Rect2(0,top,size.x,height),Color(_soil,FADE_SHARES[i]))
	var hidden := FADE/texel                     # the bed's rows above the fade's end stay the world's
	draw_texture_rect_region(bed,Rect2(0,FADE,size.x,size.y-FADE),Rect2(0,hidden,bed.get_width(),bed.get_height()-hidden))
	var loop := beat%LOOP
	var stones: Array = art.life.get("stones",[])
	for i in stones.size():
		if (loop+i*STONE_DELAY)%LOOP<STONE_BEATS:
			_sprite(String(stones[i].sprite),Vector2(stones[i].at[0],stones[i].at[1]),false)
	var crystals: Array = art.life.get("crystals",[])
	for i in crystals.size():
		var at := (loop+i*GLINT_DELAY)%LOOP
		if at<GLINT_FRAMES.size()*GLINT_FRAME_BEATS:
			_sprite(GLINT_FRAMES[at/GLINT_FRAME_BEATS],Vector2(crystals[i][0],crystals[i][1]),true)
	for spore: Vector3i in _spores:
		var at := (loop+spore.z)%LOOP
		if at<LOOP-SPORE_GONE:
			_sprite(SPORE_FRAMES[(at/SPORE_FRAME_BEATS)%SPORE_FRAMES.size()],Vector2(spore.x,spore.y-at/SPORE_RISE),true)
	var beetle: Array = art.life.get("beetle",[0,0])
	_sprite(BEETLE_FRAMES[(loop/BEETLE_FRAME_BEATS)%BEETLE_FRAMES.size()],Vector2(beetle[0]+loop/BEETLE_FRAME_BEATS,beetle[1]),true)
	var worm: Array = art.life.get("worm",[0,0])
	_sprite(WORM_FRAMES[(loop/WORM_FRAME_BEATS)%WORM_FRAMES.size()],Vector2(worm[0]-loop/WORM_CRAWL,worm[1]),true)

## Sprite `id` at texel `at` (its middle when `centred`), two canvas units per
## texel, cut off where the soil begins (above it the world shows).
func _sprite(id: String, at: Vector2, centred: bool) -> void:
	var source := art.region(id)
	if source.size==Vector2.ZERO: return
	var corner := at-(source.size/2.0).floor() if centred else at
	var cut := maxf(0.0,FADE/RiftweaveArt.TEXEL-corner.y)
	if cut>=source.size.y: return
	source = Rect2(source.position+Vector2(0,cut),source.size-Vector2(0,cut))
	draw_texture_rect_region(art.textures.parts,Rect2((corner+Vector2(0,cut))*RiftweaveArt.TEXEL,source.size*RiftweaveArt.TEXEL),source)
