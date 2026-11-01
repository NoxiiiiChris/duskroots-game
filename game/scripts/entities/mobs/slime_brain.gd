class_name SlimeBrain
extends Node
## Hostile Slime behaviour (M6 reference). Owns decisions only; SlimeMotion
## stays the presentation/motion adapter and damage goes through the director.
## It wanders and comes home in its calm hop, chases in its chain of hops,
## turns to its foe with a hop before it lunges, and spits from a distance.
## It lives by SlimeHabitat (user 2026-10-09): it keeps to the biome it was
## born in, answers with its group, is at home in its element's ground, rests
## at night as a leaf slime and melts away when its time of day is over.

signal defeated(brain: SlimeBrain)
## Its time of day is over and it has melted away (nobody defeated it).
signal faded(brain: SlimeBrain)

enum State { IDLE, WANDER, CHASE, RETURN, DEAD, ASLEEP }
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
## It is home this close to the spot it was born on (m).
const HOME_ARRIVE := 1.0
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
## the pace taken, seconds). Flame: its lunge leaves embers where it lands
## (the ground effect `slime_embers`, game/data/effects: its reach times the
## slime's size). The puddle form (water) runs flat under this share of the player's
## blows on the ground and takes nothing from them.
const CHILL_SLOW := 0.35
const CHILL_SECONDS := 1.0
## Nature: its touch poisons (damage per second and stack, seconds; user
## 2026-10-11, test values).
const POISON_DPS := 1.5
const POISON_SECONDS := 8.0
const DUCK_FORM := "puddle"
const DUCK_CHANCE := 0.35
## In a pause it shows an idle variant this often, after this many seconds (from, to).
const VARIANT_CHANCE := 0.6
const VARIANT_AFTER := Vector2(0.3,1.0)
## Its home ground (test values): where it stands is looked at every
## BORDER_LOOK_S; a chase that leaves its home ground is given up
## BORDER_CHASE_M beyond it, and it then gives no chase by itself for
## GIVE_UP_REST_S. A slime at home in water takes the first of SHORE_TRIES
## goals of a wander that lies on a shore.
const BORDER_LOOK_S := 0.25
const BORDER_CHASE_M := 5.0
const GIVE_UP_REST_S := 6.0
const SHORE_TRIES := 4
## Its rest (test values): asleep it sees nobody, but wakes when its foe
## comes within WAKE_NEAR m or a noise is made within NOISE_RADIUS m; woken,
## it stands for WAKE_PAUSE s and stays up for AWAKE_SECONDS at least.
const WAKE_NEAR := 2.5
const NOISE_RADIUS := 12.0
const WAKE_PAUSE := 1.0
const AWAKE_SECONDS := 20.0

## Its record (Entity) and its world contact (ActorContact) are its body's,
## the Creature's: read through it.
var entity: Entity:
	get: return motion.entity if motion!=null else null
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
var contact: ActorContact:
	get: return motion.contact if motion!=null else null
## Where the body stood after the last footing pass (guards its next move).
var footing := Vector3.INF
## Its lunge waits while another creature stands in its lane (BlowHold).
var hold := BlowHold.new()
var rng_state := 0
## (point) -> bool: ground the slime avoids (A4: rift-core plots). It never
## chases into it, turns back at its edge and does not wander there.
var avoid := func(_point: Vector3) -> bool: return false
## The other slimes of its group (MobDirector): what one sees or feels, they
## all answer, and they wake together.
var mates: Array[SlimeBrain] = []
## The biome it was born in ("": none, it is at home anywhere) and
## (point) -> String: the surface biome there (SlimeHabitat.at_home).
var home_biome := ""
var biome_at := func(_point: Vector3) -> String: return ""
## () -> int: the minute of the day (below 0: no clock).
var clock := func() -> int: return -1
## Whether it stands off its home ground, where it last stood on it, and the
## seconds until it looks again.
var abroad := false
var last_home := Vector3.ZERO
var border_look := 0.0
## Seconds it gives no chase by itself (it gave one up beyond its border) and
## seconds it stays up (it was woken).
var gave_up := 0.0
var awake := 0.0
## It melts away (its time of day is over) instead of dying.
var fading := false

## Wires it to its body and starts it. False, and it stays idle, when its
## body could not be dressed (fails closed: no contact, no spawn; its spawner
## frees the body).
func configure(slime: SlimeMotion, record: Entity, size: String, player: Node3D, ground: Callable, seed_value: int) -> bool:
	motion = slime
	motion.entity = record
	size_class = size if SIZES.has(size) else "normal"
	target = player
	home = slime.global_position
	last_home = home
	rng_state = seed_value
	var homely: Array = SlimeHabitat.AT_EASE.get(entity.primary_element,[])
	motion.sinks = not ActorContact.SNOW in homely
	motion.set_element(entity.primary_element)
	if not motion.dressed():
		set_physics_process(false)
		return false
	motion.set_body_scale(float(SIZES[size_class].scale))
	motion.lunge_scale = reach()
	motion.contact = ActorContact.new(motion,motion.body_radius,ground)
	contact.at_ease.assign(homely)
	motion.hit_handler = take_hit
	motion.steady_handler = take_steady
	Footfalls.follow(motion,contact,motion.footfall_weight())
	contact.touched_down.connect(_on_touched_down)
	motion.play_spawn()
	motion.contact_targets = [player] as Array[Node3D]
	motion.spat.connect(_spit)
	timer = 1.0+_roll()*2.0
	return true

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
	wake_up(true)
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
	match entity.primary_element:
		"frost": return [{"id":"chilled","duration":CHILL_SECONDS,"magnitude":CHILL_SLOW}]
		"nature": return [{"id":"poisoned","duration":POISON_SECONDS,"magnitude":POISON_DPS}]
	return []

## Its spit left its body (`spat`): the lump flies to the spot its foe
## stands on, the projectile spec MobDirector.SPIT_SPEC thrown through its
## body (Creature.fling; the director throws it, Flinging), in its element
## and colour.
func _spit(from: Vector3, _direction: Vector3) -> void:
	if state==State.DEAD or not is_instance_valid(target): return
	var at: Array[Vector3] = [target.global_position]
	var launch := ProjectileLaunch.make(MobDirector.SPIT_SPEC,motion,from,at,SPIT_DAMAGE*reach(),touch_effects(),"slime",motion.body_scale)
	launch.element = entity.primary_element
	launch.tint = motion.element_tint
	motion.fling(launch)

## Whether its lunge leaves embers where it lands.
func leaves_embers() -> bool:
	return entity.primary_element=="flame"

## The lane of a lunge along `to_target` (a WorldImpacts area).
func _lane(to_target: Vector3) -> Dictionary:
	return WorldImpacts.area(motion,to_target.length(),to_target,LANE_ARC_COS,motion.body_radius*LANE_NEAR)

## It dies and melts where it stands; `away`: nobody killed it, its time of
## day is over (it melts quietly and tells `faded`).
## Damage over time from its status (ActorContact): no hurt reaction.
func take_steady(amount: float, element: String) -> void:
	if state==State.DEAD: return
	if entity.damage(amount,element,true): _die()

func _die(away: bool = false) -> void:
	fading = away
	state = State.DEAD
	# Its group goes on without it (a freed brain must not stay in their lists).
	for mate: Variant in mates:
		if is_instance_valid(mate): (mate as SlimeBrain).mates.erase(self)
	mates.clear()
	contact.leave()
	timer = CORPSE_SECONDS
	motion.request_walk(Vector3.ZERO)
	motion.kill(away)

## Whether lava is its home (a flame slime): it walks through and does not burn.
func _lava_proof() -> bool:
	return ActorContact.LAVA in contact.at_ease

## Lava burns it like the player (DuskrootWorld.LAVA_DPS).
func _burn(delta: float) -> void:
	if entity.damage(DuskrootWorld.LAVA_DPS*delta,"flame",true): _die()

## A fall hurts it like the player (FallDamage; user 2026-10-01: a shove
## knocks a mob over a cliff's edge): a hit by nobody.
func _on_touched_down(drop: float, hopped: bool) -> void:
	if not hopped: take_hit(FallDamage.points(WorldRoot.of(motion),motion.global_position,drop,entity.health_max),motion.global_position,"",0.0,motion)

## Hops along `direction` in `gait`, but not into lava: it must see it as far
## ahead as its hop still carries it (along the way it is hopping).
func _walk(direction: Vector3, gait: String = SlimeMotion.GAIT_CALM) -> void:
	var heading := motion.walker.heading()
	var ahead := heading if not heading.is_zero_approx() else direction
	motion.request_walk(Vector3.ZERO if not _lava_proof() and contact.lava_ahead(ahead,motion.stop_reach(gait)) else direction,gait)

## It gives chase; `alert`: and so does its group (those who can and are not
## after their foe or on their way home already).
func _give_chase(alert: bool = true) -> void:
	wake_up()
	if state!=State.CHASE: motion.react("alert")
	state = State.CHASE
	gave_up = 0.0
	spit_cooldown = maxf(spit_cooldown,lerpf(SPIT_FIRST.x,SPIT_FIRST.y,_roll()))
	if not alert: return
	for mate: SlimeBrain in mates:
		if is_instance_valid(mate) and mate.state in [State.IDLE,State.WANDER,State.ASLEEP] and mate._can_hunt(): mate._give_chase(false)

## It wakes (`at_once`: startled, it is up without righting itself), and its
## group with it.
func wake_up(at_once: bool = false) -> void:
	if state!=State.ASLEEP: return
	motion.wake(at_once)
	awake = AWAKE_SECONDS
	_pause(WAKE_PAUSE)
	for mate: SlimeBrain in mates:
		if is_instance_valid(mate): mate.wake_up()

## A noise was made at `at` (the rift tool): it wakes a slime that rests near.
func hear(at: Vector3) -> void:
	if state==State.ASLEEP and _flat_distance(at)<=NOISE_RADIUS: wake_up()

## Whether it would lie down to rest now (the leaf slime at night).
func _sleepy() -> bool:
	return awake<=0.0 and SlimeHabitat.rests(entity.primary_element,int(clock.call()))

func _home_ground(point: Vector3) -> bool:
	return SlimeHabitat.at_home(str(biome_at.call(point)),home_biome)

## Every BORDER_LOOK_S: whether it stands off its home ground, and where it
## last stood on it.
func _watch_border(delta: float) -> void:
	border_look -= delta
	if border_look>0.0: return
	border_look = BORDER_LOOK_S
	# Round its own spot it is home, whatever lies beside it.
	abroad = _flat_distance(home)>=HOME_ARRIVE and not _home_ground(motion.global_position)
	if not abroad: last_home = motion.global_position

## A wander's goal round its home (INF: none, the roll fell beyond its
## border). A slime at home in water likes a shore.
func _wander_goal() -> Vector3:
	var goal := Vector3.INF
	for i in range(SHORE_TRIES if ActorContact.WATER in contact.at_ease else 1):
		var angle := _roll()*TAU
		var point := home+Vector3(cos(angle),0,sin(angle))*(1.0+_roll()*3.5)
		var biome := str(biome_at.call(point))
		if not SlimeHabitat.at_home(biome,home_biome): continue
		if biome in SlimeHabitat.SHORES: return point
		if not goal.is_finite(): goal = point
	return goal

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
	# Its body's tier sets its tick too (SimTiers).
	delta = SimTiers.step(motion,delta)
	if delta<=0.0: return
	if footing.is_finite(): contact.guard(footing)
	# The slime hops by its own clips; a drop it falls, a small step it eases.
	contact.settle(delta,Vector3.ZERO,false)
	motion.ground_lift = contact.lift()
	motion.pace = contact.pace()
	footing = motion.global_position
	if state!=State.DEAD and not _lava_proof() and contact.in_lava(): _burn(delta)
	if state!=State.DEAD: _watch_border(delta)
	gave_up = maxf(0.0,gave_up-delta)
	awake = maxf(0.0,awake-delta)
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
	# Shoved into deep water it hops ashore, whatever it was after (ActorWater;
	# its contact steers the body there, SlimeMotion._move).
	if state!=State.DEAD and contact.paddling():
		_walk(contact.shore_way())
		return
	# Its time of day is over: out of a fight it melts away where it stands.
	if state in [State.IDLE,State.WANDER,State.RETURN,State.ASLEEP] and motion.height_px<=SlimeMotion.GROUND_PX and not motion.acting() \
			and not SlimeHabitat.present(entity.primary_element,int(clock.call())):
		_die(true)
		return
	match state:
		State.DEAD:
			if timer<=0.0:
				(faded if fading else defeated).emit(self)
				motion.queue_free()
		State.ASLEEP:
			motion.request_walk(Vector3.ZERO)
			motion.react("sleep")
			if not SlimeHabitat.rests(entity.primary_element,int(clock.call())) \
					or (_can_hunt() and _flat_distance(target.global_position)<=WAKE_NEAR):
				wake_up()
		State.IDLE:
			motion.request_walk(Vector3.ZERO)
			motion.look_toward(Vector3.ZERO)
			if variant_in>=0.0:
				# It shows once the slime stands (its last hop may still run out).
				variant_in = maxf(0.0,variant_in-delta)
				if variant_in<=0.0 and motion.play_variant(variant): variant_in = -1.0
			if _sees_target(): _give_chase()
			elif abroad:
				state = State.RETURN
			elif _sleepy():
				if motion.sleep():
					state = State.ASLEEP
					variant_in = -1.0
			elif timer<=0.0:
				wander_to = _wander_goal()
				state = State.WANDER
				timer = 4.0
		State.WANDER:
			if _sees_target():
				_give_chase()
			elif abroad:
				# It turns back at the edge of its home ground.
				state = State.RETURN
			elif not wander_to.is_finite() or _flat_distance(wander_to)<WANDER_ARRIVE or timer<=0.0 or avoid.call(wander_to) or _sleepy():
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
				motion.react("question")
			elif abroad and _flat_distance(last_home)>BORDER_CHASE_M:
				# It follows its foe a little way off its home ground and no farther.
				state = State.RETURN
				gave_up = GIVE_UP_REST_S
				motion.react("question")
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
					if cooldown<=0.0 and motion.request_attack(to_target,_lunge_look()):
						cooldown = ATTACK_COOLDOWN
						motion.react("anger")
			elif spit_cooldown<=0.0 and to_target.length()>=SPIT_NEAR*reach() and to_target.length()<=SPIT_FAR*reach() \
					and MobDirector.can_spit() and motion.request_spit(to_target):
				spit_cooldown = SPIT_COOLDOWN
				motion.react("anger")
			else:
				motion.re_aim(to_target)
				_walk(to_target,SlimeMotion.GAIT_CHASE)
		State.RETURN:
			if _flat_distance(home)<HOME_ARRIVE:
				_pause(1.0)
			else:
				_walk(home-motion.global_position)

## Whether it may go after its foe at all: near enough to its home, and its
## foe on ground it does not avoid.
func _can_hunt() -> bool:
	return is_instance_valid(target) and _flat_distance(home)<LEASH_RADIUS and not avoid.call(target.global_position)

func _sees_target() -> bool:
	return gave_up<=0.0 and _can_hunt() and _flat_distance(target.global_position)<=SENSE_RADIUS*reach()

func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x-motion.global_position.x,point.z-motion.global_position.z).length()

## Whether it has the player as its aim right now (MobBars).
func fights_player() -> bool:
	return state==State.CHASE
