class_name UltHush
extends Node
## The world sounds muffled and lower while an ult's moment slows it (ults,
## Documentation/plan/ults.md; user 2026-10-20: "Welt dumpf, Ult klar"):
## the world's buses (WORLD_BUSES) get a low-pass, a slight pitch drop and a
## few dB less (effects of their own on them, never their volume, which is
## the player's setting), gliding in and out in real time; the ult's own
## sounds while it hushes play on CLEAR_BUS, made at runtime beside them at
## the effects' volume, so they stay clear. By owner (a cast's id) like the tempo and the bands; a
## hush nobody ends goes after MAX_S; the effects are taken off the buses
## when it is over, so the mix is untouched outside a moment. This device's
## sound only, presentation only.

const NODE_NAME := "UltHush"
## The buses the world sounds on and the one an ult's own sounds stay clear on.
const WORLD_BUSES: Array[StringName] = [&"SFX",&"Ambience"]
const CLEAR_BUS := &"UltClear"
## The volume the clear bus follows (the player's effects volume).
const CLEAR_FOLLOWS := &"SFX"
## At its deepest: the low-pass's cutoff (Hz), the pitch, the volume taken
## (dB); the cutoff where it is open (Hz), how fast it comes and goes (share
## of the way a second, real time: it lets go with the release's snap of
## time, within about a tenth of a second), the longest it stays (real s).
const CUTOFF_HZ := 900.0
const OPEN_HZ := 20000.0
const PITCH := 0.92
const QUIETER_DB := -3.0
const IN_RATE := 4.0
const OUT_RATE := 8.0
const MAX_S := 8.0

var _owner := -1
var _goal := 0.0
var _depth := 0.0
var _until_ms := 0
var _last_ms := 0
## bus index -> [low-pass, pitch shift, amplify] while they are on it.
var _effects: Dictionary = {}

## The hush of `node`'s tree (made under its root when `make`).
static func of(node: Node, make: bool = true) -> UltHush:
	if node==null or not node.is_inside_tree(): return null
	var root := node.get_tree().root
	var found := root.get_node_or_null(NODE_NAME) as UltHush
	if found==null and make:
		found = UltHush.new()
		found.name = NODE_NAME
		root.add_child(found)
	return found

## The bus an ult's own sound plays on now in `node`'s tree: the clear one
## while a hush lasts, else none (its catalogue's).
static func bus_now(node: Node) -> StringName:
	if node==null or not node.is_inside_tree(): return &""
	var hush := node.get_tree().root.get_node_or_null(NODE_NAME) as UltHush
	return CLEAR_BUS if hush!=null and (hush._goal>0.0 or hush._depth>0.0) else &""

## The bus an ult's own sounds stay clear on (made beside the others on first use).
static func clear_bus() -> StringName:
	if AudioServer.get_bus_index(CLEAR_BUS)<0:
		AudioServer.add_bus()
		var index := AudioServer.bus_count-1
		AudioServer.set_bus_name(index,CLEAR_BUS)
		AudioServer.set_bus_send(index,&"Master")
	return CLEAR_BUS

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## `owner`'s moment muffles the world.
func hush(owner: int) -> void:
	_owner = owner
	_goal = 1.0
	_until_ms = Time.get_ticks_msec()+int(MAX_S*1000.0)
	_last_ms = Time.get_ticks_msec()
	clear_bus()
	_follow_volume()

## `owner`'s slow motion is over: the world sounds as it was (another owner's stays).
func release(owner: int) -> void:
	if owner==_owner: _goal = 0.0

## How deep the hush is now (0 none .. 1 deepest).
func depth() -> float:
	return _depth

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var step := float(now-_last_ms)/1000.0 if _last_ms>0 else 0.0
	_last_ms = now
	if _goal>0.0 and now>=_until_ms: _goal = 0.0
	if is_equal_approx(_depth,_goal) and _depth<=0.0: return
	_depth = move_toward(_depth,_goal,(IN_RATE if _goal>_depth else OUT_RATE)*step)
	_follow_volume()
	if _depth<=0.0:
		_take_off()
		return
	for name: StringName in WORLD_BUSES:
		var bus := AudioServer.get_bus_index(name)
		if bus<0: continue
		if not _effects.has(bus): _put_on(bus)
		var on: Array = _effects[bus]
		(on[0] as AudioEffectLowPassFilter).cutoff_hz = lerpf(OPEN_HZ,CUTOFF_HZ,_depth)
		(on[1] as AudioEffectPitchShift).pitch_scale = lerpf(1.0,PITCH,_depth)
		(on[2] as AudioEffectAmplify).volume_db = QUIETER_DB*_depth

func _exit_tree() -> void:
	_take_off()

func _put_on(bus: int) -> void:
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = OPEN_HZ
	var on: Array[AudioEffect] = [low,AudioEffectPitchShift.new(),AudioEffectAmplify.new()]
	for effect: AudioEffect in on: AudioServer.add_bus_effect(bus,effect)
	_effects[bus] = on

## The effects come off the buses they were put on (found by themselves:
## another effect added meanwhile keeps its place).
func _take_off() -> void:
	for bus: int in _effects.keys():
		for effect: AudioEffect in _effects[bus]:
			for index in range(AudioServer.get_bus_effect_count(bus)-1,-1,-1):
				if AudioServer.get_bus_effect(bus,index)==effect:
					AudioServer.remove_bus_effect(bus,index)
					break
	_effects.clear()

## The clear bus plays at the player's effects volume (its setting's bus).
func _follow_volume() -> void:
	var clear := AudioServer.get_bus_index(CLEAR_BUS)
	var follows := AudioServer.get_bus_index(CLEAR_FOLLOWS)
	if clear>=0 and follows>=0: AudioServer.set_bus_volume_db(clear,AudioServer.get_bus_volume_db(follows))
