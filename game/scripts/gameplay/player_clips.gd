class_name PlayerClips
extends RefCounted
## Presentation-only overlays over the player's stance and gait (user
## 2026-09-30): idle variants and short gestures (hurt, interact, wave,
## knockback), the rift tool's channel pose, and which state shows the gait
## under the feet (wading, trudging, swimming). Walking itself (the gaits,
## their starts and stops, the turns) is PlayerStride's. Physics, input and
## facing stay with the Player; this layer only chooses which frame the
## sprite shows while the Player is grounded and standing or moving. Every
## clip fails closed: without it the base animation simply keeps playing.

## Idle variants after this many standing seconds (user 2026-09-30).
const IDLE_VARIANT_MIN_SECONDS := 8.0
const IDLE_VARIANT_MAX_SECONDS := 14.0
## Chance that a fitting context variant (cold, heat, rain) wins over the general ones.
const CONTEXT_VARIANT_CHANCE := 0.7
## Night factor from which the evening variants and the cold apply.
const NIGHT_FROM := 0.5
## The shiver loop repeats this often.
const SHIVER_REPEATS := 3
## Energy-line flare while the rift hand is looked at (idle_hand "glow" phase).
const HAND_GLOW_FLARE := 1.0
const GENERAL_VARIANTS := ["idle_look","idle_stretch","idle_hand"]
## Gestures that play only while standing; hurt plays in motion too.
const STANDING_GESTURES := ["interact","wave"]
## The state that shows each gait of the ground (GeneratedWorld.gait_at) and
## the idle in it; a missing idle clip falls back to the plain idle.
const GAIT_MOVE := {"wade":"wade","stream":"wade","pond":"wade","swim":"swim","trudge":"trudge"}
const GAIT_IDLE := {"wade":"wade_idle","stream":"wade_idle","pond":"wade_idle","swim":"swim_idle"}
const STANDING_STATES := ["idle","wade_idle","swim_idle"]
## The states in which the rift tool's channel pose shows (standing, or turning on the spot).
const CHANNEL_STATES := ["idle",PlayerStride.TURNING]
## Sprite depth radius while swimming: half the prone body's length.
const SWIM_DEPTH_RADIUS := 0.9
## Overlays that play on when the figure sets out or stops (a hit, a shove).
const HELD_OVERLAYS := ["hurt","knockback"]
## Body events of overlays as they start (Player.body_event).
const OVERLAY_EVENTS := {"idle_stretch":&"stretch","idle_shiver":&"shiver","idle_yawn":&"yawn"}

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""
var _base := ""
var _overlay := ""
var _overlay_dir := ""
var _overlay_elapsed := 0.0
var _overlay_repeats := 0
var _glow: Array = []
var _afloat := false
var _idle_wait := 0.0
var _idle_due := 0.0
var _channeling := false
# A gesture that waits for the figure's own poses (play_gesture_after).
var _due := ""
var _rng := RandomNumberGenerator.new()
# Surroundings (set by the session each frame).
var _biome := ""
var _night := 0.0
var _weather := ""
var _sheltered := false

func _init(owner: CharacterBody3D, character: String) -> void:
	player = owner
	_character = character
	_rng.randomize()
	_idle_due = _next_idle_due()

func set_surroundings(biome: String, night: float, weather: String, sheltered: bool) -> void:
	_biome = biome
	_night = night
	_weather = weather
	_sheltered = sheltered

func set_channeling(active: bool) -> void:
	_channeling = active

## One-shot gesture; false when it cannot show (missing clip, moving for standing gestures).
func play_gesture(clip: String) -> bool:
	if _base=="" or (clip in STANDING_GESTURES and _base!="idle") or not _has(clip,player.facing):
		return false
	_start(clip,player.facing)
	return true

## A gesture that plays now or, while a landing or a hop owns the sprite,
## as soon as the figure's own poses are back.
func play_gesture_after(clip: String) -> void:
	_due = "" if play_gesture(clip) else clip

## Drops every overlay and the stride (jumps, falls, sitting, scripted states take the sprite).
func interrupt() -> void:
	_base = ""
	_overlay = ""
	_idle_wait = 0.0
	player.glow.flare = 0.0
	player.stride.rest()

## The state that shows the gait under the feet.
func gait_state(gait: String, fast: bool) -> String:
	var state: String = GAIT_MOVE.get(gait,"")
	if gait=="trudge" and fast: state = "run"   # a sprint breaks through the snow
	return state if state!="" else ("run" if fast else "walk")

## The standing clip state for the gait under the feet.
func idle_state(gait: String) -> String:
	var state: String = GAIT_IDLE.get(gait,"")
	return state if state!="" and _has(state,player.facing) else "idle"

## The figure's offset this frame. Swimming floats it with its anchor at the
## water surface; the swim clips carry their own underwater look, so the
## sprite's depth then reaches as far toward the camera as the prone body
## and the game's water never covers it a second time; their baked
## waterline then foams and laps (W0, PlayerFigure.set_afloat).
func update_float() -> Vector3:
	var afloat: bool = player.gait=="swim" and not is_nan(player.water_level)
	if afloat!=_afloat:
		_afloat = afloat
		player.figure.set_depth_radius(SWIM_DEPTH_RADIUS if afloat else player.SPRITE_DEPTH_RADIUS)
		player.figure.set_afloat(afloat)
	return Vector3.UP*(player.water_level-player.global_position.y) if afloat else Vector3.ZERO

## Called every physics frame while the player is grounded and standing or
## walking: `state` is the standing state, or the state PlayerStride shows.
## Returns true when an overlay frame is shown (it then covers the stance or
## the gait's pose).
func present(state: String, delta: float) -> bool:
	_watch_push()
	var previous := _base
	_base = state
	if _due!="": play_gesture_after(_due)
	# The channel pose follows the aim at once: it covers the figure's turn on the spot under it.
	var channels := _channeling and state in CHANNEL_STATES
	# Setting out or stopping ends a gesture or variant (a hit plays on).
	if previous!="" and previous!=state and not _overlay in HELD_OVERLAYS and not (_overlay=="channel" and channels): _overlay = ""
	if channels and (_overlay=="" or (_overlay=="channel" and _overlay_dir!=player.facing)) and _has("channel",player.facing):
		_start("channel",player.facing)
	elif _overlay=="channel" and not channels:
		_overlay = ""
	_update_idle_timer(state,delta)
	if _overlay=="":
		player.glow.flare = 0.0
		return false
	return _show_overlay(delta)

## A shove starts the knockback (the Player has turned to face its source).
func _watch_push() -> void:
	if not player.status.shove_began or not _has("knockback",player.facing): return
	_start("knockback",player.facing)

func _show_overlay(delta: float) -> bool:
	_overlay_elapsed += delta
	var clip := _overlay+"_"+_overlay_dir
	var frames: int = player.visual.sprite_frames.get_frame_count(clip)
	var index := 0
	var remaining := _overlay_elapsed
	while index<frames and remaining>=player.clip_frame_seconds(clip,index):
		remaining -= player.clip_frame_seconds(clip,index)
		index += 1
	if index>=frames:
		if player.visual.sprite_frames.get_animation_loop(clip) and (_overlay=="channel" or _overlay_repeats>1):
			_overlay_repeats = maxi(1,_overlay_repeats-1)
			_overlay_elapsed = remaining
			index = 0
		else:
			_overlay = ""
			player.glow.flare = 0.0
			_restart_base()
			return false
	player.glow.flare = HAND_GLOW_FLARE if _glow.size()==2 and index>=int(_glow[0]) and index<=int(_glow[1]) else 0.0
	return _show(_overlay,_overlay_dir,index)

func _show(state: String, direction: String, frame: int) -> bool:
	var clip := state+"_"+direction
	if player.visual.animation!=clip:
		player.visual.animation = clip
	player.visual.speed_scale = 1.0
	player.visual.pause()
	player.visual.set_frame_and_progress(frame,0.0)
	return true

func _start(clip: String, direction: String) -> void:
	_overlay = clip
	_overlay_dir = direction
	_overlay_elapsed = 0.0
	_overlay_repeats = SHIVER_REPEATS if clip=="idle_shiver" else 1
	_glow = AssetCatalog.clip_phases("characters",_character,clip).get("glow",[])
	_idle_wait = 0.0
	if OVERLAY_EVENTS.has(clip): player.body_event.emit(OVERLAY_EVENTS[clip])

## A standing loop continues from its first frame after an overlay (a gait's
## pose is PlayerStride's).
func _restart_base() -> void:
	if not _base in STANDING_STATES: return
	var clip: String = player.directional_animation(_base)
	if player.visual.sprite_frames.has_animation(clip):
		player.visual.play(clip)
		player.visual.set_frame_and_progress(0,0.0)

func _update_idle_timer(state: String, delta: float) -> void:
	if state!="idle" or _overlay!="" or _channeling:
		if state!="idle": _idle_wait = 0.0
		return
	_idle_wait += delta
	if _idle_wait<_idle_due: return
	_idle_wait = 0.0
	_idle_due = _next_idle_due()
	var variant := _pick_variant()
	if variant!="" and _has(variant,player.facing): _start(variant,player.facing)

func _pick_variant() -> String:
	var context := _context_variant()
	if context!="" and _rng.randf()<CONTEXT_VARIANT_CHANCE: return context
	var variant: String = GENERAL_VARIANTS[_rng.randi_range(0,GENERAL_VARIANTS.size()-1)]
	# Evenings and nights yawn instead of stretching.
	return "idle_yawn" if variant=="idle_stretch" and _night>=NIGHT_FROM else variant

func _context_variant() -> String:
	if _sheltered: return ""
	if _weather=="rain": return "idle_shake"
	if _biome=="snow" or _night>=NIGHT_FROM: return "idle_shiver"
	if _biome=="desert": return "idle_wipe"
	return ""

func _next_idle_due() -> float:
	return _rng.randf_range(IDLE_VARIANT_MIN_SECONDS,IDLE_VARIANT_MAX_SECONDS)

func _has(state: String, direction: String) -> bool:
	return player.visual!=null and player.visual.sprite_frames!=null and player.visual.sprite_frames.has_animation(state+"_"+direction)
