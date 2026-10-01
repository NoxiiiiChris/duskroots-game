class_name PlayerClips
extends RefCounted
## Presentation-only clip layer over the player's base locomotion (user
## 2026-09-30): turn steps between facings, start/stop and walk<->run
## transitions, the 180-degree run turn, idle variants and short gestures
## (hurt, interact, wave, knockback) plus the rift tool's channel pose and
## the clip per gait (wading, trudging, swimming). Physics, input and facing
## stay with the Player; this layer only chooses which frame the sprite
## shows while the Player is grounded and standing or moving. Every clip
## fails closed: without it the base animation simply keeps playing.

## Seconds each intermediate octant shows while the facing swings.
const TURN_STEP_SECONDS := 0.1
## Facing change (in octants) from which the turn plays; one octant snaps.
const TURN_MIN_OCTANTS := 2
## Moving turns skip every other octant, so the body never shows a long turn
## while it already travels the new way.
const TURN_OCTANTS_PER_STEP_MOVING := 2
## A sprint reversal of at least this many octants (135 degrees) plays the run turn.
const RUN_TURN_MIN_OCTANTS := 3
## Idle variants after this many standing seconds (user 2026-09-30).
const IDLE_VARIANT_MIN_SECONDS := 8.0
const IDLE_VARIANT_MAX_SECONDS := 14.0
## Physics frames a held input may stand still before the body counts as
## stopped (a reversal passes zero speed; a wall stops it for good).
const REVERSAL_FRAMES := 8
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
## A stop never restarts another stop (run -> walk -> idle while braking).
const STOPS := ["walk_stop","run_stop"]
## Locomotion clip per gait (GeneratedWorld.gait_at) and the idle in it;
## a missing clip falls back to the plain walk/idle.
const GAIT_MOVE := {"wade":"wade","stream":"wade","pond":"wade","swim":"swim","trudge":"trudge"}
const GAIT_IDLE := {"wade":"wade_idle","stream":"wade_idle","pond":"wade_idle","swim":"swim_idle"}
const STANDING_STATES := ["idle","wade_idle","swim_idle"]
## Sprite depth radius while swimming: half the prone body's length.
const SWIM_DEPTH_RADIUS := 0.9
## Overlays that play on through transitions and turns (a hit, a shove).
const HELD_OVERLAYS := ["hurt","knockback"]
## Body events of overlays as they start (Player.body_event).
const OVERLAY_EVENTS := {"run_stop":&"skid","run_turn":&"skid","idle_stretch":&"stretch","idle_shiver":&"shiver","idle_yawn":&"yawn"}
const TRANSITIONS := {"idle>walk":"walk_start","idle>run":"run_start","walk>run":"run_start",
	"run>walk":"run_to_walk","walk>idle":"walk_stop","run>idle":"run_stop"}

const AssetCatalog := preload("res://scripts/assets/asset_loader.gd")

## The owning player (player.gd has no class_name, so it stays untyped).
var player
var _character := ""
## Direction the sprite currently shows (lags the facing during a turn).
var shown_facing := ""
var _base := ""
var _overlay := ""
var _overlay_dir := ""
var _overlay_elapsed := 0.0
var _overlay_repeats := 0
var _glow: Array = []
var _turn_steps: Array[String] = []
var _turn_left := true
var _turn_index := 0
var _turn_elapsed := 0.0
# Physics frames the body has stood still under held input (see _tracked_state).
var _stalled := 0
var _afloat := false
var _idle_wait := 0.0
var _idle_due := 0.0
var _channeling := false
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

## The base state name of a directional clip ("walk_start_north-east" -> "walk_start").
static func state_of(clip: String) -> String:
	for direction: String in OctantFacing.DIRECTIONS:
		if clip.ends_with("_"+direction):
			return clip.left(clip.length()-direction.length()-1)
	return clip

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

## Drops every overlay (jumps, falls, sitting, scripted states take the sprite).
func interrupt() -> void:
	_base = ""
	_overlay = ""
	_turn_steps.clear()
	_idle_wait = 0.0
	shown_facing = player.facing
	player.glow_flare = 0.0

## The locomotion clip state for the gait under the feet.
func gait_state(gait: String, fast: bool) -> String:
	var state: String = GAIT_MOVE.get(gait,"")
	if gait=="trudge" and fast: state = "run"   # a sprint breaks through the snow
	return state if state!="" and _has(state,player.facing) else ("run" if fast else "walk")

## The standing clip state for the gait under the feet.
func idle_state(gait: String) -> String:
	var state: String = GAIT_IDLE.get(gait,"")
	return state if state!="" and _has(state,player.facing) else "idle"

## The figure's offset this frame. Swimming floats it with its anchor at the
## water surface; the swim clips carry their own underwater look, so the
## sprite's depth then reaches as far toward the camera as the prone body
## and the game's water never covers it a second time.
func update_float() -> Vector3:
	var afloat: bool = player.gait=="swim" and not is_nan(player.water_level)
	if afloat!=_afloat:
		_afloat = afloat
		player.set_depth_radius(SWIM_DEPTH_RADIUS if afloat else player.SPRITE_DEPTH_RADIUS)
	return Vector3.UP*(player.water_level-player.global_position.y) if afloat else Vector3.ZERO

## Called every physics frame while the player is grounded and standing or
## moving in its gait. Returns true when an overlay frame is shown (the
## Player then skips its base clip).
func present(state: String, delta: float) -> bool:
	_watch_push()
	var previous := _base
	var tracked := _tracked_state(previous,state)
	# Passing through a slower state: the sprite keeps its locomotion clip.
	var passing := tracked!=state
	state = tracked
	_base = state
	_follow_facing(previous,state)
	if previous!="" and previous!=state and _turn_steps.is_empty() and _overlay!="run_turn":
		var transition := _transition(previous,state)
		if _overlay in HELD_OVERLAYS or transition==_overlay or (_overlay in STOPS and transition in STOPS): pass
		elif transition!="" and _has(transition,player.facing): _start(transition,player.facing)
		elif _overlay!="": _overlay = ""
	if state=="idle" and _channeling and _overlay=="" and _has("channel",player.facing):
		_start("channel",player.facing)
	elif _overlay=="channel" and (not _channeling or state!="idle"):
		_overlay = ""
	_update_idle_timer(state,delta)
	if not _turn_steps.is_empty():
		return _show_turn(delta)
	if _overlay=="":
		player.glow_flare = 0.0
		return passing
	return _show_overlay(delta)

## The locomotion state the transitions follow. The body passes through the
## slower states while its speed eases (a sprint start crosses walk speed, a
## reversal crosses zero), which must not read as a new start or stop.
func _tracked_state(previous: String, state: String) -> String:
	var standing: bool = state in STANDING_STATES and player.move_input
	_stalled = _stalled+1 if standing else 0
	# A reversal crosses zero speed for a few frames; a wall stops the body for good.
	if standing and previous in player.LOCOMOTION_STATES and _stalled<=REVERSAL_FRAMES: return previous
	if state=="walk" and previous=="run" and player.sprinting(): return "run"
	return state

func _transition(previous: String, state: String) -> String:
	var transition: String = TRANSITIONS.get(previous+">"+state,"")
	# Released while sprinting: the body brakes through walk speed.
	if transition=="run_to_walk" and not player.move_input: return "run_stop"
	# Sprinting from a stand goes straight into the sprint start.
	if transition=="walk_start" and player.sprinting(): return "run_start"
	return transition

## A shove starts the knockback (the Player has turned to face its source).
func _watch_push() -> void:
	if not player.status.shove_began or not _has("knockback",player.facing): return
	shown_facing = player.facing
	_turn_steps.clear()
	_start("knockback",player.facing)

func _follow_facing(previous: String, state: String) -> void:
	if shown_facing=="" or previous=="":
		shown_facing = player.facing
		return
	if player.facing==shown_facing: return
	var from := _turn_steps[0] if not _turn_steps.is_empty() else shown_facing
	var octants := _octants(from,player.facing)
	shown_facing = player.facing
	_turn_steps.clear()
	if absi(octants)<TURN_MIN_OCTANTS: return
	if state=="run" and previous=="run" and absi(octants)>=RUN_TURN_MIN_OCTANTS and _has("run_turn",player.facing):
		_start("run_turn",player.facing)
		return
	if not _has("turn",player.facing): return
	# The facing list runs clockwise on screen; clockwise is a right turn.
	_turn_left = octants<0
	var stride := TURN_OCTANTS_PER_STEP_MOVING if state!="idle" else 1
	var step_sign := -1 if _turn_left else 1
	var index := OctantFacing.DIRECTIONS.find(from)
	var step := stride
	while step<absi(octants):
		_turn_steps.append(OctantFacing.DIRECTIONS[posmod(index+step_sign*step,8)])
		step += stride
	_turn_elapsed = 0.0
	_turn_index = 0
	player.glow_flare = 0.0
	# A turn replaces the gesture or variant that was showing (a hit plays on after it).
	if not _overlay in HELD_OVERLAYS: _overlay = ""

func _show_turn(delta: float) -> bool:
	_turn_elapsed += delta
	while _turn_elapsed>=TURN_STEP_SECONDS and not _turn_steps.is_empty():
		_turn_elapsed -= TURN_STEP_SECONDS
		_turn_steps.pop_front()
		_turn_index += 1
	if _turn_steps.is_empty():
		_restart_base()
		return false
	# Alternate the two steps of the turn side (head-led, catch-up).
	return _show("turn",_turn_steps[0],(0 if _turn_left else 2)+_turn_index%2)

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
			player.glow_flare = 0.0
			_restart_base()
			return false
	player.glow_flare = HAND_GLOW_FLARE if _glow.size()==2 and index>=int(_glow[0]) and index<=int(_glow[1]) else 0.0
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

## Loops continue from their first frame after an overlay (the transitions end
## on the loop's contact pose).
func _restart_base() -> void:
	var clip: String = player.directional_animation(_base)
	if player.visual.sprite_frames.has_animation(clip):
		player.visual.play(clip)
		player.visual.set_frame_and_progress(0,0.0)

func _update_idle_timer(state: String, delta: float) -> void:
	if state!="idle" or _overlay!="" or not _turn_steps.is_empty() or _channeling:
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

## Signed octant steps from one facing to another (-4..4, negative = counter-clockwise).
static func _octants(from: String, to: String) -> int:
	var delta := posmod(OctantFacing.DIRECTIONS.find(to)-OctantFacing.DIRECTIONS.find(from),8)
	return delta-8 if delta>4 else delta
