class_name AncientLook
extends Node3D
## What an Ancient looks like (AncientActor's presentation): its
## Blender-pipeline sprite set (layered export, library.json schema 3), the
## body and its FX layer (glow, roots, soil, leaves) as two synced sprites,
## the torn soil in the baked ground set under it, lit like the ground
## (WorldSpriteLight rule), its glow in the reviewed band colour plus a chest
## light, the body's sun shadow only. It shows what the actor tells it to;
## it holds no state of its own beyond the frame shown.

const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
## A figure of fire (library.json runtime "fire_heats": the heat colours of its
## flames from the rim inward; the flame elemental) wears the fire variant of
## the lit pass: its fire is unlit, emits its own colours and lives.
const FIRE_SHADER := preload("res://art/shaders/character/dr_creature_fire_glow.gdshader")
const FIRE_HEATS_KEY := "fire_heats"
## The shader's array size (MAX_HEATS).
const FIRE_SHADER_HEATS := 6
## Nominal rate of the SpriteFrames (the actor's clock uses library.json timing_ms).
const CLIP_FPS := 10.0
## Glow core: the band colour itself (user 2026-09-30: the mint of the review).
const GLOW_WHITE := 0.0
## The FX layer draws over the body where both have pixels (view units).
const FX_DEPTH_BIAS := 0.05
## How far the FX depth looks down a texel column for the foot of an effect
## part (texels; the tallest root spike is shorter).
const FX_COLUMN_SCAN := 200
## The chest light never sinks below this height (m): under the soil mound
## before the Ancient rises it glows through the ground.
const LIGHT_GROUND_M := 0.4
## Crystal pulse: the peak gain on the glow and the light.
const PULSE_GAIN := 2.5
## Terrain biome -> baked FX ground set (library.json fx.grounds); a biome
## without its own set wears the nearest look.
const GROUND_SETS := {"grass":"grass","grove":"grass","forest":"grass","magic":"grass",
	"stone":"stone","ash":"stone","snow":"snow","ice":"snow","desert":"desert","beach":"desert","swamp":"swamp"}

## library.json and SpriteFrames per data root, shared by every Ancient of a kind.
static var _libraries := {}

var root := ""
var data: Dictionary
var runtime: Dictionary
var visual := AnimatedSprite3D.new()
var fx_visual := AnimatedSprite3D.new()
var light := OmniLight3D.new()
## The baked ground set the torn soil wears.
var ground_set := ""
var _materials: Array[ShaderMaterial] = []
var _fx_materials: Array[ShaderMaterial] = []
var _textures := {}

## The library of a data root: its JSON, the body frames and the FX frames
## per ground set (built on first use); empty data for a missing or foreign one.
static func library(data_root: String, schema: int) -> Dictionary:
	if not _libraries.has(data_root):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json")) if FileAccess.file_exists(data_root+"library.json") else null
		var loaded: Dictionary = parsed if parsed is Dictionary and int(parsed.get("schema_version",0))==schema else {}
		var entry := {"data":loaded,"body":null,"fx":{}}
		if not loaded.is_empty():
			var frames := SpriteFrames.new()
			frames.remove_animation("default")
			for clip_key: String in loaded.body:
				for direction: String in loaded.directions:
					_add_strip(frames,clip_key+"_"+direction,data_root+clip_key+"/"+direction+".png",loaded.body[clip_key][direction],loaded.frame_size,loaded.timing_ms[clip_key])
			entry.body = frames
		_libraries[data_root] = entry
	return _libraries[data_root]

func configure(data_root: String, entry: Dictionary) -> void:
	name = "Look"
	root = data_root
	data = entry.data
	runtime = data.runtime
	for sprite: AnimatedSprite3D in [visual,fx_visual]:
		sprite.pixel_size = float(data.pixel_size)
		sprite.scale = CardinalFacing.UPRIGHT_SCALE
		sprite.centered = false
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		add_child(sprite)
	visual.sprite_frames = entry.body
	var size := Vector2(data.frame_size[0],data.frame_size[1])
	var fx_size := Vector2(data.fx.canvas_size[0],data.fx.canvas_size[1])
	visual.offset = Vector2(-float(data.pivot[0]),-(size.y-float(data.pivot[1])))
	fx_visual.offset = Vector2(-float(data.pivot[0]+data.fx.offset[0]),-(fx_size.y-float(data.pivot[1]+data.fx.offset[1])))
	var band := Color8(int(data.glow_colour[0]),int(data.glow_colour[1]),int(data.glow_colour[2]))
	_materials = _glow_materials(visual,band,false)
	_fx_materials = _glow_materials(fx_visual,band,true)
	# Only the body casts the sun/moon shadow (user 2026-09-30).
	SpriteSunShadow.attach(visual)
	fx_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.light_color = band
	light.omni_range = float(runtime.light_range_m)
	light.shadow_enabled = false
	add_child(light)

func _glow_materials(sprite: AnimatedSprite3D, band: Color, ground_depth: bool) -> Array[ShaderMaterial]:
	var lit := ShaderMaterial.new()
	var halo := ShaderMaterial.new()
	lit.shader = FIRE_SHADER if runtime.has(FIRE_HEATS_KEY) else CRACK_SHADER
	if runtime.has(FIRE_HEATS_KEY):
		var heats := PackedVector3Array()
		for heat: Array in runtime[FIRE_HEATS_KEY]: heats.append(Vector3(heat[0],heat[1],heat[2]))
		lit.set_shader_parameter("fire_count",heats.size())
		heats.resize(FIRE_SHADER_HEATS)
		lit.set_shader_parameter("fire_heats",heats)
		lit.set_shader_parameter("fire_glow",float(runtime.get("fire_glow",1.0)))
	halo.shader = HALO_SHADER
	for material: ShaderMaterial in [lit,halo]:
		material.set_shader_parameter("crack_colour",Vector3(data.glow_colour[0],data.glow_colour[1],data.glow_colour[2]))
		material.set_shader_parameter("element_tint",band)
		material.set_shader_parameter("depth_radius",float(runtime.body_radius_m))
		material.set_shader_parameter("ground_depth",ground_depth)
		material.set_shader_parameter("depth_bias",FX_DEPTH_BIAS if ground_depth else 0.0)
		material.set_shader_parameter("column_scan",FX_COLUMN_SCAN if ground_depth else 0)
		material.set_shader_parameter("texel_world",CardinalFacing.upright_metres(1.0,float(data.pixel_size)))
	lit.set_shader_parameter("crack_white",GLOW_WHITE)
	halo.set_shader_parameter("halo_radius",float(runtime.halo_radius_px))
	lit.next_pass = halo
	sprite.material_override = lit
	return [lit,halo]

## The FX frames of every clip in one ground set ("own" for clips without
## ground-torn parts).
func _fx_frames(ground: String) -> SpriteFrames:
	var entry: Dictionary = _libraries[root]
	if not entry.fx.has(ground):
		var frames := SpriteFrames.new()
		frames.remove_animation("default")
		for clip_key: String in data.fx.clips:
			var layers: Dictionary = data.fx.clips[clip_key].frames
			var key: String = ground if layers.has(ground) else layers.keys()[0]
			for direction: String in data.directions:
				_add_strip(frames,clip_key+"_"+direction,root+"fx/"+clip_key+"/"+key+"/"+direction+".png",layers[key][direction],data.fx.canvas_size,data.timing_ms[clip_key])
		entry.fx[ground] = frames
	return entry.fx[ground]

## One animation from a strip of cropped frames: each frame an AtlasTexture
## whose margin restores the full canvas (the pivot stays the canvas pivot);
## an empty frame shows nothing.
static func _add_strip(frames: SpriteFrames, animation: String, path: String, entries: Array, canvas: Array, durations: Array) -> void:
	frames.add_animation(animation)
	frames.set_animation_loop(animation,false)
	frames.set_animation_speed(animation,CLIP_FPS)
	var strip: Texture2D = load(path) if ResourceLoader.exists(path) else null
	for index in range(entries.size()):
		var texture := AtlasTexture.new()
		var cell: Variant = entries[index]
		if cell!=null and strip!=null:
			texture.atlas = strip
			texture.region = Rect2(cell[0],0,cell[3],cell[4])
			texture.margin = Rect2(cell[1],cell[2],float(canvas[0])-float(cell[3]),float(canvas[1])-float(cell[4]))
		frames.add_frame(animation,texture,float(durations[index])*CLIP_FPS/1000.0)

## The baked ground set of a terrain biome.
func wear_ground(biome: String) -> void:
	var wanted: String = GROUND_SETS.get(biome,str(data.fx.default_ground))
	var next: String = wanted if wanted in data.fx.grounds else str(data.fx.default_ground)
	if next!=ground_set:
		ground_set = next
		fx_visual.sprite_frames = _fx_frames(ground_set)

## How much of the figure stands above the ground in a pose (emerge,
## submerge): its share of the rest clip's height.
func share(clip: String, facing: String, pose: int) -> float:
	var stance: Array = data.visible_px[str(runtime.rest_clip)][facing]
	return float(data.visible_px[clip][facing][pose])/maxf(1.0,float(stance[0]))

## Shows a pose: `glow` and `pulse` (0..1, a crystal pulse) drive the glow of
## cracks, crystal and FX and the chest light; hidden, the light glows only
## with a pulse (through the soil).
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
	_show_texture(visual,_materials)
	if has_fx: _show_texture(fx_visual,_fx_materials)
	var boost := glow*(1.0+PULSE_GAIN*pulse)
	var light_boost := glow*((1.0 if shown else 0.0)+PULSE_GAIN*pulse)
	for material: ShaderMaterial in [_materials[0],_fx_materials[0]]:
		material.set_shader_parameter("crack_glow",float(runtime.glow_strength)*boost)
	for material: ShaderMaterial in [_materials[1],_fx_materials[1]]:
		material.set_shader_parameter("halo_strength",float(runtime.halo_strength)*boost)
	var stance: Array = data.visible_px[str(runtime.rest_clip)][facing]
	var sunk := CardinalFacing.upright_metres(float(stance[0])-float(data.visible_px[clip][facing][pose]),float(data.pixel_size))
	var chest := maxf(LIGHT_GROUND_M,float(runtime.chest_height_m)-sunk) if shown else LIGHT_GROUND_M
	var forward := CardinalFacing.screen_to_world(OctantFacing.screen_vector(facing)).normalized()*float(runtime.chest_forward_m)
	light.position = Vector3(forward.x,chest,forward.z)
	light.light_energy = float(runtime.light_energy)*light_boost

## The glow shaders read the frame shown; the halo samples in strip texels.
func _show_texture(sprite: AnimatedSprite3D, materials: Array[ShaderMaterial]) -> void:
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) as AtlasTexture
	if texture==null or _textures.get(sprite)==texture: return
	_textures[sprite] = texture
	var strip := texture.atlas
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("frame_texture",texture)
		if strip!=null: material.set_shader_parameter("texel_size",Vector2(1.0/strip.get_width(),1.0/strip.get_height()))
