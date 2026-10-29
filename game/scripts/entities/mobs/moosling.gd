class_name Moosling
extends Creature
## Friendly M4 reference Entity: curious, cautious, tameable companion.
## Trust grows from calm proximity; E (interact) tames it once it trusts
## the player; a tamed Moosling follows. No attack; a blow hurts it, but it
## is never defeated (EnduringVitals: exhausted, it flees at the trot).

signal tamed(moosling: Moosling)

enum State { IDLE, WANDER, CURIOUS, WARY, FOLLOW }
const STATE_NAMES := ["IDLE","WANDER","CURIOUS","WARY","FOLLOW"]
const Typography = preload("res://scripts/presentation/duskroot_typography.gd")
## Blender-pipeline rebuild (user decisions 2026-09-26): eight directions
## (OctantFacing), library.json schema 2
## (tools/blender_pixel/characters/moosling/character.json is the source).
## It walks by its gaits (locomotion quality rule, user 2026-10-01/02;
## GaitWalker): the waddle, a trot behind the player, the flight from a
## hectic one and a sprint to catch up, with starts, stops, gait changes,
## curves and turns on the spot (in steps when it is calm, with a hop when
## it is in a hurry), all at the world's 100 ms beat; its feet stay planted
## and each has its own ground contact (ActorFeet). The gaits' paces come
## with the clips (library.json runtime.gaits).
## A Creature (creature-architecture.md section 8, user 2026-10-18: passive,
## wild; a tamed one's companionship stays on its entity): its look is the
## look part (CreatureLook) on the one builder's library.
const DATA_ROOT := "res://assets/runtime/creatures/moosling/v4/"
## Its kind in game/data/creatures/kinds.json.
const KIND := "moosling"
## Its halo's radius (texels; the halo shader's own, the Moosling never set
## another).
const HALO_RADIUS := 2.0
## Its gaits by what it does (library.json runtime.gaits, user 2026-10-02:
## the paces stay): wandering and stepping up to the player, fleeing a
## hectic one, following a tamed player and catching up with a running one.
const GAIT_WANDER := "walk"
const GAIT_FLEE := "flee"
const GAIT_FOLLOW := "trot"
const GAIT_CATCH_UP := "sprint"
## Exhausted, it flees slower (user 2026-10-14): at the trot.
const GAIT_WEARY := "trot"
## A wander leg gives up after this distance at the waddle's pace (a timeout).
const WANDER_LEG_METRES := 5.5
## A wander leg ends this close to its goal (m): wider than the curve it
## walks, so it never circles a goal it cannot step on.
const WANDER_ARRIVE_M := 0.5
const CURIOUS_RADIUS := 7.0
## Curious, it steps up to COMFORT_DISTANCE of the player; standing, it sets
## out again only beyond COMFORT_SLACK more (no start and stop on the spot
## when the player sways at that distance).
const COMFORT_DISTANCE := 2.4
const COMFORT_SLACK := 0.5
const WARY_RADIUS := 5.0
const SAFE_DISTANCE := 7.5
const TRUST_RADIUS := 4.0
const TRUST_NEEDED := 10.0
const INTERACT_RADIUS := 2.6
## A companion sets out after the player beyond FOLLOW_FAR and trots up to
## FOLLOW_NEAR; beyond FOLLOW_SPRINT it sprints until it is back within
## FOLLOW_FAR.
const FOLLOW_NEAR := 2.0
const FOLLOW_FAR := 3.2
const FOLLOW_SPRINT := 4.5
## A companion rejoins the player by a jump through the rift only from really
## far away (user 2026-10-01: no teleporting otherwise): well beyond the
## screen. Blocked by a cliff or a wall, it waits FOLLOW_WAIT_SECONDS after
## FOLLOW_STUCK_SECONDS without progress, then tries again.
const FOLLOW_TELEPORT := 30.0
const FOLLOW_STUCK_SECONDS := 1.2
const FOLLOW_WAIT_SECONDS := 2.0
## Making less than this share of its way toward the player counts as stuck;
## the way wanted and the way made are weighed over STUCK_WINDOW_S, from
## STUCK_MIN_M wanted on.
const STUCK_SPEED_SHARE := 0.25
const STUCK_WINDOW_S := 0.5
const STUCK_MIN_M := 0.05
## Footfall weight (Footfalls: 1 is the Rifthollow).
const WEIGHT := 0.4
## Its own step sound is heard every STEP_GAP_M of the way, on the foot set
## down there (user 2026-10-02; print, dust and splash fall with every foot).
const STEP_GAP_M := 0.3
## Body at the 0.9 m size (user 2026-09-29: collision, depth, shadow and
## prompt follow the visible size).
const BODY_RADIUS := 0.16
const BODY_HEIGHT := 0.58
const CONTACT_SHADOW_SIZE := Vector2(0.29,0.15)
## Grass push radius: the default 0.5 m x the body's size ratio (0.525).
const PUSH_RADIUS := 0.26
const PROMPT_HEIGHT := 1.3

## Its health: hurt by blows, never defeated, recovering (simulation).
var vitals: EnduringVitals
var data: Dictionary
var visual := AnimatedSprite3D.new()
var prompt: InteractPrompt
var state := State.IDLE
## A8 sounds: startle, curiosity and joy on state changes, soft steps, murmurs.
var _voice := CreatureVoice.new({"WARY": &"sfx_cr_moos_startle", "CURIOUS": &"sfx_cr_moos_idle", "FOLLOW": &"sfx_cr_moos_happy"},
	&"sfx_cr_moos_walk",0.0,&"sfx_cr_moos_idle",PackedStringArray(["IDLE","WANDER"]),8.0,18.0)
## Its whimper when a blow takes health (user 2026-10-15).
const HURT_SOUND := &"sfx_cr_moos_hurt"
## Its walk by the gaits and its feet on the ground.
var walker: GaitWalker
var feet: ActorFeet
## World metres on the ground per metre of depth its sprites show (GaitMotion).
var depth_share := 1.0
## The clip shown (without its direction).
var shown_clip := "idle"
var player: CharacterBody3D
var home := Vector3.ZERO
var trust := 0.0
var timer := 1.0
var wander_to := Vector3.ZERO
var rng_state := 1
var stuck_time := 0.0
var wait_time := 0.0
## The way wanted and the way made lately (m, fading over STUCK_WINDOW_S).
var _wanted_m := 0.0
var _made_m := 0.0
var _set_down := true
## What it wants this step (its mind, or who leads its walk: GaitWalker.lead).
var _way := Vector3.ZERO
var _look := Vector3.ZERO
var _gait := GAIT_WANDER
## Its look's body pass and contact shadow (the base's creature_look).
var crack_material: ShaderMaterial
var contact_shadow: ContactShadow
## What it tells its look each frame (CreatureLook.present).
var _look_state := CreatureLookState.new()
## One-shot joy jump after taming (clip "tame"); the body stays put meanwhile.
var tame_playing := false

func configure(record: Entity, local_player: CharacterBody3D, ground: Callable, seed_value: int) -> void:
	entity = record
	vitals = EnduringVitals.new(record)
	_voice.hurt_id = HURT_SOUND
	player = local_player
	contact = ActorContact.new(self,BODY_RADIUS,ground)
	Footfalls.follow(self,contact,WEIGHT)
	rng_state = seed_value|1
	home = global_position
	if is_node_ready(): _show_health()

## Its health on the HUD (MobBars: numbers, and a bar after the first blow);
## once, whether it is configured before or after it comes into the world.
func _show_health() -> void:
	MobBars.show_creature(entity,self,BODY_HEIGHT,Callable())

## Its look: crack glow and halo in the crack shader's own colour and
## strength, the halo's radius its own (CreatureLookProfile).
static func look_profile() -> CreatureLookProfile:
	var profile := CreatureLookProfile.new()
	profile.halo_radius = HALO_RADIUS
	return profile

func _ready() -> void:
	# Stands in the ground cover (pushes and tramples it).
	add_to_group(GroundCoverField.ACTOR_GROUP)
	add_to_group(GaitWalker.GROUP)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,BODY_RADIUS)
	set_meta(GroundCoverField.PUSH_RADIUS_META,PUSH_RADIUS)
	collision_layer = PhysicsLayers.MOBS
	collision_mask = PhysicsLayers.MOB_MASK
	# Its kind's traits and its library (the one builder's, shared by every
	# Moosling); one that cannot be shown leaves an inert body (fails closed).
	take_spec(KIND)
	var library := Creature.library_of(DATA_ROOT)
	if spec==null or not LookContract.loaded(library):
		set_physics_process(false)
		set_process(false)
		return
	data = library.data
	# Lit like the ground it stands on (WorldSpriteLight rule): at night the body
	# darkens; only the cracks glow in the element tint (lit pass + additive pixel
	# halo), its look part; depth from the body capsule's front (A4).
	creature_look = CreatureLook.new(look_profile())
	if not creature_look.bind(self,visual,library,float(data.pixel_size),BODY_RADIUS,CONTACT_SHADOW_SIZE):
		set_physics_process(false)
		set_process(false)
		return
	crack_material = creature_look.passes[0]
	contact_shadow = creature_look.contact_shadow
	visual.animation_finished.connect(_on_animation_finished)
	visual.play("idle_south")
	# The sprite stands on its pivot pixel, the same in every direction.
	creature_look.pivot(facing)
	walker = GaitWalker.new(data,facing)
	depth_share = GaitMotion.depth_share(float(data.camera_elevation_deg))
	# Each foot lands by itself (the print, the dust, the step); the body's
	# shadow and its push in the cover cover both feet.
	feet = ActorFeet.new()
	add_child(feet)
	feet.configure((data.feet_m[str(data.runtime.rest_clip)][0] as Array).size(),float(data.runtime.foot_radius_m),WEIGHT,Vector2.ZERO,float(data.runtime.footfall_surface_db),false)
	feet.step_gap_m = STEP_GAP_M
	feet.planted_m = float(data.runtime.foot_planted_m)
	feet.landed.connect(func(_index: int, at: Vector3, sounded: bool) -> void:
		if sounded: _voice.step(self,at))
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = BODY_HEIGHT
	shape.shape = capsule
	shape.position.y = BODY_HEIGHT*0.5
	add_child(shape)
	prompt = InteractPrompt.new()
	prompt.position.y = PROMPT_HEIGHT
	prompt.visible = false
	add_child(prompt)
	if entity!=null: _show_health()

func is_tamed() -> bool:
	return state==State.FOLLOW

func can_be_tamed() -> bool:
	return not is_tamed() and trust>=TRUST_NEEDED and _player_distance()<=INTERACT_RADIUS

func tame() -> bool:
	if not can_be_tamed():
		if not is_tamed() and _player_distance()<=INTERACT_RADIUS: react("heartbreak")
		return false
	state = State.FOLLOW
	entity.faction_id = "player_companion"
	entity.entity_revision += 1
	tame_playing = visual.sprite_frames.has_animation("tame_"+facing)
	tamed.emit(self)
	react("heart")
	return true

## Restores an already-tamed companion (save load) without the trust ritual.
func follow() -> void:
	state = State.FOLLOW
	entity.faction_id = "player_companion"

## A blow met it (WorldImpacts): it is no fighter, but the blow takes real
## health (EnduringVitals) and throws it back, and a wild one is startled and
## flees. Its player's blow leaves a companion alone. Returns the damage dealt.
func take_hit(amount: float, from: Vector3, element: String = "", push: float = 0.0, attacker: Node = null) -> float:
	if vitals==null or contact==null or spared_by(attacker): return 0.0
	contact.knock(from,push)
	if state!=State.FOLLOW:
		state = State.WARY
		react("sweat")
	var taken := vitals.take(amount,element)
	if taken>0.0: _voice.hurt(self)
	return taken

## Damage over time from its status (ActorContact); never defeated by it
## either (EnduringVitals).
func take_steady(amount: float, element: String) -> void:
	if vitals!=null: vitals.take(amount,element)

## Whether a blow of `source` passes it by (WorldImpacts): a companion's player's.
func spared_by(source: Node) -> bool:
	return vitals!=null and vitals.spares(source,player)

func _roll() -> float:
	rng_state ^= rng_state<<13
	rng_state ^= rng_state>>7
	rng_state ^= rng_state<<17
	return float(absi(rng_state)%10000)/10000.0

func _player_distance() -> float:
	if not is_instance_valid(player): return INF
	return Vector2(player.global_position.x-global_position.x,player.global_position.z-global_position.z).length()

func _player_hectic() -> bool:
	return is_instance_valid(player) and player.has_method("sprinting") and player.sprinting() or (is_instance_valid(player) and player.get("attack_active")==true)

func _physics_process(delta: float) -> void:
	if entity==null: return
	delta = SimTiers.step(self,delta)
	if delta<=0.0: return
	vitals.step(delta)
	var distance := _player_distance()
	if walker.led:
		_way = walker.led_way
		_gait = walker.led_gait
		_look = walker.led_look
	else: _think(delta,distance)
	# Shoved into deep water it paddles ashore with its walk, whatever it
	# wanted (ActorWater; its contact steers the body there).
	if contact.paddling():
		_way = contact.shore_way()
		_gait = GAIT_WANDER
		_look = Vector3.ZERO
	_walk(delta,distance)
	prompt.visible = can_be_tamed()

## Its mind: where it wants to go (_way) in which gait (_gait), or, standing,
## where it looks (_look).
func _think(delta: float, distance: float) -> void:
	var to_player := (player.global_position-global_position) if is_instance_valid(player) else Vector3.ZERO
	to_player.y = 0.0
	var way := Vector3.ZERO
	var look := Vector3.ZERO
	var gait := GAIT_WANDER
	timer -= delta
	if state!=State.FOLLOW:
		if distance<=TRUST_RADIUS and not _player_hectic():
			if trust<TRUST_NEEDED and trust+delta>=TRUST_NEEDED: react("heart")
			trust = minf(TRUST_NEEDED*1.5,trust+delta)
		elif distance<=WARY_RADIUS and _player_hectic():
			trust = maxf(0.0,trust-delta*2.0)
	match state:
		State.IDLE, State.WANDER:
			if distance<=WARY_RADIUS and _player_hectic():
				state = State.WARY
				react("alert")
			elif distance<=CURIOUS_RADIUS:
				state = State.CURIOUS
				react("alert")
			elif state==State.IDLE and timer<=0.0:
				var angle := _roll()*TAU
				wander_to = home+Vector3(cos(angle),0,sin(angle))*(1.0+_roll()*3.0)
				state = State.WANDER
				timer = WANDER_LEG_METRES/walker.speed_of(GAIT_WANDER)
			elif state==State.WANDER:
				var to_target := wander_to-global_position
				to_target.y = 0.0
				if to_target.length()<WANDER_ARRIVE_M or timer<=0.0:
					state = State.IDLE
					timer = 2.0+_roll()*3.0
				else:
					way = to_target
		State.CURIOUS:
			if _player_hectic() and distance<=WARY_RADIUS:
				state = State.WARY
			elif distance>CURIOUS_RADIUS*1.3:
				state = State.IDLE
				timer = 1.0
				react("question")
			elif distance>COMFORT_DISTANCE+(COMFORT_SLACK if walker.resting() else 0.0):
				way = to_player
			else:
				look = to_player
		State.WARY:
			if distance>=SAFE_DISTANCE or (not _player_hectic() and distance>WARY_RADIUS):
				state = State.IDLE
				timer = 1.5
				react("question")
			else:
				way = -to_player
				gait = GAIT_WEARY if vitals.exhausted() else GAIT_FLEE
		State.FOLLOW:
			wait_time = maxf(0.0,wait_time-delta)
			var following := walker.gait in [GAIT_FOLLOW,GAIT_CATCH_UP]
			if distance>FOLLOW_TELEPORT:
				# Straight below or above the player there is no direction: land south of it.
				var away := -to_player.normalized() if to_player.length_squared()>0.01 else Vector3.BACK
				global_position = player.global_position+away*FOLLOW_NEAR
				contact.reset()
				stuck_time = 0.0
				wait_time = 0.0
				_set_down = true
			elif stuck_time>FOLLOW_STUCK_SECONDS:
				stuck_time = 0.0
				wait_time = FOLLOW_WAIT_SECONDS
			elif wait_time>0.0:
				look = to_player
			elif distance>FOLLOW_SPRINT or (walker.gait==GAIT_CATCH_UP and distance>FOLLOW_FAR):
				way = to_player
				gait = GAIT_CATCH_UP
			elif distance>FOLLOW_FAR or (following and distance>FOLLOW_NEAR):
				way = to_player
				gait = GAIT_FOLLOW
			else:
				look = to_player
	_way = way
	_gait = gait
	_look = look

## Its body: the walk by its gaits along the way wanted, on the ground it
## stands on.
func _walk(delta: float, distance: float) -> void:
	var way := _way
	var look := _look
	if tame_playing:
		way = Vector3.ZERO
		look = Vector3.ZERO
	# It keeps out of lava: it must see it as far ahead as its gait needs to
	# stop; near lava it only waddles, at its edge it takes no step.
	var gait := _gait
	var ahead := walker.heading() if not walker.gait.is_empty() else way
	var reach := walker.stop_reach(walker.gait if not walker.gait.is_empty() else GAIT_WANDER)
	if walker.runtime.gaits.has(gait): reach = maxf(reach,walker.stop_reach(gait))
	if contact.lava_ahead(ahead,reach): gait = GAIT_WANDER
	if contact.lava_ahead(ahead,walker.stop_reach(GAIT_WANDER)): way = Vector3.ZERO
	# In the air of a hop or a fall its walk waits; wading and trudging slow its beat.
	var grounded := contact.air==ActorContact.Air.NONE
	var stride := walker.step(delta,way,gait,look,contact.pace()) if grounded else Vector3.ZERO
	var target := contact.steer(Vector2(stride.x,stride.z)/delta)
	velocity = Vector3(target.x,0,target.y)
	var before := global_position
	slide()
	# The way really made, after the footing guard (plate edges are no collision).
	var made := contact.guard(before)
	contact.stepped(stride)
	var heading := walker.heading()
	# What reads its pace (cover particles, a hop's speed) sees the gait's.
	velocity = heading*walker.speed_of(walker.gait) if not walker.gait.is_empty() else Vector3.ZERO
	# Cliffs, walls and doors: following into them makes no way, and a
	# player on another level (upper floor, cliff top) is out of reach: the
	# companion waits there (FOLLOW_WAIT_SECONDS).
	var fade := exp(-delta/STUCK_WINDOW_S)
	_wanted_m = _wanted_m*fade+stride.length()
	_made_m = _made_m*fade+Vector2(made.x,made.z).length()
	var other_level := is_instance_valid(player) and absf(player.global_position.y-global_position.y)>MobFooting.CLIMB
	var blocked := state==State.FOLLOW and wait_time<=0.0 and ((distance>FOLLOW_FAR and _wanted_m>=STUCK_MIN_M and _made_m<_wanted_m*STUCK_SPEED_SHARE) or other_level)
	stuck_time = stuck_time+delta if blocked else 0.0
	contact.settle(delta,heading)
	_animate(delta)
	# After a hop or a fall the contact's own landing speaks for the feet.
	if not grounded: _set_down = true
	_place_feet(heading)

## The clip it shows while its walk rests.
func _rest_clip() -> String:
	if tame_playing: return "tame"
	if state==State.CURIOUS and data.timing_ms.has("curious"): return "curious"
	return "idle"

## Shows the walk's pose, or at rest its own clips at their own pace.
func _animate(delta: float) -> void:
	_voice.update(self,STATE_NAMES[state],0.0,delta)
	facing = walker.facing
	if walker.resting():
		var base := _rest_clip()
		var clip := base+"_"+facing
		if visual.animation!=clip or not visual.is_playing():
			# The joy jump goes on from its frame when the direction changes.
			var keep := visual.frame if base=="tame" and shown_clip=="tame" else 0
			visual.play(clip)
			visual.frame = keep
		shown_clip = base
		return
	shown_clip = walker.clip
	visual.animation = walker.clip+"_"+facing
	visual.pause()
	visual.frame = walker.pose

## Its feet where the pose shown has them: each sets down by itself.
func _place_feet(heading: Vector3) -> void:
	var poses: Array = data.feet_m[shown_clip]
	var spots := GaitMotion.foot_spots(poses[mini(visual.frame,poses.size()-1)],facing,GaitMotion.ground_centre(data,global_position),depth_share)
	var lift := visual.position.y
	feet.place(spots,contact.ground_y,heading,is_visible_in_tree(),_set_down,lift)
	if contact.air==ActorContact.Air.NONE and lift<=ActorFeet.PLANTED_M: _set_down = false

func _process(_delta: float) -> void:
	if data.is_empty() or creature_look==null or visual.sprite_frames==null: return
	# The game lifts the sprite for jumps (library.json height_px, game pixels).
	var heights: Array = data.get("height_px",{}).get(shown_clip,[])
	var jump := CardinalFacing.upright_metres(float(heights[visual.frame]),visual.pixel_size) if visual.frame<heights.size() else 0.0
	# Lift -> sprite -> twin -> contact shadow, the tint when it changes; the
	# frame reaches its shaders on the sprite's own signal (FrameReader).
	_look_state.lift = jump+(contact.lift() if contact!=null else 0.0)
	var element := entity.primary_element if entity!=null else "nature"
	_look_state.tint = Entity.ELEMENT_TINTS.get(element,Color.WHITE)
	creature_look.present(_look_state)

func _on_animation_finished() -> void:
	if shown_clip=="tame":
		tame_playing = false
