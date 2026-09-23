class_name DuskrootHudFrame
extends Control

const FRAME_SHADER = preload("res://art/shaders/ui/dr_ui_frame.gdshader")
const PANEL_SHADER = preload("res://art/shaders/ui/dr_ui_panel.gdshader")

var separator_start := 116.0
var separator_end := 454.0
var separator_y := 28.0
var shimmer_surface: ColorRect
var background_surface: ColorRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background_surface = ColorRect.new()
	background_surface.name = "ProceduralPanelBackground"
	background_surface.color = Color.WHITE
	background_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background_surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background_surface.show_behind_parent = true
	var background_material := ShaderMaterial.new()
	background_material.shader = PANEL_SHADER
	background_surface.material = background_material
	background_surface.size = size
	add_child(background_surface)
	shimmer_surface = ColorRect.new()
	shimmer_surface.name = "AnimatedRiftEdge"
	shimmer_surface.color = Color.WHITE
	shimmer_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shimmer_surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material := ShaderMaterial.new()
	material.shader = FRAME_SHADER
	shimmer_surface.material = material
	shimmer_surface.size = size
	add_child(shimmer_surface)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		if background_surface != null:
			background_surface.size = size
		if shimmer_surface != null:
			shimmer_surface.size = size
		queue_redraw()

func _draw() -> void:
	var outer := Rect2(4,4,maxf(8.0,size.x-8.0),maxf(8.0,size.y-8.0))
	var inner := outer.grow(-3.0)
	# Transparent stained-glass backing: the world remains visible through it.
	draw_rect(outer,Color(0.02,0.035,0.075,0.58),true)
	draw_rect(outer,Color("9a774f"),false,2.0)
	draw_rect(inner,Color("28304a"),false,1.0)
	# Pixel-corner brackets keep the frame modular without a repeated opaque tile.
	var gold := Color("c19a61")
	var blue := Color("536588")
	for corner in [Vector2(10,10),Vector2(size.x-10,10),Vector2(10,size.y-10),Vector2(size.x-10,size.y-10)]:
		var sx := -1.0 if corner.x>size.x*0.5 else 1.0
		var sy := -1.0 if corner.y>size.y*0.5 else 1.0
		draw_line(corner,corner+Vector2(13*sx,0),gold,2.0)
		draw_line(corner,corner+Vector2(0,13*sy),gold,2.0)
		draw_line(corner+Vector2(4*sx,4*sy),corner+Vector2(9*sx,4*sy),blue,1.0)
	# A quiet separator lets the three values read as one status group.
	draw_line(Vector2(separator_start,separator_y),Vector2(minf(separator_end,size.x-16.0),separator_y),Color(0.55,0.62,0.78,0.30),1.0)
