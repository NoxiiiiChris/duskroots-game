class_name SlimeBrain
extends Node
## Hostile Slime behaviour (M6 reference). Owns decisions only; SlimeMotion
## stays the presentation/motion adapter and damage goes through the director.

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
const BASE_HEALTH := 60.0
const CONTACT_DAMAGE := 12.0

var entity: Entity
var size_class := "normal"
var motion: SlimeMotion
var target: Node3D
var home := Vector3.ZERO
var state := State.IDLE
var timer := 0.0
var cooldown := 0.0
var wander_to := Vector3.ZERO
var flash := 0.0
## (x, z, from_y) -> Dictionary: MobFooting ground (MobDirector.ground).
var ground_probe: Callable
## Where the body stood after the last footing pass (guards its next move).
var footing := Vector3.INF
var rng_state := 0
## (point) -> bool: ground the slime avoids (A4: rift-core plots). It never
## chases into it, turns back at its edge and does not wander there.
var avoid := func(_point: Vector3) -> bool: return false

func configure(slime: SlimeMotion, record: Entity, size: String, player: Node3D, ground: Callable, seed_value: int) -> void:
	motion = slime
	entity = record
	size_class = size if SIZES.has(size) else "normal"
	target = player
	ground_probe = ground
	home = slime.global_position
	rng_state = seed_value
	motion.element_tint = Entity.ELEMENT_TINTS.get(entity.primary_element,Color.WHITE)
	motion.set_body_scale(float(SIZES[size_class].scale))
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

func take_hit(amount: float, from: Vector3) -> void:
	if state==State.DEAD: return
	flash = 0.12
	motion.play_hurt()
	var away := motion.global_position-from
	away.y = 0.0
	if away.length_squared()>0.0001:
		motion.move_and_collide(away.normalized()*0.35)
	if entity.damage(amount):
		state = State.DEAD
		timer = CORPSE_SECONDS
		motion.request_walk(Vector3.ZERO)
		motion.kill()
	elif state!=State.CHASE and is_instance_valid(target):
		state = State.CHASE

func _physics_process(delta: float) -> void:
	if motion==null: return
	if footing.is_finite(): MobFooting.guard(motion,footing,motion.body_radius,ground_probe)
	_snap_to_ground()
	footing = motion.global_position
	flash = maxf(0.0,flash-delta)
	motion.flash = 1.0 if flash>0.0 else 0.0
	cooldown = maxf(0.0,cooldown-delta)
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
			if _sees_target(): state = State.CHASE
			elif timer<=0.0:
				var angle := _roll()*TAU
				wander_to = home+Vector3(cos(angle),0,sin(angle))*(1.0+_roll()*3.5)
				state = State.WANDER
				timer = 4.0
		State.WANDER:
			if _sees_target():
				state = State.CHASE
			elif _flat_distance(wander_to)<0.4 or timer<=0.0 or avoid.call(wander_to):
				state = State.IDLE
				timer = 1.5+_roll()*2.5
			else:
				motion.request_walk(wander_to-motion.global_position)
		State.CHASE:
			var to_target := target.global_position-motion.global_position if is_instance_valid(target) else Vector3.ZERO
			to_target.y = 0.0
			var ahead := motion.global_position+to_target.normalized()*0.6 if to_target.length()>0.01 else motion.global_position
			if not is_instance_valid(target) or to_target.length()>FORGET_RADIUS*reach() or _flat_distance(home)>LEASH_RADIUS \
					or avoid.call(target.global_position) or avoid.call(ahead):
				state = State.RETURN
			elif to_target.length()<=ATTACK_RANGE*reach():
				motion.request_walk(Vector3.ZERO)
				if cooldown<=0.0 and motion.request_attack(to_target):
					cooldown = ATTACK_COOLDOWN
			else:
				motion.request_walk(to_target)
		State.RETURN:
			if _flat_distance(home)<1.0:
				state = State.IDLE
				timer = 1.0
			else:
				motion.request_walk(home-motion.global_position)

func _sees_target() -> bool:
	return is_instance_valid(target) and _flat_distance(target.global_position)<=SENSE_RADIUS*reach() and _flat_distance(home)<LEASH_RADIUS \
		and not avoid.call(target.global_position)

func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x-motion.global_position.x,point.z-motion.global_position.z).length()

func _snap_to_ground() -> void:
	if not ground_probe.is_valid(): return
	var hit: Dictionary = ground_probe.call(motion.global_position.x,motion.global_position.z,motion.global_position.y)
	if hit.has("position"):
		motion.global_position.y = float(hit.position.y)
