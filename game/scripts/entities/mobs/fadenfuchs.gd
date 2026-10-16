class_name Fadenfuchs
extends CharacterBody3D
## Fadenfuchs: shy wild fox (Blender-pipeline creature, user decisions
## 2026-09-26, tools/blender_pixel/characters/fadenfuchs/character.json).
## Wanders, rests (sit, sleep), pounces at mice, comes closer to a calm player,
## flees a hectic one and hops up or drops down terrain steps (jump, fall).
## Each individual carries its own element: the thread lines glow in the tint.
## It walks by its gaits (locomotion quality rule, user 2026-10-01/02;
## GaitWalker): the walk, a trot on longer ways and the gallop of its flight,
## with starts, stops, gait changes, curves and turns on the spot (in steps
## when it is calm, with a hop when it is in a hurry), all at the world's
## 100 ms beat; its paws stay planted and each has its own ground contact
## (ActorFeet). The gaits' paces come with the clips (library.json
## runtime.gaits); the juvenile walks the same clips rendered smaller, so at
## 70 % of the pace (user 2026-10-04).
## A blow hurts it, but it is never defeated (EnduringVitals: exhausted, it
## flees at the trot; user 2026-10-14).
## Taming comes later as its own mechanic (user decision 2026-09-26); with it
## the companion behaviour (follow, attack against slimes, the tame clip). The
## clips are exported already and stay unused until then.

enum State { IDLE, WANDER, CURIOUS, WARY, REST, POUNCE }
const STATE_NAMES := ["IDLE","WANDER","CURIOUS","WARY","REST","POUNCE"]
const DATA_ROOT := "res://assets/runtime/creatures/fadenfuchs/v2/"
## Uniformly smaller render of the same master (70 %, user decision).
const JUVENILE_DATA_ROOT := "res://assets/runtime/creatures/fadenfuchs/v2_juvenile/"
const CRACK_SHADER := preload("res://art/shaders/character/dr_creature_crack_glow.gdshader")
const HALO_SHADER := preload("res://art/shaders/character/dr_creature_crack_halo.gdshader")
## character.json bands.thread (sRGB): the cream thread lines glow.
const THREAD_COLOUR := Vector3(250.0,242.0,214.0)
## Its gaits by what it does (library.json runtime.gaits, user 2026-10-04):
## wandering and stepping up to the player, a wander leg of WANDER_TROT_M or
## more, fleeing a hectic player.
const GAIT_WALK := "walk"
const GAIT_TROT := "trot"
const GAIT_FLEE := "flee"
const WANDER_TROT_M := 3.0
## Exhausted, it flees slower (user 2026-10-14): at the trot.
const GAIT_WEARY := GAIT_TROT
## A wander leg gives up after this distance at its gait's pace (a timeout).
const WANDER_LEG_METRES := 4.5
## A wander leg ends this close to its goal (m): wider than the curve it
## walks, so it never circles a goal it cannot step on.
const WANDER_ARRIVE_M := 0.4
const CURIOUS_RADIUS := 6.0
## Curious, it steps up to COMFORT_DISTANCE of the player; standing, it sets
## out again only beyond COMFORT_SLACK more.
const COMFORT_DISTANCE := 3.0
const COMFORT_SLACK := 0.5
const WARY_RADIUS := 5.5
const SAFE_DISTANCE := 9.0
## A sleeping fox only notices a calm player this close.
const WAKE_RADIUS := 2.5
## Rest and pounce choices when an idle spell ends (the rest wanders).
const SIT_CHANCE := 0.25
const SLEEP_CHANCE := 0.15
const POUNCE_CHANCE := 0.15
## The way of an adult's pounce (m), covered in the clip's air poses
## (library.json movement_weights), pose by pose (user 2026-10-04: the clip
## stays, the body steps on with each pose); the juvenile's by its size.
const POUNCE_LEAP_M := 0.9
## Footfall weight (Footfalls: 1 is the Rifthollow).
const WEIGHT := 0.3
## Its own step sound is heard every STEP_GAP_M of the way, on the paw set
## down there (user 2026-10-04; print, dust and splash fall with every paw).
const STEP_GAP_M := 0.3
## The fall clip shows its enter frame this long (s), then its hold frame.
const FALL_ENTER_S := 0.2
## Body of an adult at the 0.9 m size, scaled by library.json variant_scale
## (user 2026-09-29: collision, depth and shadow follow the visible size).
const BODY_RADIUS := 0.13
const BODY_HEIGHT := 0.48
const CONTACT_SHADOW_SIZE := Vector2(0.28,0.13)
## Grass push radius: the default 0.5 m x the body's size ratio (0.395).
const PUSH_RADIUS := 0.2

## One sprite set (the adult's or the juvenile's), shared by every fox that
## wears it (read only): its library, frames and the clip parts.
class SpriteSet extends RefCounted:
	var data: Dictionary
	var frames: SpriteFrames
	## animation name -> [clip, source frame indices] (sit/sleep split into enter/loop)
	var frame_maps: Dictionary = {}

static var _sets: Dictionary = {}
var entity: Entity
## Its health: hurt by blows, never defeated, recovering (simulation).
var vitals: EnduringVitals
var juvenile := false
var data: Dictionary
var visual := AnimatedSprite3D.new()
var state := State.IDLE
## A8 sounds: sniffing, flight and the pounce yip on state changes, paw
## steps (by its feet), an occasional call.
var _voice := CreatureVoice.new({"WARY": &"sfx_cr_fox_flee", "CURIOUS": &"sfx_cr_fox_sniff", "POUNCE": &"sfx_cr_fox_idle"},
	&"sfx_cr_fox_step",0.0,&"sfx_cr_fox_idle",PackedStringArray(["IDLE","WANDER"]),14.0,30.0)
## Its yelp when a blow takes health (user 2026-10-15).
const HURT_SOUND := &"sfx_cr_fox_hurt"
var facing := "south"
## Its walk by the gaits and its paws on the ground.
var walker: GaitWalker
var feet: ActorFeet
## World metres on the ground per metre of depth its sprites show (GaitMotion).
var depth_share := 1.0
## The clip shown (without its direction; sit and sleep by their parts).
var shown_clip := "idle"
var player: CharacterBody3D
var home := Vector3.ZERO
var timer := 1.0
var wander_to := Vector3.ZERO
var wander_gait := GAIT_WALK
## (x, z, from_y) -> Dictionary: MobFooting ground (MobDirector.ground).
var ground_probe: Callable
var rng_state := 1
var crack_material := ShaderMaterial.new()
var halo_material := ShaderMaterial.new()
var contact_shadow: ContactShadow
var sun_shadow: SpriteSunShadow
var frame_maps: Dictionary = {}
## Rest: "sit" or "sleep"; phase "enter" -> "loop" -> "exit" (enter backwards).
var rest_kind := "sit"
var rest_phase := ""
## The pounce's source frame whose way the body has already made (-1: none).
var pounce_frame := -1
## Its ground, steps, water and lava (the rule of every mob). Over steps the
## fox shows its own clips: the jump clip's phases while it hops, the fall
## clip from that clip's min_height, then the landing frames of `landing`
## ("jump" or "fall", "" when none play).
var contact: ActorContact
var landing := ""
var land_frames: Array = []
var land_elapsed := 0.0
var body_radius := BODY_RADIUS
var size := 1.0
var _set_down := true
## What it wants this step (its mind, or who leads its walk: GaitWalker.lead).
var _way := Vector3.ZERO
var _look := Vector3.ZERO
var _gait := GAIT_WALK

## Called before add_child (the juvenile flag picks the sprite set in _ready);
## the spawner sets `home` once the fox stands in the world.
func configure(record: Entity, local_player: CharacterBody3D, ground: Callable, seed_value: int, is_juvenile: bool = false) -> void:
	entity = record
	vitals = EnduringVitals.new(record)
	_voice.hurt_id = HURT_SOUND
	player = local_player
	ground_probe = ground
	rng_state = seed_value|1
	juvenile = is_juvenile
	if is_node_ready(): _show_health()

## Its health on the HUD (MobBars: numbers, and a bar after the first blow)
## over its scaled body; once, whether it is configured before or after it
## comes into the world.
func _show_health() -> void:
	MobBars.show_creature(entity,self,BODY_HEIGHT*size,Callable())

static func sprite_set(root: String) -> SpriteSet:
	if not _sets.has(root):
		CreatureFrameLoader.built_on_use(root)
		_sets[root] = build_sprite_set(root)
		CreatureLibraries.on_release(root,Callable(Fadenfuchs,"_drop"))
	return _sets[root]

## Main thread: takes a sprite set built ahead, unless one is held already.
static func adopt_sprite_set(root: String, built: Variant) -> void:
	if built is SpriteSet and not _sets.has(root):
		_sets[root] = built
		CreatureLibraries.on_release(root,Callable(Fadenfuchs,"_drop"))

## The sprite set of `root` is no longer owned (CreatureLibraries): dropped.
static func _drop(root: String) -> void:
	_sets.erase(root)

## The sprite set of `root` from its files: touches no shared state, so
## CreatureFrameLoader builds it on a worker and hands it to adopt_sprite_set.
static func build_sprite_set(root: String) -> SpriteSet:
	var sprites := SpriteSet.new()
	sprites.data = JSON.parse_string(FileAccess.get_file_as_string(root+"library.json"))
	var clips := {}
	var paths := {}
	for clip: String in sprites.data.timing_ms:
		var durations: Array = sprites.data.timing_ms[clip]
		var phases: Dictionary = sprites.data.get("phases",{}).get(clip,{})
		var parts := {}
		if phases.has("enter") and phases.has("loop"):
			parts[clip+"_enter"] = [phases.enter,false]
			parts[clip+"_loop"] = [phases.loop,true]
		else:
			parts[clip] = [range(durations.size()),bool(sprites.data.get("loop",{}).get(clip,true))]
		for part: String in parts:
			var indices: Array = parts[part][0]
			sprites.frame_maps[part] = [clip,indices]
			for direction: String in sprites.data.directions:
				var key := part+"_"+direction
				clips[key] = {"fps":10.0,"loop":parts[part][1],"frame_durations_ms":indices.map(func(i: Variant) -> int: return int(durations[int(i)]))}
				paths[key] = indices.map(func(i: Variant) -> String: return root+clip+"/"+direction+"/frame_%02d.png" % int(i))
	sprites.frames = SpriteAnimationSystem.build_image_sequences(clips,paths,Vector2(sprites.data.frame_size[0],sprites.data.frame_size[1]))
	return sprites

func _ready() -> void:
	# Stands in the ground cover (pushes and tramples it).
	add_to_group(GroundCoverField.ACTOR_GROUP)
	add_to_group(GaitWalker.GROUP)
	collision_layer = PhysicsLayers.MOBS
	collision_mask = PhysicsLayers.MOB_MASK
	var sprites := sprite_set(JUVENILE_DATA_ROOT if juvenile else DATA_ROOT)
	data = sprites.data
	frame_maps = sprites.frame_maps
	visual.sprite_frames = sprites.frames
	visual.pixel_size = float(data.pixel_size)
	visual.scale = CardinalFacing.UPRIGHT_SCALE
	visual.centered = false
	visual.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# Lit like the ground it stands on (WorldSpriteLight rule); only the thread
	# lines glow in the element tint (lit pass + additive pixel halo).
	crack_material.shader = CRACK_SHADER
	halo_material.shader = HALO_SHADER
	for material: ShaderMaterial in [crack_material,halo_material]:
		material.set_shader_parameter("crack_colour",THREAD_COLOUR)
	halo_material.set_shader_parameter("texel_size",Vector2(1.0/float(data.frame_size[0]),1.0/float(data.frame_size[1])))
	halo_material.set_shader_parameter("halo_radius",1.0)
	crack_material.next_pass = halo_material
	visual.material_override = crack_material
	add_child(visual)
	sun_shadow = SpriteSunShadow.attach(visual)
	size = float(data.get("variant_scale",1.0))
	contact_shadow = ContactShadow.create(CONTACT_SHADOW_SIZE*size)
	add_child(contact_shadow)
	visual.animation_finished.connect(_on_animation_finished)
	_play("idle")
	# The sprite stands on its pivot pixel, the same in every direction (user
	# 2026-10-04: its paws keep their place through a turn; Sprite3D offsets
	# use +y up).
	visual.offset = Vector2(-float(data.pivot[0]),-(float(data.frame_size[1])-float(data.pivot[1])))
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	body_radius = BODY_RADIUS*size
	capsule.radius = body_radius
	capsule.height = maxf(body_radius*2.0,BODY_HEIGHT*size)
	# Sprite depth rule (A4): depth from the body capsule's front; the ground
	# cover yields around the same radius.
	for material: ShaderMaterial in [crack_material,halo_material]: material.set_shader_parameter("depth_radius",body_radius)
	set_meta(GroundCoverField.DEPTH_RADIUS_META,body_radius)
	set_meta(GroundCoverField.PUSH_RADIUS_META,PUSH_RADIUS*size)
	shape.shape = capsule
	shape.position.y = capsule.height*0.5
	add_child(shape)
	contact = ActorContact.new(self,body_radius,ground_probe)
	contact.touched_down.connect(_on_landed)
	Footfalls.follow(self,contact,WEIGHT*size)
	_voice.weight = WEIGHT*size
	walker = GaitWalker.new(data,facing)
	depth_share = GaitMotion.depth_share(float(data.camera_elevation_deg))
	# Each paw lands by itself (the print, the dust, the step); the body's
	# shadow and its push in the cover cover all four.
	feet = ActorFeet.new()
	add_child(feet)
	feet.configure((data.feet_m[str(data.runtime.rest_clip)][0] as Array).size(),float(data.runtime.foot_radius_m),WEIGHT*size,Vector2.ZERO,float(data.runtime.footfall_surface_db),false)
	feet.step_gap_m = STEP_GAP_M*size
	feet.planted_m = float(data.runtime.foot_planted_m)
	feet.landed.connect(func(_index: int, at: Vector3, sounded: bool) -> void:
		if sounded: _voice.step(self,at))
	if entity!=null: _show_health()

## A blow met it (WorldImpacts): it is no fighter, but the blow takes real
## health (EnduringVitals) and throws it back; it is startled and bolts (out
## of a rest at once). Returns the damage dealt.
func take_hit(amount: float, from: Vector3, element: String = "", push: float = 0.0, attacker: Node = null) -> float:
	if vitals==null or contact==null or spared_by(attacker): return 0.0
	contact.knock(from,push)
	rest_phase = ""
	state = State.WARY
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
	vitals.step(delta)
	if walker.led:
		_way = walker.led_way
		_gait = walker.led_gait
		_look = walker.led_look
	else: _think(delta)
	_walk(delta)

## Its mind: where it wants to go (_way) in which gait (_gait), or, standing,
## where it looks (_look).
func _think(delta: float) -> void:
	var distance := _player_distance()
	var to_player := (player.global_position-global_position) if is_instance_valid(player) else Vector3.ZERO
	to_player.y = 0.0
	var hectic := distance<=WARY_RADIUS and _player_hectic()
	var way := Vector3.ZERO
	var look := Vector3.ZERO
	var gait := GAIT_WALK
	timer -= delta
	match state:
		State.IDLE, State.WANDER:
			if hectic:
				state = State.WARY
			elif distance<=CURIOUS_RADIUS:
				state = State.CURIOUS
			elif state==State.IDLE and timer<=0.0 and walker.resting():
				_choose_idle_action()
			elif state==State.WANDER:
				var to_target := wander_to-global_position
				to_target.y = 0.0
				if to_target.length()<WANDER_ARRIVE_M or timer<=0.0:
					state = State.IDLE
					timer = 2.0+_roll()*3.0
				else:
					way = to_target
					gait = wander_gait
		State.REST:
			# Startled foxes bolt at once; otherwise they stand up first.
			if hectic:
				rest_phase = ""
				state = State.WARY
			elif rest_phase=="loop" and (timer<=0.0 or distance<=(WAKE_RADIUS if rest_kind=="sleep" else CURIOUS_RADIUS)):
				rest_phase = "exit"
				visual.play_backwards(rest_kind+"_enter_"+facing)
		State.POUNCE:
			pass
		State.CURIOUS:
			if hectic:
				state = State.WARY
			elif distance>CURIOUS_RADIUS*1.3:
				state = State.IDLE
				timer = 1.0
			elif distance>COMFORT_DISTANCE+(COMFORT_SLACK if walker.resting() else 0.0):
				way = to_player
			else:
				look = to_player
		State.WARY:
			if distance>=SAFE_DISTANCE or (not _player_hectic() and distance>WARY_RADIUS):
				state = State.IDLE
				timer = 1.5
			else:
				way = -to_player
				gait = GAIT_WEARY if vitals.exhausted() else GAIT_FLEE
	_way = way
	_gait = gait
	_look = look

func _choose_idle_action() -> void:
	var roll := _roll()
	if roll<SIT_CHANCE:
		_start_rest("sit",8.0+_roll()*8.0)
	elif roll<SIT_CHANCE+SLEEP_CHANCE:
		_start_rest("sleep",18.0+_roll()*20.0)
	elif roll<SIT_CHANCE+SLEEP_CHANCE+POUNCE_CHANCE and data.timing_ms.has("pounce") and not contact.lava_ahead(GaitMotion.ground_offset(facing,0.0,1.0,depth_share),POUNCE_LEAP_M*size+contact.radius):
		# It pounces where it looks: its paws leave the ground and land along its facing.
		state = State.POUNCE
		pounce_frame = -1
		_play("pounce",false,true)
	else:
		var angle := _roll()*TAU
		var leg := 1.5+_roll()*4.0
		wander_to = home+Vector3(cos(angle),0,sin(angle))*leg
		wander_gait = GAIT_TROT if Vector2(wander_to.x-global_position.x,wander_to.z-global_position.z).length()>=WANDER_TROT_M else GAIT_WALK
		state = State.WANDER
		timer = WANDER_LEG_METRES/walker.speed_of(wander_gait)

func _start_rest(kind: String, seconds: float) -> void:
	if not frame_maps.has(kind+"_enter"):
		timer = 1.0
		return
	state = State.REST
	rest_kind = kind
	rest_phase = "enter"
	timer = seconds
	_play(kind+"_enter",false,true)

## Its body: the walk by its gaits along the way wanted, on the ground it
## stands on; in a pounce the leap's way pose by pose.
func _walk(delta: float) -> void:
	var way := _way
	var look := _look
	var gait := _gait
	# Resting and pouncing it stands where it is; a startled fox (WARY) has
	# left both already.
	if state==State.REST or state==State.POUNCE:
		way = Vector3.ZERO
		look = Vector3.ZERO
	# It keeps out of lava: it must see it as far ahead as its gait needs to
	# stop; near lava it only walks, at its edge it takes no step.
	var ahead := walker.heading() if not walker.gait.is_empty() else way
	var reach := walker.stop_reach(walker.gait if not walker.gait.is_empty() else GAIT_WALK)
	if walker.runtime.gaits.has(gait): reach = maxf(reach,walker.stop_reach(gait))
	if contact.lava_ahead(ahead,reach): gait = GAIT_WALK
	if contact.lava_ahead(ahead,walker.stop_reach(GAIT_WALK)): way = Vector3.ZERO
	# In the air of a hop or a fall and while it lands its walk waits; wading
	# and trudging slow its beat.
	var grounded := _on_ground()
	var stride := Vector3.ZERO
	if state==State.POUNCE: stride = _pounce_stride()
	elif grounded: stride = walker.step(delta,way,gait,look,contact.pace())
	var target := contact.steer(Vector2(stride.x,stride.z)/delta)
	velocity = Vector3(target.x,0,target.y)
	var before := global_position
	move_and_slide()
	global_position.y = before.y
	# The footing guard keeps it on its plate (plate edges are no collision).
	contact.guard(before)
	var heading := walker.heading()
	# What reads its pace (cover particles, a hop's speed) sees the gait's.
	velocity = heading*walker.speed_of(walker.gait) if not walker.gait.is_empty() else Vector3.ZERO
	# A pouncing or landing fox does not hop; without a jump clip none does.
	contact.settle(delta,heading,state!=State.POUNCE and landing=="" and data.get("phases",{}).has("jump"))
	facing = walker.facing
	_air_frames(delta)
	_animate()
	# After a hop or a fall the contact's own landing speaks for the paws.
	if not grounded: _set_down = true
	_place_feet(heading)

## The way the body makes this step in a pounce: when the clip moves on from
## an air pose, that pose's share of the leap, along its facing.
func _pounce_stride() -> Vector3:
	var source := _source_frame()
	if not visual.animation.begins_with("pounce_") or source==pounce_frame: return Vector3.ZERO
	var weights: Array = data.movement_weights.get("pounce",[])
	var durations: Array = data.timing_ms.pounce
	var total := 0.0
	for index in range(weights.size()): total += float(weights[index])*float(durations[index])
	var metres := 0.0
	# The poses passed since the last step (a slow frame may skip one).
	for index in range(maxi(pounce_frame,0),source):
		metres += float(weights[index])*float(durations[index])/total*POUNCE_LEAP_M*size
	pounce_frame = source
	return GaitMotion.ground_offset(facing,0.0,metres,depth_share)

## On the ground and not playing out a landing: its clips run by their own timing.
func _on_ground() -> bool:
	return contact.air==ActorContact.Air.NONE and landing==""

## Back on the ground after a hop or a fall of `drop` m: the clip's landing
## frames play out (a short drop has none).
func _on_landed(drop: float, hopped: bool) -> void:
	var phases: Dictionary = data.get("phases",{})
	land_frames = []
	if hopped:
		land_frames = phases.get("jump",{}).get("landing",[])
	elif phases.has("fall") and drop>=float(phases.fall.get("min_height",0.7)):
		land_frames = phases.fall.get("land_heavy" if drop>=float(phases.fall.get("heavy_height",2.0)) else "land_light",[])
	landing = "" if land_frames.is_empty() else ("jump" if hopped else "fall")
	land_elapsed = 0.0
	if landing!="": _hold_frame(landing,int(land_frames[0]))

## Jump and fall frames follow the physics phase, not the clip timing.
func _air_frames(delta: float) -> void:
	var phases: Dictionary = data.get("phases",{})
	match contact.air:
		ActorContact.Air.WINDUP:
			_hold_frame("jump",int(phases.jump.get("ground",[0,0])[0]))
		ActorContact.Air.JUMP:
			var p: Dictionary = phases.jump
			var frame := int(p.takeoff[0]) if contact.air_time<ActorContact.HOP_WINDUP_S else int(p.rise_hold)
			if absf(contact.air_vy)<=float(p.get("apex_speed",1.4)): frame = int(p.apex)
			elif contact.air_vy<0.0: frame = int(p.fall_hold)
			_hold_frame("jump",frame)
		ActorContact.Air.FALL:
			if not phases.has("fall"): return
			var p: Dictionary = phases.fall
			# Short drops keep the walk; the fall clip starts after its delay.
			if contact.air_start_y-global_position.y<float(p.get("min_height",0.7)) or contact.air_time<float(p.get("start_delay",0.12)): return
			_hold_frame("fall",int(p.enter) if contact.air_time<FALL_ENTER_S else int(p.hold))
		_:
			if landing=="": return
			var durations: Array = data.timing_ms[landing]
			var t := land_elapsed
			land_elapsed += delta
			for index in range(land_frames.size()):
				var source := int(land_frames[index])
				t -= float(durations[source])/1000.0
				if t<0.0:
					_hold_frame(landing,source)
					return
			landing = ""

func _hold_frame(clip: String, source: int) -> void:
	var name := clip+"_"+facing
	if visual.animation!=name: visual.play(name)
	visual.pause()
	visual.frame = source
	shown_clip = clip

## Source frame index (library.json frame order) of the current animation frame.
func _source_frame() -> int:
	var entry: Array = frame_maps.get(shown_clip,["",[]])
	return int(entry[1][visual.frame]) if visual.frame<entry[1].size() else visual.frame

## A finished one-shot stays on its last frame until restart (pounce, rest enter).
func _play(part: String, keep_frame: bool = false, restart: bool = false) -> void:
	var name := part+"_"+facing
	shown_clip = part
	if visual.animation==name and not restart and (visual.is_playing() or not visual.sprite_frames.get_animation_loop(name)): return
	var frame := visual.frame if keep_frame else 0
	visual.play(name)
	visual.frame = frame

## The clip part it shows while its walk rests.
func _rest_part() -> String:
	match state:
		State.REST: return rest_kind+("_loop" if rest_phase=="loop" else "_enter")
		State.POUNCE: return "pounce"
		State.CURIOUS: return "curious"
	return "idle"

## Shows the walk's pose, or at rest its own clips at their own pace.
func _animate() -> void:
	_voice.update(self,STATE_NAMES[state],0.0,get_physics_process_delta_time())
	if not _on_ground(): return
	if not walker.resting():
		shown_clip = walker.clip
		visual.animation = walker.clip+"_"+facing
		visual.pause()
		visual.frame = walker.pose
		return
	if state==State.REST and rest_phase=="exit":
		var exit_name := rest_kind+"_enter_"+facing
		if visual.animation!=exit_name: visual.play_backwards(exit_name)
		shown_clip = rest_kind+"_enter"
		return
	var part := _rest_part()
	# A walk's last pose is held, not played: the rest clip starts fresh; a
	# facing change mid-clip keeps the frame (rest enter).
	var keep := shown_clip==part and part in ["sit_enter","sleep_enter"]
	_play(part,keep,shown_clip!=part)

## Its paws where the pose shown has them: each sets down by itself.
func _place_feet(heading: Vector3) -> void:
	var clip: String = frame_maps.get(shown_clip,[shown_clip,[]])[0]
	var poses: Array = data.feet_m[clip]
	var spots := GaitMotion.foot_spots(poses[mini(_source_frame(),poses.size()-1)],facing,GaitMotion.ground_centre(data,global_position),depth_share)
	var lift := visual.position.y
	feet.place(spots,contact.ground_y,heading,is_visible_in_tree(),_set_down,lift)
	if contact.air==ActorContact.Air.NONE and lift<=ActorFeet.PLANTED_M: _set_down = false

func _process(_delta: float) -> void:
	if data.is_empty() or visual.sprite_frames==null: return
	var clip: String = frame_maps.get(shown_clip,[shown_clip,[]])[0]
	# The game lifts the sprite for the pounce and the hop turn (library.json height_px, game pixels).
	var heights: Array = data.get("height_px",{}).get(clip,[])
	var source := _source_frame()
	visual.position.y = (CardinalFacing.upright_metres(float(heights[source]),visual.pixel_size) if _on_ground() and source<heights.size() else 0.0)+contact.lift()
	if sun_shadow!=null: sun_shadow.sync()
	if contact_shadow!=null: contact_shadow.follow(visual.position.y)
	var texture := visual.sprite_frames.get_frame_texture(visual.animation,visual.frame)
	var element := entity.primary_element if entity!=null else "nature"
	var tint: Color = Entity.ELEMENT_TINTS.get(element,Color.WHITE)
	for material: ShaderMaterial in [crack_material,halo_material]:
		material.set_shader_parameter("frame_texture",texture)
		material.set_shader_parameter("element_tint",tint)

func _on_animation_finished() -> void:
	if state==State.REST and shown_clip==rest_kind+"_enter":
		if rest_phase=="enter":
			rest_phase = "loop"
			_play(rest_kind+"_loop")
		elif rest_phase=="exit":
			rest_phase = ""
			state = State.IDLE
			timer = 1.0+_roll()*2.0
	elif state==State.POUNCE and shown_clip=="pounce":
		state = State.IDLE
		timer = 1.0+_roll()*2.0
