class_name LookProbeView
extends RefCounted
## The look probe's two picture A/Bs (visual-finish.md §16.11):
##   A/B 1, the world's resolution: "today" draws the 3D picture at the
##   step of graphics/render_resolution (High 1, Medium 1/2, Low 1/3 of the
##   picture, scaled up texel by texel by the engine's whole-number upscale)
##   with the smooth zoom; "texel" draws it at a whole fraction 1/k of the
##   picture with the camera's size set so that one terrain texel column is
##   exactly m picture texels wide, and the camera moved in whole picture
##   texels (the zoom then has whole steps only). The terrain's texel rows
##   are 1/0.8165 as many per metre as its columns (terrain_texel's squash),
##   the figure has 56.5 texels per metre and props 24: only one grid locks.
##   A/B 2, the outline: a depth-only outline pass (dr_probe_outline) over
##   the world, or none.
## The HUD is never in the probe's picture; it keeps the window's full
## resolution in the game.

const OUTLINE_SHADER := preload("res://art/shaders/probe/dr_probe_outline.gdshader")
## Terrain texel columns per metre on screen (terrain_texel.gdshaderinc).
const TERRAIN_TEXELS := 32.0
## The outline quad sits this far in front of the camera.
const OUTLINE_DISTANCE := 1.0

var outline: MeshInstance3D
var material: ShaderMaterial
var buffer := "today"
var texel_k := 3
var texel_m := 1.0

func setup(camera: Camera3D) -> void:
	material = ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	material.render_priority = Material.RENDER_PRIORITY_MAX
	outline = MeshInstance3D.new()
	outline.name = "Outline"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	outline.mesh = quad
	outline.material_override = material
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drawn over the whole picture by its shader: never culled.
	outline.extra_cull_margin = 16384.0
	outline.position = Vector3(0.0,0.0,-OUTLINE_DISTANCE)
	camera.add_child(outline)

func apply(picture: SubViewport, look: Dictionary) -> void:
	buffer = str(look.buffer)
	texel_k = int(look.texel_k)
	texel_m = float(look.texel_m)
	if buffer=="texel": picture.scaling_3d_scale = 1.0/float(texel_k)
	else: picture.scaling_3d_scale = 1.0/float(RenderResolution.DIVISOR.get(str(look.render_step),1))
	outline.visible = bool(look.outline)
	material.set_shader_parameter("jump",float(look.outline_jump))
	material.set_shader_parameter("darkness",float(look.outline_darkness))
	material.set_shader_parameter("thickness",float(look.outline_thickness))
	material.set_shader_parameter("inner",bool(look.outline_inner))

## The camera's size and place for this frame (after copying the App's).
func frame(picture: SubViewport, camera: Camera3D) -> void:
	if buffer!="texel": return
	var rows := float(picture.size.y/texel_k)
	camera.size = rows/(TERRAIN_TEXELS*texel_m)
	var texel := camera.size/rows
	var basis := camera.global_transform.basis
	var at := camera.global_position
	var right := at.dot(basis.x)
	var up := at.dot(basis.y)
	at += basis.x*(roundf(right/texel)*texel-right)+basis.y*(roundf(up/texel)*texel-up)
	camera.global_position = at
