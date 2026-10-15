class_name RiftToolFight
extends RefCounted
## The rift tool's fight mode (split out of RiftTool, 2026-10-02): a slash
## spends rift energy, the body strikes (user 2026-09-30) and the element
## slash leaves the hand as a blow (WorldImpacts, the rule of every ability).

const SLASHES_PER_POOL := 80.0
const COOLDOWN := 0.35
## The slash as a blow: its reach beyond a body's edge (user 2026-09-29: the
## old 2.4 m centre reach against the old 0.46 m body), its arc, the distance
## inside which it hits in any direction, its damage, the knockback it gives
## (m/s) and how the world answers it (Footfalls weight).
const REACH := 1.94
const ARC_COS := 0.34
const NEAR := 0.4
const DAMAGE := 22.0
const PUSH := 4.5
const WEIGHT := 1.0
## The slash leaves the hand this high above the feet (m).
const HAND_M := 0.55

var tool: RiftTool
var _cooldown := 0.0

func tick(delta: float) -> void:
	_cooldown = maxf(0.0,_cooldown-delta)

## The next slash may follow at once (captures).
func rearm() -> void:
	_cooldown = 0.0

## Seconds until the next slash may follow (the wheel shows them).
func cooldown_left() -> float:
	return _cooldown

## Rift energy one slash costs out of a pool of `energy_max`.
static func slash_cost(energy_max: float) -> float:
	return energy_max/SLASHES_PER_POOL

## True while the player's pool holds a slash (the wheel dims the attack
## otherwise); a player without vitals cannot strike.
func can_afford() -> bool:
	var vitals: PlayerVitalsState = tool.app.session.world.player_vitals(tool.actor())
	return vitals!=null and vitals.rift_energy>=slash_cost(vitals.rift_energy_max)

func slash() -> void:
	var app: Node = tool.app
	# A staggered player cannot strike (user 2026-09-29); a strike still in its
	# wind-up/contact holds the next one (no double slash).
	if _cooldown>0.0 or app.player.status.staggered or app.player.strike.locked(): return
	var vitals: PlayerVitalsState = app.session.world.player_vitals(tool.actor())
	if vitals==null or not app.session.world.spend_rift_energy(tool.actor(),slash_cost(vitals.rift_energy_max)):
		tool.say(DuskrootLocale.t("TOOL_NO_ENERGY"))
		if app.audio!=null: app.audio.play(&"sfx_rift_energy_empty")
		return
	var toward: Vector3 = tool.target_point-app.player.global_position
	toward.y = 0.0
	if toward.length_squared()<0.01: toward = Vector3(1,0,0)
	_cooldown = COOLDOWN
	# The slash leaves the hand in the strike's contact frame. Without a
	# strike (mid-air, no clip) it fires now.
	if not app.player.start_strike(toward,_release.bind(toward)):
		_release("",toward)

## The element slash and its hit. A forehand of the right hand sweeps from the
## body's right to its left, the left hand's the other way.
func _release(hand: String, toward: Vector3) -> void:
	var app: Node = tool.app
	var feet: Vector3 = app.player.global_position
	var slash := RiftFx.make_slash(tool.element,feet+Vector3.UP*HAND_M,toward,-1.0 if hand=="right" else 1.0)
	slash.top_level = true
	tool.world.add_child(slash)
	# It hits every creature in reach with the player's element (an animal is
	# hurt but never defeated, a tamed companion is spared: EnduringVitals).
	var impacts := WorldImpacts.dealing(tool)
	var record: Entity = app.session.world.player_entity(tool.actor())
	var hits := 0
	if impacts!=null:
		hits = (impacts.strike({"at":feet,"reach":REACH,"forward":toward,"arc_cos":ARC_COS,"near":NEAR,
			"damage":DAMAGE,"element":record.primary_element if record!=null else "","push":PUSH,
			"source":app.player,"player":false,"weight":WEIGHT,"ground":true}).hit as Array).size()
	if app.audio!=null:
		app.audio.play(&"sfx_act_punch_swing",feet)
		if hits>0: app.audio.play(&"sfx_act_punch_hit_body",feet+toward.normalized()*REACH*0.5)
