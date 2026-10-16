extends RefCounted
## One-variable probes for capture_sheet_compare.gd (performance package 6s):
## where the sheets' differences from the single frames come from. A probe
## changes one thing on every slime of every pass (sheets, frames, sheets
## again) once it is dressed and posed; the passes are then compared as
## before. A tool for the cause, not a test, and nothing of the game changes.
##
##   base        nothing changed
##   halo_off    no halo pass (the form's next_pass)
##   twins_off   the shadow twins cast nothing
##   wave_off    a steady glow band (glow_flow 0)
##   raw_colour  unlit, the sampled texel as stored: no ramp, light, shadow,
##               halo or wave; twins off
##   raw_texel   as raw_colour, the frame's texel the UV falls on written out
##               (floor(UV * frame_px) - frame_origin): x in red, y in green
##   canvas_raw  as raw_colour, both kinds drawn on the frame's full canvas and
##               read by one integer texel reader
##   canvas_lit  the game's body, halo and twin, each on the full canvas and
##               reading through that reader (the fix proposed by Codex)

const PROBES: Array[String] = ["base","halo_off","twins_off","wave_off","raw_colour","raw_texel","canvas_raw","canvas_lit"]
const PROBE_CLIP := "probe"
const SAMPLER_LINE := "uniform sampler2D frame_texture"
## The integer texel reader, put after the shader's frame_texture: the UV is
## the frame canvas's own (0..1), the texel is fetched from the sampled
## texture at probe_origin (a sheet page's texel of the canvas's first one),
## and only inside the cell (probe_cell: x, y, w, h in canvas texels).
const READER := """
uniform vec2 probe_canvas = vec2(96.0);
uniform ivec2 probe_origin = ivec2(0);
uniform ivec4 probe_cell = ivec4(0, 0, 96, 96);
vec4 probe_read(vec2 uv) {
	ivec2 on_canvas = ivec2(floor(uv * probe_canvas));
	if (any(lessThan(on_canvas, probe_cell.xy)) || any(greaterThanEqual(on_canvas, probe_cell.xy + probe_cell.zw))) {
		return vec4(0.0);
	}
	return texelFetch(frame_texture, on_canvas + probe_origin, 0);
}
"""
## The unlit probes; raw_texel writes a texel id as (id + 0.5) / 128 (every id of a 96 canvas below 1).
const RAW := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, fog_disabled;
#include "res://art/shaders/lighting/dr_lighting_sprite_world.gdshaderinc"
#include "res://art/shaders/character/dr_sprite_depth.gdshaderinc"
uniform sampler2D frame_texture : source_color, filter_nearest;
uniform vec2 frame_px = vec2(96.0);
uniform vec2 frame_origin = vec2(0.0);
uniform bool texel_id = false;
void vertex() { DR_SPRITE_WORLD_VERTEX }
void fragment() {
	vec4 c = texture(frame_texture, UV);
	vec2 texel = floor(UV * frame_px) - frame_origin;
	ALBEDO = texel_id ? vec3((texel + 0.5) / 128.0, 0.0) : c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	DEPTH = dr_sprite_depth(VERTEX, NODE_POSITION_WORLD, VIEW_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX, depth_radius, 0.0);
}
"""
## The twin's shadow through the reader (SpriteSunShadow casts with alpha discard).
const NO_TWIN := """shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment() {
	discard;
}
"""
const TWIN := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D frame_texture : source_color, filter_nearest;
void fragment() {
	vec4 c = texture(frame_texture, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""

var probe := "base"
var _shaders := {}
## Canvas size -> the frames of one placeholder of that size.
var _canvas_frames := {}

func _init(probe_name: String) -> void:
	probe = probe_name

## The probes asked for with --probes=a,b (all when not given); unknown names
## are refused.
static func asked() -> Array[String]:
	var names: Array[String] = []
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--probes="):
			for probe_name: String in argument.trim_prefix("--probes=").split(",",false):
				if not PROBES.has(probe_name):
					push_error("Unknown probe: "+probe_name)
					return []
				names.append(probe_name)
	return names if not names.is_empty() else PROBES.duplicate()

## The probe on one slime, dressed and posed: after this its pose is held.
func apply(slime: SlimeMotion) -> void:
	var body := slime.eye_material
	match probe:
		"halo_off":
			body.next_pass = null
		"twins_off":
			_twin_off(slime)
		"wave_off":
			body.set_shader_parameter("glow_flow",0.0)
		"raw_colour","raw_texel":
			body.next_pass = null
			_twin_off(slime)
			body.shader = _shader("raw",RAW,false)
			body.set_shader_parameter("texel_id",probe=="raw_texel")
		"canvas_raw":
			body.next_pass = null
			_twin_off(slime)
			body.shader = _shader("canvas_raw",RAW,true)
			var read: Array[ShaderMaterial] = [body]
			_on_canvas(slime,read)
		"canvas_lit":
			var read: Array[ShaderMaterial] = [body]
			body.shader = _shader("canvas_body",SlimeMotion.RAMP_SHADER.code,true)
			if slime.form.halo_material!=null:
				slime.form.halo_material.shader = _shader("canvas_halo",SlimeForm.HALO_SHADER.code,true)
				read.append(slime.form.halo_material)
			var twin := ShaderMaterial.new()
			twin.shader = _shader("canvas_twin",TWIN,true)
			slime.sun_shadow.material_override = twin
			read.append(twin)
			_on_canvas(slime,read)

## The twin keeps casting only shadows but draws nothing into them: switching
## its cast_shadow off would draw it as a visible sprite (run of 2026-10-16).
func _twin_off(slime: SlimeMotion) -> void:
	var nothing := ShaderMaterial.new()
	nothing.shader = _shader("no_twin",NO_TWIN,false)
	slime.sun_shadow.material_override = nothing

## A shader once per probe; `canvas`: its frame_texture reads go through READER.
func _shader(key: String, code: String, canvas: bool) -> Shader:
	if not _shaders.has(key):
		var source := code
		if canvas:
			var at := source.find("\n",source.find(SAMPLER_LINE))
			assert(at>0,"no frame_texture in the shader "+key)
			source = source.insert(at+1,READER).replace("texture(frame_texture, UV)","probe_read(UV)").replace("texture(frame_texture, uv)","probe_read(uv)")
		var shader := Shader.new()
		shader.code = source
		_shaders[key] = shader
	return _shaders[key]

## Draws the slime on its frame's full canvas (one placeholder texture of the
## canvas's size, as a frame of its own is drawn) and hands the frame shown to
## the readers in `materials`: the page and cell of a sheet's frame, or the
## frame itself. Its pose is held from here on (render_pose finds no clip).
func _on_canvas(slime: SlimeMotion, materials: Array[ShaderMaterial]) -> void:
	var canvas := Vector2(slime.data.frame_size[0],slime.data.frame_size[1])
	var texture := slime.visual.sprite_frames.get_frame_texture(slime.visual.animation,slime.visual.frame)
	var page := texture
	var origin := Vector2i.ZERO
	var cell := Vector4i(0,0,int(canvas.x),int(canvas.y))
	var cropped := texture as AtlasTexture
	if cropped!=null:
		page = cropped.atlas
		origin = Vector2i(cropped.region.position-cropped.margin.position)
		cell = Vector4i(int(cropped.margin.position.x),int(cropped.margin.position.y),int(cropped.region.size.x),int(cropped.region.size.y))
	if not _canvas_frames.has(canvas):
		var frames := SpriteFrames.new()
		frames.add_animation(PROBE_CLIP)
		var placeholder := PlaceholderTexture2D.new()
		placeholder.size = canvas
		frames.add_frame(PROBE_CLIP,placeholder)
		_canvas_frames[canvas] = frames
	slime.visual.sprite_frames = _canvas_frames[canvas]
	slime.visual.animation = PROBE_CLIP
	slime.visual.frame = 0
	slime.sun_shadow.sync()
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("frame_texture",page)
		material.set_shader_parameter("frame_px",canvas)
		material.set_shader_parameter("frame_origin",Vector2.ZERO)
		material.set_shader_parameter("texel_size",Vector2.ONE/canvas)
		material.set_shader_parameter("probe_canvas",canvas)
		material.set_shader_parameter("probe_origin",origin)
		material.set_shader_parameter("probe_cell",cell)
