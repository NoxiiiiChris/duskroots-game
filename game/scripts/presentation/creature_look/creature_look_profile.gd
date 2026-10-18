class_name CreatureLookProfile
extends RefCounted
## What a kind looks like, the same for every individual of it (the look data
## of its CreatureSpec once that exists; creature-architecture.md section
## 6.2.3): the shader set and its constants, how its sprite is drawn, which
## shadows it casts. Never changed after a look is bound with it; an
## individual's own values are its CreatureLookStyle.

const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
const UNLIT_SHADER := preload("res://art/shaders/character/dr_creature_unlit.gdshader")

## The shader sets: crack glow with its pixel halo (lit like the ground, the
## glow band in the element tint), crack glow alone, the palette ramp, and
## unlit (the frame's own colours, as the sprite's built-in unshaded look).
enum Shading {CRACK_HALO,CRACK,RAMP,UNLIT}

var shading := Shading.CRACK_HALO
## crack_colour (character.json bands.glow, sRGB 0..255); null leaves the
## shader's own.
var glow_colour: Variant = null
## crack_glow; null leaves the shader's own.
var glow_strength: Variant = null
## The halo's radius (texels).
var halo_radius := 1.0
## Sets a kind's constants on its body pass from its library.json
## ((material, data) -> void; the palette ramp's bounds).
var body_setup := Callable()
## The sprite: billboard, built-in shading flag (kept as the kind had it).
var billboard := BaseMaterial3D.BILLBOARD_FIXED_Y
var shaded := true
## The sun shadow twin (SpriteSunShadow, reading the frames).
var sun_shadow := true
## A fixed frame anchor (texels from the canvas's left, its top) instead of
## the channel's pivot per direction; null: the pivot.
var anchor: Variant = null
## The sprite's own alpha cut (SpriteBase3D; the material chain decides what
## is drawn, the flag is kept as each kind had it).
var alpha_cut := SpriteBase3D.ALPHA_CUT_DISCARD
## A ring of light of the halo shader as a second pass, set up by the kind
## ((material, data) -> void; the Slime's forms): not with CRACK_HALO, which
## brings its own; unset: none.
var halo_setup := Callable()

## The profile of the fragment mobs' body: crack glow + halo in `glow` at `strength`.
static func crack_halo(glow: Vector3, strength: float, radius: float) -> CreatureLookProfile:
	var profile := CreatureLookProfile.new()
	profile.glow_colour = glow
	profile.glow_strength = strength
	profile.halo_radius = radius
	return profile

## The profile of a thing flung (MobProjectile): no shadow twin, a fixed
## anchor, its sprite unshaded as it always was.
static func flung(with_shading: Shading, at_anchor: Vector2) -> CreatureLookProfile:
	var profile := CreatureLookProfile.new()
	profile.shading = with_shading
	profile.sun_shadow = false
	profile.shaded = false
	profile.anchor = at_anchor
	return profile

## The material chain of one individual (never shared): its passes, head first.
func materials(data: Dictionary, depth_radius: float) -> Array[ShaderMaterial]:
	var passes: Array[ShaderMaterial] = []
	var body := ShaderMaterial.new()
	match shading:
		Shading.CRACK_HALO,Shading.CRACK: body.shader = CRACK_SHADER
		Shading.RAMP: body.shader = RAMP_SHADER
		Shading.UNLIT: body.shader = UNLIT_SHADER
	passes.append(body)
	if shading==Shading.CRACK_HALO or halo_setup.is_valid():
		var halo := ShaderMaterial.new()
		halo.shader = HALO_SHADER
		passes.append(halo)
	for material: ShaderMaterial in passes:
		# The unlit body takes no crack colour and no depth; a ring after it does.
		if shading==Shading.UNLIT and material==body: continue
		if glow_colour!=null and shading!=Shading.RAMP: material.set_shader_parameter("crack_colour",glow_colour)
		material.set_shader_parameter("depth_radius",depth_radius)
	if glow_strength!=null: body.set_shader_parameter("crack_glow",glow_strength)
	if shading==Shading.CRACK_HALO:
		var canvas: Array = data.get("frame_size",[1,1])
		passes[1].set_shader_parameter("texel_size",Vector2(1.0/float(canvas[0]),1.0/float(canvas[1])))
		passes[1].set_shader_parameter("halo_radius",halo_radius)
		body.next_pass = passes[1]
	if body_setup.is_valid(): body_setup.call(body,data)
	if shading!=Shading.CRACK_HALO and passes.size()>1:
		halo_setup.call(passes[1],data)
		body.next_pass = passes[1]
	return passes
