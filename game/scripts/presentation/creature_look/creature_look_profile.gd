class_name CreatureLookProfile
extends RefCounted
## What a kind looks like, the same for every individual of it (the look data
## of its CreatureSpec once that exists; creature-architecture.md section
## 6.2.3): the shader set and its constants, how its sprite is drawn, which
## shadows it casts. Never changed after a look is bound with it; an
## individual's own values are its CreatureLookStyle.

const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const FX_SHADER := preload("res://art/shaders/character/dr_creature_fx_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
const RAMP_SHADER := preload("res://art/shaders/character/dr_creature_palette_ramp.gdshader")
const UNLIT_SHADER := preload("res://art/shaders/character/dr_creature_unlit.gdshader")
## A figure of fire (library.json runtime "fire_heats", the flame Elemental):
## its lit pass unlit and alive, its see-through rim heats in a last, blended
## pass (the stage's F9 and the spells' flame impact read these constants).
const FIRE_SHADER := preload("res://art/shaders/character/dr_creature_fire_glow.gdshader")
const FIRE_FRINGE_SHADER := preload("res://art/shaders/character/dr_creature_fire_fringe.gdshader")
## The fire pair of an FX layer that takes no shadows (FX_NO_SHADOW_KEY), and every shader fire burns in.
const FIRE_FX_SHADER := preload("res://art/shaders/character/dr_creature_fire_fx_glow.gdshader")
const FIRE_FX_FRINGE_SHADER := preload("res://art/shaders/character/dr_creature_fire_fx_fringe.gdshader")
const FIRE_LIT_SHADERS: Array[Shader] = [FIRE_SHADER,FIRE_FX_SHADER]
const FIRE_HEATS_KEY := "fire_heats"
## A layered export whose FX layer takes no shadows (library.json runtime; FX_SHADER, a figure of fire's FIRE_FX_SHADER).
const FX_NO_SHADOW_KEY := "fx_no_shadow"
## How far a layered body's lit pass is moved along the view ray (library.json runtime; m; dr_creature_crack_glow).
const LIGHT_LIFT_KEY := "light_lift_m"
## The fire shader's array size (MAX_HEATS).
const FIRE_SHADER_HEATS := 6
## A layered figure's glow core is the band colour itself (crack_white 0;
## user 2026-09-30); its FX layer draws over the body where both have pixels
## (view units) and looks this far down a texel column for an effect's foot.
const LAYERED_WHITE := 0.0
const LAYERED_FX_BIAS := 0.05
const LAYERED_FX_SCAN := 200

## The shader sets: crack glow with its pixel halo (lit like the ground, the
## glow band in the element tint), crack glow alone, the palette ramp, unlit
## (the frame's own colours, as the sprite's built-in unshaded look), and fire
## (fire glow, its halo and the see-through fringe).
enum Shading {CRACK_HALO,CRACK,RAMP,UNLIT,FIRE}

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
## Whether its sprite casts a shadow of its own (false: a figure's FX layer,
## whose body alone casts the sun/moon shadow, user 2026-09-30).
var casts_shadow := true
## Whether its lit pass takes the sun's shadows (an FX layer below the ground plane must not: FX_SHADER, FIRE_FX_SHADER).
var takes_shadow := true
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
## Sets a kind's constants on every pass of its chain ((material, data) ->
## void; a layered figure's depth and texel scale), after the set's own.
var pass_setup := Callable()
## The fire's heats, rim inward (FIRE: from library.json runtime fire_heats).
var fire_heats := PackedVector3Array()
var fire_glow := 1.0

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

## The profile of a layered figure's channel (the Elementals and the
## Ancients; the chain AncientLook drew them with before package 7): crack
## glow and its halo, or fire where its library.json runtime names fire
## heats; its glow colour, halo radius and, on every pass, its texel scale
## and the FX layer's ground depth (`effects`: the FX channel).
## Its glow and halo strength come with each present (CreatureLookState).
static func layered(data: Dictionary, effects: bool) -> CreatureLookProfile:
	var profile := CreatureLookProfile.new()
	var runtime: Dictionary = data.get("runtime",{})
	profile.glow_colour = Vector3(data.glow_colour[0],data.glow_colour[1],data.glow_colour[2])
	profile.halo_radius = float(runtime.get("halo_radius_px",1.0))
	profile.sun_shadow = not effects
	profile.casts_shadow = not effects
	profile.takes_shadow = not (effects and bool(runtime.get(FX_NO_SHADOW_KEY,false)))
	if runtime.has(FIRE_HEATS_KEY):
		profile.shading = Shading.FIRE
		for heat: Array in runtime[FIRE_HEATS_KEY]: profile.fire_heats.append(Vector3(heat[0],heat[1],heat[2]))
		profile.fire_glow = float(runtime.get("fire_glow",1.0))
	var texel := CardinalFacing.upright_metres(1.0,float(data.pixel_size))
	profile.pass_setup = func(material: ShaderMaterial, _data: Dictionary) -> void:
		material.set_shader_parameter("ground_depth",effects)
		material.set_shader_parameter("depth_bias",LAYERED_FX_BIAS if effects else 0.0)
		material.set_shader_parameter("column_scan",LAYERED_FX_SCAN if effects else 0)
		material.set_shader_parameter("texel_world",texel)
	var light_lift := 0.0 if effects else float(runtime.get(LIGHT_LIFT_KEY,0.0))
	profile.body_setup = func(material: ShaderMaterial, _data: Dictionary) -> void:
		material.set_shader_parameter("crack_white",LAYERED_WHITE)
		material.set_shader_parameter("light_lift",light_lift)
	return profile

## The material chain of one individual (never shared): its passes, head first.
func materials(data: Dictionary, depth_radius: float) -> Array[ShaderMaterial]:
	var passes: Array[ShaderMaterial] = []
	var body := ShaderMaterial.new()
	match shading:
		Shading.CRACK_HALO,Shading.CRACK: body.shader = CRACK_SHADER if takes_shadow else FX_SHADER
		Shading.RAMP: body.shader = RAMP_SHADER
		Shading.UNLIT: body.shader = UNLIT_SHADER
		Shading.FIRE: body.shader = FIRE_SHADER if takes_shadow else FIRE_FX_SHADER
	passes.append(body)
	if shading==Shading.CRACK_HALO or shading==Shading.FIRE or halo_setup.is_valid():
		var halo := ShaderMaterial.new()
		halo.shader = HALO_SHADER
		passes.append(halo)
	if shading==Shading.FIRE:
		# Its see-through rim heats come last, blended, with the lit pass's fire.
		var fringe := ShaderMaterial.new()
		fringe.shader = FIRE_FRINGE_SHADER if takes_shadow else FIRE_FX_FRINGE_SHADER
		passes.append(fringe)
		var heats := fire_heats.duplicate()
		heats.resize(FIRE_SHADER_HEATS)
		for material: ShaderMaterial in [body,fringe]:
			material.set_shader_parameter("fire_count",fire_heats.size())
			material.set_shader_parameter("fire_heats",heats)
			material.set_shader_parameter("fire_glow",fire_glow)
			material.set_shader_parameter("fire_fringe",true)
		passes[1].next_pass = fringe
	for material: ShaderMaterial in passes:
		# The unlit body takes no crack colour and no depth; a ring after it does.
		if shading==Shading.UNLIT and material==body: continue
		if glow_colour!=null and shading!=Shading.RAMP: material.set_shader_parameter("crack_colour",glow_colour)
		material.set_shader_parameter("depth_radius",depth_radius)
	if glow_strength!=null: body.set_shader_parameter("crack_glow",glow_strength)
	if shading==Shading.CRACK_HALO or shading==Shading.FIRE:
		var canvas: Array = data.get("frame_size",[1,1])
		passes[1].set_shader_parameter("texel_size",Vector2(1.0/float(canvas[0]),1.0/float(canvas[1])))
		passes[1].set_shader_parameter("halo_radius",halo_radius)
		body.next_pass = passes[1]
	if body_setup.is_valid(): body_setup.call(body,data)
	if shading!=Shading.CRACK_HALO and shading!=Shading.FIRE and passes.size()>1:
		halo_setup.call(passes[1],data)
		body.next_pass = passes[1]
	if pass_setup.is_valid():
		for material: ShaderMaterial in passes: pass_setup.call(material,data)
	return passes
