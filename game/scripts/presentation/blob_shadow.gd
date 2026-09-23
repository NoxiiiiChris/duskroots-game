class_name BlobShadow
extends MeshInstance3D
## Soft ground-contact shadow for sprite creatures. Sprite billboards cast
## distorted shadows from the directional light; this stays on the ground,
## shrinks while its owner is airborne and fades with daylight.

static var _material: StandardMaterial3D
var base_size := Vector2(0.9,0.5)

static func material() -> StandardMaterial3D:
	if _material!=null: return _material
	var size := 32
	var image := Image.create(size,size,false,Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x+0.5-size/2.0,y+0.5-size/2.0).length()/(size/2.0)
			# Hard-edged two-step falloff keeps the pixel-art look.
			var alpha := 0.42 if d<0.62 else (0.22 if d<0.9 else 0.0)
			image.set_pixel(x,y,Color(0.03,0.04,0.06,alpha))
	_material = StandardMaterial3D.new()
	_material.albedo_texture = ImageTexture.create_from_image(image)
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.render_priority = -1
	return _material

static func create(size: Vector2) -> BlobShadow:
	var shadow := BlobShadow.new()
	shadow.name = "BlobShadow"
	shadow.base_size = size
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	shadow.mesh = quad
	shadow.material_override = material()
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = 0.03
	shadow.scale = Vector3(size.x,1,size.y)
	return shadow

## height: owner elevation above ground in metres.
func follow(height: float) -> void:
	var shrink := clampf(1.0-height*0.35,0.45,1.0)
	scale = Vector3(base_size.x*shrink,1,base_size.y*shrink)
