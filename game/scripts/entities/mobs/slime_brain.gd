class_name SlimeBrain
extends Node
## Hostile Slime behaviour (M6 reference). Owns decisions only; SlimeMotion
## stays the presentation/motion adapter and damage goes through the director.
## It wanders and comes home in its calm hop, chases in its chain of hops,
## turns to its foe with a hop before it lunges, and spits from a distance.

signal defeated(brain: SlimeBrain)

enum State { IDLE, WANDER, CHASE, RETURN, DEAD }
## Size classes; scale (sprite and body): 0.5 / 0.7 / 1.0 m tall beside the
## player (user 2026-09-29).
const SIZES := {"small":{"scale":0.74,"health":0.7,"reach":0.85},"normal":{"scale":1.0,"health":1.0,"reach":1.0},"large":{"scale":1.45,"health":1.6,"reach":1.2}}
const SENSE_RADIUS := 7.0
const FORGET_RADIUS := 11.0
const LEASH_RADIUS := 14.0
const ATTACK_RANGE := 2.4
const ATTACK_COOLDOWN := 1.4
const CORPSE_SECONDS := 2.2
## A hit slime flashes this long (s).
const HURT_FLASH_S := 0.12
const BASE_HEALTH := 60.0
const CONTACT_DAMAGE := 12.0
## Its lunge throws whoever it touches back at this speed (m/s, times its reach).
const CONTACT_PUSH := 3.0
## A lunge's lane: another creature inside this arc (cosine) round the way to
## the target, or within LANE_NEAR body radii of the slime in any direction,
## stands in it.
const LANE_ARC_COS := 0.94
const LANE_NEAR := 2.0
## A wander's goal is reached this close to it (m): a hop is 0.76 m along one
## of eight ways, so it seldom lands on the spot itself.
const WANDER_ARRIVE := 0.5
## The lunge's looks (SlimeMotion.LUNGES) and the roll below which each is
## taken: the plain lunge half the time, the flat thrust and the high arc a
## quarter each.
const LUNGE_LOOKS := {"attack":0.5,"attack_low":0.75,"attack_high":1.0}
## The gel spit, its second attack (user 2026-10-09; test values): chasing,
## from this far (m, times its reach) it stops and spits a lump (GelLump) at
## the spot its foe stands on; damage (times its reach), seconds until the
## next, and the wait before the first of a chase.
const SPIT_NEAR := 4.0
const SPIT_FAR := 7.0
const SPIT_DAMAGE := 6.0
const SPIT_COOLDOWN := 5.0
const SPIT_FIRST := Vector2(1.0,3.0)
## What an element's Slime does beside its look (user 2026-10-09: light
## effects, test values). Frost: its touch and its spit chill (the share of
## the pace taken, seconds). Flame: its lunge leaves embers where it lands (a
## small SlagPuddle: reach in m times its size, seconds, share of the slag's
## burn). The puddle form (water) runs flat under this share of the player's
## blows on the ground and takes nothing from them.
const CHILL_SLOW := 0.35
const CHILL_SECONDS := 1.0
const EMBER_REACH := 0.5
const EMBER_SECONDS := 2.0
const EMBER_BURN_SHARE := 0.6
const DUCK_FORM := "puddle"
const DUCK_CHANCE := 0.35
## In a pause it shows an idle variant this often, after this many seconds (from, to).
const VARIANT_CHANCE := 0.6
const VARIANT_AFTER := Vector2(0.3,1.0)

var entity: Entity
var size_class := "normal"
var motion: SlimeMotion
var target: Node3D
var home := Vector3.ZERO
var state := State.IDLE
var timer := 0.0
var cooldown := 0.0
var spit_cooldown := 0.0
## Seconds until an idle variant shows in this pause (negative: none), and which.
var variant_in := -1.0
var variant := ""
var wander_to := Vector3.ZERO
var flash := 0.0
## Its ground, steps, water and lava (the rule of every mob): it keeps out of
## lava and burns in it, a flame slime less (the player's rule).
var contact: ActorContact
## Where the body stood after the last footing pass (guards its next move).
var footing := Vector3.INF
## Its lunge waits while another creature stands in its lane (BlowHold).
var hold := BlowHold.new()
var rng_state := 0
## (point) -> bool: ground the slime avoids (A4: rift-core plots). It never
## chases into it, turns back at its edge and does not wander there.
var avoid := func(_point: Vector3) -> bool: return false

func configure(slime: SlimeMotion, record: Entity, size: String, player: Node3D, ground: Callable, seed_value: int) -> void:
	motion = slime
	entity = record
	size_class = size if SIZES.has(size) else "normal"
	target = player
	home = slime.global_position
	rng_state = seed_value
	motion.set_element(entity.primary_element)
	motion.set_body_scale(float(SIZES[size_class].scale))
	motion.lunge_scale = reach()
	contact = ActorContact.new(motion,motion.body_radius,ground)
	motion.hit_handler = take_hit
	Footfalls.follow(motion,contact,motion.footfall_weight())
	contact.touched_down.connect(_on_touched_down)
	motion.play_spawn()
	motion.contact_targets = [player] as Array[Node3D]
	timer = 1.0+_roll()*2.0

func reach() -> float:
	return float(SIZES[size_class].reach)

func _roll() -> float:
	# xorshift keeps wander decisions local and reproducible per spawn.
	rng_state ^= rng_state<<13
	rng_state ^= rng_state>>7
	rng_state ^= rng_state<<17
	return float(absi(rng_state)%10000)/10000.0

## A blow met it (WorldImpacts): thrown back at `push` (m/s), hurt by
## `amount`; a slime that lives through its target's blow gives chase.
## Returns the damage dealt.
func take_hit(amount: float, from: Vector3, element: String = "", push: float = 0.0, attacker: Node = null) -> float:
	if state==State.DEAD: return 0.0
	# The puddle form runs flat under some of the player's blows.
	if amount>0.0 and attacker!=null and attacker==target and motion.form.id()==DUCK_FORM and _roll()<DUCK_CHANCE and motion.duck():
		if state!=State.CHASE: _give_chase()
		return 0.0
	contact.knock(from,push)
	if amount<=0.0: return 0.0
	flash = HURT_FLASH_S
	motion.play_hurt()
	if entity.damage(amount,element): _die()
	elif state!=State.CHASE and is_instance_valid(target) and (attacker==null or attacker==target):
		_give_chase()
	return amount

## What its touch and its spit do beside their damage (StatusEffects entries).
func touch_effects() -> Array:
	return [{"id":"chilled","duration":CHILL_SECONDS,"magnitude":CHILL_SLOW}] if entity.primary_element=="frost" else []

## Whether its lunge leaves embers where it lands.
func leaves_embers() -> bool:
	return entity.primary_element=="flame"

## The lane of a lunge along `to_target` (a WorldImpacts area).
func _lane(to_target: Vector3) -> Dictionary:
	return WorldImpacts.area(motion,to_target.length(),to_target,LANE_ARC_COS,motion.body_radius*LANE_NEAR)

func _die() -> void:
	state = State.DEAD
	contact.leave()
	timer = CORPSE_SECONDS
	motion.request_walk(Vector3.ZERO)
	motion.kill()

## Lava burns it like the player: DuskrootWorld.LAVA_DPS, a flame slime
## FLAME_LAVA_FACTOR of it.
func _burn(delta: float) -> void:
	var factor := DuskrootWorld.FLAME_LAVA_FACTOR if entity.primary_element=="flame" else 1.0
	if entity.damage(DuskrootWorld.LAVA_DPS*factor*delta,"flame",true): _die()

## A fall hurts it like the player (FallDamage; user 2026-10-01: a shove
## knocks a mob over a cliff's edge): a hit by nobody.
func _on_touched_down(drop: float, hopped: bool) -> void:
	if not hopped: take_hit(FallDamage.points(WorldRoot.of(motion),motion.global_position,drop,entity.health_max),motion.global_position,"",0.0,motion)

## Hops along `direction` in `gait`, but not into lava: it must see it as far
## ahead as its hop still carries it (along the way it is hopping).
func _walk(direction: Vector3, gait: String = SlimeMotion.GAIT_CALM) -> void:
	var heading := motion.walker.heading()
	var ahead := heading if not heading.is_zero_approx() else direction
	motion.request_walk(Vector3.ZERO if contact.lava_ahead(ahead,motion.stop_reach(gait)) else direction,gait)

func _give_chase() -> void:
	state = State.CHASE
	spit_cooldown = maxf(spit_cooldown,lerpf(SPIT_FIRST.x,SPIT_FIRST.y,_roll()))

## A pause begins: `seconds` of standing, perhaps with an idle variant.
func _pause(seconds: float) -> void:
	state = State.IDLE
	timer = seconds
	variant_in = lerpf(VARIANT_AFTER.x,VARIANT_AFTER.y,_roll()) if _roll()<VARIANT_CHANCE else -1.0
	variant = SlimeMotion.IDLE_VARIANTS[mini(int(_roll()*SlimeMotion.IDLE_VARIANTS.size()),SlimeMotion.IDLE_VARIANTS.size()-1)]

## The look of the next lunge.
func _lunge_look() -> String:
	var roll := _roll()
	for look: String in LUNGE_LOOKS:
		if roll<float(LUNGE_LOOKS[look]): return look
	return SlimeMotion.LUNGES[0]

func _physics_process(delta: float) -> void:
	if motion==null: return
	if footing.is_finite(): contact.guard(footing)
	# The slime hops by its own clips; a drop it falls, a small step it eases.
	contact.settle(delta,Vector3.ZERO,false)
	motion.ground_lift = contact.lift()
	motion.pace = contact.pace()
	footing = motion.global_position
	if state!=State.DEAD and contact.in_lava(): _burn(delta)
	flash = maxf(0.0,flash-delta)
	motion.flash = 1.0 if flash>0.0 else 0.0
	# The lunge's pause counts from where it begins (it may turn to its foe first).
	if motion.pending in SlimeMotion.LUNGES: cooldown = ATTACK_COOLDOWN
	cooldown = maxf(0.0,cooldown-delta)
	spit_cooldown = maxf(0.0,spit_cooldown-delta)
	timer -= delta
	if motion.busy() and state!=State.DEAD:
		motion.request_walk(Vector3.ZERO)
		return
	match state:
		State.DEAD:
			if timer<=0.0:
				defeated.emit(self)
				motion.queue_free()
		State.IDLE:
			motion.request_walk(Vector3.ZERO)
			motion.look_toward(Vector3.ZERO)
			if variant_in>=0.0:
				# It shows once the slime stands (its last hop may still run out).
				variant_in = maxf(0.0,variant_in-delta)
				if variant_in<=0.0 and motion.play_variant(variant): variant_in = -1.0
			if _sees_target(): _give_chase()
			elif timer<=0.0:
				var angle := _roll()*TAU
				wander_to = home+Vector3(cos(angle),0,sin(angle))*(1.0+_roll()*3.5)
				state = State.WANDER
				timer = 4.0
		State.WANDER:
			if _sees_target():
				_give_chase()
			elif _flat_distance(wander_to)<WANDER_ARRIVE or timer<=0.0 or avoid.call(wander_to):
				_pause(1.5+_roll()*2.5)
			else:
				_walk(wander_to-motion.global_position)
		State.CHASE:
			var to_target := target.global_position-motion.global_position if is_instance_valid(target) else Vector3.ZERO
			to_target.y = 0.0
			var ahead := motion.global_position+to_target.normalized()*0.6 if to_target.length()>0.01 else motion.global_position
			if not is_instance_valid(target) or to_target.length()>FORGET_RADIUS*reach() or _flat_distance(home)>LEASH_RADIUS \
					or avoid.call(target.global_position) or avoid.call(ahead):
				state = State.RETURN
			elif to_target.length()<=ATTACK_RANGE*reach():
				# It holds its lunge while another creature stands in the lane
				# (mobs do not strike each other on purpose), then hops round.
				if cooldown<=0.0 and not motion.acting() and not hold.clear(_lane(to_target),to_target,delta):
					_walk(hold.sidestep(to_target))
				else:
					# In a fight it stands turned to its foe: a wide turn is one high hop.
					motion.request_walk(Vector3.ZERO)
					motion.look_toward(to_target,true)
					motion.re_aim(to_target)
					if cooldown<=0.0 and motion.request_attack(to_target,_lunge_look()): cooldown = ATTACK_COOLDOWN
			elif spit_cooldown<=0.0 and to_target.length()>=SPIT_NEAR*reach() and to_target.length()<=SPIT_FAR*reach() \
					and GelLump.available() and motion.request_spit(to_target):
				spit_cooldown = SPIT_COOLDOWN
			else:
				motion.re_aim(to_target)
				_walk(to_target,SlimeMotion.GAIT_CHASE)
		State.RETURN:
			if _flat_distance(home)<1.0:
				_pause(1.0)
			else:
				_walk(home-motion.global_position)

func _sees_target() -> bool:
	return is_instance_valid(target) and _flat_distance(target.global_position)<=SENSE_RADIUS*reach() and _flat_distance(home)<LEASH_RADIUS \
		and not avoid.call(target.global_position)

func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x-motion.global_position.x,point.z-motion.global_position.z).length()
