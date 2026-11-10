class_name SlimeMotion
extends Creature
## The Slime's body, sprite and motion; no mind and no damage model (SlimeBrain,
## its composed brain: a child node it wires in `configure`, ticking after the
## body). A Creature (creature-architecture.md section 9, user 2026-10-18:
## hostile, wild, it spits `gel_lump`): its record and world contact are the
## base's, its look is the look part (CreatureLook) in its form's profile.
## It has no feet: it hops by its gait table (GaitWalker; locomotion rework,
## user 2026-10-09). The way lies in the air alone: on the ground its base
## stands, and the body steps on with each pose of a flight. Its facing turns
## at a takeoff or with a hop on the spot, never on the ground. A hop's height
## is its clip's (height_px per pose, stepped with the pose). By its element it
## wears a form (SlimeForm: its own frames, a glow, a light).
signal marker_reached(name: String)
signal contact_hit(target: Node3D)
## Its spit left it (the spit clip's release): from where, along which way.
signal spat(from: Vector3, direction: Vector3)

const DATA_ROOT := "res://assets/runtime/creatures/slime/v4/"
## Its kind in game/data/creatures/kinds.json.
const KIND := "slime"
## The player's body radius (contact_reach).
const PlayerScript := preload("res://scripts/gameplay/player.gd")
const IDLE := "idle"
## state while the gait walker leads: its clip and pose show.
const WALK := "walk"
const DEATH := "death"
const SPIT := "spit"
## The clip of a duck under a blow (it runs flat and rights itself).
const DUCK := "idle_melt"
## Its gaits (library.json runtime.gaits): the calm hop with a rest between
## two hops, and the chain of the chase.
const GAIT_CALM := "hop"
const GAIT_CHASE := "bound"
## The lunge and its looks: the same way, timing and events.
const LUNGES: Array[String] = ["attack","attack_low","attack_high"]
## One-shots shown in a pause; anything it wants to do breaks them off.
const IDLE_VARIANTS: Array[String] = ["idle_look","idle_bubble","idle_melt","idle_shiver"]
## Clips that play once and then hand back to the idle (death holds its last pose).
const ONE_SHOT_INTERRUPTS: Array[String] = ["hurt","spawn"]
## Its rest (SlimeBrain: the leaf slime at night): it settles, sleeps in a
## loop and rights itself. A form without these clips rests in its stance.
const SLEEP_START := "sleep_start"
const SLEEP := "sleep"
const SLEEP_STOP := "sleep_stop"
const SLEEP_CLIPS: Array[String] = [SLEEP_START,SLEEP,SLEEP_STOP]
## World metres per texel (user 2026-09-29, prop stage: the normal slime
## reads 0.7 m beside the player; SlimeBrain.SIZES scale the classes).
const PIXEL_SIZE := 0.0144
## Body of the normal class at 0.7 m (user 2026-09-29: collision, depth, grass
## push and contact shadow follow the visible size); set_body_scale scales it
## per SlimeBrain size class.
const BODY_RADIUS := 0.27
const BODY_HEIGHT := 0.67
const CONTACT_SHADOW_SIZE := Vector2(0.46,0.23)
const PUSH_RADIUS := 0.29
## Share of its height the slime sinks into snow or sand at most: its eyes
## sit low on the body and stay free (GroundCoverField.SINK_META).
const COVER_SINK_SHARE := 0.1
## A slime that does not sink (`sinks`) caps a layer this far over its base
## (m): 0 would hide it as deep as the layer lies.
const NO_SINK_M := 0.005
## A lunge touches the player when the centres come within both body radii
## plus CONTACT_MARGIN (bodies collide, so the reach must exceed their sum).
const CONTACT_MARGIN := 0.27
## Footfall weight of the normal class (Footfalls: 1 is the Rifthollow).
const WEIGHT := 0.5
## The gravity a slime killed in the air falls with (texels/s²).
const DEATH_FALL := 160.0
## Where its spit leaves it: this share of its body height up, a body radius ahead.
const MOUTH_HEIGHT_SHARE := 0.55
## Its voice by its size (user 2026-10-09: a small one sounds higher, a large
## one lower): pitch = body scale to this power.
const PITCH_BY_SCALE := -0.45
## Its sounds (A8; all pitched by its size): leaving and meeting the ground,
## a blow, its death, the duck, and per own clip the pose a sound is heard on
## (the spit's swelling and its fling, the idle variants).
const SOUND_HOP := &"sfx_cr_slime_hop"
const SOUND_LAND := &"sfx_cr_slime_land"
const SOUND_HURT := &"sfx_cr_slime_hurt"
const SOUND_DEATH := &"sfx_cr_slime_death"
const SOUND_DUCK := &"sfx_cr_slime_duck"
const POSE_SOUNDS := {
	"spit":{0:&"sfx_cr_slime_spit_swell",4:&"sfx_cr_slime_spit"},
	"idle_look":{0:&"sfx_cr_slime_idle"},"idle_melt":{1:&"sfx_cr_slime_idle"},"idle_shiver":{0:&"sfx_cr_slime_idle"},
	"idle_bubble":{4:&"sfx_cr_slime_bubble"}}
## A wish's direction shorter than this (squared) is no direction.
const MIN_WAY_SQ := 0.0001
## Float sums of pose times (ms) and a height that counts as the ground (texels).
const TIME_EPS := 0.00001
const GROUND_PX := 0.001

var data: Dictionary
var visual := AnimatedSprite3D.new()
var walker: GaitWalker
var state := IDLE
var time_ms := 0.0
var height_px := 0.0
var dead := false
var falling_after_death := false
var fall_speed := 0.0
## What its driver wants: a way and its gait (request_walk), or, standing, a
## look (look_toward; hurried: a wide turn is the high hop).
var moving := false
var desired_direction := Vector3.ZERO
var gait := GAIT_CALM
var look_direction := Vector3.ZERO
var hurried := false
## The lunge's way, taken where it begins.
var committed_direction := Vector3.ZERO
## The lunge's length against the normal size class's (SlimeBrain.reach; user
## 2026-10-09: it follows the class's reach like its damage and its range).
var lunge_scale := 1.0
## A lunge or the spit asked for (its clip; ""): it starts from the stance,
## turned to its aim.
var pending := ""
var aim := Vector3.ZERO
var hit_ids := {}
## It ducks under a blow (duck): the clip runs through, whatever it wants
## meanwhile, and is heard by the duck's own sound alone.
var ducking := false
## It rests (sleep, wake): the sleep's loop shows until it is woken.
var asleep := false
## Whether it sinks into snow and sand (a frost slime does not, SlimeBrain).
var sinks := true
var contact_targets: Array[Node3D] = []
var paused := false
var locomotion_enabled := true
var preview_loop := false
## Its element (set_element): the colour of its gel (Entity.ELEMENT_TINTS,
## mapped through the palette ramp) and the form it wears; flash 0..1 = hit flash.
var element := ""
var element_tint := Color.WHITE
var form := SlimeForm.new()
var flash := 0.0
var marker_log: Array[String] = []
## Its look's body pass (the palette ramp), sun shadow twin and contact
## shadow (the base's creature_look; kept for what reads them).
var eye_material: ShaderMaterial
var sun_shadow: SpriteSunShadow
var contact_shadow: ContactShadow
## What it tells its look each frame (CreatureLook.present) and the flash
## its body pass shows.
var _look_state := CreatureLookState.new()
var _shown_flash := 0.0
var body_scale := 1.0
## Set by its driver (SlimeBrain, from the slime's ActorContact): the share of
## its speed the ground leaves it (wading) and the sprite's lift over the body
## while it falls down a drop or eases after a step (m).
var pace := 1.0
var ground_lift := 0.0
## (amount, from, element, push, attacker) -> float damage dealt: what a blow
## does to this slime (SlimeBrain.take_hit); unset: nothing.
var hit_handler: Callable
## Its brain's rule for damage over time (SlimeBrain.take_steady).
var steady_handler: Callable
var body_radius := BODY_RADIUS
var capsule := CapsuleShape3D.new()
var body_shape := CollisionShape3D.new()

func _ready() -> void:
	add_to_group(GaitWalker.GROUP)
	take_spec(KIND)
	body_shape.shape = capsule
	add_child(body_shape)
	_dress()

## Whether it is dressed and can live: its kind known and its look bound
## (fails closed: an undressed body is inert, its brain does not start it).
func dressed() -> bool:
	return creature_look!=null and not data.is_empty()

## Its element: the colour of its gel and the form it wears (SlimeForm). Set
## while it stands (its spawn): the form brings its own frames.
func set_element(of_element: String) -> void:
	element = of_element
	if contact_shadow!=null: _dress()

## The palette ramp's constants of an export (library.json palette_ramp) on a
## material of the ramp shader (the Slime, its lump).
static func set_ramp(material: ShaderMaterial, library_data: Dictionary) -> void:
	var ramp: Dictionary = library_data.get("palette_ramp",{})
	for key: String in ["lo","hi","dark","mid","white"]:
		if ramp.has(key): material.set_shader_parameter("ramp_"+key,float(ramp[key]))
	for key: String in ["outline_max","eye_min"]:
		if ramp.has(key): material.set_shader_parameter(key,float(ramp[key]))

## Loads the frames of its element's form (one library and one set of frames
## for every slime of a form: read-only, shared) and dresses it: its look in
## the form's profile, bound on the first dress, shown anew on the sprite at
## a later one. Upright (Y-axis) billboard like every other world sprite, lit
## by the scene so it darkens at night; grey bands map onto the element ramp
## and only the eyes keep a faint glow. A body whose kind or look cannot be
## had is left inert (fails closed).
func _dress() -> void:
	if form.light!=null: form.light.queue_free()
	element_tint = Entity.ELEMENT_TINTS.get(element,Color.WHITE)
	form = SlimeForm.new(element,Creature.library_of(DATA_ROOT).data)
	var library: Dictionary = Creature.library_of(SlimeForm.root(DATA_ROOT,element))
	if spec==null or not LookContract.loaded(library):
		_inert()
		return
	var profile := form.look_profile(library.data)
	var radius := BODY_RADIUS*body_scale*form.radius()
	if creature_look==null:
		var look := CreatureLook.new(profile)
		if not look.bind(self,visual,library,PIXEL_SIZE*body_scale,radius,CONTACT_SHADOW_SIZE):
			_inert()
			return
		creature_look = look
	elif not creature_look.rebind(library,profile,radius):
		_inert()
		return
	eye_material = creature_look.passes[0]
	sun_shadow = creature_look.sun_shadow
	contact_shadow = creature_look.contact_shadow
	# The sprite stands on its pivot pixel, the same in every direction.
	creature_look.pivot(facing)
	data = library.data
	creature_look.style.body_uniforms = {"element_tint":element_tint,"flash":flash}
	_shown_flash = flash
	creature_look.restyle()
	walker = GaitWalker.new(data,facing)
	form.dress(self)
	_apply_body()
	render_pose()

## It cannot be dressed: no tick, nothing shown (its brain sees `dressed`);
## its sprite goes with the body (it was never bound to a look).
func _inert() -> void:
	data = {}
	visual.visible = false
	if visual.get_parent()==null: add_child(visual)
	set_physics_process(false)
	set_process(false)

## Sprite, collision, depth, grass push and contact shadow at one scale
## (SlimeBrain size classes). Before _ready it is only stored; _ready applies it.
func set_body_scale(factor: float) -> void:
	body_scale = factor
	if contact_shadow!=null: _apply_body()

func _apply_body() -> void:
	body_radius = BODY_RADIUS*body_scale*form.radius()
	visual.pixel_size = PIXEL_SIZE*body_scale
	capsule.radius = body_radius
	capsule.height = maxf(body_radius*2.0,BODY_HEIGHT*body_scale)
	body_shape.position.y = capsule.height*0.5
	contact_shadow.base_size = CONTACT_SHADOW_SIZE*body_scale
	contact_shadow.follow(visual.position.y)
	# Sprite depth rule (A4): depth from the body capsule's front, on every pass.
	creature_look.style.uniforms["depth_radius"] = body_radius
	creature_look.restyle()
	set_meta(GroundCoverField.DEPTH_RADIUS_META,body_radius)
	set_meta(GroundCoverField.PUSH_RADIUS_META,PUSH_RADIUS*body_scale)
	set_meta(GroundCoverField.SINK_META,capsule.height*COVER_SINK_SHARE if sinks else NO_SINK_M)
	form.fit(self)

## A blow met the body (WorldImpacts): its driver decides what it does.
func take_hit(amount: float, from: Vector3, blow_element: String = "", push: float = 0.0, attacker: Node = null) -> float:
	return float(hit_handler.call(amount,from,blow_element,push,attacker)) if hit_handler.is_valid() else 0.0

## Damage over time from its status (ActorContact), handed to its brain.
func take_steady(amount: float, steady_element: String) -> void:
	if steady_handler.is_valid(): steady_handler.call(amount,steady_element)

## Its footfall weight (Footfalls), grown with its size class.
func footfall_weight() -> float:
	return WEIGHT*body_scale

## Centre distance at which a lunge touches the player.
func contact_reach() -> float:
	return body_radius+PlayerScript.BODY_RADIUS+CONTACT_MARGIN

## The pace of a gait for this slime (m/s): its hops grow with its size
## (user 2026-10-09), the beat is the same.
func speed_of(gait_name: String) -> float:
	return walker.speed_of(gait_name)*body_scale

## The way it still makes at most when told to stop in `gait_name` (m): what
## it must see ahead (lava).
func stop_reach(gait_name: String) -> float:
	return walker.stop_reach(gait_name)*body_scale

## The clip shown: the walker's while it leads, else its own.
func shown_clip() -> String:
	return walker.clip if state==WALK and walker!=null and not walker.clip.is_empty() else (IDLE if state==WALK else state)

func shown_pose() -> int:
	return walker.pose if state==WALK and walker!=null and not walker.clip.is_empty() else frame_at(time_ms)

func duration_ms() -> float:
	var total := 0.0
	for t in data.timing_ms[state]: total += float(t)
	return total

func frame_at(t: float) -> int:
	var total := 0.0
	var times: Array = data.timing_ms[state]
	for i in times.size():
		total += float(times[i])
		if t<total: return i
	return times.size()-1

func begin(clip: String) -> void:
	state = clip
	time_ms = 0.0
	ducking = false
	_pose_sound(0)
	if clip in LUNGES:
		hit_ids.clear()
		committed_direction = aim
	if data.get("events",{}).has(clip):
		marker_log.clear()
		emit_marker("anticipation")
	render_pose()

## Whether what shows stands on the ground and may be broken off there: the
## base stands, and no curve or turn is under way (their poses show the body
## turned in the facing it leaves).
func _may_cut() -> bool:
	if height_px>GROUND_PX or ducking: return false
	if state!=WALK: return state==IDLE or state in IDLE_VARIANTS or state in SLEEP_CLIPS
	return walker.resting() or not (walker.runtime.turns.has(walker.clip) or walker.clip==str(walker.runtime.stand_turns.hop))

## Hit reaction: breaks off the idle and a hop on the ground only (user decision 2026-09-25).
func play_hurt() -> bool:
	if dead or not data.timing_ms.has("hurt") or not (state=="hurt" or _may_cut()): return false
	walker.halt()
	asleep = false
	begin("hurt")
	_sfx(SOUND_HURT)
	return true

## It ducks under a blow (a puddle form, SlimeBrain): it runs flat where it
## stands. False where it cannot (in the air, mid turn, acting).
func duck() -> bool:
	if dead or acting() or not _may_cut() or not data.timing_ms.has(DUCK): return false
	walker.halt()
	begin(DUCK)
	ducking = true
	_sfx(SOUND_DUCK)
	return true

## Emerges from the ground; locomotion and attacks wait until it has finished.
func play_spawn() -> void:
	if dead or not data.timing_ms.has("spawn"): return
	height_px = 0.0
	begin("spawn")

## An idle variant in a pause (IDLE_VARIANTS); false when it is doing something.
func play_variant(clip: String) -> bool:
	if dead or state!=IDLE or not walker.resting() or not pending.is_empty() or not data.timing_ms.has(clip): return false
	begin(clip)
	return true

## It lies down to rest where it stands and sleeps until it is woken. False
## while it cannot (in the air, turning, acting).
func sleep() -> bool:
	if dead or asleep: return asleep
	if acting() or not walker.resting() or not _may_cut(): return false
	asleep = true
	moving = false
	if data.timing_ms.has(SLEEP_START) and data.timing_ms.has(SLEEP): begin(SLEEP_START)
	elif state!=IDLE: begin(IDLE)
	return true

## It wakes and rights itself; `at_once`: it is up without that (startled).
func wake(at_once: bool = false) -> void:
	if not asleep: return
	asleep = false
	if state in SLEEP_CLIPS: begin(IDLE if at_once or not data.timing_ms.has(SLEEP_STOP) else SLEEP_STOP)

func busy() -> bool:
	return state in ONE_SHOT_INTERRUPTS or ducking or state==SLEEP_STOP

## It wants to go along `direction` in `gait_name` (zero: to stand).
func request_walk(direction: Vector3, gait_name: String = GAIT_CALM) -> void:
	if dead or not direction.is_finite(): return
	moving = direction.length_squared()>MIN_WAY_SQ
	gait = gait_name
	if moving:
		desired_direction = Vector3(direction.x,0,direction.z).normalized()
		look_direction = Vector3.ZERO

## Standing, it turns to look along `direction` (zero: as it stands);
## `in_a_hurry`: a wide turn is one high hop (a fight).
func look_toward(direction: Vector3, in_a_hurry: bool = false) -> void:
	look_direction = Vector3(direction.x,0,direction.z)
	hurried = in_a_hurry

## A lunge along `direction` in the look `clip` (LUNGES): it starts from the
## stance once it has turned to its aim. False while one is asked for or runs.
func request_attack(direction: Vector3, clip: String = "attack") -> bool:
	return _request(clip if clip in LUNGES and data.timing_ms.has(clip) else LUNGES[0],direction)

## The spit along `direction`; `spat` tells where it leaves the slime.
func request_spit(direction: Vector3) -> bool:
	return data.timing_ms.has(SPIT) and _request(SPIT,direction)

func _request(clip: String, direction: Vector3) -> bool:
	if dead or acting() or not direction.is_finite(): return false
	var flat := Vector3(direction.x,0,direction.z)
	if flat.length_squared()<MIN_WAY_SQ: return false
	aim = flat.normalized()
	pending = clip
	return true

## A lunge or the spit that waits for its start follows its foe: its aim
## turns to `direction` until the clip begins.
func re_aim(direction: Vector3) -> void:
	var flat := Vector3(direction.x,0,direction.z)
	if not pending.is_empty() and flat.length_squared()>=MIN_WAY_SQ: aim = flat.normalized()

## A lunge or the spit is asked for or under way.
func acting() -> bool:
	return not pending.is_empty() or state in LUNGES or state==SPIT

## It dies and melts where it stands; `quiet`: without its death's sound (a
## slime whose time of day is over melts away).
func kill(quiet: bool = false) -> void:
	if dead: return
	dead = true
	asleep = false
	pending = ""
	moving = false
	hit_ids.clear()
	walker.halt()
	form.darken()
	if state==WALK: begin(IDLE)
	falling_after_death = height_px>GROUND_PX
	fall_speed = 0.0
	if not quiet: _sfx(SOUND_DEATH)
	if not falling_after_death: begin(DEATH)

func hit_window(t: float) -> bool:
	if dead or not state in LUNGES: return false
	var events: Dictionary = data.events[state]
	return t>=float(events.active_start) and t<float(events.active_end)

## The lunge touches `target` (once per lunge). The caller says that the hit
## window was open: _advance_own tests it where a step begins, so the step
## that ends on the window's end, and carries the last leap, still counts.
func register_hit(target: Node3D) -> bool:
	if not is_instance_valid(target) or hit_ids.has(target.get_instance_id()): return false
	hit_ids[target.get_instance_id()] = true
	contact_hit.emit(target)
	return true

func emit_marker(label: String) -> void:
	marker_log.append(label)
	marker_reached.emit(label)
	if state==SPIT and label=="release":
		var mouth := global_position+aim*body_radius+Vector3.UP*BODY_HEIGHT*body_scale*MOUTH_HEIGHT_SHARE
		spat.emit(mouth,aim)

func advance(delta: float) -> void:
	if paused or not is_finite(delta) or delta<=0: return
	if falling_after_death:
		fall_speed += DEATH_FALL*delta
		height_px = maxf(0,height_px-fall_speed*delta)
		visual.position.y = CardinalFacing.upright_metres(height_px,visual.pixel_size)+ground_lift
		if height_px<=0:
			falling_after_death = false
			begin(DEATH)
		return
	var from := global_position
	if not dead and (state==IDLE or state==WALK or state in IDLE_VARIANTS): _advance_led(delta)
	else: _advance_own(delta)
	# The pace of this step, for what reads a body's speed (cover particles).
	velocity = Vector3(global_position.x-from.x,0.0,global_position.z-from.z)/delta
	render_pose()

## The stance and the hops: the gait walker leads. It turns and hops as its
## driver wants; a lunge or the spit starts from the stance, turned to its aim.
func _advance_led(delta: float) -> void:
	# A duck runs through: nothing it wants meanwhile reaches the walker.
	if ducking:
		_advance_own(delta)
		return
	var acts := not pending.is_empty()
	if (acts or state in IDLE_VARIANTS and (moving or not look_direction.is_zero_approx())) and _may_cut():
		walker.halt()
		if state!=IDLE: begin(IDLE)
	var way := desired_direction if moving and not acts else Vector3.ZERO
	var look := aim if acts else look_direction
	var stride := walker.step(delta,way,gait,look,pace,acts or hurried) if not walker.led else walker.step(delta,walker.led_way,walker.led_gait,walker.led_look,pace)
	facing = walker.facing
	if locomotion_enabled: _move(stride*body_scale,delta)
	if walker.resting():
		if state==WALK: begin(IDLE)
		_set_height(0.0)
		if acts and OctantFacing.from_world(aim,facing)==facing:
			var clip := pending
			pending = ""
			begin(clip)
			return
		_advance_own(delta)
		return
	state = WALK
	_set_height(float(data.height_px[walker.clip][walker.pose]))

## Its own clips (idle, variants, hurt, spawn, death, the lunges, the spit) on
## their own time, split at pose ends and events so that none is skipped. A
## lunge's way is made where a pose of its flight ends.
func _advance_own(delta: float) -> void:
	var remaining := delta*1000.0
	while remaining>TIME_EPS:
		var finish := duration_ms()
		if time_ms>=finish-TIME_EPS:
			if state==DEATH: return
			begin(_next_clip())
			finish = duration_ms()
		var pose := frame_at(time_ms)
		var pose_end := 0.0
		for i in pose+1: pose_end += float(data.timing_ms[state][i])
		var boundary := minf(finish,pose_end)
		var events: Dictionary = data.get("events",{}).get(state,{})
		for key: String in events:
			var moment := float(events[key])
			if moment>time_ms+TIME_EPS: boundary = minf(boundary,moment)
		var step_ms := minf(remaining,boundary-time_ms)
		if step_ms<=0: break
		var active := hit_window(time_ms)
		var before := global_position
		var start_ms := time_ms
		# Exactly onto the boundary reached: a float sum just short of a pose's
		# end would show that pose again and make its way twice.
		time_ms = boundary if step_ms>=boundary-time_ms else time_ms+step_ms
		remaining -= step_ms
		if time_ms>=pose_end: _leap(pose,delta)
		if active:
			for target in contact_targets:
				if not is_instance_valid(target): continue
				var nearest := Geometry3D.get_closest_point_to_segment(target.global_position,before,global_position)
				if nearest.distance_to(target.global_position)<=contact_reach():
					register_hit(target)
					if dead: return
		if not dead:
			# An event fires in the one step that crosses it by the boundaries' TIME_EPS (one at the
			# play's start with its first step), not again where the next tick lands exactly on it.
			for key: String in events:
				var moment := float(events[key])
				if key!="anticipation" and (start_ms<moment-TIME_EPS or start_ms==0.0) and time_ms>=moment-TIME_EPS: emit_marker(key)
			if frame_at(time_ms)!=pose: _pose_sound(frame_at(time_ms))
		_set_height(float(data.height_px[state][frame_at(time_ms)]))

## The clip its own clip hands over to where it ends: the sleep's loop while
## it rests, else the stance.
func _next_clip() -> String:
	if state in LUNGES and preview_loop: return state
	return SLEEP if asleep and (state==SLEEP_START or state==SLEEP) else IDLE

## A lunge's pose ended: the body makes that pose's way (library.json
## travel_m, times lunge_scale) along the way the lunge took.
func _leap(pose: int, delta: float) -> void:
	if dead or not locomotion_enabled or not state in LUNGES or committed_direction.is_zero_approx(): return
	var metres := GaitMotion.pose_travel(data,state,pose).y
	if metres>0.0: _move(committed_direction*metres*lunge_scale*pace,delta)

## The body makes `way` of this step (`delta`) as its world contact steers it
## (ActorContact.steer: no hop into deep water by itself; shoved in, it
## paddles ashore and hops out onto the bank), or as it is without one.
func _move(way: Vector3, delta: float) -> void:
	if contact!=null:
		var steered := contact.steer(Vector2(way.x,way.z)/delta,way.length())*delta
		way = Vector3(steered.x,0.0,steered.y)
	if way.is_zero_approx(): return
	move_and_collide(way)
	# A pose's way is a step, drawn at once (ActorContact.stepped).
	reset_physics_interpolation()

## The hop's height with the pose shown; leaving and meeting the ground is heard.
func _set_height(texels: float) -> void:
	var airborne := height_px>GROUND_PX
	height_px = texels
	if not airborne and texels>GROUND_PX:
		# The chain is heard by its landings alone (user 2026-10-09: two sounds every 0.6 s are too dense).
		if not (state==WALK and walker.gait==GAIT_CHASE): _sfx(SOUND_HOP)
	elif airborne and texels<=GROUND_PX:
		_sfx(SOUND_LAND)
		# A form's own landing sound is heard where its lunge lands alone (user 2026-10-09: with every hop it is too dense).
		if state in LUNGES and form.land_sound()!=&"": _sfx(form.land_sound())
		var falls := Footfalls.of(self)
		if falls!=null:
			falls.land(global_position,footfall_weight(),0.0,walker.heading(),Footfalls.CREATURE_STEP_DB)
			# Each hop's landing is its mark in a ground layer (its kind's print:
			# "hop"). While its contact holds it in the air (a fall, a hop over a
			# step) the clip's end is no landing: the touch-down brings the
			# crater (Footfalls.follow).
			if contact==null or not (contact.airborne() or contact.aloft):
				falls.crater(global_position,float(get_meta(GroundCoverField.PUSH_RADIUS_META,body_radius))*GroundCoverPrints.LAND_SHARE,footfall_weight())

## The sound of the pose `pose` of its own clip beginning (POSE_SOUNDS).
func _pose_sound(pose: int) -> void:
	var sound: Variant = POSE_SOUNDS.get(state,{}).get(pose)
	if sound!=null and not ducking and not dead: _sfx(sound)

## Positional creature sound (A8), pitched by its size; silent outside a scene with an AudioDirector.
func _sfx(id: StringName) -> void:
	var audio := AudioDirector.of(self)
	if audio!=null: audio.play(id,global_position,0.0,pow(body_scale,PITCH_BY_SCALE))

## Its clip and pose on the sprite, then its look: lift -> sprite -> twin ->
## contact shadow, and the hit flash on its body pass when it changed.
func render_pose() -> void:
	if data.is_empty() or creature_look==null: return
	var animation := shown_clip()+"_"+facing
	if not visual.sprite_frames.has_animation(animation): return
	visual.animation = animation
	visual.pause()
	visual.set_frame_and_progress(shown_pose(),0)
	_look_state.lift = CardinalFacing.upright_metres(height_px,visual.pixel_size)+ground_lift
	creature_look.present(_look_state)
	if flash!=_shown_flash:
		_shown_flash = flash
		creature_look.style.body_uniforms["flash"] = flash
		creature_look.restyle()

func _physics_process(delta: float) -> void:
	delta = SimTiers.step(self,delta)
	if delta<=0.0: return
	advance(delta)
	form.look(self,delta)
