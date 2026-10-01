class_name AncientActor
extends CharacterBody3D
## An Ancient on its test stage (user 2026-09-30; alpha-plan §14.3: no Ancient
## appears in normal play). Its Blender-pipeline sprite set (layered export,
## tools/blender_pixel/creature_export.py --layers, library.json schema 3): the
## body and its FX layer (glow, roots, soil, leaves) as two synced sprites, the
## torn soil in the baked ground set under it. A stepped clock driven only by
## _process(delta) plays the clips (deterministic under --fixed-fps); scripts
## steer it (AncientStage, the TikTok captures):
##   var s := AncientActor.spawn(app, "sylvaroth", at, "south", true)
##   s.pulse_crystal(3, 1.2)
##   s.play("emerge"); await s.clip_finished
##   s.walk_to(point); await s.arrived
## Never an Entity with health (AncientRegistry): a presence, lit like the
## ground (WorldSpriteLight rule), its glow in the reviewed band colour plus a
## chest light, the body's sun shadow only, trampling cover like every mob.

## A one-shot clip reached its last pose (a quarter turn has turned by then).
signal clip_finished(clip: String)
## walk_to / walk_path reached its last point.
signal arrived
## A sound cue of the pose just shown (library.json cues) or a crystal pulse;
## the sound plays at `at`, the capture marks it for the edit.
signal cue(id: String, semantic: String, at: Vector3)

const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
const DATA_ROOT := "res://assets/runtime/ancients/%s/v1/"
const SCHEMA := 3
## Nominal rate of the SpriteFrames (the clock uses library.json timing_ms).
const CLIP_FPS := 10.0
## Glow core: the band colour itself (user 2026-09-30: the mint of the review).
const GLOW_WHITE := 0.0
## The FX layer draws over the body where both have pixels (view units).
const FX_DEPTH_BIAS := 0.05
## How far the FX depth looks down a texel column for the foot of an effect
## part (texels; the tallest root spike is shorter).
const FX_COLUMN_SCAN := 200
## A frame showing less of the figure than this share of its stance (emerge,
## submerge) casts no contact shadow and pushes no cover.
const CONTACT_MIN_SHARE := 0.35
## The chest light never sinks below this height (m): under the soil mound
## before the Ancient rises it glows through the ground.
const LIGHT_GROUND_M := 0.4
## Crystal pulse (a heartbeat): rise and fall (s) and the peak gain on the
## glow and the light.
const PULSE_RISE_S := 0.12
const PULSE_FALL_S := 0.7
const PULSE_GAIN := 2.5
## A spawn probes the ground from this far above the given point (m).
const SPAWN_PROBE_M := 40.0
## Distance (m) at which a walk point counts as reached.
const ARRIVE_M := 0.02
## Terrain biome -> baked FX ground set (library.json fx.grounds); a biome
## without its own set wears the nearest look.
const GROUND_SETS := {"grass":"grass","grove":"grass","forest":"grass","magic":"grass",
	"stone":"stone","ash":"stone","snow":"snow","ice":"snow","desert":"desert","beach":"desert","swamp":"swamp"}

## library.json and SpriteFrames per data root, shared by every stage.
static var _libraries := {}

var ancient_id := ""
var data: Dictionary
var runtime: Dictionary
var visual := AnimatedSprite3D.new()
var fx_visual := AnimatedSprite3D.new()
var contact_shadow: ContactShadow
var sun_shadow: SpriteSunShadow
var light := OmniLight3D.new()
var world: Node
var facing := "south"
var clip := ""
## Playback rate of clips and walks (1 = as authored).
var speed := 1.0
## Multiplier on the glow of cracks, crystal and FX and on the chest light.
const DEFAULT_GLOW := 1.0
var glow := DEFAULT_GLOW
## Figure, FX and shadows shown; the chest light glows either way (a pulse
## under the soil before the Ancient rises). play() shows it.
var shown := true:
	set(value):
		shown = value
		_sync_shown()
## The baked ground set its torn soil wears (picked from the ground under it).
var ground_set := ""
var pose := 0
var _clip_ms := 0.0
var _held := -1
var _done := false
var _path: Array[Vector3] = []
var _after_walk := ""
var _pulses_left := 0
var _pulse_interval := 0.0
var _pulse_clock := 0.0
var _pulse := 0.0
var _materials: Array[ShaderMaterial] = []
var _fx_materials: Array[ShaderMaterial] = []
var _textures := {}

## Adds the Ancient to the world at `at` (ground snapped) facing `face`
## (OctantFacing name); `hidden` keeps the figure out of sight until play().
## Null when its runtime export is missing (fails closed).
static func spawn(app: Node, id: String, at: Vector3, face: String = "south", hidden: bool = false) -> AncientActor:
	if not FileAccess.file_exists(DATA_ROOT % id+"library.json"): return null
	var actor := AncientActor.new()
	actor.ancient_id = id
	actor.world = app.world_root
	actor.facing = face if face in OctantFacing.DIRECTIONS else "south"
	actor.name = id.capitalize()
	app.world_root.add_child(actor)
	if actor.data.is_empty():
		actor.queue_free()
		return null
	actor.global_position = at
	actor.global_position.y = actor._ground_y(at.x,at.z,maxf(at.y,0.0)+SPAWN_PROBE_M)
	actor.play(str(actor.runtime.idle_clip))
	actor.shown = not hidden
	return actor

func _ready() -> void:
	collision_layer = PhysicsLayers.MOBS
	collision_mask = 0
	var library := _library(DATA_ROOT % ancient_id)
	data = library.data
	if data.is_empty():
		push_warning("AncientActor: no layered library for "+ancient_id)
		set_process(false)
		return
	runtime = data.runtime
	for sprite: AnimatedSprite3D in [visual,fx_visual]:
		sprite.pixel_size = float(data.pixel_size)
		sprite.scale = CardinalFacing.UPRIGHT_SCALE
		sprite.centered = false
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		add_child(sprite)
	visual.sprite_frames = library.body
	var size := Vector2(data.frame_size[0],data.frame_size[1])
	var fx_size := Vector2(data.fx.canvas_size[0],data.fx.canvas_size[1])
	visual.offset = Vector2(-float(data.pivot[0]),-(size.y-float(data.pivot[1])))
	fx_visual.offset = Vector2(-float(data.pivot[0]+data.fx.offset[0]),-(fx_size.y-float(data.pivot[1]+data.fx.offset[1])))
	var band := Color8(int(data.glow_colour[0]),int(data.glow_colour[1]),int(data.glow_colour[2]))
	_materials = _glow_materials(visual,band,false)
	_fx_materials = _glow_materials(fx_visual,band,true)
	# Only the body casts the sun/moon shadow (user 2026-09-30).
	sun_shadow = SpriteSunShadow.attach(visual)
	fx_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact_shadow = ContactShadow.create(Vector2(runtime.contact_shadow_m[0],runtime.contact_shadow_m[1]))
	add_child(contact_shadow)
	light.light_color = band
	light.omni_range = float(runtime.light_range_m)
	light.shadow_enabled = false
	add_child(light)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = float(runtime.body_radius_m)
	capsule.height = float(runtime.body_height_m)
	shape.shape = capsule
	shape.position.y = capsule.height*0.5
	add_child(shape)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,float(runtime.body_radius_m))
	set_meta(GroundCoverField.PUSH_RADIUS_META,float(runtime.push_radius_m))

func _glow_materials(sprite: AnimatedSprite3D, band: Color, ground_depth: bool) -> Array[ShaderMaterial]:
	var lit := ShaderMaterial.new()
	var halo := ShaderMaterial.new()
	lit.shader = CRACK_SHADER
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

## The library of a data root: its JSON, the body frames and the FX frames
## per ground set (built on first use).
static func _library(root: String) -> Dictionary:
	if not _libraries.has(root):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
		var loaded: Dictionary = parsed if parsed is Dictionary and int(parsed.get("schema_version",0))==SCHEMA else {}
		var entry := {"data":loaded,"body":null,"fx":{}}
		if not loaded.is_empty():
			var frames := SpriteFrames.new()
			frames.remove_animation("default")
			for clip_key: String in loaded.body:
				for direction: String in loaded.directions:
					_add_strip(frames,clip_key+"_"+direction,root+clip_key+"/"+direction+".png",loaded.body[clip_key][direction],loaded.frame_size,loaded.timing_ms[clip_key])
			entry.body = frames
		_libraries[root] = entry
	return _libraries[root]

## The FX frames of every clip in one ground set ("own" for clips without
## ground-torn parts).
func _fx_frames(ground: String) -> SpriteFrames:
	var entry: Dictionary = _library(DATA_ROOT % ancient_id)
	if not entry.fx.has(ground):
		var frames := SpriteFrames.new()
		frames.remove_animation("default")
		var root := DATA_ROOT % ancient_id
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

# --- script API ------------------------------------------------------------------

## Every clip of the Ancient.
func clips() -> Array:
	return data.get("timing_ms",{}).keys()

## Length of a clip at speed 1 (s).
func clip_seconds(clip_name: String) -> float:
	return data.timing_ms.get(clip_name,[]).reduce(func(sum: float, ms: Variant) -> float: return sum+float(ms)/1000.0,0.0)

## Plays a clip from its first pose (loops keep looping, one-shots hold their
## last pose and emit clip_finished); shows the figure. False for an unknown clip.
func play(clip_name: String) -> bool:
	if data.is_empty() or not data.timing_ms.has(clip_name): return false
	if clip_name!=str(runtime.walk_clip): _path.clear()
	clip = clip_name
	_clip_ms = 0.0
	_held = -1
	_done = false
	pose = -1
	shown = true
	_pick_ground()
	return true

## Turns to an OctantFacing direction, keeping clip and pose.
func face(direction: String) -> void:
	if direction in OctantFacing.DIRECTIONS: facing = direction

## Pins the current clip on one pose (a still); release() plays on.
func hold(index: int) -> void:
	_held = clampi(index,0,data.timing_ms.get(clip,[0]).size()-1)

func freeze() -> void:
	_held = maxi(pose,0)

func release() -> void:
	if _held>=0: _clip_ms = _pose_start(_held)
	_held = -1

func is_done() -> bool:
	return _done

## Walks along the ground to `target` (the walk clip at the pace that keeps
## the feet planted), then plays `then`.
func walk_to(target: Vector3, then: String = "") -> void:
	walk_path([target],then)

## play() of another clip ends a walk early (without `arrived`).
func walk_path(points: Array, then: String = "") -> void:
	if points.is_empty(): return
	var walk := str(runtime.walk_clip)
	if clip!=walk or _done: play(walk)
	_path.clear()
	for point: Vector3 in points: _path.append(point)
	_after_walk = then if not then.is_empty() else str(runtime.idle_clip)

## `count` crystal pulses `interval_s` apart, the first at once: the glow and
## the chest light swell like a heartbeat, each with its sound cue.
func pulse_crystal(count: int, interval_s: float) -> void:
	_pulses_left = count
	_pulse_interval = maxf(interval_s,PULSE_RISE_S+PULSE_FALL_S)
	_pulse_clock = _pulse_interval

# --- clock -----------------------------------------------------------------------

func _process(delta: float) -> void:
	if data.is_empty() or clip.is_empty(): return
	_walk(delta)
	_step_pulse(delta)
	_step_clip(delta)
	_present()

func _step_clip(delta: float) -> void:
	var total := _pose_start(data.timing_ms[clip].size())
	var looping := bool(data.loop.get(clip,false))
	var shown_pose := _held
	if _held<0:
		_clip_ms += delta*1000.0*speed
		_clip_ms = fmod(_clip_ms,total) if looping else minf(_clip_ms,total)
		shown_pose = _pose_at(_clip_ms)
	if shown_pose!=pose:
		pose = shown_pose
		_cues()
	if _held<0 and not looping and _clip_ms>=total and not _done: _finish()

## The end of a one-shot: a quarter turn turns the facing and rests in the
## stance, so the next clip starts where the turn ended.
func _finish() -> void:
	_done = true
	var finished := clip
	var steps := int(runtime.turns.get(clip,0))
	if steps!=0:
		facing = OctantFacing.DIRECTIONS[posmod(OctantFacing.DIRECTIONS.find(facing)+steps,OctantFacing.DIRECTIONS.size())]
		clip = str(runtime.rest_clip)
		_clip_ms = 0.0
		pose = 0
	clip_finished.emit(finished)

func _pose_start(index: int) -> float:
	var start := 0.0
	var durations: Array = data.timing_ms[clip]
	for i in range(mini(index,durations.size())): start += float(durations[i])
	return start

func _pose_at(ms: float) -> int:
	var start := 0.0
	var durations: Array = data.timing_ms[clip]
	for i in range(durations.size()):
		start += float(durations[i])
		if ms<start: return i
	return durations.size()-1

func _cues() -> void:
	# A hidden figure makes no sound (only its crystal pulses do).
	if not shown: return
	for id: String in data.cues.get(clip,{}).get(str(pose),[]):
		_cue(id,str(data.frame_semantics[clip][pose]))

func _cue(id: String, semantic: String) -> void:
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(StringName(id),global_position)
	cue.emit(id,semantic,global_position)

func _step_pulse(delta: float) -> void:
	_pulse = 0.0
	if _pulse_interval<=0.0: return
	_pulse_clock += delta
	if _pulses_left>0 and _pulse_clock>=_pulse_interval:
		_pulse_clock -= _pulse_interval
		_pulses_left -= 1
		_cue(str(runtime.pulse_cue),"crystal_pulse")
	var since := _pulse_clock
	if _pulses_left<=0 and since>=PULSE_RISE_S+PULSE_FALL_S:
		_pulse_interval = 0.0
		return
	_pulse = since/PULSE_RISE_S if since<PULSE_RISE_S else maxf(0.0,1.0-(since-PULSE_RISE_S)/PULSE_FALL_S)

# --- motion ----------------------------------------------------------------------

func _walk(delta: float) -> void:
	if _path.is_empty() or _held>=0: return
	var walk := str(runtime.walk_clip)
	var metres_per_s := float(data.ground_cycle_m.get(walk,0.0))/maxf(clip_seconds(walk),0.001)*speed
	var left := metres_per_s*delta
	while left>0.0 and not _path.is_empty():
		var to := _path[0]-global_position
		to.y = 0.0
		if to.length()<=left+ARRIVE_M:
			global_position = Vector3(_path[0].x,global_position.y,_path[0].z)
			left -= to.length()
			_path.pop_front()
		else:
			global_position += to.normalized()*left
			left = 0.0
		if not to.is_zero_approx(): facing = OctantFacing.from_world(to,facing)
	global_position.y = _ground_y(global_position.x,global_position.z,global_position.y)
	_pick_ground()
	if _path.is_empty():
		play(_after_walk)
		arrived.emit()

func _ground_y(x: float, z: float, from_y: float) -> float:
	if not is_inside_tree(): return from_y
	var hit := MobFooting.probe(get_world_3d().direct_space_state,x,z,from_y,[get_rid()])
	return float(hit.position.y) if hit.has("position") else global_position.y

## The baked ground set of the terrain under the Ancient.
func _pick_ground() -> void:
	var cell: Dictionary = world.cell_at(global_position.x,global_position.z) if world!=null and world.has_method("cell_at") else {}
	var wanted: String = GROUND_SETS.get(str(cell.get("biome","")),str(data.fx.default_ground))
	var next: String = wanted if wanted in data.fx.grounds else str(data.fx.default_ground)
	if next!=ground_set:
		ground_set = next
		fx_visual.sprite_frames = _fx_frames(ground_set)

# --- presentation ----------------------------------------------------------------

func _present() -> void:
	var animation := clip+"_"+facing
	var index := maxi(pose,0)
	visual.animation = animation
	visual.frame = index
	var has_fx: bool = data.fx.clips.has(clip)
	fx_visual.visible = shown and has_fx
	if has_fx:
		fx_visual.animation = animation
		fx_visual.frame = index
	_show_texture(visual,_materials)
	if has_fx: _show_texture(fx_visual,_fx_materials)
	var boost := glow*(1.0+PULSE_GAIN*_pulse)
	# Hidden, the chest light glows only with a pulse (through the soil).
	var light_boost := glow*((1.0 if shown else 0.0)+PULSE_GAIN*_pulse)
	for material: ShaderMaterial in [_materials[0],_fx_materials[0]]:
		material.set_shader_parameter("crack_glow",float(runtime.glow_strength)*boost)
	for material: ShaderMaterial in [_materials[1],_fx_materials[1]]:
		material.set_shader_parameter("halo_strength",float(runtime.halo_strength)*boost)
	# How much of the figure stands above the ground (emerge, submerge).
	var stance: Array = data.visible_px[str(runtime.rest_clip)][facing]
	var share := float(data.visible_px[clip][facing][index])/maxf(1.0,float(stance[0]))
	var sunk := CardinalFacing.upright_metres(float(stance[0])-float(data.visible_px[clip][facing][index]),float(data.pixel_size))
	var chest := maxf(LIGHT_GROUND_M,float(runtime.chest_height_m)-sunk) if shown else LIGHT_GROUND_M
	var forward := CardinalFacing.screen_to_world(OctantFacing.screen_vector(facing)).normalized()*float(runtime.chest_forward_m)
	light.position = Vector3(forward.x,chest,forward.z)
	light.light_energy = float(runtime.light_energy)*light_boost
	contact_shadow.visible = shown and share>=CONTACT_MIN_SHARE
	_sync_cover(shown and share>=CONTACT_MIN_SHARE)

## The glow shaders read the frame shown; the halo samples in strip texels.
func _show_texture(sprite: AnimatedSprite3D, materials: Array[ShaderMaterial]) -> void:
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) as AtlasTexture
	if texture==null or _textures.get(sprite)==texture: return
	_textures[sprite] = texture
	var strip := texture.atlas
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("frame_texture",texture)
		if strip!=null: material.set_shader_parameter("texel_size",Vector2(1.0/strip.get_width(),1.0/strip.get_height()))

func _sync_shown() -> void:
	visual.visible = shown
	fx_visual.visible = shown and not clip.is_empty() and data.get("fx",{}).get("clips",{}).has(clip)
	if contact_shadow!=null: contact_shadow.visible = shown
	_sync_cover(shown)

## Tramples cover and leaves prints like every mob (user 2026-09-30) while
## the figure stands on the ground.
func _sync_cover(on: bool) -> void:
	if on and not is_in_group(GroundCoverField.ACTOR_GROUP): add_to_group(GroundCoverField.ACTOR_GROUP)
	elif not on and is_in_group(GroundCoverField.ACTOR_GROUP): remove_from_group(GroundCoverField.ACTOR_GROUP)
