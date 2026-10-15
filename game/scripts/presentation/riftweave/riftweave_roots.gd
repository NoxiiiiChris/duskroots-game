class_name RiftweaveRoots
extends TextureRect
## The Rissgeflecht's drawn root layer with its one canvas shader
## (art/shaders/ui/dr_ui_riftweave_roots.gdshader, drawn as a rect; it lies
## under res://art/shaders for the canvas warm-up that comes with main, until
## then it compiles at the first opening). The veins light as far as each segment's fill; the
## pulse and the rootlets' sway move with the beat. The shader's arrays are
## set when the fills change, the beat once a step: nothing per frame here.

const SHADER := preload("res://art/shaders/ui/dr_ui_riftweave_roots.gdshader")
## Segments the shader holds (its SEGMENTS).
const SEGMENTS := 96
## How far the pulse lightens the element's vein colour toward white.
const PULSE_LIGHT := 0.4

var art: RiftweaveArt
var _material := ShaderMaterial.new()
var _fill := PackedFloat32Array()

func configure(source: RiftweaveArt) -> void:
	art = source
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture = art.textures.roots
	stretch_mode = TextureRect.STRETCH_SCALE
	size = Vector2(texture.get_size())*RiftweaveArt.TEXEL
	_material.shader = SHADER
	material = _material
	_material.set_shader_parameter("mask",art.textures.roots_mask)
	var spans := PackedFloat32Array()
	var starts := PackedFloat32Array()
	spans.resize(SEGMENTS)
	starts.resize(SEGMENTS)
	_fill.resize(SEGMENTS)
	for segment: int in art.span:
		if segment>0 and segment<SEGMENTS:
			spans[segment] = art.span[segment]
			starts[segment] = art.start.get(segment,0.0)
	if art.span.keys().any(func(segment: int) -> bool: return segment>=SEGMENTS):
		push_warning("RiftweaveRoots: the root layer has more segments than the shader's %d" % SEGMENTS)
	_material.set_shader_parameter("span",spans)
	_material.set_shader_parameter("start",starts)

## The element's colours (RiftFx.STYLES): its pale core lights the vein, its middle the wood.
func colour(element: String) -> void:
	var style: Dictionary = RiftFx.STYLES.get(element,RiftFx.STYLES[""])
	_material.set_shader_parameter("vein_colour",style.core)
	_material.set_shader_parameter("glow_colour",style.mid)
	_material.set_shader_parameter("pulse_colour",(style.core as Color).lerp(Color.WHITE,PULSE_LIGHT))

func set_fills(fills: Dictionary) -> void:
	_fill.fill(0.0)
	for segment: int in fills:
		if segment>0 and segment<SEGMENTS: _fill[segment] = fills[segment]
	_material.set_shader_parameter("fill",_fill)

func step(beat: int) -> void:
	_material.set_shader_parameter("beat",beat)
