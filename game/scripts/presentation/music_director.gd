class_name MusicDirector
extends Node
## Title theme playback (A8, user decision 2026-09-30). On the title screen
## the theme plays, rests briefly and plays again; inside a world it returns
## only now and then, quieter, with slow fades. Presentation only: it reads
## no world state and owns nothing that needs saving or syncing.

const TITLE_THEME := preload("res://assets/runtime/audio/music/a_chapter_of_cold_ink.mp3")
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
const FADE_OUT_S := 2.5

enum Mode { OFF, TITLE, WORLD }

var mode := Mode.OFF
var _player: AudioStreamPlayer
var _wait := 0.0
var _tween: Tween

func _ready() -> void:
	# Keeps counting while the pause menu stops the world.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.stream = TITLE_THEME
	_player.bus = AudioSettingsAdapter.BUS_MUSIC
	_player.finished.connect(_on_finished)
	add_child(_player)

func play_title() -> void:
	if mode==Mode.TITLE: return
	mode = Mode.TITLE
	# A world play in progress swells to title level instead of restarting.
	if _player.playing: _fade_to(TITLE_DB,TITLE_FADE_IN_S)
	else: _start(TITLE_DB,TITLE_FADE_IN_S)

func enter_world() -> void:
	mode = Mode.WORLD
	_fade_out()
	_wait = randf_range(WORLD_FIRST_MIN_S,WORLD_FIRST_MAX_S)

func _process(delta: float) -> void:
	if mode==Mode.OFF or _player.playing: return
	_wait -= delta
	if _wait>0.0: return
	if mode==Mode.TITLE: _start(TITLE_DB,TITLE_FADE_IN_S)
	else: _start(WORLD_DB,WORLD_FADE_IN_S)

func _on_finished() -> void:
	_wait = TITLE_REST_S if mode==Mode.TITLE else randf_range(WORLD_REST_MIN_S,WORLD_REST_MAX_S)

func _start(target_db: float, fade_s: float) -> void:
	_kill_tween()
	_player.volume_db = FADE_FLOOR_DB
	_player.play()
	_fade_to(target_db,fade_s)

func _fade_to(target_db: float, fade_s: float) -> void:
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_player,"volume_db",target_db,fade_s)

func _fade_out() -> void:
	if not _player.playing: return
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_player,"volume_db",FADE_FLOOR_DB,FADE_OUT_S)
	_tween.tween_callback(_player.stop)

func _kill_tween() -> void:
	if _tween!=null and _tween.is_valid(): _tween.kill()
