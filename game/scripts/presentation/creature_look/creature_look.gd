class_name CreatureLook
extends RefCounted
## The look part of a creature (Documentation/plan/creature-architecture.md
## section 6; first package 2026-10-16: the body path, sheets off). A part
## its owner holds and calls, never a node of its own with a tick:
##
## - `bind` takes over the sprite a kind plays (its frames, how it is drawn,
##   its material chain from the kind's CreatureLookProfile, this
##   individual's CreatureLookStyle), adds the sun shadow twin reading the
##   frames (SpriteSunShadow.read_frames) and the contact shadow, and hands
##   every pass the frame the sprite shows through one FrameReader;
## - `present` is called where the kind presents today (its _process), with
##   what the kind computed: lift -> sprite -> twin -> contact shadow, in that
##   order; the tint and the ground set when they change;
## - `release` lets go of the readers and the shadows, `rebind` shows another
##   library on the same sprite.
##
## It owns no clock, no events and no playback: the kind plays its clips,
## sets their speed and reads clip progress, events and `animation_finished`
## as before. It registers no effect lights. Ownership of the library stays
## with CreatureLibraries and the kind's key.

## The uniform a pass takes its frame's old effect coordinates by (fire).
const EFFECT_UNIFORM := "effect_origin"
## The uniform a pass takes the surface over the body by (dr_creature_water).
const WATER_LINE := &"water_line"
## A camera whose view dips less than this (the sine) looks level (from_view).
const VIEW_LEVEL := 0.0001

var profile: CreatureLookProfile
var style := CreatureLookStyle.new()
## The channel of the export it shows (LookContract: the body, an effects or
## a layer channel), set before `bind`: a figure of several sprites holds a
## look per channel (package 6, the Elementals).
var channel := LookContract.BODY
var library: Dictionary = {}
var sprite: AnimatedSprite3D
## The body's material chain, head first (never shared with another individual).
var passes: Array[ShaderMaterial] = []
var reader: FrameReader
var sun_shadow: SpriteSunShadow
var contact_shadow: ContactShadow
## The ground set shown and the sets the owner holds for it (name -> SpriteFrames).
var ground := LookContract.OWN_GROUND
var _ground_sets := {}
var _own_frames: SpriteFrames
var _noted := {}
## Animation -> the effect coordinates of its poses (LookContract.effect_origin).
var _effects := {}
var _shown_tint: Variant = null
## The water line shown (dr_creature_water) and the contact it is read from.
var _water_line := ActorWater.DRY_LINE
var _water_owner: Node3D
## The bound library's entry of its channel (_channel).
var _bound := {}

func _init(with_profile: CreatureLookProfile) -> void:
	profile = with_profile

## Takes over `on_sprite` (added to `owner` if it is not in the tree) for the
## library `with_library` (a load result); `pixel_size` and `depth_radius`
## are this individual's, `shadow_size` its contact shadow (zero: none).
## False, with the reason noted once, when the library cannot be shown.
func bind(owner: Node3D, on_sprite: AnimatedSprite3D, with_library: Dictionary, pixel_size: float, depth_radius: float, shadow_size: Vector2 = Vector2.ZERO) -> bool:
	sprite = on_sprite
	library = with_library
	_bound = {}
	if not LookContract.loaded(library):
		_note("library","CreatureLook: the library of %s cannot be shown (%s)" % [_name(owner),", ".join(library.get("errors",PackedStringArray()))])
		return false
	_own_frames = _frames_of(library)
	if _own_frames==null:
		_note("channel","CreatureLook: the library of %s has no channel %s" % [_name(owner),channel])
		return false
	sprite.sprite_frames = _own_frames
	sprite.pixel_size = pixel_size
	sprite.scale = CardinalFacing.UPRIGHT_SCALE
	sprite.centered = false
	sprite.billboard = profile.billboard
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = profile.alpha_cut
	if not profile.shaded: sprite.shaded = false
	if not profile.casts_shadow: sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	passes = profile.materials(library.data,depth_radius)
	_water_owner = owner
	_water_line = ActorWater.DRY_LINE
	# A sheet's frame only on a chain whose every pass reads it (fails closed).
	if int(library.get("backend",LookContract.Backend.FRAMES))==LookContract.Backend.SHEETS:
		var errors := LookContract.chain_errors(passes[0])
		if not errors.is_empty():
			_note("chain","CreatureLook: %s cannot show its sheets (%s)" % [_name(owner),", ".join(errors)])
			return false
	style.apply(passes)
	sprite.material_override = passes[0]
	if profile.anchor!=null:
		sprite.offset = Vector2(-float(profile.anchor.x),-(float(_canvas()[1])-float(profile.anchor.y)))
	if sprite.get_parent()==null: owner.add_child(sprite)
	# The passes are handed the frame before the twin's first look at it, so
	# a sheet's frame is read from the start (the twin's guard heals nothing).
	reader = FrameReader.attach(sprite)
	for material: ShaderMaterial in passes: reader.add(material)
	if profile.sun_shadow: sun_shadow = SpriteSunShadow.attach(sprite,true)
	if shadow_size!=Vector2.ZERO:
		contact_shadow = ContactShadow.create(shadow_size)
		owner.add_child(contact_shadow)
	_follow_effects()
	return true

## Shows `state` on its channel: the lift, then the twin and the contact
## shadow follow; the tint and the ground set when they changed. A channel
## the export does not have is missing: nothing happens.
func present(state: CreatureLookState) -> void:
	if sprite==null or state.channel!=channel: return
	sprite.position.y = state.lift
	for index in range(mini(state.pass_values.size(),passes.size())):
		for uniform_name: String in state.pass_values[index]: passes[index].set_shader_parameter(uniform_name,state.pass_values[index][uniform_name])
	_show_water()
	if sun_shadow!=null: sun_shadow.sync()
	if contact_shadow!=null: contact_shadow.follow(maxf(0.0,sprite.position.y))
	if state.tint!=null and state.tint!=_shown_tint:
		_shown_tint = state.tint
		restyle_tint(state.tint)
	if state.ground!=ground or (ground!=LookContract.OWN_GROUND and not _ground_sets.has(ground)): _show_ground(state.ground)

## Under water the creature is tinted like the swimming player (user
## 2026-10-25): every pass takes the surface over its body as its tint line
## (dr_creature_water; ActorWater.surface_line), only when it changes. The
## contact is its owner's (bind), read as it presents (a kind may make it
## after its look).
func _show_water() -> void:
	var contact := ActorContact.of(_water_owner) if is_instance_valid(_water_owner) else null
	var line := contact.water.surface_line() if contact!=null else ActorWater.DRY_LINE
	if line==_water_line: return
	_water_line = line
	for pass_material: ShaderMaterial in passes: pass_material.set_shader_parameter(WATER_LINE,line)

## How far `at` lies on the ground from the point `camera` looks at, at its
## height (m): a creature's light shows within a sight of that point, not of
## the camera itself, which stands far off its picture (App.CAMERA_OFFSET,
## about 38 m; a glowing slime's light never showed, user 2026-10-26). A
## camera looking level falls back to its own distance.
static func from_view(camera: Camera3D, at: Vector3) -> float:
	var ahead := -camera.global_transform.basis.z
	if absf(ahead.y)<VIEW_LEVEL: return camera.global_position.distance_to(at)
	var look := camera.global_position+ahead*(at.y-camera.global_position.y)/ahead.y
	return Vector2(look.x-at.x,look.z-at.z).length()

## World metres a figure's picture stands higher for `up` metres more in its
## picture (its sprites are rendered at a flatter angle than the game looks
## at them; library.json camera_elevation_deg): an Elemental's free hand, a
## thrown splinter.
static func picture_rise(data: Dictionary, up: float) -> float:
	var rows := up*cos(deg_to_rad(float(data.camera_elevation_deg)))/float(data.pixel_size)
	return CardinalFacing.upright_metres(rows,float(data.pixel_size))

## Sets the tint and applies the whole style.
func restyle_tint(tint: Color) -> void:
	style.tint = tint
	style.apply(passes)

## Applies the whole style again after a change of it (a key ramp worn).
func restyle() -> void:
	style.apply(passes)

## The sprite's offset for `facing`: the channel's pivot in that direction
## (library.json pivot_by_direction, else pivot), its feet on the ground.
func pivot(facing: String) -> void:
	if sprite==null or profile.anchor!=null: return
	var bound := _channel()
	var point: Array = bound.get("pivot_by_direction",{}).get(facing,bound.get("pivot",library.data.get("pivot",[0,0])))
	sprite.offset = Vector2(-float(point[0]),-(float(_canvas()[1])-float(point[1])))

## The owner holds the ground set `set_name` for this look (loaded and owned
## by the owner); it is shown at a present that asks for it.
func hold_ground(set_name: String, frames: SpriteFrames) -> void:
	_ground_sets[set_name] = frames

## The owner no longer holds `set_name`: a sprite showing it goes back to its
## own frames at the next present (never outside one).
func drop_ground(set_name: String) -> void:
	_ground_sets.erase(set_name)

## Shows the held set `set_name` from now on (a kind that holds its clips in
## several sets changes it before it names a pose of that set).
func wear(set_name: String) -> void:
	if set_name!=ground or (ground!=LookContract.OWN_GROUND and not _ground_sets.has(ground)): _show_ground(set_name)

## Shows the ground set `set_name` (its own frames for OWN_GROUND) on the
## sprite, keeping what the kind plays: animation, pose, progress, direction
## and whether it plays (a SpriteFrames swap stops the sprite otherwise).
func _show_ground(set_name: String) -> void:
	var frames: SpriteFrames = _own_frames if set_name==LookContract.OWN_GROUND else _ground_sets.get(set_name)
	if frames==null:
		_note("ground "+set_name,"CreatureLook: ground set %s is not held; %s is shown" % [set_name,ground])
		frames = _own_frames
		set_name = LookContract.OWN_GROUND
	ground = set_name
	if sprite.sprite_frames==frames: return
	var animation := sprite.animation
	var frame := sprite.frame
	var progress := sprite.frame_progress
	var playing := sprite.is_playing()
	# The kind's own playback speed and its sign (play(name, speed) or play_backwards).
	var custom := sprite.get_playing_speed()/sprite.speed_scale if not is_zero_approx(sprite.speed_scale) else 1.0
	sprite.sprite_frames = frames
	if frames.has_animation(animation): sprite.animation = animation
	if playing: sprite.play(sprite.animation,custom)
	sprite.set_frame_and_progress(frame,progress)

## Shows another library on the same sprite (the same kind's next load);
## `with_profile`: in another look of the kind (a Slime's form), its chain
## made and checked before anything is shown (`depth_radius` this
## individual's), the old passes out of the reader, every new one handed the
## frame shown, the style applied. The sprite, its shadows and its reader
## stay. False, the old look kept, when it cannot be shown.
func rebind(with_library: Dictionary, with_profile: CreatureLookProfile = null, depth_radius: float = 0.0) -> bool:
	if sprite==null or not LookContract.loaded(with_library): return false
	var chain := passes
	if with_profile!=null:
		chain = with_profile.materials(with_library.data,depth_radius)
		if int(with_library.get("backend",LookContract.Backend.FRAMES))==LookContract.Backend.SHEETS:
			var errors := LookContract.chain_errors(chain[0])
			if not errors.is_empty():
				_note("chain","CreatureLook: %s cannot show its sheets (%s)" % [_name(sprite.get_parent()),", ".join(errors)])
				return false
	if _frames_of(with_library)==null: return false
	library = with_library
	_bound = {}
	_own_frames = _frames_of(library)
	ground = LookContract.OWN_GROUND
	sprite.sprite_frames = _own_frames
	if with_profile!=null:
		profile = with_profile
		for material: ShaderMaterial in passes: reader.remove(material)
		passes = chain
		_water_line = ActorWater.DRY_LINE
		style.apply(passes)
		sprite.material_override = passes[0]
		sprite.alpha_cut = profile.alpha_cut
		for material: ShaderMaterial in passes: reader.add(material)
	_follow_effects()
	return true

## Lets go of the reader, the effect coordinates and the shadows; the sprite
## and the library stay with the owner.
func release() -> void:
	if reader!=null: reader.detach()
	reader = null
	_unfollow_effects()
	if is_instance_valid(sun_shadow): sun_shadow.queue_free()
	if is_instance_valid(contact_shadow): contact_shadow.queue_free()
	sun_shadow = null
	contact_shadow = null
	if is_instance_valid(sprite): sprite.material_override = null
	passes.clear()
	_ground_sets.clear()

## Hands the frame's effect coordinates to the passes that take them.
func _follow_effects() -> void:
	_unfollow_effects()
	_effects = library.get("effects",{}).get(channel,{})
	if _effects.is_empty():
		# A library without coordinates leaves none of the one before behind.
		for material: ShaderMaterial in passes:
			if FrameReader.takes(material.shader,EFFECT_UNIFORM): material.set_shader_parameter(EFFECT_UNIFORM,null)
		return
	sprite.frame_changed.connect(_hand_effects)
	sprite.animation_changed.connect(_hand_effects)
	_hand_effects()

func _unfollow_effects() -> void:
	if not is_instance_valid(sprite): return
	for changed: Signal in [sprite.frame_changed,sprite.animation_changed]:
		if changed.is_connected(_hand_effects): changed.disconnect(_hand_effects)

func _hand_effects() -> void:
	var origins: Array = _effects.get(str(sprite.animation),[])
	# A pose without coordinates leaves none of an earlier pose behind (the shader's default).
	var origin: Variant = origins[sprite.frame] if sprite.frame<origins.size() else null
	for material: ShaderMaterial in passes:
		if FrameReader.takes(material.shader,EFFECT_UNIFORM): material.set_shader_parameter(EFFECT_UNIFORM,origin)

## The frames of its channel in a load result (null: the export has none).
func _frames_of(result: Dictionary) -> SpriteFrames:
	if channel==LookContract.BODY: return result.get("frames") as SpriteFrames
	return (result.get("channel_frames",{}) as Dictionary).get(channel) as SpriteFrames

## Its channel's entry in the bound library (LookContract.channel), kept
## at each bind (`pivot` runs every present), and its canvas.
func _channel() -> Dictionary:
	if _bound.is_empty():
		var channels: Array[Dictionary] = []
		channels.assign(library.get("channels",[]))
		_bound = LookContract.channel(channels,channel)
	return _bound

func _canvas() -> Array:
	var bound := _channel()
	return bound.canvas if bound.get("canvas") is Array else library.data.frame_size

func _note(key: String, message: String) -> void:
	if _noted.has(key): return
	_noted[key] = true
	push_warning(message)

func _name(owner: Node) -> String:
	return str(owner.get_path()) if is_instance_valid(owner) and owner.is_inside_tree() else (str(owner.name) if is_instance_valid(owner) else "a creature")
