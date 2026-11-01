class_name LayeredFigure
extends Node3D
## A figure of a layered export (Documentation/plan/creature-architecture.md
## 10.2.5 and 13.2): its body (or one of its layers) and its FX layer, each
## sprite shown by a look part of its own (CreatureLook, a look per channel,
## the layered glow profile: crack glow and halo, or fire), the FX layer sorted
## by its ground depth and casting no shadow, the body's sun shadow, its glow
## in the reviewed band colour and the light at its core (the figure's own: a
## light is not the look part's). It shows what its owner tells it to
## (`present`, from the owner's _process); it holds no state of its own beyond
## what it shows. Its owner lifts it (ActorContact's lift): its looks present
## at their own place. Its kinds: ElementalFigure (and the Elementals'
## pieces), AncientFigure, FirnhauerFigure.

## The core light never sinks below this height (m), and a pulse lifts the
## glow and the light by up to this gain.
const LIGHT_GROUND_M := 0.4
const PULSE_GAIN := 2.5
## Its one pivot is the same in every direction.
const PIVOT_FACING := "south"

## The load result it shows (Creature.library_of) and its library.json.
var library: Dictionary
var data: Dictionary
var runtime: Dictionary
## The sprite of its part (the body or a layer; null for an effect alone,
## which draws no other sprite) and its FX layer's.
var visual: AnimatedSprite3D
var fx_visual := AnimatedSprite3D.new()
var light := OmniLight3D.new()
## The look of each sprite (null where it shows no channel).
var body_look: CreatureLook
var fx_look: CreatureLook
var _body_state := CreatureLookState.new()
var _fx_state := CreatureLookState.new()

## Shows `with_library` (a layered export): `part` on its sprite (the body,
## or a layer channel; "": none, the sprite stays hidden) and the FX layer.
## False when a channel cannot be shown (its owner stays inert).
func configure(with_library: Dictionary, part: String = LookContract.BODY) -> bool:
	name = "Look"
	library = with_library
	data = library.data
	runtime = data.runtime
	# The sprites first, then their shadow twin: the order the figure was always built in.
	if not part.is_empty():
		visual = AnimatedSprite3D.new()
		add_child(visual)
	add_child(fx_visual)
	if visual!=null:
		body_look = _bind(visual,part,false)
		if body_look==null: return false
	# Only the body casts the sun/moon shadow (the FX profile, user 2026-09-30).
	fx_look = _bind(fx_visual,LookContract.FX,true)
	if fx_look==null: return false
	_fx_state.channel = LookContract.FX
	_body_state.channel = part
	for state: CreatureLookState in [_body_state,_fx_state]: state.pass_values = [{},{}]
	light.light_color = band()
	light.omni_range = float(runtime.get("light_range_m",0.0))
	light.shadow_enabled = false
	add_child(light)
	return true

## The reviewed band colour of its glow.
func band() -> Color:
	return Color8(int(data.glow_colour[0]),int(data.glow_colour[1]),int(data.glow_colour[2]))

func _bind(sprite: AnimatedSprite3D, channel: String, effects: bool) -> CreatureLook:
	var look := CreatureLook.new(CreatureLookProfile.layered(data,effects))
	look.channel = channel
	look.style.tint = band()
	if not look.bind(self,sprite,library,float(data.pixel_size),float(runtime.body_radius_m)):
		look.release()
		return null
	look.pivot(PIVOT_FACING)
	return look

## Shows a pose: `glow` and `pulse` (0..1, a crystal pulse or a burst's
## flash) drive the glow of cracks, flames and FX and the core light; hidden,
## the light glows only with a pulse (through the soil). A light without
## energy is hidden: a visible one would still take one of a mesh's 8 light
## slots (visual-finish.md 16.11).
func present(clip: String, facing: String, pose: int, shown: bool, glow: float, pulse: float) -> void:
	var animation := clip+"_"+facing
	visual.visible = shown
	visual.animation = animation
	visual.frame = pose
	var has_fx: bool = data.fx.clips.has(clip)
	fx_visual.visible = shown and has_fx
	if has_fx:
		fx_visual.animation = animation
		fx_visual.frame = pose
	var boost := glow*(1.0+PULSE_GAIN*pulse)
	var light_boost := glow*((1.0 if shown else 0.0)+PULSE_GAIN*pulse)
	shine(boost)
	var stance: Array = data.visible_px[str(runtime.rest_clip)][facing]
	var sunk := CardinalFacing.upright_metres(float(stance[0])-float(data.visible_px[clip][facing][pose]),float(data.pixel_size))
	var chest := maxf(LIGHT_GROUND_M,float(runtime.chest_height_m)-sunk) if shown else LIGHT_GROUND_M
	var forward := CardinalFacing.screen_to_world(OctantFacing.screen_vector(facing)).normalized()*float(runtime.chest_forward_m)
	light.position = Vector3(forward.x,chest,forward.z)
	light.light_energy = float(runtime.light_energy)*light_boost
	light.visible = light.light_energy>0.0
	_present()

## Its glow at `gain` on both looks: the cracks' or flames' glow on the lit
## pass, the halo's strength on the halo (the fringe takes neither).
func shine(gain: float) -> void:
	for state: CreatureLookState in [_body_state,_fx_state]:
		state.pass_values[0]["crack_glow"] = float(runtime.glow_strength)*gain
		state.pass_values[1]["halo_strength"] = float(runtime.halo_strength)*gain

## Each look shows what its sprite was set to (its twin follows).
func _present() -> void:
	if body_look!=null: body_look.present(_body_state)
	fx_look.present(_fx_state)
