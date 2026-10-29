class_name CaveReverb
extends Node
## The cave's room on the world's effects (A4.8 phase end, user 2026-10-29:
## in a cave steps and actions get a reverb): a reverb effect of its own on
## the SFX bus, never its volume (the player's setting), its wet share
## gliding with `goal` (0 open air .. 1 deep in a cave). It is taken off the
## bus when it has died away, so the mix is untouched outside a cave (the
## pattern of UltHush). This device's sound only, presentation only.

const BUS := &"SFX"
## The room: size, damping, how much of the dry sound stays, the wet share at
## its fullest, and how fast it comes and goes (share of the way a second).
const ROOM_SIZE := 0.7
const DAMPING := 0.55
const DRY := 1.0
const WET := 0.32
const RATE := 0.6

var goal := 0.0
var _depth := 0.0
var _effect: AudioEffectReverb = null
var _bus := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## How deep the room is now (0 none .. 1 full).
func depth() -> float:
	return _depth

func _process(delta: float) -> void:
	if is_equal_approx(_depth,goal) and _depth<=0.0: return
	_depth = move_toward(_depth,clampf(goal,0.0,1.0),RATE*delta)
	if _depth<=0.0:
		_take_off()
		return
	if _effect==null: _put_on()
	if _effect!=null: _effect.wet = WET*_depth

func _exit_tree() -> void:
	_take_off()

func _put_on() -> void:
	_bus = AudioServer.get_bus_index(BUS)
	if _bus<0: return
	_effect = AudioEffectReverb.new()
	_effect.room_size = ROOM_SIZE
	_effect.damping = DAMPING
	_effect.dry = DRY
	_effect.wet = 0.0
	AudioServer.add_bus_effect(_bus,_effect)

## The effect comes off its bus (found by itself: another effect added
## meanwhile keeps its place).
func _take_off() -> void:
	if _effect==null or _bus<0: return
	for index in range(AudioServer.get_bus_effect_count(_bus)-1,-1,-1):
		if AudioServer.get_bus_effect(_bus,index)==_effect:
			AudioServer.remove_bus_effect(_bus,index)
			break
	_effect = null
