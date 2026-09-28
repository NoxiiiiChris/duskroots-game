class_name ContactShadow
extends MeshInstance3D
## Small, hard-edged ground contact shadow at the base of a sprite. The real
## sun/moon shadow (SpriteSunShadow, prop shader) grows out of it, so figures
## and props read as standing on the ground (user request 2026-09-23). It
## shrinks while its owner is airborne.

## Materials per fade step (0 full, 1 lighter, 2 faint).
const FADES := [1.0,0.7,0.45]
static var _materials := {}
var base_size := Vector2(0.5,0.25)

static func material(fade: int = 0) -> StandardMaterial3D:
	if _materials.has(fade): return _materials[fade]
	var size := 16
	var factor: float = FADES[fade]
	var image := Image.create(size,size,false,Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x+0.5-size/2.0,y+0.5-size/2.0).length()/(size/2.0)
			# Two hard steps keep the pixel-art look: dense core, light rim.
			var alpha := 0.34 if d<0.6 else (0.18 if d<0.95 else 0.0)
			image.set_pixel(x,y,Color(0.03,0.04,0.06,alpha*factor))
	var result := StandardMaterial3D.new()
	result.albedo_texture = ImageTexture.create_from_image(image)
	result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	result.render_priority = -1
	_materials[fade] = result
	return result

## `size`: ground ellipse in metres (screen width, depth).
static func create(size: Vector2) -> ContactShadow:
	var shadow := ContactShadow.new()
	shadow.name = "ContactShadow"
	shadow.base_size = size
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	shadow.mesh = quad
	shadow.material_override = material()
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = 0.03
	# The ellipse's long axis runs screen-horizontal.
	shadow.rotation.y = CardinalFacing.SCREEN_YAW
	shadow.scale = Vector3(size.x,1,size.y)
	return shadow

## height: owner elevation above ground in metres. The ellipse shrinks and
## fades in hard steps (pixel look), never smoothly.
func follow(height: float) -> void:
	var shrink := clampf(1.0-height*0.35,0.45,1.0)
	scale = Vector3(base_size.x*shrink,1,base_size.y*shrink)
	var fade := 0 if height<0.35 else (1 if height<1.2 else 2)
	material_override = material(fade)
