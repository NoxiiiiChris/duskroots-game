extends CanvasLayer

const POST_PROCESS_LAYER := 100
const POST_PROCESS_SHADER := preload("res://art/shaders/post/dr_post_duskroot.gdshader")

const SHADER_PARAMETERS := {
	"sharpness": 0.20,
	"grain_amount": 0.035,
	"contrast": 1.04,
	"saturation": 1.05,
	"warmth": 0.06,
	"vignette_strength": 0.08,
	"ambience_darkness": 0.30,
	"light_anchor_lift": 0.12
}

var overlay: ColorRect
var material: ShaderMaterial

func _ready() -> void:
	layer = POST_PROCESS_LAYER
	overlay = ColorRect.new()
	overlay.name = "FullFrameFilter"
	overlay.color = Color.WHITE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = ShaderMaterial.new()
	material.shader = POST_PROCESS_SHADER
	for parameter: String in SHADER_PARAMETERS:
		material.set_shader_parameter(parameter, SHADER_PARAMETERS[parameter])
	overlay.material = material
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
