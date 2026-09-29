class_name StatusFeedback
extends RefCounted
## Status effects shown on the player figure (user decision 2026-09-29: HUD
## icons + figure feedback; no screen filter): embers rise while burning, rime
## drifts while chilled, dark slag flecks at the feet in a slag puddle. The
## stagger sway lives in player.gd. Presentation only: reads StatusEffects.

## Seconds between bursts per effect, where on the figure (m above the feet)
## and the colours.
const FX := {
	"burn": {"preset":"embers","every":0.18,"height":0.8,"colours":[Color8(255,140,50),Color8(255,214,120),Color8(200,70,30)]},
	"chilled": {"preset":"rime","every":0.22,"height":1.3,"colours":[Color8(200,236,255),Color8(150,220,255),Color8(255,255,255)]},
	"slag": {"preset":"footstep","every":0.3,"height":0.05,"colours":[Color8(34,26,24),Color8(90,40,26)]},
}
## Bursts scatter this far around the figure's axis (m).
const SPREAD := 0.25

var _timers: Dictionary = {}
var _random := RandomNumberGenerator.new()

func update(running: StatusEffects, figure: Node3D, pool: PixelParticles, delta: float) -> void:
	if running==null or figure==null or pool==null: return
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
