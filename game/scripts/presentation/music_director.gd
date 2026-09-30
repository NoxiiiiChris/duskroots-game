class_name MusicDirector
extends Node
## Music playback (A8, user decisions 2026-09-30). The title screen plays the
## title theme, rests briefly and plays it again. Inside a world music returns
## only now and then, quieter, and follows the time of day: morning plays
## "Sun Dappled Glade", the day "Midday at the Hollow Creek", dusk and night
## the title theme "A Chapter Of Cold Ink". Crossing dusk or dawn while a
## piece plays crossfades into the next phase's piece; morning -> day lets the
## morning piece finish. Presentation only: it reads the authority clock and
## owns nothing that needs saving or syncing.

const Clock = preload("res://scripts/gameplay/time_system.gd")

const TITLE_THEME := preload("res://assets/runtime/audio/music/a_chapter_of_cold_ink.mp3")
const MORNING_THEME := preload("res://assets/runtime/audio/music/sun_dappled_glade.mp3")
const DAY_THEME := preload("res://assets/runtime/audio/music/midday_at_the_hollow_creek.mp3")

const TITLE_DB := 0.0
## Subtle in the world: well below the title level.
const WORLD_DB := -10.0
const FADE_FLOOR_DB := -60.0
const TITLE_REST_S := 12.0
## First world play after a few minutes, then long random rests.
const WORLD_FIRST_MIN_S := 180.0
const WORLD_FIRST_MAX_S := 360.0
const WORLD_REST_MIN_S := 600.0
const WORLD_REST_MAX_S := 1200.0
const TITLE_FADE_IN_S := 2.0
const WORLD_FADE_IN_S := 8.0
const CROSSFADE_S := 8.0
const FADE_OUT_S := 2.5
## Morning ends at 10:00 (game minute); night begins with the dusk fade.
const MORNING_END_MINUTE := 600

enum Mode { OFF, TITLE, WORLD }
enum Phase { MORNING, DAY, NIGHT }

const PHASE_THEMES := {
	Phase.MORNING: MORNING_THEME,
	Phase.DAY: DAY_THEME,
	Phase.NIGHT: TITLE_THEME,
}

var mode := Mode.OFF
var phase := Phase.DAY
## Two players so a phase change can crossfade; _current is the audible one.
var _players: Array[AudioStreamPlayer] = []
var _current: AudioStreamPlayer
var _tweens := {}
var _wait := 0.0

func _ready() -> void:
	# Keeps counting while the pause menu stops the world.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = AudioSettingsAdapter.BUS_MUSIC
		player.finished.connect(_on_finished.bind(player))
		add_child(player)
		_players.append(player)
	_current = _players[0]

static func phase_for_minute(minute: int) -> Phase:
	if minute>=Clock.DAWN and minute<MORNING_END_MINUTE: return Phase.MORNING
	if minute>=MORNING_END_MINUTE and minute<Clock.NIGHT_FADE_START: return Phase.DAY
	return Phase.NIGHT

func play_title() -> void:
	if mode==Mode.TITLE: return
	mode = Mode.TITLE
	# A title theme already playing in the world swells instead of restarting.
	if _current.playing and _current.stream==TITLE_THEME: _fade(_current,TITLE_DB,TITLE_FADE_IN_S)
	else: _play(TITLE_THEME,TITLE_DB,TITLE_FADE_IN_S)

func enter_world() -> void:
	mode = Mode.WORLD
	# The fading title piece leaves _current, so nothing counts as playing.
	_fade(_current,FADE_FLOOR_DB,FADE_OUT_S,true)
	_current = _idle_player()
	_wait = randf_range(WORLD_FIRST_MIN_S,WORLD_FIRST_MAX_S)

## Called by the session with the authority clock's minute of the day.
func set_day_minute(minute: int) -> void:
	var next := phase_for_minute(minute)
	if next==phase: return
	phase = next
	# Dusk and dawn crossfade a playing piece; morning -> day lets it finish.
	if mode==Mode.WORLD and _current.playing and next!=Phase.DAY:
		_play(PHASE_THEMES[next],WORLD_DB,CROSSFADE_S)

func _process(delta: float) -> void:
	if mode==Mode.OFF or _current.playing: return
	_wait -= delta
	if _wait>0.0: return
	if mode==Mode.TITLE: _play(TITLE_THEME,TITLE_DB,TITLE_FADE_IN_S)
	else: _play(PHASE_THEMES[phase],WORLD_DB,WORLD_FADE_IN_S)

func _on_finished(player: AudioStreamPlayer) -> void:
	if player!=_current: return
	_wait = TITLE_REST_S if mode==Mode.TITLE else randf_range(WORLD_REST_MIN_S,WORLD_REST_MAX_S)

## Starts `stream` on the idle player and fades the previous one out.
func _play(stream: AudioStream, target_db: float, fade_s: float) -> void:
	var previous := _current
	_current = _idle_player()
	_current.stream = stream
	_current.volume_db = FADE_FLOOR_DB
	_current.play()
	_fade(_current,target_db,fade_s)
	_fade(previous,FADE_FLOOR_DB,fade_s,true)

func _fade(player: AudioStreamPlayer, target_db: float, fade_s: float, stop_after: bool = false) -> void:
	var running: Tween = _tweens.get(player)
	if running!=null and running.is_valid(): running.kill()
	if stop_after and not player.playing: return
	var tween := create_tween()
	tween.tween_property(player,"volume_db",target_db,fade_s)
	if stop_after: tween.tween_callback(player.stop)
	_tweens[player] = tween

## The other player, silenced first: a fade-out still running on it would
## otherwise count as playing or cut the next piece.
func _idle_player() -> AudioStreamPlayer:
	var idle := _players[1] if _current==_players[0] else _players[0]
	var running: Tween = _tweens.get(idle)
	if running!=null and running.is_valid(): running.kill()
	idle.stop()
	return idle
