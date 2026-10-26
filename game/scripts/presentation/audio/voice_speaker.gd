class_name VoiceSpeaker
extends Node3D
## A figure's syllable voice (Documentation/plan/voice-palette.md §3): plays a
## VoiceLine's syllables on the Voices bus at their times, each cut after its
## step with a short fade (the listening page's envelope), with the voice's
## soft bed under the speech where it has one (the narrator's hum). One line at
## a time: a new line or call replaces the one before. Syllables more than
## LATE_S late (a pause, a hitch) are skipped, never played in a burst. The
## local player and the narrator are heard without position; an NPC or another
## player from where it stands. It plays what it is told and reads nothing of
## the simulation. The entry for NPC barks (A7.5) and the narrator: speak().

const NODE_NAME := &"VoiceSpeaker"
const BUS := &"Voices"
## Syllables (and the bed) sounding at once.
const POLYPHONY := 12
## A syllable sounds HOLD_SHARE of its length, then fades out over DECAY_S.
const HOLD_SHARE := 0.8
const DECAY_S := 0.03
const LATE_S := 0.15
const DEFAULT_PITCH := 1.2
## The bed under a line: 0.22 of the line's level, fading in and out.
const BED_DB := -13.15
const BED_IN_S := 0.3
const BED_OUT_S := 0.6
## Silence of a faded bed.
const BED_FLOOR_DB := -60.0

var voice: StringName = &""
var pitch := DEFAULT_PITCH
var positional := false
var palette: VoicePalette
var _player: Node
var _playback: AudioStreamPlaybackPolyphonic
var _line: VoiceLine
var _start_ms := 0.0
var _next := 0
## Sounding syllables: [stream id, stop time (ms)].
var _sounding: Array[Vector2i] = []
var _bed_id := -1
var _bed_start_ms := 0.0
var _bed_end_ms := 0.0

## The voice of `actor`, made on first use (`create`), null without an actor
## or, with `create` false, when it has none.
static func of(actor: Node3D, create: bool = true) -> VoiceSpeaker:
	if actor==null or not is_instance_valid(actor): return null
	var found := actor.get_node_or_null(NodePath(NODE_NAME)) as VoiceSpeaker
	if found!=null or not create: return found
	var made := VoiceSpeaker.new()
	made.name = NODE_NAME
	actor.add_child(made)
	return made

func _init() -> void:
	palette = VoicePalette.shared()

## Speaks with `voice_id` at `voice_pitch`; `at_position` hears it from where
## it stands (an NPC, another player).
func configure(voice_id: StringName, voice_pitch: float = DEFAULT_PITCH, at_position: bool = false) -> void:
	voice = voice_id
	pitch = voice_pitch if is_finite(voice_pitch) and voice_pitch>0.0 else DEFAULT_PITCH
	if at_position!=positional and _player!=null:
		stop()
		_player.queue_free()
		_player = null
		_playback = null
	positional = at_position

## Whether its voice can speak (known to the palette).
func speaks() -> bool:
	return palette!=null and palette.has(voice)

## `text` as this voice reads it (silent typing times without a voice).
func line_for(text: String) -> VoiceLine:
	return VoiceLine.read(text,palette.count(voice) if speaks() else 0,pitch,_seed(text))

## The call of an emote on `contour` (EmoteTable.call_contour).
func call_for(emote_id: String, contour: Array) -> VoiceLine:
	return VoiceLine.call_out(contour,palette.count(voice) if speaks() else 0,pitch,_seed(emote_id))

func _seed(text: String) -> int:
	return (str(voice)+"|"+text).hash()

## Plays `line` from `start_ms` (Time.get_ticks_msec()'s clock), replacing
## what it says. Without a voice nothing sounds.
func speak(line: VoiceLine, start_ms: float) -> void:
	stop()
	if line==null or not speaks() or line.notes()==0: return
	_line = line
	_start_ms = start_ms
	_next = 0
	if palette.bed(voice)!=null and line.text!="":
		_bed_start_ms = start_ms
		_bed_end_ms = start_ms+line.seconds*1000.0

## Stops the line and the bed at once.
func stop() -> void:
	for sounding: Vector2i in _sounding: _stop(sounding.x)
	_sounding.clear()
	if _bed_id>=0: _stop(_bed_id)
	_bed_id = -1
	_bed_end_ms = 0.0
	_line = null

## Whether a line or its bed still sounds or waits.
func speaking() -> bool:
	return (_line!=null and _next<_line.notes()) or not _sounding.is_empty() or _bed_end_ms>0.0

func _process(_delta: float) -> void:
	step(float(Time.get_ticks_msec()))

## Plays what is due at `now_ms`, ends what has sounded long enough.
func step(now_ms: float) -> void:
	var kept: Array[Vector2i] = []
	for sounding: Vector2i in _sounding:
		if now_ms>=sounding.y: _stop(sounding.x)
		else: kept.append(sounding)
	_sounding = kept
	_step_bed(now_ms)
	if _line==null: return
	var syllables := palette.syllables(voice)
	while _next<_line.notes():
		var at := _start_ms+_line.starts[_next]*1000.0
		if at>now_ms: break
		var slot := _line.slots[_next]
		if now_ms-at<=LATE_S*1000.0 and slot>=0 and slot<syllables.size():
			var id := _play(syllables[slot],_line.pitches[_next],_line.levels_db[_next])
			var length := _line.lengths[_next]*HOLD_SHARE+DECAY_S
			if id>=0: _sounding.append(Vector2i(id,ceili(at+length*1000.0)))
		_next += 1

func _step_bed(now_ms: float) -> void:
	if _bed_end_ms<=0.0 or now_ms<_bed_start_ms: return
	if now_ms>=_bed_end_ms+BED_OUT_S*1000.0:
		if _bed_id>=0: _stop(_bed_id)
		_bed_id = -1
		_bed_end_ms = 0.0
		return
	var level := bed_level_db(now_ms-_bed_start_ms,_bed_end_ms-_bed_start_ms)
	if _bed_id<0: _bed_id = _play(palette.bed(voice),1.0,level)
	elif _playback!=null: _playback.set_stream_volume(_bed_id,level)

## The bed's level `since_ms` after a line of `line_ms` began: it swells in
## over BED_IN_S, holds, and fades out over BED_OUT_S after the line.
static func bed_level_db(since_ms: float, line_ms: float) -> float:
	if since_ms<0.0: return BED_FLOOR_DB
	var share := minf(since_ms/(BED_IN_S*1000.0),1.0)
	if since_ms>line_ms: share = minf(share,1.0-(since_ms-line_ms)/(BED_OUT_S*1000.0))
	if share<=0.0: return BED_FLOOR_DB
	return maxf(BED_DB+linear_to_db(share),BED_FLOOR_DB)

## Starts `stream`; the stream's id, or -1 when it cannot play now.
func _play(stream: AudioStream, scale: float, level_db: float) -> int:
	if stream==null or not _ensure_player(): return -1
	return _playback.play_stream(stream,0.0,level_db,scale,AudioServer.PLAYBACK_TYPE_DEFAULT,BUS)

func _stop(id: int) -> void:
	if _playback!=null and id>=0: _playback.stop_stream(id)

func _ensure_player() -> bool:
	if _playback!=null: return true
	if not is_inside_tree(): return false
	var polyphonic := AudioStreamPolyphonic.new()
	polyphonic.polyphony = POLYPHONY
	if positional:
		var spatial := AudioStreamPlayer3D.new()
		spatial.unit_size = AudioDirector.UNIT_SIZE
		spatial.max_distance = AudioDirector.MAX_DISTANCE
		spatial.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_player = spatial
	else:
		_player = AudioStreamPlayer.new()
	_player.name = "Voice"
	_player.set("stream",polyphonic)
	_player.set("bus",BUS)
	add_child(_player)
	_player.call("play")
	_playback = _player.call("get_stream_playback") as AudioStreamPlaybackPolyphonic
	return _playback!=null
