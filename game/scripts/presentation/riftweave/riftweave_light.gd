class_name RiftweaveLight
extends Control
## The Rissgeflecht's drawn light (plan progression.md §6.2): stepped discs of
## the art's atlas laid additively (art/shaders/ui/dr_ui_riftweave_light.gdshader)
## round the core, every set node and a glimmering seal: drawn, never cast by a
## light node. Redrawn on a beat. Local origin: the root layer's top left texel.

const SHADER := preload("res://art/shaders/ui/dr_ui_riftweave_light.gdshader")
## A glimmering seal's light (the sample's colour and share per frame). The
## sample laid one flat disc; the node's stepped disc stands in, scaled so its
## middle carries the share.
const SEAL_COLOUR := Color8(70,110,190)
const SEAL_SHARE := {"sealed_glimmer_1":0.08,"sealed_glimmer_2":0.2}
const NODE_MIDDLE_SHARE := 0.22
## Sides of a seam that stands at both screen edges.
const SIDES := [":east",":west"]

var art: RiftweaveArt
var progress: RiftweaveProgress
var seals: RiftweaveSeals
var beat := 0
var _colour := Color.WHITE

func configure(source: RiftweaveArt, seal_layer: RiftweaveSeals) -> void:
	art = source
	seals = seal_layer
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var light := ShaderMaterial.new()
	light.shader = SHADER
	material = light

func show_state(state: RiftweaveProgress) -> void:
	progress = state
	var style: Dictionary = RiftFx.STYLES.get(state.element,RiftFx.STYLES[""])
	_colour = style.mid
	queue_redraw()

func step(next: int) -> void:
	beat = next
	queue_redraw()

func _draw() -> void:
	if art==null or progress==null: return
	_disc("light_core",art.socket(RiftweaveTree.CORE),_colour)
	for id: String in progress.taken:
		var at := art.socket(id)
		if at.x>=0.0:
			_disc("light_node",at,_colour)
		else:
			for side: String in SIDES: _disc("light_node",art.socket(id+side),_colour)
	for i in RiftweaveSeals.SEALS:
		var part := RiftweaveSeals.frame(i,beat)
		if SEAL_SHARE.has(part) and seals.place(i).x>=0.0:
			_disc("light_node",seals.place(i)/RiftweaveArt.TEXEL,Color(SEAL_COLOUR*(SEAL_SHARE[part]/NODE_MIDDLE_SHARE),1.0))

## Disc `id` centred on texel `at`, two canvas units per texel, in `colour`.
func _disc(id: String, at: Vector2, colour: Color) -> void:
	var source := art.region(id)
	if source.size==Vector2.ZERO or at.x<0.0: return
	var half := (source.size/2.0).floor()
	draw_texture_rect_region(art.textures.parts,Rect2((at-half)*RiftweaveArt.TEXEL,source.size*RiftweaveArt.TEXEL),source,colour)
