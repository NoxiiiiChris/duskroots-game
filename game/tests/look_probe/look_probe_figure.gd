class_name LookProbeFigure
extends RefCounted
## The figure's light in the look probe (visual-finish.md §16.11, "Figures'
## light"): the Rifthollow drawn with dr_probe_figure.gdshader (its authored
## look kept, the pooled local lights adding diffuse light, a glint and a rim
## shaped by its normal pass) or as today (dr_character_sprite, unshaded).
## The normal frames come from tools/blender_pixel/normal_pass.py, read at
## run time from build/ (outside game/: no import, no active art touched).

const FIGURE_SHADER := preload("res://art/shaders/probe/dr_probe_figure.gdshader")
const NORMALS := "res://../build/sprites/rifthollow_normals/exports/normals"

var player: CharacterBody3D
var today: Material
var material: ShaderMaterial
var _normals := {}

func setup(figure: CharacterBody3D) -> void:
	player = figure
	today = player.visual.material_override
	material = ShaderMaterial.new()
	material.shader = FIGURE_SHADER
	material.set_shader_parameter("depth_radius",player.SPRITE_DEPTH_RADIUS)

func apply(look: Dictionary) -> void:
	var visual: AnimatedSprite3D = player.visual
	if str(look.figure)!="probe":
		visual.material_override = today
		return
	var clip := str(visual.animation)
	var frame := visual.sprite_frames.get_frame_texture(clip,visual.frame)
	material.set_shader_parameter("sprite_texture",frame)
	var normal := _normal(clip,visual.frame) if bool(look.figure_normals) else null
	material.set_shader_parameter("has_normals",normal!=null)
	if normal!=null: material.set_shader_parameter("normal_texture",normal)
	material.set_shader_parameter("glint",float(look.figure_glint))
	material.set_shader_parameter("glint_roughness",float(look.figure_glint_roughness))
	material.set_shader_parameter("rim",float(look.figure_rim))
	material.set_shader_parameter("rim_width",float(look.figure_rim_width))
	material.set_shader_parameter("moon_rim",bool(look.figure_moon_rim))
	material.set_shader_parameter("diffuse_share",float(look.figure_diffuse))
	visual.material_override = material

## The normal frame of `clip` ("idle_south") at `index`, or null.
func _normal(clip: String, index: int) -> Texture2D:
	var key := "%s#%d" % [clip,index]
	if _normals.has(key): return _normals[key]
	var split := clip.rfind("_")
	var path := ProjectSettings.globalize_path("%s/%s/%s/frame_%02d_n.png" % [NORMALS,clip.substr(0,split),clip.substr(split+1),index])
	var texture: Texture2D = null
	if FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image!=null: texture = ImageTexture.create_from_image(image)
	_normals[key] = texture
	return texture
