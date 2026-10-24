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
## The figure's own render layer while the probe lights it (its only one):
## its rift light (PlayerGlow) shines on the world round it, not on its own
## body; every other light reaches every layer.
const OWN_LAYER := 1 << 19

var player: CharacterBody3D
var today: Material
var today_layers := 1
var material: ShaderMaterial
var _normals := {}

## A creature's sprite depth radius when it has none of its own (m).
const CREATURE_DEPTH_RADIUS := 0.35

func setup(figure: CharacterBody3D) -> void:
	player = figure
	today = player.visual.material_override
	today_layers = player.visual.layers
	material = ShaderMaterial.new()
	material.shader = FIGURE_SHADER
	var depth_radius: Variant = player.get("SPRITE_DEPTH_RADIUS")
	material.set_shader_parameter("depth_radius",float(depth_radius) if depth_radius!=null else CREATURE_DEPTH_RADIUS)

func apply(look: Dictionary) -> void:
	var visual: AnimatedSprite3D = player.visual
	# A creature (scene 2's Glimmfalter) has no rift light of its own.
	var glow: Variant = player.get("glow")
	var rift: OmniLight3D = (glow as PlayerGlow).light if glow is PlayerGlow else null
	var probe := str(look.figure)=="probe"
	visual.layers = OWN_LAYER if probe else today_layers
	if rift!=null: rift.light_cull_mask = (rift.light_cull_mask & ~OWN_LAYER) if probe else (rift.light_cull_mask | OWN_LAYER)
	if not probe:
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
	material.set_shader_parameter("cloud_share",float(look.get("cloud_figure",0.0)))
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
