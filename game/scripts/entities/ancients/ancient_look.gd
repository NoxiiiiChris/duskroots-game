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
## Its rim heats are see-through (user 2026-10-15): the lit pass leaves them to
## this last, blended pass (next_pass after the halo).
const FIRE_FRINGE_SHADER := preload("res://art/shaders/character/dr_creature_fire_fringe.gdshader")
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
## The part name of a further ground set (set_key).
const SET_PART := "set:"

## library.json and SpriteFrames per data root, shared by every Ancient of a kind.
static var _libraries := {}

var root := ""
var data: Dictionary
var runtime: Dictionary
var visual := AnimatedSprite3D.new()
var fx_visual := AnimatedSprite3D.new()
var light := OmniLight3D.new()
## The baked ground set the torn soil wears, and the one the ground under the
## figure asks for (wear_ground): shown from the next present once it is held.
var ground_set := ""
var wanted_set := ""
var _materials: Array[ShaderMaterial] = []
var _fx_materials: Array[ShaderMaterial] = []
var _textures := {}

## Every strip a figure of `data_root` can show: its body's, its FX in every
## ground set and its parts' layers. CreatureFrameLoader loads them on
## threads before the figure spawns, so no build reads a file in play (the
## FX of a ground set are built when the figure first stands on it).
static func strip_paths(data_root: String) -> PackedStringArray:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json")) if FileAccess.file_exists(data_root+"library.json") else null
	return strip_paths_of(data_root,parsed if parsed is Dictionary else {})

## `strip_paths` from the parsed library.json `loaded` (the loader's thread
## read it: nothing is read from a file here).
static func strip_paths_of(data_root: String, loaded: Dictionary) -> PackedStringArray:
	var paths := PackedStringArray()
	if not loaded.get("directions") is Array: return paths
	if loaded.get("body") is Dictionary:
		for clip_key: String in loaded.body:
			for direction: String in loaded.directions:
				if drawn(loaded.body[clip_key].get(direction)): paths.append(data_root+clip_key+"/"+direction+".png")
	var clips: Variant = loaded.get("fx",{}).get("clips") if loaded.get("fx") is Dictionary else null
	if clips is Dictionary:
		for clip_key: String in clips:
			for ground: String in clips[clip_key].frames:
				for direction: String in loaded.directions:
					if drawn(clips[clip_key].frames[ground].get(direction)): paths.append(data_root+"fx/"+clip_key+"/"+ground+"/"+direction+".png")
	var layers: Variant = loaded.get("layers",{}).get("frames") if loaded.get("layers") is Dictionary else null
	if layers is Dictionary:
		for clip_key: String in layers:
			for layer: String in layers[clip_key]:
				for direction: String in layers[clip_key][layer]:
					if drawn(layers[clip_key][layer][direction]): paths.append(data_root+"layers/"+layer+"/"+clip_key+"/"+direction+".png")
	return paths

## Whether a strip shows a frame: the export writes no file for a strip
## whose cells are all empty (the earth Elemental's hidden hands), and a
## strip named here that is missing makes its library fail, never a silent
## empty frame (Codex, read l of 2026-10-14).
static func drawn(cells: Variant) -> bool:
	return cells is Array and (cells as Array).any(func(cell: Variant) -> bool: return cell!=null)

## The library of a data root: its JSON, the body frames, the FX frames per
## ground set and the parts' layers; empty data for a missing or foreign
## one. Built here on first use it holds the body alone and the rest
## follows when it is first shown: a spawn in play asks the loader first
## (`announce`), which builds all of it on a worker.
static func library(data_root: String, schema: int) -> Dictionary:
	if not _libraries.has(data_root):
		CreatureFrameLoader.built_on_use(data_root)
		_libraries[data_root] = build_library(data_root,schema,false)
		CreatureLibraries.on_release(data_root,Callable(AncientLook,"_drop"))
	return _libraries[data_root]

## A key of a figure's library is no longer owned (CreatureLibraries): the
## base drops the whole library, with the parts' layers an ElementalPiece
## built for it; a ground set's part drops that set (never the default one,
## which is the base's).
static func _drop(key: String) -> void:
	var data_root := CreatureLibraries.root_of(key)
	if key==data_root:
		_libraries.erase(data_root)
		_pending_sets.erase(data_root)
		ElementalPiece._drop(data_root)
		return
	var held: Dictionary = _libraries.get(data_root,{})
	var ground := key.get_slice(CreatureLibraries.PART,1).trim_prefix(SET_PART)
	(_pending_sets.get(data_root,{}) as Dictionary).erase(ground)
	if not held.is_empty() and ground!=str(held.data.get("fx",{}).get("default_ground","")): (held.fx as Dictionary).erase(ground)

## The key of a further ground set's part of `data_root`'s library: it loads,
## lives and goes on its own (the user, 2026-10-15: only the sets of the
## biomes round the figure). Gaiathyr's five sets are 489.3 MB each, the
## figure wears one at a time.
static func set_key(data_root: String, ground: String) -> String:
	return CreatureLibraries.part(data_root,SET_PART+ground)

## Tells `loader` how the library of `data_root` is loaded and built ahead:
## its base (body, layers, the default ground set) on threads, then on a
## worker (measured 2026-10-13, headless: a first spawn read its strips in
## 0.2 to 0.9 s on the main thread, each new ground set again; with the strips
## loaded the assembly alone was still 6 to 21 ms); a further ground set as
## its own part (`announce_set`).
static func announce(loader: CreatureFrameLoader, data_root: String, schema: int) -> void:
	loader.builders[data_root] = [build_library.bind(schema,true),adopt_library,base_paths_of]

## Tells `loader` how a further ground set of `data_root` loads: its FX strips
## on threads, its SpriteFrames on a worker, adopted into the held library.
static func announce_set(loader: CreatureFrameLoader, data_root: String, schema: int, ground: String) -> void:
	loader.builders[set_key(data_root,ground)] = [build_set.bind(schema),adopt_set,set_paths_of]

## The strips of the base: the body's, the parts' layers and the FX in the
## default ground set (with the clips that tear no ground, "own").
static func base_paths_of(data_root: String, loaded: Dictionary) -> PackedStringArray:
	var paths := PackedStringArray()
	if not loaded.get("directions") is Array: return paths
	for path: String in strip_paths_of(data_root,loaded):
		if not path.begins_with(data_root+"fx/"): paths.append(path)
	if loaded.get("fx") is Dictionary: paths.append_array(fx_paths_of(data_root,loaded,str(loaded.fx.get("default_ground",""))))
	return paths

## The strips of a ground set's part (`key`): what fx_frames_of reads for it.
static func set_paths_of(key: String, loaded: Dictionary) -> PackedStringArray:
	var ground := key.get_slice(CreatureLibraries.PART,1).trim_prefix(SET_PART)
	return fx_paths_of(CreatureLibraries.root_of(key),loaded,ground) if loaded.get("fx") is Dictionary and loaded.get("directions") is Array else PackedStringArray()

## The FX strips fx_frames_of reads for `ground`: each clip's strip in that
## ground, or in the clip's own key where it tears none.
static func fx_paths_of(data_root: String, loaded: Dictionary, ground: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for clip_key: String in loaded.fx.clips:
		var layers: Dictionary = loaded.fx.clips[clip_key].frames
		var key: String = ground if layers.has(ground) else layers.keys()[0]
		for direction: String in loaded.directions:
			if drawn(layers[key].get(direction)): paths.append(data_root+"fx/"+clip_key+"/"+key+"/"+direction+".png")
	return paths

## A further ground set's SpriteFrames from its files (worker).
static func build_set(key: String, schema: int) -> Variant:
	var data_root := CreatureLibraries.root_of(key)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json")) if FileAccess.file_exists(data_root+"library.json") else null
	if not parsed is Dictionary or int(parsed.get("schema_version",0))!=schema or not parsed.get("fx") is Dictionary: return null
	return fx_frames_of(data_root,parsed,key.get_slice(CreatureLibraries.PART,1).trim_prefix(SET_PART))

## Main thread: takes a ground set built ahead into the held library; one
## that came before its base (asked for together at a spawn) waits for it.
static func adopt_set(key: String, built: Variant) -> void:
	if not built is SpriteFrames: return
	var data_root := CreatureLibraries.root_of(key)
	var ground := key.get_slice(CreatureLibraries.PART,1).trim_prefix(SET_PART)
	CreatureLibraries.on_release(key,Callable(AncientLook,"_drop"))
	if not _libraries.has(data_root):
		if not _pending_sets.has(data_root): _pending_sets[data_root] = {}
		_pending_sets[data_root][ground] = built
		return
	if not (_libraries[data_root].fx as Dictionary).has(ground): _libraries[data_root].fx[ground] = built

## Ground sets adopted before their base (root -> {ground: SpriteFrames}).
static var _pending_sets := {}

## Whether the held library of this figure has the ground set `ground`.
func held_set(ground: String) -> bool:
	return ((_libraries.get(root,{}) as Dictionary).get("fx",{}) as Dictionary).has(ground)

## The library of `data_root` from its files: touches no shared state, so
## CreatureFrameLoader builds it on a worker and hands it to adopt_library.
## `whole`: the base, with the FX frames of the default ground set and every
## part's layer (the further sets are parts of their own, build_set).
static func build_library(data_root: String, schema: int, whole: bool) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_root+"library.json")) if FileAccess.file_exists(data_root+"library.json") else null
	var loaded: Dictionary = parsed if parsed is Dictionary and int(parsed.get("schema_version",0))==schema else {}
	var entry := {"data":loaded,"body":null,"fx":{},"layers":{}}
	if loaded.is_empty(): return entry
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for clip_key: String in loaded.body:
		for direction: String in loaded.directions:
			_add_strip(frames,clip_key+"_"+direction,data_root+clip_key+"/"+direction+".png",loaded.body[clip_key][direction],loaded.frame_size,loaded.timing_ms[clip_key])
	entry.body = frames
	if not whole: return entry
	if loaded.get("fx") is Dictionary and loaded.fx.get("default_ground")!=null:
		entry.fx[str(loaded.fx.default_ground)] = fx_frames_of(data_root,loaded,str(loaded.fx.default_ground))
	if loaded.get("layers") is Dictionary:
		for clip_key: String in loaded.layers.frames:
			for layer: String in loaded.layers.frames[clip_key]:
				if not entry.layers.has(layer): entry.layers[layer] = layer_frames_of(data_root,loaded,layer)
	return entry

## Main thread: takes a library built ahead. One held already keeps what it
## has (a figure may show its frames) and takes the ground sets and layers
## it lacks, so a figure that spawned past the loader builds no more in play.
static func adopt_library(data_root: String, built: Variant) -> void:
	if not built is Dictionary: return
	CreatureLibraries.on_release(data_root,Callable(AncientLook,"_drop"))
	if not _libraries.has(data_root): _libraries[data_root] = built
	else:
		var held: Dictionary = _libraries[data_root]
		for part: String in ["fx","layers"]:
			for key: String in (built[part] as Dictionary):
				if not held[part].has(key): held[part][key] = built[part][key]
	# A ground set that came first joins it now.
	var pending: Dictionary = _pending_sets.get(data_root,{})
	_pending_sets.erase(data_root)
	for ground: String in pending:
		if not (_libraries[data_root].fx as Dictionary).has(ground): _libraries[data_root].fx[ground] = pending[ground]

## The FX frames of every clip in one ground set, from the files.
static func fx_frames_of(data_root: String, loaded: Dictionary, ground: String) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for clip_key: String in loaded.fx.clips:
		var layers: Dictionary = loaded.fx.clips[clip_key].frames
		var key: String = ground if layers.has(ground) else layers.keys()[0]
		for direction: String in loaded.directions:
			_add_strip(frames,clip_key+"_"+direction,data_root+"fx/"+clip_key+"/"+key+"/"+direction+".png",layers[key][direction],loaded.fx.canvas_size,loaded.timing_ms[clip_key])
	return frames

## Every clip that shows the part `part_layer`, one animation per clip and
## direction, from the files.
static func layer_frames_of(data_root: String, loaded: Dictionary, part_layer: String) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for clip_key: String in loaded.layers.frames:
		var cells: Dictionary = loaded.layers.frames[clip_key].get(part_layer,{})
		for direction: String in cells:
			_add_strip(frames,clip_key+"_"+direction,data_root+"layers/"+part_layer+"/"+clip_key+"/"+direction+".png",cells[direction],loaded.frame_size,loaded.timing_ms[clip_key])
	return frames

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
	var passes: Array[ShaderMaterial] = [lit,halo]
	var fire := runtime.has(FIRE_HEATS_KEY)
	lit.shader = FIRE_SHADER if fire else CRACK_SHADER
	if fire:
		# Its see-through rim heats come last, blended (FIRE_FRINGE_SHADER).
		var fringe := ShaderMaterial.new()
		fringe.shader = FIRE_FRINGE_SHADER
		passes.append(fringe)
		var heats := PackedVector3Array()
		for heat: Array in runtime[FIRE_HEATS_KEY]: heats.append(Vector3(heat[0],heat[1],heat[2]))
		var count := heats.size()
		heats.resize(FIRE_SHADER_HEATS)
		for material: ShaderMaterial in [lit,fringe]:
			material.set_shader_parameter("fire_count",count)
			material.set_shader_parameter("fire_heats",heats)
			material.set_shader_parameter("fire_glow",float(runtime.get("fire_glow",1.0)))
			material.set_shader_parameter("fire_fringe",true)
		halo.next_pass = fringe
	halo.shader = HALO_SHADER
	for material: ShaderMaterial in passes:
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
	return passes

## The FX frames of every clip in one ground set ("own" for clips without
## ground-torn parts).
func _fx_frames(ground: String) -> SpriteFrames:
	var entry: Dictionary = _libraries[root]
	if not entry.fx.has(ground):
		# A library built on first use holds the body alone: this set is built in play.
		CreatureFrameLoader.built_on_use(root)
		entry.fx[ground] = fx_frames_of(root,data,ground)
	return entry.fx[ground]

## One animation from a strip of cropped frames: each frame an AtlasTexture
## whose margin restores the full canvas (the pivot stays the canvas pivot);
## an empty frame shows nothing.
static func _add_strip(frames: SpriteFrames, animation: String, path: String, entries: Array, canvas: Array, durations: Array) -> void:
	frames.add_animation(animation)
	frames.set_animation_loop(animation,false)
	frames.set_animation_speed(animation,CLIP_FPS)
	# A strip with no frame to show has no file (drawn); one that shows
	# frames was loaded ahead, so this load finds it cached.
	var strip: Texture2D = load(path) if drawn(entries) and ResourceLoader.exists(path) else null
	for index in range(entries.size()):
		var texture := AtlasTexture.new()
		var cell: Variant = entries[index]
		if cell!=null and strip!=null:
			texture = SpriteAnimationSystem.cropped_frame(strip,Rect2(cell[0],0,cell[3],cell[4]),Vector2(cell[1],cell[2]),Vector2(canvas[0],canvas[1]))
		frames.add_frame(animation,texture,float(durations[index])*CLIP_FPS/1000.0)

## The baked ground set of a terrain biome.
## The baked ground set of a terrain biome is the one wanted from now on;
## true when it is held (a further set not held yet is the actor's to ask
## for: CreatureFrameLoader, set_key). The set is changed in `present`,
## frames, pose and textures at once (Codex, read l: a change of SpriteFrames
## stops the sprite at frame 0).
func wear_ground(biome: String) -> bool:
	wanted_set = set_of(biome)
	return held_set(wanted_set)

## The ground set this figure wears on a terrain biome (its default one where
## it has none of its own for it).
func set_of(biome: String) -> String:
	var wanted: String = GROUND_SETS.get(biome,default_set())
	return wanted if wanted in data.fx.grounds else default_set()

## The ground set of the base (held with the body, never a part of its own).
func default_set() -> String:
	return str(data.fx.default_ground)

## Before a pose is shown: the wanted set where it is held, else the one worn
## (the default one at the start). No set is built here in play: only the
## base's default set, built on first use where a figure spawned past the
## loader (tests, captures; noted).
func _show_ground() -> void:
	var next := wanted_set if held_set(wanted_set) else ground_set
	if next.is_empty(): next = default_set()
	if next==ground_set and fx_visual.sprite_frames!=null: return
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
	_show_ground()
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
	# Hidden between pulses it has no energy; a visible light would still
	# take one of a mesh's 8 light slots.
	light.visible = light.light_energy>0.0

## The glow shaders read the frame shown; the halo samples in strip texels.
func _show_texture(sprite: AnimatedSprite3D, materials: Array[ShaderMaterial]) -> void:
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) as AtlasTexture
	if texture==null or _textures.get(sprite)==texture: return
	_textures[sprite] = texture
	var strip := texture.atlas
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("frame_texture",texture)
		if strip!=null: material.set_shader_parameter("texel_size",Vector2(1.0/strip.get_width(),1.0/strip.get_height()))
