class_name AncientActor
extends Creature
## An Ancient on its test stage (user 2026-09-30; alpha-plan §14.3: no Ancient
## appears in normal play). A stepped clock driven only by the physics step
## plays its clips at the world's 100 ms beat (deterministic under
## --fixed-fps); scripts steer it (AncientStage, the TikTok captures):
##   var s := AncientActor.spawn(app, "sylvaroth", at, "south", true)
##   s.pulse_crystal(3, 1.2)
##   s.play("emerge"); await s.clip_finished
##   s.walk_to(point, "", "slow"); await s.arrived
## It walks in its gaits (library.json runtime.gaits: a start out of the
## stance, the loop, a stop after a foot strike): the body moves only when the
## pose changes, by the distance its planted foot travels in that pose
## (travel_m), so the feet never slide (user 2026-10-01); each foot has its
## own ground contact (ActorFeet; a knuckle-walker's fists are feet too, each
## limb with its own size, weight and step sound: runtime.feet), the body
## stands in the world by the rule
## of every mob (ActorContact). Its clips act on the world: the blows of a
## pose (library.json abilities) go through WorldImpacts, the rule of every
## ability (AncientBlows). It walks by AncientWalk. A Creature of the kind
## `ancient` (game/data/creatures/kinds.json; creature-architecture.md 13.2):
## its facing and contact are the base's; AncientFigure shows it (a
## CreatureLook a channel of its layered export, from the one library store).
## Never an Entity with health (AncientRegistry): a presence; a blow makes it
## flinch, nothing more.

## A one-shot clip played by play() reached its last pose (a quarter turn has
## turned by then).
signal clip_finished(clip: String)
## walk_to / walk_path reached its last point, or where something solid
## stopped it (`blocked` came first).
signal arrived
## A cliff, a tree, a wall or deep water is in the way: the walk ends here
## through the gait's stop (scripts may route round it; like `arrived` it
## comes at the end of the frame).
signal blocked(at: Vector3)
## A blow of the clip was dealt (WorldImpacts: its data and what it met).
signal struck(blow: Dictionary, report: Dictionary)
## A sound cue of the pose just shown (library.json cues), a crystal pulse or
## a foot set down ("footfall"); the capture marks it for the edit.
signal cue(id: String, semantic: String, at: Vector3)

const DATA_ROOT := "res://assets/runtime/ancients/%s/%s/"
## The runtime export each Ancient is shown from (an Ancient without one is
## not in the game yet): since package 7c the versions on pages, their strips
## in the versions before (library.json `strips`).
const VERSIONS := {"sylvaroth":"v3","gaiathyr":"v2"}
const KIND := "ancient"
## The role under which a figure owns its base while it exists (CreatureLibraries).
const BASE_ROLE := "figure"
## A frame showing less of the figure than this share of its stance (emerge,
## submerge) has no ground contact: no foot shadows, no cover pushed.
const CONTACT_MIN_SHARE := 0.35
## Crystal pulse (a heartbeat): rise and fall (s).
const PULSE_RISE_S := 0.12
const PULSE_FALL_S := 0.7
## A spawn probes the ground from this far above the given point (m).
const SPAWN_PROBE_M := 40.0
const DEFAULT_GLOW := 1.0

var ancient_id := ""
var data: Dictionary
var runtime: Dictionary
var look: AncientFigure
## The ground sets it wears and keeps; the app's loader that loads them (spawn).
var ground: AncientGround
var loader: CreatureFrameLoader
var feet: ActorFeet
## The body sprite (what reads an actor's sprite: the size check, the cover field).
var visual: AnimatedSprite3D
var world: Node
var clip := ""
## Playback rate of clips and walks (1 = as authored).
var speed := 1.0
## Multiplier on the glow of cracks, crystal and FX and on the chest light.
var glow := DEFAULT_GLOW
## Figure, FX and shadows shown; the chest light glows either way (a pulse
## under the soil before the Ancient rises). play() shows it.
var shown := true
var pose := 0
## The baked ground set its torn soil wears (picked from the ground under it).
var ground_set: String:
	get: return look.ground_set if look!=null else ""
var _pose_ms := 0.0
var _held := -1
var _done := false
## Its walk: phase, way, gait and strides.
var walk := AncientWalk.new(self)
var _pulses_left := 0
var _pulse_interval := 0.0
var _pulse_clock := 0.0
var _pulse := 0.0
## World metres on the ground per metre of depth the sprites show (GaitMotion).
var _depth_share := 1.0
var _teleported := true
## Flinching or staggering from a blow: the idle clip follows by itself.
var _reacting := false
var _blows := AncientBlows.new(self)
## runtime.feet: each limb's own size, weight and step sound (none: all alike).
var _limbs: Array = []

## Where an Ancient's runtime export lies ("" for one without).
static func data_root(id: String) -> String:
	return DATA_ROOT % [id,VERSIONS[id]] if VERSIONS.has(id) else ""

## Calls `then` once the library of the Ancient `id` is loaded and built ahead
## (CreatureFrameLoader below `app`): a spawn after it reads no file and
## builds nothing. Every spawn in play goes through this; `spawn` alone
## builds the library on the main thread (tests, captures). `owner` keeps the
## library under `role` (CreatureLibraries) until it drops it or is freed.
static func when_loaded(app: Node, id: String, then: Callable, owner: Object, role: String = "", at: Vector3 = Vector3.INF) -> void:
	var library_root := data_root(id)
	if library_root.is_empty():
		then.call()
		return
	var loader := CreatureFrameLoader.of(app)
	# Its base first; then the ground set it stands on at `at`, so it comes
	# out of the ground in the right soil (none asked for at a default one).
	# Both are units of the one builder (LookContract.set_key).
	loader.request([library_root] as Array[String],func() -> void:
		var ground := AncientGround.spawn_set(app.world_root,library_root,at)
		if ground.is_empty():
			if then.is_valid(): then.call()
			return
		loader.request([LookContract.set_key(library_root,ground)] as Array[String],func() -> void:
			if then.is_valid(): then.call(),owner,role),owner,role)

## Adds the Ancient to the world at `at` (ground snapped) facing `face`
## (OctantFacing name); `hidden` keeps the figure out of sight until play().
## Null when its runtime export is missing (fails closed).
static func spawn(app: Node, id: String, at: Vector3, face: String = "south", hidden: bool = false) -> AncientActor:
	if not FileAccess.file_exists(data_root(id)+"library.json"): return null
	var actor := AncientActor.new()
	actor.ancient_id = id
	actor.world = app.world_root
	actor.facing = face if face in OctantFacing.DIRECTIONS else "south"
	actor.name = id.capitalize()
	actor.loader = CreatureFrameLoader.of(app)
	# Its body enters at the spawn point; the snap to the ground below moves it up or down only.
	ActorContact.enter(app.world_root,actor,Vector3(at.x,maxf(at.y,0.0),at.z))
	if actor.data.is_empty():
		actor.queue_free()
		return null
	actor.teleport(Vector3(at.x,maxf(at.y,0.0)+SPAWN_PROBE_M,at.z))
	actor.play(str(actor.runtime.idle_clip))
	actor.shown = not hidden
	return actor

func _ready() -> void:
	collision_layer = PhysicsLayers.MOBS
	# What stops a mob stops it too (the walk tests each stride against it),
	# but not the player: the player has to step aside.
	collision_mask = PhysicsLayers.MOB_MASK&~PhysicsLayers.PLAYER
	take_spec(KIND)
	var root := data_root(ancient_id)
	var library := Creature.library_of(root)
	# The figure keeps its base while it exists, whoever asked for it.
	CreatureLibraries.own(root,self,BASE_ROLE)
	data = library.data
	look = AncientFigure.new()
	look.root = root
	add_child(look)
	# Fails closed: a kind it does not know or a library it cannot show leaves it inert.
	if spec==null or not LookContract.loaded(library) or not look.configure(library):
		push_warning("AncientActor: no layered library for "+ancient_id)
		data = {}
		set_process(false)
		set_physics_process(false)
		return
	runtime = data.runtime
	_depth_share = GaitMotion.depth_share(float(data.camera_elevation_deg))
	ground = AncientGround.new(self,look,loader)
	visual = look.visual
	feet = ActorFeet.new()
	add_child(feet)
	var shadow: Array = runtime.foot_shadow_m
	feet.configure((data.feet_m[str(runtime.rest_clip)][0] as Array).size(),float(runtime.foot_radius_m),float(runtime.footfall_weight),Vector2(shadow[0],shadow[1]),float(runtime.footfall_surface_db))
	_limbs = runtime.get("feet",[])
	for index in range(mini(_limbs.size(),feet.feet.size())):
		var limb: Dictionary = _limbs[index]
		feet.shape(index,float(limb.radius_m),float(limb.weight),Vector2(limb.shadow_m[0],limb.shadow_m[1]))
	feet.landed.connect(_on_foot_landed)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = float(runtime.body_radius_m)
	capsule.height = float(runtime.body_height_m)
	shape.shape = capsule
	shape.position.y = capsule.height*0.5
	add_child(shape)
	contact = ActorContact.new(self,capsule.radius,_probe)
	Footfalls.follow(self,contact,float(runtime.footfall_weight))
	# The body's slot in the cover: its sprite's depth window and its sink in
	# a layer; the feet push the cover and leave the prints.
	set_meta(GroundCoverField.DEPTH_RADIUS_META,float(runtime.body_radius_m))
	set_meta(GroundCoverField.PUSH_RADIUS_META,float(runtime.push_radius_m))
	set_meta(GroundCoverField.DEPTH_WIDTH_META,float(runtime.depth_half_width_m))
	set_meta(GroundCoverField.OWN_FOOTFALLS_META,true)

# --- script API ------------------------------------------------------------------

## Every clip of the Ancient.
func clips() -> Array:
	return data.get("timing_ms",{}).keys()

## Its gaits (runtime.gaits keys), the default one first.
func gaits() -> Array:
	var names: Array = runtime.gaits.keys()
	names.erase(str(runtime.default_gait))
	names.push_front(str(runtime.default_gait))
	return names

## Length of a clip at speed 1 (s), for scripts that time a shot.
func clip_seconds(clip_name: String) -> float:
	return data.timing_ms.get(clip_name,[]).reduce(func(sum: float, ms: Variant) -> float: return sum+float(ms)/1000.0,0.0)

## Plays a clip from its first pose (loops keep looping, one-shots hold their
## last pose and emit clip_finished); shows the figure and ends a walk
## (without `arrived`). False for an unknown clip.
func play(clip_name: String) -> bool:
	if data.is_empty() or not data.timing_ms.has(clip_name): return false
	walk.halt()
	start_clip(clip_name)
	return true

## Turns to an OctantFacing direction, keeping clip and pose.
func face(direction: String) -> void:
	if direction in OctantFacing.DIRECTIONS: facing = direction

## Pins the current clip on one pose (a still); release() plays on.
func hold(index: int) -> void:
	_held = clampi(index,0,data.timing_ms.get(clip,[0]).size()-1)

func freeze() -> void:
	_held = maxi(pose,0)

func release() -> void:
	if _held>=0:
		pose = _held
		_pose_ms = 0.0
	_held = -1

func is_done() -> bool:
	return _done

func is_walking() -> bool:
	return walk.walking()

## A blow met him (WorldImpacts). He has no health (a presence, alpha-plan
## §14.3) and is not thrown back, but standing free (no walk, no held pose)
## he shows it: a flinch, or a stagger under a blow of runtime.stagger_damage
## or more. Returns the damage dealt: none.
func take_hit(amount: float, _from: Vector3, _element: String = "", _push: float = 0.0, _attacker: Node = null) -> float:
	if amount>0.0 and shown and not walk.walking() and _held<0 and clip in [str(runtime.rest_clip),str(runtime.idle_clip)]:
		start_clip(str(runtime.stagger_clip) if amount>=float(runtime.stagger_damage) else str(runtime.hit_clip))
		_reacting = true
	return 0.0

## Sets the Ancient down on the ground under `at` (probed from `at` down)
## without a step or footfall.
func teleport(at: Vector3) -> void:
	var hit := _probe(at.x,at.z,at.y)
	global_position = Vector3(at.x,float(hit.position.y) if hit.has("position") else at.y,at.z)
	contact.reset()
	_teleported = true

## Walks along the ground to `target` in a gait (runtime.gaits, "" = the
## default one), then plays `then` (the idle clip by default).
func walk_to(target: Vector3, then: String = "", gait: String = "") -> void:
	walk_path([target],then,gait)

## Turns toward the way in quarter turns, starts out of the stance, walks the
## points and stops on the last one; its strides are fitted to the distance.
## `arrived` comes at the end of the frame the walk ends in (also for a way
## too short to walk). A new walk replaces a running one (without `arrived`).
func walk_path(points: Array, then: String = "", gait: String = "") -> void:
	if points.is_empty() or data.is_empty(): return
	shown = true
	walk.begin(points,then,gait)

## `count` crystal pulses `interval_s` apart, the first at once: the glow and
## the chest light swell like a heartbeat, each with its sound cue.
func pulse_crystal(count: int, interval_s: float) -> void:
	_pulses_left = count
	_pulse_interval = maxf(interval_s,PULSE_RISE_S+PULSE_FALL_S)
	_pulse_clock = _pulse_interval

# --- clock -----------------------------------------------------------------------

## The clock, the walk and the ground contact step with the physics (before
## anything that reads the Ancient's place this frame, like the cover field);
## _process only shows the result.
func _physics_process(delta: float) -> void:
	if data.is_empty() or clip.is_empty(): return
	delta = SimTiers.step(self,delta)
	if delta<=0.0: return
	ground.look_round(world)
	_step_pulse(delta)
	_step_clip(delta)
	# He strides over steps (no hop); a drop he falls, a small step he eases.
	contact.settle(delta,Vector3.ZERO,false)
	_place_feet()

func _process(delta: float) -> void:
	if data.is_empty() or clip.is_empty(): return
	look.position.y = contact.lift()
	look.present(clip,facing,pose,shown,glow,_pulse)

## Starts a clip from its first pose (`carry` keeps the time left over from
## the pose before: a walk's next phase stays on the beat).
func start_clip(clip_name: String, carry: bool = false) -> void:
	clip = clip_name
	if not carry: _pose_ms = 0.0
	_held = -1
	_done = false
	pose = 0
	shown = true
	_reacting = false
	_blows.reset()
	_enter_pose()

func _step_clip(delta: float) -> void:
	if _held>=0:
		if pose!=_held:
			pose = _held
			# A still: its cue sounds, its blows are not dealt.
			_enter_pose(false)
		return
	if _done: return
	_pose_ms += delta*1000.0*speed
	var durations: Array = data.timing_ms[clip]
	while not _done and _pose_ms>=float(durations[pose]):
		_pose_ms -= float(durations[pose])
		_leave_pose()
		durations = data.timing_ms[clip]

## The pose's time is up: the body travels what its planted foot did in it,
## then the next pose, the loop's first, the walk's next phase or the end.
func _leave_pose() -> void:
	var before := global_position
	if walk.phase in [AncientWalk.Phase.START,AncientWalk.Phase.LOOP,AncientWalk.Phase.STOP]: walk.travel(GaitMotion.pose_travel(data,clip,pose).y)
	elif clip in runtime.get("travel_clips",[]): walk.carry(GaitMotion.pose_travel(data,clip,pose).y)
	# A pose's travel is a step, drawn at once (ActorContact.stepped).
	contact.stepped(global_position-before)
	if walk.phase==AncientWalk.Phase.LOOP and walk.loop_pose_done(): return
	var last: bool = pose+1>=data.timing_ms[clip].size()
	if last and not bool(data.loop.get(clip,false)):
		_finish()
		return
	pose = 0 if last else pose+1
	_enter_pose()

## `played`: the clock reached the pose (its blows are dealt).
func _enter_pose(played: bool = true) -> void:
	_cues()
	_pick_ground()
	if played: _blows.deal()

## The end of a one-shot: a quarter turn turns the facing and rests in the
## stance, so the next clip starts where the turn ended; a walk goes on.
func _finish() -> void:
	var finished := clip
	var steps := int(runtime.turns.get(clip,0))
	if steps!=0:
		facing = OctantFacing.DIRECTIONS[posmod(OctantFacing.DIRECTIONS.find(facing)+steps,OctantFacing.DIRECTIONS.size())]
		clip = str(runtime.rest_clip)
		pose = 0
		_pose_ms = 0.0
	match walk.phase:
		AncientWalk.Phase.TURN: walk.set_out()
		AncientWalk.Phase.START: walk.enter_loop()
		AncientWalk.Phase.STOP: walk.arrive()
		_:
			if _reacting:
				start_clip(str(runtime.idle_clip))
				return
			_done = true
			clip_finished.emit(finished)

func _cues() -> void:
	# A hidden figure makes no sound (only its crystal pulses do).
	if not shown: return
	for id: String in data.cues.get(clip,{}).get(str(pose),[]):
		_cue(id,str(data.frame_semantics[clip][pose]))

func _cue(id: String, semantic: String) -> void:
	_sound(id,semantic,global_position)

func _sound(id: String, semantic: String, at: Vector3) -> void:
	var audio := AudioDirector.of(self)
	if audio!=null and not id.is_empty(): audio.play(StringName(id),at)
	cue.emit(id,semantic,at)

## A limb set down: its own step sound where it landed (runtime.feet cue;
## an Ancient whose steps are cued by its poses has none).
func _on_foot_landed(index: int, at: Vector3, _sounded: bool) -> void:
	_sound(str(_limbs[index].get("cue","")) if index<_limbs.size() else "","footfall",at)

func _step_pulse(delta: float) -> void:
	_pulse = 0.0
	if _pulse_interval<=0.0: return
	_pulse_clock += delta
	if _pulses_left>0 and _pulse_clock>=_pulse_interval:
		_pulse_clock -= _pulse_interval
		_pulses_left -= 1
		_cue(str(runtime.pulse_cue),"crystal_pulse")
	var since := _pulse_clock
	if _pulses_left<=0 and since>=PULSE_RISE_S+PULSE_FALL_S:
		_pulse_interval = 0.0
		return
	_pulse = since/PULSE_RISE_S if since<PULSE_RISE_S else maxf(0.0,1.0-(since-PULSE_RISE_S)/PULSE_FALL_S)

# --- walking ---------------------------------------------------------------------

## World metres the body moves per metre its planted foot slides in the
## sprite: the sprites show depth flatter than the game's view, so a stride
## toward or away from the camera covers less ground (the feet stay planted
## on screen in every direction).
func gain_of(direction: String) -> float:
	return GaitMotion.gain(direction,_depth_share)

## Where a point `left` m to the figure's left and `forward` m ahead of its
## ground centre lies in the world, as its sprite shows it.
func ground_offset(left: float, forward: float) -> Vector3:
	return GaitMotion.ground_offset(facing,left,forward,_depth_share)

# --- ground ----------------------------------------------------------------------

## The ground under (x, z) as a mob standing at `from_y` reaches it (MobFooting).
func _probe(x: float, z: float, from_y: float) -> Dictionary:
	return MobFooting.probe(get_world_3d().direct_space_state,x,z,from_y,[get_rid()]) if is_inside_tree() else {}

## The baked ground set of the terrain under the Ancient (AncientGround).
func _pick_ground() -> void:
	ground.pick(world)

# --- ground contact --------------------------------------------------------------

func _place_feet() -> void:
	# Out of the ground far enough to stand on it (emerge, submerge).
	var standing := shown and look.share(clip,facing,pose)>=CONTACT_MIN_SHARE
	feet.place(GaitMotion.foot_spots(data.feet_m[clip][pose],facing,global_position,_depth_share),contact.ground_y,walk.heading,standing,_teleported)
	_teleported = false
	if standing and not is_in_group(GroundCoverField.ACTOR_GROUP): add_to_group(GroundCoverField.ACTOR_GROUP)
	elif not standing and is_in_group(GroundCoverField.ACTOR_GROUP): remove_from_group(GroundCoverField.ACTOR_GROUP)
