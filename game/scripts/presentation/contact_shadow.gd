class_name ContactShadow
extends MeshInstance3D
## Small, hard-edged ground contact shadow at the base of a sprite. The real
## sun/moon shadow (SpriteSunShadow, prop shader) grows out of it, so figures
## and props read as standing on the ground (user request 2026-09-23). It
## shrinks while its owner is airborne.

static var _material: StandardMaterial3D
var base_size := Vector2(0.5,0.25)

static func material() -> StandardMaterial3D:
	if _material!=null: return _material
	var size := 16
	var image := Image.create(size,size,false,Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x+0.5-size/2.0,y+0.5-size/2.0).length()/(size/2.0)
			# Two hard steps keep the pixel-art look: dense core, light rim.
			var alpha := 0.34 if d<0.6 else (0.18 if d<0.95 else 0.0)
			image.set_pixel(x,y,Color(0.03,0.04,0.06,alpha))
	_material = StandardMaterial3D.new()
	_material.albedo_texture = ImageTexture.create_from_image(image)
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.render_priority = -1
	return _material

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

## height: owner elevation above ground in metres.
func follow(height: float) -> void:
	var shrink := clampf(1.0-height*0.35,0.45,1.0)
	scale = Vector3(base_size.x*shrink,1,base_size.y*shrink)
