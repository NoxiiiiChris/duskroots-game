class_name ContactShadow
extends MeshInstance3D
## Small, hard-edged ground contact shadow at the base of a sprite. The real
## sun/moon shadow (SpriteSunShadow, prop shader) grows out of it, so figures
## and props read as standing on the ground (user request 2026-09-23). It
## shrinks while its owner is airborne.

## Two hard steps (pixel look): core and rim alpha inside these radii (share
## of the ellipse); props (strong) are darker than actors. GroundCover shades
## the grass under a shadow with the same values.
const CORE_RADIUS := 0.6
const RIM_RADIUS := 0.95
const CORE := 0.34
const RIM := 0.18
const STRONG_CORE := 0.5
const STRONG_RIM := 0.28
## Materials per strength and fade step (0 full, 1 lighter, 2 faint).
const FADES := [1.0,0.7,0.45]
## The shadow lies this far above the ground it falls on (m).
const GROUND_LIFT := 0.03
## Drawn unshaded and cut with its ground by the depth view and the Riss-Sog.
const SHADER := preload("res://art/shaders/world/dr_world_contact_shadow.gdshader")
static var _materials := {}
var base_size := Vector2(0.5,0.25)
var strong := false

## `strong`: props (user 2026-09-27) take a darker core than actors.
static func material(strong_core: bool = false, fade: int = 0) -> ShaderMaterial:
	var key := Vector2i(int(strong_core),fade)
	if _materials.has(key): return _materials[key]
	var core := STRONG_CORE if strong_core else CORE
	var rim := STRONG_RIM if strong_core else RIM
	var size := 16
	var factor: float = FADES[fade]
	var image := Image.create(size,size,false,Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var d := Vector2(x+0.5-size/2.0,y+0.5-size/2.0).length()/(size/2.0)
			# Two hard steps keep the pixel-art look: dense core, light rim.
			var alpha := core if d<CORE_RADIUS else (rim if d<RIM_RADIUS else 0.0)
			image.set_pixel(x,y,Color(0.03,0.04,0.06,alpha*factor))
	var result := ShaderMaterial.new()
	result.shader = SHADER
	result.set_shader_parameter("ellipse",ImageTexture.create_from_image(image))
	result.render_priority = -1
	_materials[key] = result
	return result

## `size`: ground ellipse in metres (screen width, depth).
static func create(size: Vector2, strong_core: bool = false) -> ContactShadow:
	var shadow := ContactShadow.new()
	shadow.name = "ContactShadow"
	shadow.base_size = size
	shadow.strong = strong_core
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	shadow.mesh = quad
	shadow.material_override = material(strong_core)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = GROUND_LIFT
	# The ellipse's long axis runs screen-horizontal.
	shadow.rotation.y = CardinalFacing.SCREEN_YAW
	shadow.scale = Vector3(size.x,1,size.y)
	return shadow

## height: owner elevation above ground in metres. The ellipse shrinks and
## fades in hard steps (pixel look), never smoothly; never fainter than the
## step `faintest` (FADES).
func follow(height: float, faintest: int = FADES.size()-1) -> void:
	var shrink := clampf(1.0-height*0.35,0.45,1.0)
	scale = Vector3(base_size.x*shrink,1,base_size.y*shrink)
	var fade := mini(0 if height<0.35 else (1 if height<1.2 else 2),faintest)
	material_override = material(strong,fade)
