class_name ElementalPiece
extends ElementalFigure
## A part of an elemental shown by itself in the world (user 2026-10-09: the
## hands move free of the body): one of its render layers (a layer channel of
## its export: a hand) and the effect of the clip it plays, or an effect alone
## (a rock column: library.json only_fx). The same looks and glow as the body
## (ElementalFigure), at its own place, with a light of its own in the
## creatures' light budget: a hand over its body shows the body clip's layer
## frames, a free one its own clips. Presentation only: whoever leads the part
## tells it what to show, every tick (the actor its hands, a column itself).

## A layer drawn over its body stands this far toward the camera (m), so it
## never fights the body's pixels for depth.
const OVER_BODY_M := 0.002

## The layer shown ("": an effect alone).
var layer := ""
## How high the light of a glowing part hangs over its ground point (m).
var light_height := 0.0
## Whether it could show its library (a piece that cannot stays hidden and dark).
var bound := false

## A piece of the figure whose load result is `with_library`: `part_layer`
## and its effects, or its effects alone.
static func create(with_library: Dictionary, part_layer: String = "") -> ElementalPiece:
	var piece := ElementalPiece.new()
	piece.layer = part_layer
	piece.bound = piece.configure(with_library,part_layer)
	if not piece.bound: push_warning("ElementalPiece: a piece of %s cannot be shown; it stays hidden" % str(with_library.get("data",{}).get("character","an elemental")))
	return piece

func configure(with_library: Dictionary, part: String = LookContract.BODY) -> bool:
	if not super.configure(with_library,part): return false
	name = "Piece_"+(layer if not layer.is_empty() else "fx")
	top_level = true
	light.light_energy = 0.0
	light.visible = false
	return true

## Whether the part's layer has frames for a clip.
func has_clip(clip: String) -> bool:
	return not layer.is_empty() and data.layers.frames.get(clip,{}).has(layer)

## Shows a pose at `at` (the ground point under the part), `lift` m above
## where its picture stands: `part_clip` on the layer ("" hides it) and the
## effect of `fx_clip` ("" or a clip without one: none). `light_gain` lights
## a glowing part (0: no light).
func show_part(at: Vector3, lift: float, part_clip: String, fx_clip: String, facing: String, pose: int, glow: float, light_gain: float = 0.0) -> void:
	if not bound:
		hide_part()
		return
	global_position = at+Vector3.UP*lift
	var has_part := has_clip(part_clip)
	if visual!=null: visual.visible = has_part
	if has_part:
		var animation := part_clip+"_"+facing
		visual.animation = animation
		visual.frame = mini(pose,visual.sprite_frames.get_frame_count(animation)-1)
	var has_fx: bool = data.fx.clips.has(fx_clip)
	fx_visual.visible = has_fx
	if has_fx:
		var fx_animation := fx_clip+"_"+facing
		fx_visual.animation = fx_animation
		fx_visual.frame = mini(pose,fx_visual.sprite_frames.get_frame_count(fx_animation)-1)
	shine(glow)
	_present()
	light.position = Vector3(0.0,light_height,0.0)
	# The creatures' effect lights share one budget (EffectLights); a dark one is hidden.
	EffectLights.want(light,float(runtime.light_energy)*light_gain)

func hide_part() -> void:
	if visual!=null: visual.visible = false
	fx_visual.visible = false
	EffectLights.want(light,0.0)
