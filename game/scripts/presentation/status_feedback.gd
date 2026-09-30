class_name StatusFeedback
extends RefCounted
## Status effects shown on the player figure (user decision 2026-09-29: HUD
## icons + figure feedback; no screen filter): embers rise while burning, rime
## drifts while chilled, dark slag flecks at the feet in a slag puddle. The
## stagger sway lives in player.gd. Sounds (A8): an effect that starts plays
## its own sound (START_SOUNDS), else the buff or debuff cue; a buff that ends
## plays BUFF_OFF; LOOPS sound as long as their effect lasts. Effects running
## at the first update (a loaded save) start silently. Presentation only:
## reads StatusEffects.

## Seconds between bursts per effect, where on the figure (m above the feet)
## and the colours.
const FX := {
	"burn": {"preset":"embers","every":0.18,"height":0.8,"colours":[Color8(255,140,50),Color8(255,214,120),Color8(200,70,30)]},
	"chilled": {"preset":"rime","every":0.22,"height":1.3,"colours":[Color8(200,236,255),Color8(150,220,255),Color8(255,255,255)]},
	"slag": {"preset":"footstep","every":0.3,"height":0.05,"colours":[Color8(34,26,24),Color8(90,40,26)]},
}
## Bursts scatter this far around the figure's axis (m).
const SPREAD := 0.25
const START_SOUNDS := {"chilled":&"sfx_ply_chilled","stagger":&"sfx_ply_stagger","knockback":&"sfx_ply_knockback"}
const BUFF_ON := &"sfx_ply_buff_on"
const BUFF_OFF := &"sfx_ply_buff_off"
const DEBUFF_ON := &"sfx_ply_debuff_on"
## Effect id -> loop sound (the AudioDirector loop key is LOOP_PREFIX + id).
const LOOPS := {"burn":&"sfx_ply_burn_loop"}
const LOOP_PREFIX := "status_"

var _timers: Dictionary = {}
var _random := RandomNumberGenerator.new()
## Effect ids running at the last update; null before the first one.
var _running: Variant = null

func update(running: StatusEffects, figure: Node3D, pool: PixelParticles, delta: float) -> void:
	if running==null or figure==null or pool==null: return
	_sounds(running,AudioDirector.of(figure))
	for id: String in FX:
		if not running.has(id):
			_timers.erase(id)
			continue
		var left := float(_timers.get(id,0.0))-delta
		if left<=0.0:
			var fx: Dictionary = FX[id]
			var at := figure.global_position+Vector3(_random.randf_range(-SPREAD,SPREAD),float(fx.height),_random.randf_range(-SPREAD,SPREAD))
			pool.emit(str(fx.preset),at,fx.colours)
			left = float(fx.every)
		_timers[id] = left

func _sounds(running: StatusEffects, audio: AudioDirector) -> void:
	var now := {}
	for effect: Dictionary in running.effects: now[str(effect.id)] = true
	if audio!=null and _running!=null:
		for id: String in now:
			if not (_running as Dictionary).has(id): audio.play(START_SOUNDS.get(id,BUFF_ON if _buff(id) else DEBUFF_ON))
		for id: String in _running:
			if not now.has(id) and _buff(id): audio.play(BUFF_OFF)
	if audio!=null:
		for id: String in LOOPS:
			var key := StringName(LOOP_PREFIX+id)
			if now.has(id) and not audio.is_looping(key): audio.start_loop(key,LOOPS[id])
			elif not now.has(id) and audio.is_looping(key): audio.stop_loop(key)
	_running = now

## A new world: effects running at its first update start silently again.
func reset() -> void:
	_running = null
	_timers.clear()

static func _buff(id: String) -> bool:
	return bool((StatusEffects.DEFS.get(id,{}) as Dictionary).get("buff",false))
