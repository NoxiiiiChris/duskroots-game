class_name ProjectileLaunch
extends RefCounted
## One throw as its thrower resolved it (creature-architecture.md 7.3): the
## mind keeps where it samples its target and rolls its draws; this carries
## what came of it to the one throw path (Flinging), which finds the ground
## and makes and launches each projectile from its spec. Serialisable values
## only, apart from `thrower` (bound locally, never sent).

## The projectile spec (game/data/projectiles/<id>.json).
var spec_id := ""
## Who throws (its blow's source; may be gone by the time it lands).
var thrower: Node3D
var from := Vector3.ZERO
## Where each projectile is aimed (one per projectile, in throw order).
var targets: Array[Vector3] = []
## Its blow on the player it meets, and the status effects of that blow.
var amount := 0.0
var status: Array = []
## The blow's name (the thrower's archetype) and the look's size.
var blow_name := ""
var size := 1.0
## The element its blow carries and the tint it wears, where its spec takes
## them from its thrower ("": none).
var element := ""
var tint := Color.WHITE
## Each projectile's form: the target's index (a spec with several forms).
var form_by_index := true
## A flight under gravity's own values (a spell's bolt): the point aimed at,
## its heading on the ground plane (its way when the aim gives none), range,
## speed, gravity (m/s²), hit reach and height, the push of its blow, how
## much less each creature it pierces takes than the one before, and where it
## meets the ground how often it hops on and how far it then rolls.
var aim := Vector3.ZERO
var heading := Vector3.ZERO
var range_m := 0.0
var speed := 0.0
var gravity := 0.0
var hit_reach := 0.0
var hit_height := 0.0
var push := 0.0
var pierce_falloff := 0.0
var bounces := 0
var roll_m := 0.0
## A ground flight's height above the ground where it is let go (m; an
## Elemental's hand); `from` is the ground point under it.
var height := 0.0

static func make(of_spec: String, by: Node3D, at: Vector3, aimed: Array[Vector3], blow: float, effects: Array, as_name: String, scale: float) -> ProjectileLaunch:
	var launch := ProjectileLaunch.new()
	launch.spec_id = of_spec
	launch.thrower = by
	launch.from = at
	launch.targets = aimed
	launch.amount = blow
	launch.status = effects
	launch.blow_name = as_name
	launch.size = scale
	return launch
