class_name SpaceBackdrop
extends CanvasLayer
## Calm pixel-art space behind the title, world selection and loading
## screen (user request 2026-09-24). No world exists while it is shown.

const SHADER := preload("res://art/shaders/ui/dr_ui_space_backdrop.gdshader")
const PIXEL_SCALE := 3
## Above the world, below the tool's and the UI's layers; RenderWarmup's
## canvas stage lies just below it, covered.
const LAYER := 100

var rect: ColorRect

func _init() -> void:
	name = "SpaceBackdrop"
	layer = LAYER
	rect = ColorRect.new()
	rect.name = "Space"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SHADER
	rect.material = material
	add_child(rect)

func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var size := get_viewport().get_visible_rect().size
	rect.position = Vector2.ZERO
	rect.size = size
	(rect.material as ShaderMaterial).set_shader_parameter("grid",(size/PIXEL_SCALE).floor().max(Vector2.ONE))
