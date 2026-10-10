class_name ElementalPiece
extends AncientLook
## A part of an elemental shown by itself in the world (user 2026-10-09: the
## hands move free of the body): one of its render layers (library.json
## layers: a hand) and the effect of the clip it plays, or an effect alone (a
## rock column, a thrown splinter: library.json only_fx). The same sprites,
## glow and light as the body (AncientLook), at its own place: a hand over
## its body shows the body clip's layer frames, a free one its own clips.
## Presentation only: whoever leads the part tells it what to show.

## A layer drawn over its body stands this far toward the camera (m), so it
## never fights the body's pixels for depth.
const OVER_BODY_M := 0.002

## The SpriteFrames of a layer per data root, shared by every figure of a kind.
static var _layer_frames := {}

## The layer shown ("": an effect alone).
var layer := ""
## How high the light of a glowing part hangs over its ground point (m).
var light_height := 0.0

static func create(data_root: String, entry: Dictionary, part_layer: String = "") -> ElementalPiece:
	var piece := ElementalPiece.new()
	piece.layer = part_layer
	piece.configure(data_root,entry)
	return piece

func configure(data_root: String, entry: Dictionary) -> void:
	super.configure(data_root,entry)
	name = "Piece_"+(layer if not layer.is_empty() else "fx")
	top_level = true
	if layer.is_empty(): visual.visible = false
	else: visual.sprite_frames = _frames_of(data_root,data,layer)
	wear_ground("")
	light.light_energy = 0.0

## Every clip that shows `part_layer`, one animation per clip and direction.
static func _frames_of(data_root: String, library_data: Dictionary, part_layer: String) -> SpriteFrames:
	var key := data_root+part_layer
	if not _layer_frames.has(key):
		var frames := SpriteFrames.new()
		frames.remove_animation("default")
		for clip_key: String in library_data.layers.frames:
			var cells: Dictionary = library_data.layers.frames[clip_key].get(part_layer,{})
			for direction: String in cells:
				_add_strip(frames,clip_key+"_"+direction,data_root+"layers/"+part_layer+"/"+clip_key+"/"+direction+".png",cells[direction],library_data.frame_size,library_data.timing_ms[clip_key])
		_layer_frames[key] = frames
	return _layer_frames[key]

## Whether the part's layer has frames for a clip.
func has_clip(clip: String) -> bool:
	return not layer.is_empty() and data.layers.frames.get(clip,{}).has(layer)

## World metres a part stands higher for `up` metres more in its picture (the
## sprites are rendered at a flatter angle than the game looks at them).
static func rise(library_data: Dictionary, up: float) -> float:
	var rows := up*cos(deg_to_rad(float(library_data.camera_elevation_deg)))/float(library_data.pixel_size)
	return CardinalFacing.upright_metres(rows,float(library_data.pixel_size))

## Shows a pose at `at` (the ground point under the part), `lift` m above
## where its picture stands: `part_clip` on the layer ("" hides it) and the
## effect of `fx_clip` ("" or a clip without one: none). `light_gain` lights
## a glowing part (0: no light).
func show_part(at: Vector3, lift: float, part_clip: String, fx_clip: String, facing: String, pose: int, glow: float, light_gain: float = 0.0) -> void:
	global_position = at+Vector3.UP*lift
	var animation := part_clip+"_"+facing
	var has_part := has_clip(part_clip)
	visual.visible = has_part
	if has_part:
		visual.animation = animation
		visual.frame = mini(pose,visual.sprite_frames.get_frame_count(animation)-1)
		_show_texture(visual,_materials)
	var fx_animation := fx_clip+"_"+facing
	var has_fx: bool = data.fx.clips.has(fx_clip)
	fx_visual.visible = has_fx
	if has_fx:
		fx_visual.animation = fx_animation
		fx_visual.frame = mini(pose,fx_visual.sprite_frames.get_frame_count(fx_animation)-1)
		_show_texture(fx_visual,_fx_materials)
	for material: ShaderMaterial in [_materials[0],_fx_materials[0]]:
		material.set_shader_parameter("crack_glow",float(runtime.glow_strength)*glow)
	for material: ShaderMaterial in [_materials[1],_fx_materials[1]]:
		material.set_shader_parameter("halo_strength",float(runtime.halo_strength)*glow)
	light.position = Vector3(0.0,light_height,0.0)
	light.light_energy = float(runtime.light_energy)*light_gain

func hide_part() -> void:
	visual.visible = false
	fx_visual.visible = false
	light.light_energy = 0.0
