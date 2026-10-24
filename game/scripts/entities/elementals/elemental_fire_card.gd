class_name ElementalFireCard
extends Node3D
## Fire drawn by a shader for the flame elemental's effects (user 2026-10-15:
## the impact of its ember rain and its fire trail as real, partly see-through
## fire instead of rendered clips): one upright card whose shader draws the
## effect on the screen's texel grid (art/shaders/fx/dr_fire_fx.gdshaderinc),
## its opaque heats in one pass, its see-through ones blended in the next, and
## a real light. Presentation only: whoever leads the effect tells it what to
## show (its beat, its rect, its light).

const SHADER := preload("res://art/shaders/fx/dr_fire_fx.gdshader")
const FRINGE_SHADER := preload("res://art/shaders/fx/dr_fire_fx_fringe.gdshader")
## The effects the shader draws (dr_fire_fx.gdshaderinc).
const TRAIL := 0
const EMBER := 1
const PUDDLE := 2
## The breath of a spell (spells v1, Glutatem): a jet from seg_a to seg_b.
const BREATH := 3
## The shader's array of heats (DR_FIRE_HEATS).
const SHADER_HEATS := 6
## Upright parts sort this far in front of where they stand (m, the sprite depth rule).
const DEPTH_RADIUS := 0.1

## One quad for every card; the shader spans it over the card's rect.
static var _quad: QuadMesh

var mesh := MeshInstance3D.new()
var heart := ShaderMaterial.new()
var fringe := ShaderMaterial.new()
var light := OmniLight3D.new()
var _light_energy := 0.0

## A card of `effect` for the elemental `actor`, its heats and light from its
## library, spanning `rect` (m: left, bottom, width, height; right and world up).
static func create(actor: ElementalActor, effect: int, rect: Rect2, light_height: float) -> ElementalFireCard:
	var card := ElementalFireCard.new()
	card.name = "FireCard"
	card._configure(actor.runtime.get(CreatureLookProfile.FIRE_HEATS_KEY,[]),float(actor.runtime.get("fire_glow",1.0)),float(actor.data.pixel_size),
		Color8(int(actor.data.glow_colour[0]),int(actor.data.glow_colour[1]),int(actor.data.glow_colour[2])),float(actor.runtime.light_range_m),
		float(actor.runtime.light_energy),effect,light_height)
	card.span(rect)
	return card

## A card of `effect` without an elemental (a spell's fire): its heats (sRGB
## rim to heart), glow, texel size and light given directly.
static func create_with(heats: Array, glow: float, texel: float, light_colour: Color, light_range: float, light_energy: float, effect: int,
		rect: Rect2, light_height: float) -> ElementalFireCard:
	var card := ElementalFireCard.new()
	card.name = "FireCard"
	card._configure(heats,glow,texel,light_colour,light_range,light_energy,effect,light_height)
	card.span(rect)
	return card

func _configure(heat_list: Array, glow: float, texel: float, light_colour: Color, light_range: float, light_energy: float, effect: int, light_height: float) -> void:
	if _quad==null: _quad = QuadMesh.new()
	var heats := PackedVector3Array()
	for heat: Array in heat_list: heats.append(Vector3(heat[0],heat[1],heat[2]))
	var count := heats.size()
	heats.resize(SHADER_HEATS)
	heart.shader = SHADER
	fringe.shader = FRINGE_SHADER
	for material: ShaderMaterial in [heart,fringe]:
		material.set_shader_parameter("fire_heats",heats)
		material.set_shader_parameter("fire_count",count)
		material.set_shader_parameter("fire_glow",glow)
		material.set_shader_parameter("effect",effect)
		material.set_shader_parameter("texel",texel)
		material.set_shader_parameter("depth_radius",DEPTH_RADIUS)
	heart.next_pass = fringe
	mesh.mesh = _quad
	mesh.material_override = heart
	# Fire casts no sun shadow (as the body's effects).
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	light.light_color = light_colour
	light.omni_range = light_range
	light.shadow_enabled = false
	light.position = Vector3(0.0,light_height,0.0)
	light.visible = false
	add_child(light)
	_light_energy = light_energy

## The card spans `rect` (m: right and world up from its node); its bounds for
## culling cover every yaw of the camera.
func span(rect: Rect2) -> void:
	for material: ShaderMaterial in [heart,fringe]:
		material.set_shader_parameter("card_rect",Vector4(rect.position.x,rect.position.y,rect.end.x,rect.end.y))
	var wide := maxf(absf(rect.position.x),absf(rect.end.x))
	mesh.custom_aabb = AABB(Vector3(-wide,rect.position.y,-wide),Vector3(wide*2.0,rect.size.y,wide*2.0))

## Sets a parameter of the effect in both passes.
func set_fire(parameter: StringName, value: Variant) -> void:
	heart.set_shader_parameter(parameter,value)
	fringe.set_shader_parameter(parameter,value)

## Lights the card at `gain` of the library's light (0: dark, hidden); the
## creatures' effect lights share one budget (EffectLights).
func shine(gain: float) -> void:
	EffectLights.want(light,_light_energy*gain)
