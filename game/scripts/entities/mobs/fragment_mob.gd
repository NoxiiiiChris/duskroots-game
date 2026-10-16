class_name FragmentMob
extends CharacterBody3D
## Shared body of the fragment creatures (Glutkaefer, Eisschnepfe, Kiesel-Molch;
## user decisions 2026-09-29, Documentation/domains/entities/fragment-mobs-brief.md).
## Blender-pipeline sprite set (library.json, eight OctantFacing directions),
## lit like the ground with a glowing band (dr_creature_crack_glow + halo in
## the fixed element tint), ground footing, health through the Entity record,
## a small state machine and clip events. The subclasses hold only their AI.
##
## Authority: a mob never touches the world state. Its attacks are blows it
## hands to WorldImpacts (damage and status effects on the player through
## DuskrootWorld, on other creatures by their own rules), and it emits
## `defeated`; so the same mob code can run on a host.

signal defeated(mob: FragmentMob)

const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const ACCELERATION := 10.0
## Ground clips play at the rate that keeps the feet planted (library.json
## ground_cycle_m), from MIN_ANIMATION_RATE up to their cap: walks at most
## 12 fps on the 10 fps grid (user 2026-09-29). A creature that walks by
## planned gaits (FragmentStride) has no ground clips.
const MIN_ANIMATION_RATE := 0.5
const WALK_MAX_RATE := 1.2
## Seconds a corpse stays before the spawner removes it.
const CORPSE_SECONDS := 2.4
## Its blows throw whoever they hit back at this speed per point of damage
## (m/s), unless the attack sets its own push.
const PUSH_PER_DAMAGE := 0.2
## A flier this high passes over cliffs, does not block terrain edits and is
## out of reach of fists and the rift tool (m).
const FLIGHT_CLEARANCE := 1.0
## Nominal clip rate; library.json timing_ms holds the real frame durations.
const CLIP_FPS := 10.0
## Pixel halo of the glow band (texels).
const HALO_RADIUS := 1.0
## roll() resolution.
const ROLL_STEPS := 10000
## Shortest walk cycle the ground coupling divides by (s).
const MIN_CYCLE_SECONDS := 0.05
## Shortest physics step the travelled speed divides by (s).
const MIN_DELTA := 0.0001
## Individual size (user 2026-09-29): every creature has its own, fixed by its
## entity id (the same on every host). Most lie between SIZE_MIN and SIZE_MAX,
## weighted to the middle; an old animal (ELDER_CHANCE) up to ELDER_MAX. The
## size scales the sprite and body, the attack reach and damage (and the
## strength of burns and knockbacks) linearly, the health by
## size^HEALTH_EXPONENT (like the slime classes) and the drops (the spawner).
## Speeds stay; the walk clips play slower so the feet stay planted.
const SIZE_MIN := 0.85
const SIZE_MAX := 1.2
const ELDER_CHANCE := 0.05
const ELDER_MAX := 1.3
const HEALTH_EXPONENT := 1.5
## Effect kinds whose magnitude is a strength (StatusEffects.DEFS kind).
const SCALED_EFFECT_KINDS := ["dot","push"]

## Set by the subclass in _init (constants of that creature).
var data_root := ""
var pixel_size := 0.0079
var body_radius := 0.2
var body_height := 0.4
var contact_shadow_size := Vector2(0.4,0.2)
var push_radius := 0.3
## Footfall weight at size 1 (Footfalls: 1 is the Rifthollow).
var footfall_weight := 0.4
## character.json bands.glow (sRGB 0..255) and the glow strength in the game.
var glow_colour := Vector3.ZERO
var glow_strength := 1.4
## Clips whose playback follows the ground speed -> their rate cap.
var ground_clips: Dictionary = {}
## library.json and SpriteFrames per creature, shared by every individual.
static var _libraries: Dictionary = {}

var entity: Entity
var player: CharacterBody3D
var home := Vector3.ZERO
## (x, z, from_y) -> Dictionary: MobFooting ground (MobDirector.ground).
var ground_probe: Callable
## Its ground, steps, water and lava (the rule of every mob); a creature that
## burns in lava does not walk in.
var contact: ActorContact
## (point) -> bool: ground a hostile creature keeps out of (A4.5: plots and
## 4 m around lights, as MobDirector gives the slimes); unset = none.
var avoid: Callable
var rng_state := 1
## This individual's size (individual_size), 1 = the modelled size.
var size_factor := 1.0
var data: Dictionary
var visual := AnimatedSprite3D.new()
var crack_material := ShaderMaterial.new()
var halo_material := ShaderMaterial.new()
var contact_shadow: ContactShadow
var sun_shadow: SpriteSunShadow
## Its look (CreatureLook, for a kind moved onto it: CreatureLook.KINDS) and
## what it tells the look each frame; null: the old look (_old_look).
var creature_look: CreatureLook
var _look_state := CreatureLookState.new()
var facing := "south"
## Sprite lift above the body (m), for fliers (the body stays on the ground).
var altitude := 0.0
## Sounds (A8), set by the subclass in _init: state sounds, steps and idle
## calls through a CreatureVoice (steps count only in `step_states`); per
## state a sound at the clip's impact event (hit or miss) and one when a
## strike lands; hurt and death.
var voice: CreatureVoice
var step_states: PackedStringArray = []
var impact_sounds: Dictionary = {}
var strike_sounds: Dictionary = {}
var hurt_sound := &""
var death_sound := &""
## state -> the state it goes on in after a flinch (a blow from anyone but
## the player, _flinch); a state not named here is resumed itself, "" means
## it does not flinch there. Set by the subclass in _init.
var flinch_resume: Dictionary = {}
## Its blows wait while another creature stands in them (BlowHold).
var hold := BlowHold.new()
## Its walk by planned gaits, when its export brings them (FragmentStride;
## null: it moves by drive and the ground-coupled clips), the walker that
## leads it (GaitWalker.GROUP reads `walker`) and, set by the subclass in
## _init, the way between two of its own step sounds (m at size 1).
var stride: FragmentStride
var walker: GaitWalker
var step_gap_m := 0.0

## State machine: the subclass implements _tick_<state>(delta) and optionally
## _enter_<state>(); `state_time` counts seconds in the current state.
var state := ""
var state_time := 0.0
## The states in which this creature has the player as its aim (set by the
## subclass; MobBars shows its health bar meanwhile).
var fight_states: Array[String] = []
## Clip clock (ms since the current clip started, speed scaled) for events.
var clip_ms := 0.0
var _clip_ms_before := 0.0
var _clip := ""
## The state a flinch returns to ("" after the player's blow: _after_recoil).
var _resume := ""
var _backwards := false
var _tick := Callable()
## The corpse reported `defeated` (once; queue_free lands at the frame end).
var _reported := false
var _shown_texture: Texture2D
var _shown_tint := Color.TRANSPARENT

## `at`: where it stands in the world, its home. A spawner places it there
## before add_child (FragmentSpawner._spawn); _ready places it there before
## its first state for any other caller.
func configure(record: Entity, local_player: CharacterBody3D, ground: Callable, seed_value: int, at: Vector3, size: float = 1.0) -> void:
	entity = record
	player = local_player
	ground_probe = ground
	rng_state = seed_value|1
	home = at
	size_factor = size

## The size of the individual with this entity id (deterministic).
static func individual_size(entity_id: String) -> float:
	var random := RandomNumberGenerator.new()
	random.seed = hash(entity_id+"/size")
	if random.randf()<ELDER_CHANCE: return random.randf_range(SIZE_MAX,ELDER_MAX)
	return SIZE_MIN+(SIZE_MAX-SIZE_MIN)*(random.randf()+random.randf())*0.5

func _ready() -> void:
	# At its home before its first state reads where it stands (the
	# Glutkaefer's first leg, the Kiesel-Molch's first wander point).
	if not global_position.is_equal_approx(home): global_position = home
	add_to_group(GroundCoverField.ACTOR_GROUP)
	collision_layer = PhysicsLayers.MOBS
	collision_mask = PhysicsLayers.MOB_MASK
	var library := _library(data_root)
	data = library.data
	if data.is_empty():
		# Fails closed without its runtime export (the spawner checks first).
		push_warning("FragmentMob: no library.json in %s" % data_root)
		set_physics_process(false)
		set_process(false)
		return
	pixel_size *= size_factor
	body_radius *= size_factor
	body_height *= size_factor
	contact_shadow_size *= size_factor
	push_radius *= size_factor
	if CreatureLook.serves(str(data.get("character",""))):
		# Its look part: the sprite, crack glow + halo in its element tint,
		# the shadow twin and the contact shadow (creature look package 1).
		creature_look = CreatureLook.new(CreatureLookProfile.crack_halo(glow_colour,glow_strength,HALO_RADIUS))
		if not creature_look.bind(self,visual,library,pixel_size,body_radius,contact_shadow_size):
			set_physics_process(false)
			set_process(false)
			return
		crack_material = creature_look.passes[0]
		halo_material = creature_look.passes[1]
		sun_shadow = creature_look.sun_shadow
		contact_shadow = creature_look.contact_shadow
	else: _old_look(library)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = body_radius
	capsule.height = maxf(body_radius*2.0,body_height)
	shape.shape = capsule
	shape.position.y = capsule.height*0.5
	add_child(shape)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,body_radius)
	set_meta(GroundCoverField.PUSH_RADIUS_META,push_radius)
	contact = ActorContact.new(self,body_radius,ground_probe)
	Footfalls.follow(self,contact,footfall_weight*size_factor)
	contact.touched_down.connect(_on_touched_down)
	if voice!=null: voice.weight = footfall_weight*size_factor
	_apply_pivot()
	if FragmentStride.planned(data):
		stride = FragmentStride.new(self,step_gap_m)
		walker = stride.walker
	set_state(_first_state())

## The look before CreatureLook (temporary: the window A/B of package 1
## draws it beside CreatureLook in one run; it goes once that has passed).
func _old_look(library: Dictionary) -> void:
	visual.sprite_frames = library.frames
	visual.pixel_size = pixel_size
	visual.scale = CardinalFacing.UPRIGHT_SCALE
	visual.centered = false
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# Lit like the ground it stands on; only the glow band shines, in the
	# creature's element tint (lit pass + additive pixel halo).
	crack_material.shader = CRACK_SHADER
	halo_material.shader = HALO_SHADER
	for material: ShaderMaterial in [crack_material,halo_material]:
		material.set_shader_parameter("crack_colour",glow_colour)
		material.set_shader_parameter("depth_radius",body_radius)
	crack_material.set_shader_parameter("crack_glow",glow_strength)
	halo_material.set_shader_parameter("texel_size",Vector2(1.0/float(data.frame_size[0]),1.0/float(data.frame_size[1])))
	halo_material.set_shader_parameter("halo_radius",HALO_RADIUS)
	crack_material.next_pass = halo_material
	visual.material_override = crack_material
	add_child(visual)
	sun_shadow = SpriteSunShadow.attach(visual)
	contact_shadow = ContactShadow.create(contact_shadow_size)
	add_child(contact_shadow)

## Whether the runtime export of a creature exists (the spawner fails closed).
static func library_exists(root: String) -> bool:
	return FileAccess.file_exists(root+"library.json")

static func _library(root: String) -> Dictionary:
	if not _libraries.has(root):
		CreatureFrameLoader.built_on_use(root)
		_libraries[root] = build_library(root)
		CreatureLibraries.on_release(root,Callable(FragmentMob,"_drop"))
	return _libraries[root]

## The library of `root` is no longer owned (CreatureLibraries): dropped.
static func _drop(root: String) -> void:
	_libraries.erase(root)

## The library of `root` from its files: touches no shared state, so
## CreatureFrameLoader builds it on a worker and hands it to adopt_library.
## The one builder of the creature look part (CreatureLibraryBuilder): its
## frames from the export's sheets where the job chose them (LookContract.
## backend), else from its single frames; a library that fails has none.
static func build_library(root: String) -> Dictionary:
	return CreatureLibraryBuilder.build_library(root)

## Main thread: takes a library built ahead, unless one is held already.
static func adopt_library(root: String, entry: Variant) -> void:
	if entry is Dictionary and not _libraries.has(root):
		_libraries[root] = entry
		CreatureLibraries.on_release(root,Callable(FragmentMob,"_drop"))

## Wears `creature`'s key ramp `variant` (KeyRamp; through its look's style
## when it has one, applied whole).
func dress_key(creature: String, variant: String, glow: float = 0.0) -> void:
	if creature_look!=null:
		creature_look.style.key_variant(creature,variant,glow)
		creature_look.restyle()
	else: KeyRamp.dress(crack_material,creature,variant,glow)

# --- to override -----------------------------------------------------------------

func _first_state() -> String:
	return "idle"

## Damage factor for a hit carrying `element` (resistances, immunities).
func damage_factor(_element: String) -> float:
	return 1.0

## Hit by the player while not dead: interrupts everything with the hurt
## clip ("recoil"), then continues in _after_recoil(); the subclass may react
## differently.
func _on_hurt(_from: Vector3) -> void:
	_resume = ""
	set_state("recoil")

## Hit by anyone but the player (another creature's blow, an Ancient's): it
## flinches with the hurt clip and then goes on with what it was doing (user
## 2026-10-02); it does not turn on the player for it.
func _flinch() -> void:
	# A recoil from the player's blow runs on to its own end.
	if state=="recoil" and _resume.is_empty(): return
	if state!="recoil": _resume = str(flinch_resume.get(state,state))
	if not _resume.is_empty(): set_state("recoil")

func _after_recoil() -> String:
	return _first_state()

func _enter_recoil() -> void:
	play_once("hurt")

func _tick_recoil(delta: float) -> void:
	drive(Vector3.ZERO,0.0,delta)
	if not clip_done("hurt"): return
	var next := _after_recoil() if _resume.is_empty() else _resume
	_resume = ""
	set_state(next)

## Whether the body is down where terrain edits and blows on the ground
## reach it (a flier aloft is not).
func grounded() -> bool:
	return altitude<FLIGHT_CLEARANCE

# --- state machine ---------------------------------------------------------------

## Whether it has the player as its aim right now: in one of its fight
## states, or flinching from the player's blow.
func fights_player() -> bool:
	return state=="recoil" or state in fight_states

func set_state(next: String) -> void:
	state = next
	state_time = 0.0
	var tick := "_tick_"+next
	_tick = Callable(self,tick) if has_method(tick) else Callable()
	var enter := "_enter_"+next
	if has_method(enter): call(enter)

func _physics_process(delta: float) -> void:
	if entity==null or data.is_empty(): return
	_lava(delta)
	state_time += delta
	_clip_ms_before = clip_ms
	clip_ms += delta*1000.0*visual.speed_scale
	# Led (a stage, a capture: GaitWalker.lead), its own mind waits.
	if walker!=null and walker.led and alive(): walk(Vector3.ZERO,"",delta)
	elif _tick.is_valid(): _tick.call(delta)
	if stride!=null: stride.place_feet()
	# In the air of a hop or a fall no step falls; a creature that walks by
	# its gaits steps by its feet (FragmentStride).
	if voice!=null: voice.update(self,state,Vector2(velocity.x,velocity.z).length() if stride==null and state in step_states and contact.air==ActorContact.Air.NONE else 0.0,delta)
	if impact_sounds.has(state) and event_now("impact_ms"): _sound(impact_sounds[state])

func alive() -> bool:
	return entity!=null and entity.alive()

func _tick_dead(delta: float) -> void:
	velocity = Vector3.ZERO
	# A body that died in the air comes down.
	contact.settle(delta)
	if state_time>=CORPSE_SECONDS and not _reported:
		_reported = true
		defeated.emit(self)

# --- hits ------------------------------------------------------------------------

## A blow met it (WorldImpacts: the player's slash, another creature's attack,
## an Ancient): damage by its resistances and thrown back at `push` (m/s).
## Only the player's blow (no `attacker` counts as the player's) turns it on
## the player (_on_hurt); from anyone else it flinches and goes on as before
## (_flinch). Returns the damage dealt.
func take_hit(amount: float, from: Vector3, element: String = "", push: float = 0.0, attacker: Node = null) -> float:
	if not alive(): return 0.0
	var dealt := amount*damage_factor(element)
	# An immune creature shrugs it off: no shove, no hurt reaction.
	if amount>0.0 and dealt<=0.0: return 0.0
	contact.knock(from,push)
	if dealt<=0.0: return 0.0
	if entity.damage(dealt,element):
		_die()
		return dealt
	_sound(hurt_sound)
	if attacker==null or attacker==player: _on_hurt(from)
	else: _flinch()
	return dealt

## Damage over time it took from a blow (a burn, a poison: ActorContact's
## status), by its resistances; it never flinches or turns from it.
func take_steady(amount: float, element: String) -> void:
	if not alive(): return
	var dealt := amount*damage_factor(element)
	if dealt>0.0 and entity.damage(dealt,element,true): _die()

## Lava burns a mob on the ground like the player (DuskrootWorld.LAVA_DPS),
## scaled by its flame factor (the Glutkaefer is immune).
func _lava(delta: float) -> void:
	if not alive() or altitude>=FLIGHT_CLEARANCE: return
	var factor := damage_factor("flame")
	if factor>0.0 and contact.in_lava() and entity.damage(DuskrootWorld.LAVA_DPS*factor*delta,"flame",true): _die()

## A fall hurts a mob like the player (FallDamage; user 2026-10-01: a shove
## knocks it over a cliff's edge): a hit by nobody, it flinches and goes on.
func _on_touched_down(drop: float, hopped: bool) -> void:
	if not hopped: take_hit(FallDamage.points(WorldRoot.of(self),global_position,drop,entity.health_max),global_position,"",0.0,self)

func _die() -> void:
	_sound(death_sound)
	if stride!=null: stride.halt()
	contact.leave()
	set_state("dead")
	velocity = Vector3.ZERO
	play_once("death")

## The player within `reach` (m, body edges) and inside a frontal arc
## (cosine), measured on the ground plane, on the same level (a player on a
## floor, roof or ledge above is out of reach, as for the Moosling).
func player_in_reach(reach: float, arc_cos: float = -1.0) -> bool:
	if not _player_level(): return false
	var to := player.global_position-global_position
	to.y = 0.0
	if to.length()>reach*size_factor+body_radius+PlayerScript.BODY_RADIUS: return false
	return arc_cos<=-1.0 or to.normalized().dot(CardinalFacing.screen_to_world(OctantFacing.screen_vector(facing)).normalized())>=arc_cos

## The player on the same level within `radius` (m, centres, grows with the size).
func player_near(radius: float) -> bool:
	return _player_level() and player_distance()<=radius*size_factor

func _player_level() -> bool:
	return is_instance_valid(player) and absf(player.global_position.y-global_position.y)<=MobFooting.CLIMB

## A blow of this creature (WorldImpacts): `damage` and the strength of burns
## and pushes grow with its size. It meets the player it struck at (its AI
## tested the reach) and every creature within `reach` (m beyond its body,
## inside the arc round its facing). `answer` adds what else the blow is
## (WorldImpacts keys: ground, weight, shake, push; "spare_player": its AI's
## test found the player out of it, the blow only meets the creatures and the
## ground it lands on).
func strike(damage: float, effects: Array = [], reach: float = 0.0, arc_cos: float = -1.0, answer: Dictionary = {}) -> void:
	var scaled := []
	for effect: Dictionary in effects:
		var copy := effect.duplicate()
		if StatusEffects.kind(str(effect.id)) in SCALED_EFFECT_KINDS:
			copy.magnitude = float(effect.magnitude)*size_factor
		scaled.append(copy)
	var aimed := not bool(answer.get("spare_player",false))
	if aimed: _sound(strike_sounds.get(state,&""))
	var impacts := WorldImpacts.dealing(self)
	if impacts==null: return
	var blow := _blow(reach,arc_cos)
	blow.merge({"damage":damage*size_factor,"effects":scaled,"push":damage*size_factor*PUSH_PER_DAMAGE,"element":entity.primary_element,
		"name":entity.archetype_id,"weight":footfall_weight*size_factor,"ground":false,"player":aimed})
	blow.merge(answer,true)
	blow.erase("spare_player")
	if aimed and is_instance_valid(player): blow["sure"] = [player]
	impacts.strike(blow)

## Whether a blow of `reach` and `arc_cos` at the player may be dealt now: no
## other creature stands in it (mobs do not strike each other on purpose,
## user 2026-10-01). While it is held, circle_player moves the creature on.
func strike_clear(reach: float, arc_cos: float, delta: float) -> bool:
	return hold.clear(_blow(reach,arc_cos),to_player(),delta)

## A blow held too long: the creature circles the player at `speed` to a free
## side, its eyes on the player, in the looping `clip`. False while it waits.
func circle_player(speed: float, delta: float, clip: String) -> bool:
	var to := to_player()
	var step := hold.sidestep(to)
	if step.is_zero_approx(): return false
	# By its gaits it walks round along its way (`clip` names the gait) and
	# turns back to the player when it is there.
	if stride!=null:
		walk(step,clip,delta)
		return true
	play_loop(clip,drive(step,speed,delta))
	face(to)
	return true

## The area of a blow from this body: `reach` beyond its edge, round its facing.
func _blow(reach: float, arc_cos: float) -> Dictionary:
	return WorldImpacts.area(self,reach*size_factor+body_radius,CardinalFacing.screen_to_world(OctantFacing.screen_vector(facing)),arc_cos)

## Plays a sound at the body (presentation only; none outside the game).
func _sound(id: StringName) -> void:
	if id.is_empty(): return
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(id,global_position)

## A hostile creature ignores a player inside ground it keeps out of, and
## gives up a chase that would lead in (the slime rule, A4.5).
func player_guarded() -> bool:
	if not avoid.is_valid() or not is_instance_valid(player): return false
	var to := to_player()
	var ahead := global_position+to.normalized()*body_radius*2.0 if not to.is_zero_approx() else global_position
	return avoid.call(player.global_position) or avoid.call(ahead)

# --- motion ----------------------------------------------------------------------

func roll() -> float:
	rng_state ^= rng_state<<13
	rng_state ^= rng_state>>7
	rng_state ^= rng_state<<17
	return float((rng_state&0x7fffffff)%ROLL_STEPS)/float(ROLL_STEPS)

func to_player() -> Vector3:
	if not is_instance_valid(player): return Vector3.ZERO
	var to := player.global_position-global_position
	to.y = 0.0
	return to

## The way from the body to `point` on the ground plane.
func way_to(point: Vector3) -> Vector3:
	var to := point-global_position
	to.y = 0.0
	return to

func player_distance() -> float:
	return to_player().length() if is_instance_valid(player) else INF

## Eases toward `direction` * speed (slower where it wades), slides, keeps
## the footing and follows the ground: steps are hopped (unless `may_hop` is
## off: an attack's own movement does not break off for a hop), drops fallen
## (ActorContact). Returns the ground speed actually travelled (m/s). A flier
## off the ground neither hops nor wades; from FLIGHT_CLEARANCE up it also
## passes over cliffs and plate edges (no collision, no footing guard) and
## the lava below (`turn` off: it keeps its facing, FragmentFlight turns it).
func drive(direction: Vector3, speed: float, delta: float, accel: float = ACCELERATION, may_hop: bool = true, turn: bool = true) -> float:
	# A creature that walks by its gaits stands here (a rest clip, an attack,
	# a recoil): a walk still under way is broken off.
	if stride!=null: stride.halt()
	contact.aloft = altitude>0.0
	var flying := altitude>=FLIGHT_CLEARANCE
	var target := Vector2(direction.x,direction.z).normalized()*speed*contact.pace() if direction.length_squared()>0.0 else Vector2.ZERO
	var eased := Vector2(velocity.x,velocity.z).move_toward(contact.steer(target),accel*delta)
	# A creature that burns in lava stops at its edge (the Glutkaefer wades in).
	if not flying and damage_factor("flame")>0.0 and contact.lava_ahead(Vector3(eased.x,0.0,eased.y)): eased = Vector2.ZERO
	velocity = Vector3(eased.x,0.0,eased.y)
	var before := global_position
	collision_mask = 0 if flying else contact.walk_mask()
	move_and_slide()
	global_position.y = before.y
	var travel := (global_position-before) if flying else contact.guard(before)
	travel /= maxf(delta,MIN_DELTA)
	contact.settle(delta,direction,may_hop)
	if turn and direction.length_squared()>0.0: face(direction)
	return Vector2(travel.x,travel.z).length()

func face(direction: Vector3) -> void:
	turn_to(OctantFacing.from_world(direction,facing))
	if walker!=null: walker.facing = facing

## Shows the creature facing `direction` (an OctantFacing name).
func turn_to(direction: String) -> void:
	if direction==facing: return
	facing = direction
	_apply_pivot()
	if not _clip.is_empty() and visual.animation!=_clip+"_"+facing:
		# Same clip, same frame, new direction; a finished clip stays finished.
		var frame := visual.frame
		var playing := visual.is_playing()
		visual.animation = _clip+"_"+facing
		visual.frame = frame
		if playing:
			if _backwards: visual.play_backwards()
			else: visual.play()

## Its walk by its gaits (FragmentStride; only with an export that brings
## them): one physics step along `way` in `gait`, or, with no way, standing
## and turning to look along `look` (`hurried`: a wide turn is the hop or quick steps).
## True while the walk shows its own clips (starts, loops, stops, turns);
## false: it rests, the creature shows its own clip.
func walk(way: Vector3, gait: String, delta: float, look: Vector3 = Vector3.ZERO, hurried: bool = false, may_hop: bool = true) -> bool:
	return stride!=null and stride.step(delta,way,gait,look,hurried,may_hop)

## Holds `pose` of a locomotion clip (the walker's beat, not the sprite's clock).
func show_pose(clip: String, pose: int) -> void:
	_clip = clip
	_backwards = false
	visual.speed_scale = 1.0
	var animation := clip+"_"+facing
	if visual.animation!=animation: visual.animation = animation
	visual.pause()
	visual.frame = pose

## The clip shown (without its direction).
func shown_clip() -> String:
	return _clip

## The feet stand on the ground in every direction (library.json pivot_by_direction).
func _apply_pivot() -> void:
	if creature_look!=null:
		creature_look.pivot(facing)
		return
	var pivot: Array = data.get("pivot_by_direction",{}).get(facing,data.pivot)
	visual.offset = Vector2(-float(pivot[0]),-(float(data.frame_size[1])-float(pivot[1])))

# --- clips -----------------------------------------------------------------------

## Plays a looping clip (kept if already playing); `speed` couples walk-type
## clips to the ground speed.
func play_loop(clip: String, ground_speed: float = -1.0) -> void:
	if _clip!=clip or not visual.is_playing(): _start(clip)
	if ground_speed>=0.0 and ground_clips.has(clip):
		var cycle_seconds := float(_library(data_root).cycle_seconds.get(clip,0.0))
		var metres := float(data.get("ground_cycle_m",{}).get(clip,0.0))*size_factor
		visual.speed_scale = clampf(ground_speed/(metres/maxf(MIN_CYCLE_SECONDS,cycle_seconds)),MIN_ANIMATION_RATE,float(ground_clips[clip])) if metres>0.0 else 1.0
	else:
		visual.speed_scale = 1.0

## Plays a clip once from the start (attacks, hurt, death), also when it is
## already playing; `backwards` plays it reversed (uncurl = curl backwards).
func play_once(clip: String, backwards: bool = false) -> void:
	visual.speed_scale = 1.0
	_start(clip,backwards)

## A clip missing from the export counts as finished at once, so no state
## waits on it forever.
func _start(clip: String, backwards: bool = false) -> void:
	_clip = clip
	_backwards = backwards
	clip_ms = 0.0
	_clip_ms_before = 0.0
	visual.stop()
	if not data.timing_ms.has(clip): return
	if backwards: visual.play_backwards(clip+"_"+facing)
	else: visual.play(clip+"_"+facing)

func clip_done(clip: String) -> bool:
	return _clip==clip and not visual.is_playing()

## Clip events (library.json events.<clip>.<key>, ms): true once in the step
## where the clip clock crosses the event time.
func event_now(key: String) -> bool:
	var ms := event_ms(key)
	return ms>=0.0 and _clip_ms_before<ms and clip_ms>=ms

## Time of a clip event of the current clip (ms), -1 when it has none.
func event_ms(key: String) -> float:
	return float(data.get("events",{}).get(_clip,{}).get(key,-1.0))

## library.json movement weight of the current clip frame (0 without one).
func clip_weight() -> float:
	var weights: Array = data.get("movement_weights",{}).get(_clip,[])
	return float(weights[visual.frame]) if visual.frame<weights.size() else 0.0

func _process(_delta: float) -> void:
	# Follows the shown animation (also before the first state tick started a
	# clip), so the glow shaders never sample an unset frame.
	if data.is_empty() or visual.sprite_frames==null or not visual.sprite_frames.has_animation(visual.animation): return
	var heights: Array = data.get("height_px",{}).get(_clip,[])
	var frame := visual.frame
	var lift := CardinalFacing.upright_metres(float(heights[frame]),visual.pixel_size) if frame<heights.size() else 0.0
	if creature_look!=null:
		# Lift -> sprite -> twin -> contact shadow, the tint when it changes; the
		# frame reaches its shaders on the sprite's own signal (FrameReader).
		_look_state.lift = lift+altitude+contact.lift()
		_look_state.tint = Entity.ELEMENT_TINTS.get(entity.primary_element if entity!=null else "",Color.WHITE)
		creature_look.present(_look_state)
		return
	visual.position.y = lift+altitude+contact.lift()
	if sun_shadow!=null: sun_shadow.sync()
	if contact_shadow!=null: contact_shadow.follow(maxf(0.0,visual.position.y))
	# The glow shaders read the current frame; parameters change only on change.
	var texture := visual.sprite_frames.get_frame_texture(visual.animation,frame)
	if texture!=_shown_texture:
		_shown_texture = texture
		crack_material.set_shader_parameter("frame_texture",texture)
		halo_material.set_shader_parameter("frame_texture",texture)
	var tint: Color = Entity.ELEMENT_TINTS.get(entity.primary_element if entity!=null else "",Color.WHITE)
	if tint!=_shown_tint:
		_shown_tint = tint
		crack_material.set_shader_parameter("element_tint",tint)
		halo_material.set_shader_parameter("element_tint",tint)
