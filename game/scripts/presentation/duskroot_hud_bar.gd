class_name DuskrootHudBar
extends Control
## A bar at or below this fraction pulses (and low health plays a heartbeat).
const LOW_FRACTION := 0.25

const FLUID_SHADER = preload("res://art/shaders/ui/dr_ui_fluid_bar.gdshader")
const FRAME = preload("res://art/2d/ui/hq_v3/bar_frame.png")
const MASK = preload("res://art/2d/ui/hq_v3/bar_mask.png")
const NATIVE_SIZE := Vector2(124,12)
var value := 0.82
var bar_colour := Color("d72e4b")
var clip_mask: TextureRect
var shader_surface: ColorRect
var bar_material: ShaderMaterial

func configure(colour: Color, initial_value: float, frame_texture: Texture2D = FRAME) -> void:
	bar_colour = colour
	size = NATIVE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_mask = TextureRect.new()
	clip_mask.name = "InnerShapeClip"
	clip_mask.texture = MASK
	clip_mask.size = NATIVE_SIZE
	clip_mask.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Alpha texture supplies actual clip geometry. Plain Control draws nothing
	# and therefore produces an empty clip. Do not nest clipping ancestors.
	clip_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	add_child(clip_mask)
	shader_surface = ColorRect.new()
	shader_surface.name = "Fluid"
	shader_surface.size = NATIVE_SIZE
	shader_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shader_surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bar_material = ShaderMaterial.new()
	bar_material.shader = FLUID_SHADER
	bar_material.set_shader_parameter("resolution",NATIVE_SIZE)
	bar_material.set_shader_parameter("inner_rect",Vector4(19,4,85,5))
	bar_material.set_shader_parameter("liquid_color",colour)
	bar_material.set_shader_parameter("highlight_color",colour.lightened(0.48))
	bar_material.set_shader_parameter("phase",colour.h*8.0)
	shader_surface.material = bar_material
	clip_mask.add_child(shader_surface)
	var border := NinePatchRect.new()
	border.name = "AtlasEmptyFrame"
	border.texture = frame_texture
	border.patch_margin_left = 19
	border.patch_margin_right = 20
	border.patch_margin_top = 4
	border.patch_margin_bottom = 3
	border.draw_center = false
	var metal := ShaderMaterial.new()
	metal.shader = preload("res://art/shaders/ui/dr_ui_metal.gdshader")
	border.material = metal
	border.size = NATIVE_SIZE
	border.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(border)
	set_value(initial_value)

func set_value(next_value: float) -> void:
	# Presentation API only: no gameplay, saves or authority mutations.
	value = clampf(next_value,0.0,1.0) if is_finite(next_value) else 0.0
	if bar_material != null:
		bar_material.set_shader_parameter("fill_level",value)
		bar_material.set_shader_parameter("enable_pulse",value > 0.0 and value <= LOW_FRACTION)
