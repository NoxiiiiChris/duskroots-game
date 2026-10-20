class_name AudioDirector
extends Node
## Sound effect playback for the whole client (A8). Presentation only: it
## plays what gameplay and UI report and owns no simulation state, so a
## server never needs it and remote actors can trigger the same ids.
##
## play(id)            -> non-positional (UI, notifications, own-player feedback)
## play(id, position)  -> positional in the world (AudioStreamPlayer3D)
## start_loop(key, id) -> a named loop (lasso, fusion hold, burning, …),
##                        optionally positional; stop_loop(key) fades it out.
## Unknown ids warn once and stay silent; nothing here can break gameplay.
## Nodes without an app reference find the director with AudioDirector.of().

const POOL_2D := 12
const POOL_3D := 24
## One event cannot stack endlessly (footsteps, fusion ticks at 5/s).
const MAX_VOICES_PER_EVENT := 4
const MIN_REPEAT_S := 0.04
## World attenuation tuned to the iso camera: full level near the player,
## fading out towards the screen edge.
const UNIT_SIZE := 8.0
const MAX_DISTANCE := 42.0
const LISTENER_HEIGHT := 1.5
const LOOP_FADE_IN_S := 0.4
const LOOP_FADE_OUT_S := 0.6
const FADE_FLOOR_DB := -60.0
## The lowest pitch a shaped loop is played at (pitch_scale must stay above 0).
const MIN_LOOP_PITCH := 0.25
const GROUP := &"audio_director"

var catalogue: SfxCatalogue
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _next_2d := 0
var _next_3d := 0
var _last_played := {}
var _voices := {}
var _loops := {}
var _warned := {}
var _listener: AudioListener3D
var _listener_target: Node3D
var _camera: Camera3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	catalogue = SfxCatalogue.new()
	for i in POOL_2D:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool_2d.append(player)
	for i in POOL_3D:
		var player := AudioStreamPlayer3D.new()
		player.unit_size = UNIT_SIZE
		player.max_distance = MAX_DISTANCE
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(player)
		_pool_3d.append(player)
	_listener = AudioListener3D.new()
	add_child(_listener)

## The director of the scene tree `node` lives in, or null (tests, tools).
static func of(node: Node) -> AudioDirector:
	if node==null or not node.is_inside_tree(): return null
	return node.get_tree().get_first_node_in_group(GROUP) as AudioDirector

## The listener follows `target` (the local player) and turns with `camera`,
## so left/right panning matches the screen.
func follow(target: Node3D, camera: Camera3D) -> void:
	_listener_target = target
	_camera = camera
	if target!=null: _listener.make_current()
	else: _listener.clear_current()

func _process(_delta: float) -> void:
	if _listener_target==null or not is_instance_valid(_listener_target) or _camera==null: return
	_listener.global_transform = Transform3D(_camera.global_basis,_listener_target.global_position+Vector3.UP*LISTENER_HEIGHT)

func play(id: StringName, position: Variant = null, volume_db: float = 0.0, pitch: float = 1.0, bus: StringName = &"") -> void:
	var stream := _stream_or_warn(id)
	if stream==null: return
	if position is Vector3 and _out_of_earshot(position): return
	if not _may_play(id): return
	var gain: float = SfxCatalogue.mix(id).gain_db+volume_db
	# Another bus than its catalogue's: an ult's own sound kept clear while
	# the world is muffled (UltHush).
	var on_bus := catalogue.bus(id) if bus.is_empty() else bus
	if position is Vector3:
		var player := _take_3d()
		player.global_position = position
		_start(player,stream,on_bus,gain,pitch)
		_track_voice(id,player)
	else:
		var player := _take_2d()
		_start(player,stream,on_bus,gain,pitch)
		_track_voice(id,player)

## Starts (or keeps) the loop `key`. `anchor` makes it positional and follows it.
## `fade_in_s` is how long it swells in, `from_s` where in its take it starts
## (a take whose first seconds are quiet starts where it is full).
func start_loop(key: StringName, id: StringName, anchor: Node3D = null, volume_db: float = 0.0, fade_in_s: float = LOOP_FADE_IN_S, from_s: float = 0.0) -> void:
	if _loops.has(key) and is_instance_valid(_loops[key].player): return
	var stream := _stream_or_warn(id)
	if stream==null: return
	var player: Node
	if anchor!=null:
		var positional := AudioStreamPlayer3D.new()
		positional.unit_size = UNIT_SIZE
		positional.max_distance = MAX_DISTANCE
		anchor.add_child(positional)
		player = positional
	else:
		player = AudioStreamPlayer.new()
		add_child(player)
	player.stream = stream
	player.bus = catalogue.bus(id)
	player.volume_db = FADE_FLOOR_DB
	var length := stream.get_length()
	player.play(fmod(maxf(from_s,0.0),length) if length>0.0 else 0.0)
	var target: float = SfxCatalogue.mix(id).gain_db+volume_db
	# Tweens live on the player, so a freed anchor takes them along.
	var tween: Tween = player.create_tween()
	tween.tween_property(player,"volume_db",target,maxf(fade_in_s,0.0))
	_loops[key] = {"player": player, "id": id, "tween": tween, "started": Time.get_ticks_msec(), "fade_in": maxf(fade_in_s,0.0)}

## Shapes the running loop `key` to what it plays for (a charge rising, a
## pulse on a beat): `volume_db` over its mix gain and `pitch`. Its fade-in
## still holds: a shape early in it is reached over the rest of the fade.
func shape_loop(key: StringName, volume_db: float, pitch: float = 1.0) -> void:
	var loop: Dictionary = _loops.get(key,{})
	var player: Node = loop.get("player")
	if player==null or not is_instance_valid(player): return
	var running: Tween = loop.get("tween")
	if running!=null and running.is_valid(): running.kill()
	var target: float = SfxCatalogue.mix(StringName(loop.id)).gain_db+volume_db
	var left := float(loop.get("fade_in",0.0))-(Time.get_ticks_msec()-int(loop.get("started",0)))/1000.0
	if left>0.0:
		# Still fading in: on to the shape over the rest of the fade.
		var tween: Tween = player.create_tween()
		tween.tween_property(player,"volume_db",target,left)
		loop["tween"] = tween
	else: player.volume_db = target
	player.pitch_scale = maxf(pitch,MIN_LOOP_PITCH)

func stop_loop(key: StringName) -> void:
	var loop: Dictionary = _loops.get(key,{})
	_loops.erase(key)
	var player: Node = loop.get("player")
	if player==null or not is_instance_valid(player): return
	var running: Tween = loop.get("tween")
	if running!=null and running.is_valid(): running.kill()
	# Out of the tree (its world closed first) it goes at once.
	if not player.is_inside_tree():
		player.queue_free()
		return
	# A positional loop fades out where it stands, also when its anchor goes
	# now (a spell's crackle freed with its end): the director keeps it.
	if player is AudioStreamPlayer3D and player.get_parent()!=self: player.reparent(self)
	var tween: Tween = player.create_tween()
	tween.tween_property(player,"volume_db",FADE_FLOOR_DB,LOOP_FADE_OUT_S)
	tween.tween_callback(player.queue_free)

## Fades out every named loop (world closed, new world).
func stop_all_loops() -> void:
	for key: StringName in _loops.keys(): stop_loop(key)

func is_looping(key: StringName) -> bool:
	if not _loops.has(key): return false
	if is_instance_valid(_loops[key].player): return true
	_loops.erase(key)
	return false

func _out_of_earshot(position: Vector3) -> bool:
	if _listener_target==null or not is_instance_valid(_listener_target): return false
	return position.distance_to(_listener_target.global_position)>MAX_DISTANCE

func _stream_or_warn(id: StringName) -> AudioStream:
	var stream := catalogue.stream(id)
	if stream==null and not _warned.has(id):
		_warned[id] = true
		push_warning("AudioDirector: no sound for '%s'" % id)
	return stream

func _may_play(id: StringName) -> bool:
	var now := Time.get_ticks_msec()/1000.0
	if now-float(_last_played.get(id,-INF))<MIN_REPEAT_S: return false
	var voices: Array = _voices.get(id,[]).filter(func(p: Node) -> bool: return is_instance_valid(p) and p.playing and p.get_meta(&"sfx_id",&"")==id)
	_voices[id] = voices
	if voices.size()>=MAX_VOICES_PER_EVENT: return false
	_last_played[id] = now
	return true

func _track_voice(id: StringName, player: Node) -> void:
	player.set_meta(&"sfx_id",id)
	if not player in _voices[id]: _voices[id].append(player)

## `pitch` scales the take's frequency (a voice by its owner's size; the players are pooled, so it is set every time).
func _start(player: Node, stream: AudioStream, bus: StringName, gain_db: float, pitch: float = 1.0) -> void:
	player.stop()
	player.stream = stream
	player.bus = bus
	player.volume_db = gain_db
	player.pitch_scale = pitch
	player.play()

## Round-robin with preference for an idle player; steals the oldest otherwise.
func _take_2d() -> AudioStreamPlayer:
	for i in POOL_2D:
		var candidate := _pool_2d[(_next_2d+i)%POOL_2D]
		if not candidate.playing:
			_next_2d = (_next_2d+i+1)%POOL_2D
			return candidate
	var stolen := _pool_2d[_next_2d]
	_next_2d = (_next_2d+1)%POOL_2D
	return stolen

func _take_3d() -> AudioStreamPlayer3D:
	for i in POOL_3D:
		var candidate := _pool_3d[(_next_3d+i)%POOL_3D]
		if not candidate.playing:
			_next_3d = (_next_3d+i+1)%POOL_3D
			return candidate
	var stolen := _pool_3d[_next_3d]
	_next_3d = (_next_3d+1)%POOL_3D
	return stolen
