class_name ElementalActor
extends CharacterBody3D
## An elemental, the mini boss that guards its chamber (user 2026-10-09/10;
## earth: the Geröllwächter / Rubble Warden). It rests as a heap, puts itself
## together when the player enters its chamber, fights until the player
## leaves, then glides home and falls apart (whole again as a heap); slain,
## its heap stays for good.
## Below half health it rears up into its second phase (the p2_ clips).
##
## Simulation: a stepped clock on the physics step plays its clips at the
## world's 100 ms beat, a small state machine (one _enter_/_tick_/_end_ method
## per state, as FragmentMob) leads it and ElementalFight picks and deals its
## attacks; the state is plain data (as_data). It floats: it glides evenly
## and keeps to its level (user 2026-10-10: water, snow and swamp do not slow
## it, a step or drop of ActorContact.STEP_MIN or more is a wall for it). The
## body stands in the world through ActorContact, its whirl's contact is
## seen and heard through Footfalls, every attack is a blow through
## WorldImpacts. Its hands are actors of their own (ElementalHands).
## Presentation: AncientLook shows the body, its effects, the glow and the
## amber light at its core; an ElementalPiece shows each hand.

## One of its blows was resolved (WorldImpacts: its data and what it met).
signal struck(blow: Dictionary, report: Dictionary)
signal state_changed(state: String)
## It was slain: what it leaves ({id: amount}; ids the matter memory does
## not know yet are listed but not credited).
signal defeated(actor: ElementalActor, drops: Dictionary)
## A sound event of the fight (the capture marks it for the edit).
signal cue(id: String, at: Vector3)

const PlayerScript := preload("res://scripts/gameplay/player.gd")
const DATA_ROOT := "res://assets/runtime/creatures/elemental_%s/%s/"
## The runtime export each element is shown from (one without is not in the game yet).
const VERSIONS := {"earth":"v1","flame":"v1"}
const SCHEMA := 3
## The role under which a figure keeps its own library while it exists (CreatureLibraries).
const BASE_ROLE := "figure"
const PHASE_TWO := "p2_"
const BEAT_MS := 100.0
## Values (user 2026-10-10, "Mittel"): health, the share below which the
## second phase begins, the glide's pace by phase (m/s).
const MAX_HEALTH := {"earth":640.0,"flame":640.0}
const PHASE_TWO_SHARE := 0.5
const GLIDE_SPEED := {1:1.6,2:2.3}
## Its chamber: the player within CHAMBER_M of its home wakes it, beyond
## LEASH_M more it lets go. It closes in to APPROACH_M and stops a glide
## STOP_LEAD_M before its goal; home counts as reached within HOME_M.
const CHAMBER_M := 7.0
## The player counts as in its chamber within this height of its home (m).
const CHAMBER_RISE_M := 3.0
## An elemental without a spawn id is named by its element and spawn point.
const ID_BY_PLACE := "elemental_%s_%d_%d_%d"
const CENTIMETRES := 100.0
const LEASH_M := 1.0
const APPROACH_M := 3.2
const STOP_LEAD_M := 0.35
const HOME_M := 0.6
## A hit on its stuck fist counts this much on its own health (user).
const FIST_SHARE := 1.5
## It flinches at most this often (s), and only while it is not attacking.
const FLINCH_GAP_S := 2.5
const FLINCH_STATES := ["ready","glide","turn"]
## Asleep or gone it has nobody as its aim (MobBars shows its bar otherwise).
const PEACE_STATES := ["rest","fall_apart","death","dead"]
const UNHURT_STATES := ["rest","assemble","fall_apart","death","dead"]
## The shared attacks; the two of its element are its fight's arts (ElementalArts).
const ATTACKS := ["blow","slam","rush","throw"]
const PLAIN_ATTACKS := ["slam","throw"]
## States whose clip ends in the hover.
const HOVER_AFTER := ["assemble","hit","catch"]
const QUIET_STATES := ["rest","dead"]
## The whirl's contact with the ground: a footfall every WHIRL_STEP_M of its
## way (Footfalls weights: gliding, rushing), under the whirl's foot.
const WHIRL_STEP_M := 0.8
const WHIRL_WEIGHT := 0.6
const RUSH_WEIGHT := 2.0
const WHIRL_RADIUS_M := 0.45
## Life clips whose stones meet the ground: clip -> the poses a footfall
## falls on and its weight.
const GROUND_POSES := {"assemble":[[2,6,10],1.0],"fall_apart":[[4,8,12],1.5],"death":[[7,10,13],3.0]}
## Glow (user rule: what glows emits real light, stepped where it lives):
## the breath of eyes, core and light from pose to pose, its strength as a
## heap, slain and in the second phase, and the flash of a burst over the
## poses after it (clip -> its first pose).
const BREATH := [1.0,1.06,1.12,1.06,1.0,0.94,0.88,0.94]
const REST_GLOW := 0.35
const DEAD_GLOW := 0.15
const PHASE_TWO_GLOW := 1.35
const FLASH := [1.0,0.6,0.3,0.1]
const FLASH_POSES := {"phase_change":7,"death":1,"slam":6}
## Drops (user 2026-10-10): always a Wirbelkern of its element, 10-14 of its
## matter (flame: ember stone and basalt mixed), 4-8 ore by the rift's tier.
const DROP_CORE := "whirl_core_%s"
const DROP_MATTER := {"earth":["stone"],"flame":["ember_stone","basalt"]}
const DROP_MATTER_RANGE := [10,14]
## The ore by the rift's tier (user 2026-10-16: a warden stands in medium and
## hard caves only).
const DROP_ORE := {"medium":"silver","hard":"dusk_ore"}
const DROP_ORE_RANGE := [4,8]
## A spawn probes the ground from this far above the given point (m).
const SPAWN_PROBE_M := 40.0
## How far ahead of its edge it looks for a step that is a wall for it (m).
const STEP_LOOK_M := 0.3
## Sliding round something counts as moving while it keeps this share of its way.
const MIN_SLIDE_SHARE := 0.2

var element := "earth"
## Its individual's id (a cave's warden: from its chamber, the same on every
## host, so its fight and drops roll the same); "" names it by its place.
var spawn_id := ""
## The rift's tier it guards (its ore drop).
var tier := "medium"
var root := ""
var entry: Dictionary
var data: Dictionary
var runtime: Dictionary
var look: AncientLook
var visual: AnimatedSprite3D
var contact: ActorContact
var entity: Entity
var fight: ElementalFight
var player: CharacterBody3D
var hands: ElementalHands
var home := Vector3.ZERO
var chamber_m := CHAMBER_M
var facing := "south"
var state := ""
var state_time := 0.0
var phase := 1
var clip := ""
var pose := 0
var _pose_ms := 0.0
var _done := false
var _phase_due := false
var _flinch_wait := 0.0
var _leaving := false
var _stop_wanted := false
var _turn_way := 0
var _whirl_way := 0.0

static func data_root(of_element: String) -> String:
	return DATA_ROOT % [of_element,VERSIONS[of_element]] if VERSIONS.has(of_element) else ""

## Calls `then` once the library of the elemental of `of_element` is loaded and built ahead
## (CreatureFrameLoader below `app`): a spawn after it reads no file and
## builds nothing. Every spawn in play goes through this; `spawn` alone
## builds the library on the main thread (tests, captures). `owner` keeps the
## library under `role` (CreatureLibraries) until it drops it or is freed.
static func when_loaded(app: Node, of_element: String, then: Callable, owner: Object, role: String = "") -> void:
	var library_root := data_root(of_element)
	if library_root.is_empty():
		then.call()
		return
	var loader := CreatureFrameLoader.of(app)
	AncientLook.announce(loader,library_root,SCHEMA)
	loader.request([library_root] as Array[String],then,owner,role)

## Adds the elemental to the world as a heap at `at` (ground snapped), its
## home; null when its runtime export is missing (fails closed).
static func spawn(app: Node, of_element: String, at: Vector3, face: String = "south", rift_tier: String = "medium", id: String = "") -> ElementalActor:
	if not FileAccess.file_exists(data_root(of_element)+"library.json"): return null
	var actor := ElementalActor.new()
	actor.element = of_element
	actor.spawn_id = id
	actor.tier = rift_tier
	actor.player = app.player
	actor.facing = face if face in OctantFacing.DIRECTIONS else "south"
	actor.name = "Elemental_"+of_element
	# Its body enters at the spawn point; the snap to the ground below moves it up or down only.
	ActorContact.enter(app.world_root,actor,Vector3(at.x,maxf(at.y,0.0),at.z))
	if actor.data.is_empty():
		actor.queue_free()
		return null
	var hit := actor._probe(at.x,at.z,maxf(at.y,0.0)+SPAWN_PROBE_M)
	actor.global_position = Vector3(at.x,float(hit.position.y) if hit.has("position") else at.y,at.z)
	actor.home = actor.global_position
	actor.contact.reset()
	return actor

func _ready() -> void:
	collision_layer = PhysicsLayers.MOBS
	collision_mask = PhysicsLayers.MOB_MASK
	root = data_root(element)
	entry = AncientLook.library(root,SCHEMA)
	# The figure keeps its library while it exists, whoever asked for it: the
	# pieces it shows (hands, embers, burning ground) are built from it.
	CreatureLibraries.own(root,self,BASE_ROLE)
	data = entry.data
	if data.is_empty() or not data.has("layers"):
		push_warning("ElementalActor: no layered library for "+element)
		data = {}
		set_process(false)
		set_physics_process(false)
		return
	runtime = data.runtime
	look = AncientLook.new()
	add_child(look)
	look.configure(root,entry)
	look.wear_ground("")
	visual = look.visual
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = body_radius()
	capsule.height = float(runtime.body_height_m)
	shape.shape = capsule
	shape.position.y = capsule.height*0.5
	add_child(shape)
	contact = ActorContact.new(self,capsule.radius,_probe)
	Footfalls.follow(self,contact,float(runtime.footfall_weight))
	set_meta(GroundCoverField.DEPTH_RADIUS_META,capsule.radius)
	set_meta(GroundCoverField.PUSH_RADIUS_META,float(runtime.push_radius_m))
	set_meta(GroundCoverField.DEPTH_WIDTH_META,float(runtime.depth_half_width_m))
	# Its whirl's contact is reported by itself (Footfalls), not by the way it covers.
	set_meta(GroundCoverField.OWN_FOOTFALLS_META,true)
	add_to_group(GroundCoverField.ACTOR_GROUP)
	hands = ElementalHands.new(self)
	# A cave's warden is named by its chamber; any other by its element and its
	# spawn point in whole centimetres (user 2026-10-17: never by an instance
	# id, which other objects shift), so its fight and drops roll the same.
	var spawned := global_position*CENTIMETRES
	var id := spawn_id if not spawn_id.is_empty() else ID_BY_PLACE % [element,roundi(spawned.x),roundi(spawned.y),roundi(spawned.z)]
	entity = Entity.create(id,"elemental_"+element,1,element,"wild",float(MAX_HEALTH[element]))
	MobBars.show_creature(entity,self,capsule.height,fights_player,true)
	fight = ElementalFight.new(self,hash(entity.entity_id))
	set_state("rest")

# --- what the fight and the hands ask ---------------------------------------------

func body_radius() -> float:
	return float(runtime.body_radius_m)

func runtime_value(key: String, fallback: Variant) -> Variant:
	return runtime.get(key,fallback)

func clip_seconds(clip_name: String) -> float:
	return float(data.timing_ms.get(clip_name,[]).size())*BEAT_MS/1000.0

## The clip without its second-phase prefix.
func plain() -> String:
	return clip.trim_prefix(PHASE_TWO)

## The ground direction it faces.
func ahead() -> Vector3:
	return CardinalFacing.screen_to_world(OctantFacing.screen_vector(facing)).normalized()

## Whom it fights: the player's place (its home without one) and radius.
func target_point() -> Vector3:
	return player.global_position if is_instance_valid(player) else home

func target_radius() -> float:
	return PlayerScript.BODY_RADIUS

func solid_between(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,mask,[get_rid()]))

## Its free fist met the ground.
func fist_struck(hand: ElementalHand) -> void:
	strike({"at":hand.at,"reach":ElementalFight.BLOW_REACH,"damage":ElementalFight.BLOW_DAMAGE,"push":ElementalFight.BLOW_PUSH,
		"weight":ElementalFight.BLOW_WEIGHT,"ground":true,"shake":ElementalFight.BLOW_SHAKE_M},"blow")

## Deals a blow of its own through WorldImpacts (its fists are never hit by
## it). A `probe` blow is only dealt when somebody stands in it (a splinter in
## flight asks every step).
## `attack` names it for whoever listens to `struck`.
func strike(blow: Dictionary, attack: String) -> Dictionary:
	var impacts := WorldImpacts.dealing(self)
	if impacts==null: return {}
	blow["source"] = self
	blow["name"] = "elemental_"+element
	blow["attack"] = attack
	if not blow.has("element"): blow["element"] = element
	if float(blow.get("damage",0.0))>0.0 and not blow.has("effects") and not fight.arts.blow_effects().is_empty(): blow["effects"] = fight.arts.blow_effects()
	var spare: Array = blow.get("spare",[])
	spare.append_array(hands.fists)
	blow["spare"] = spare
	if bool(blow.get("probe",false)) and not _somebody_in(impacts,blow): return {}
	var report := impacts.strike(blow)
	# A blow that strikes the ground is heard where it lands, a ram only when it meets somebody.
	var met: bool = bool(report.player) or not (report.hit as Array).is_empty()
	if met or (attack!="rush" and bool(blow.get("ground",false))): sound(attack+"_hit",blow.at)
	struck.emit(blow,report)
	return report

func _somebody_in(impacts: WorldImpacts, blow: Dictionary) -> bool:
	if is_instance_valid(impacts.player) and bool(blow.get("player",true)):
		var offset: Vector3 = impacts.player.global_position-blow.at
		if absf(offset.y)<=MobFooting.CLIMB and Vector2(offset.x,offset.z).length()<=float(blow.reach)+PlayerScript.BODY_RADIUS: return true
	return not impacts.bystanders(blow).is_empty()

## Plays a sound event of its element where it happens (ElementalVoice).
func sound(event: String, at: Vector3) -> void:
	cue.emit(String(ElementalVoice.play(self,event,at)),at)

# --- hits --------------------------------------------------------------------------

## A blow met it (WorldImpacts). As a heap, while it puts itself together or
## falls apart it takes none; in its shell hardly any. It is never thrown.
func take_hit(amount: float, _from: Vector3, hit_element: String = "", _push: float = 0.0, _attacker: Node = null) -> float:
	if state in UNHURT_STATES or amount<=0.0: return 0.0
	var share := fight.arts.hit_share(state,plain(),pose)
	return _hurt(amount*share,hit_element,share>=1.0)

## Damage over time from its status (ActorContact): not while its guard
## holds, and it never flinches from it.
func take_steady(amount: float, steady_element: String) -> void:
	if state in UNHURT_STATES or amount<=0.0: return
	# Its guard shares it like a blow (the stone shell takes the most).
	_hurt(amount*fight.arts.hit_share(state,plain(),pose),steady_element,false)

## Its stuck fist was hit (ElementalFist).
func fist_hit(amount: float, _from: Vector3, hit_element: String, _attacker: Node) -> float:
	if state in UNHURT_STATES or amount<=0.0: return 0.0
	return _hurt(amount*FIST_SHARE,hit_element,true)

func _hurt(amount: float, hit_element: String, may_flinch: bool) -> float:
	var slain := entity.damage(amount,hit_element)
	if slain:
		set_state("death")
		return amount
	sound("hurt",global_position)
	if phase==1 and state!="phase_change" and entity.health<=entity.health_max*PHASE_TWO_SHARE: _phase_due = true
	if may_flinch and state in FLINCH_STATES and _flinch_wait<=0.0:
		_flinch_wait = FLINCH_GAP_S
		set_state("hit")
	return amount

# --- clock -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if data.is_empty(): return
	state_time += delta
	_flinch_wait = maxf(0.0,_flinch_wait-delta)
	if has_method("_tick_"+state): call("_tick_"+state,delta)
	elif state in fight.arts.led(): fight.arts.tick(state,delta)
	_step_clip(delta)
	fight.step(delta)
	hands.step(delta)
	contact.settle(delta,Vector3.ZERO,false)

func _process(_delta: float) -> void:
	if data.is_empty() or clip.is_empty(): return
	var lift := contact.lift()
	look.position.y = lift
	var glow := _glow()
	look.present(clip,facing,pose,true,glow,_flash())
	hands.present(lift,glow)

func _glow() -> float:
	if state=="dead": return DEAD_GLOW
	var breath: float = BREATH[pose%BREATH.size()] if state!="rest" else BREATH[int(state_time*1000.0/(BEAT_MS*4.0))%BREATH.size()]
	return breath*(REST_GLOW if state=="rest" else (PHASE_TWO_GLOW if phase==2 else 1.0))

func _flash() -> float:
	var since: int = pose-int(FLASH_POSES.get(plain(),fight.arts.flash_poses().get(plain(),pose+1)))
	return float(FLASH[since]) if since>=0 and since<FLASH.size() else 0.0

func set_state(next: String) -> void:
	state = next
	state_time = 0.0
	if next in PLAIN_ATTACKS or next in fight.arts.plain(): _attack(next)
	elif next in fight.arts.led(): fight.arts.enter(next)
	elif has_method("_enter_"+next): call("_enter_"+next)
	ElementalVoice.loop(self,next not in QUIET_STATES and next!="death")
	state_changed.emit(next)

## The clip of the phase it is in (its second-phase twin where one exists).
func phased(clip_name: String) -> String:
	return PHASE_TWO+clip_name if phase==2 and data.timing_ms.has(PHASE_TWO+clip_name) else clip_name

func play(clip_name: String) -> void:
	clip = phased(clip_name)
	pose = 0
	_pose_ms = 0.0
	_done = false
	_on_pose()

func _step_clip(delta: float) -> void:
	if _done: return
	_pose_ms += delta*1000.0
	while not _done and _pose_ms>=BEAT_MS:
		_pose_ms -= BEAT_MS
		# A glide ends on the beat: the stop begins where a pose would.
		if state=="glide" and _stop_wanted and plain()=="glide":
			play("glide_stop")
			continue
		var last: bool = pose+1>=data.timing_ms[clip].size()
		if last and not bool(data.loop.get(clip,false)):
			_done = true
			if state in PLAIN_ATTACKS or state in fight.arts.plain(): attack_over()
			elif state in fight.arts.led(): fight.arts.end(state)
			elif state in HOVER_AFTER: set_state("ready")
			elif has_method("_end_"+state): call("_end_"+state)
			continue
		pose = 0 if last else pose+1
		_on_pose()

func _on_pose() -> void:
	if state in ATTACKS or state in fight.arts.plain() or state in fight.arts.led(): fight.on_pose(state,plain(),pose)
	var ground: Array = GROUND_POSES.get(plain(),[])
	if not ground.is_empty() and pose in ground[0]: _footfall(float(ground[1]))

# --- states ------------------------------------------------------------------------

func _enter_rest() -> void:
	play("rest")

func _tick_rest(_delta: float) -> void:
	if _player_inside(false): set_state("assemble")

func _enter_assemble() -> void:
	play("assemble")
	sound("assemble",global_position)

func _enter_ready() -> void:
	play("idle")

func _tick_ready(_delta: float) -> void:
	if _phase_due:
		set_state("phase_change")
		return
	if hands.waiting()!=null:
		set_state("catch")
		return
	if not _player_inside(true):
		# It lets go only with both hands at its body.
		if not hands.home(): return
		_leaving = true
		set_state("glide" if _flat(home-global_position).length()>HOME_M else "fall_apart")
		return
	_leaving = false
	var to := _flat(target_point()-global_position)
	if OctantFacing.from_world(to,facing)!=facing:
		set_state("turn")
		return
	# A hand on its way back is waited for.
	if hands.returning(): return
	var attack := fight.choose(to.length())
	if not attack.is_empty(): set_state(attack)
	elif to.length()>APPROACH_M: set_state("glide")

func _enter_turn() -> void:
	_turn_way = signi(OctantFacing.steps(facing,OctantFacing.from_world(_flat(target_point()-global_position),facing)))
	play("turn_right" if _turn_way>0 else "turn_left")

func _end_turn() -> void:
	facing = OctantFacing.turned(facing,_turn_way)
	set_state("ready")

func _enter_glide() -> void:
	_stop_wanted = false
	play("glide_start")

func _tick_glide(delta: float) -> void:
	var to := _flat((home if _leaving else target_point())-global_position)
	var inside := _player_inside(true)
	var part := plain()
	if part!="glide_stop" and not _stop_wanted:
		var near := to.length()<=(STOP_LEAD_M if _leaving else APPROACH_M-STOP_LEAD_M)
		var due := _phase_due or not hands.home() or (not _leaving and not fight.choose(to.length()).is_empty())
		_stop_wanted = near or due or _leaving==inside
	if to.length_squared()<=0.0001: return
	var count := float(data.timing_ms[clip].size())
	var share := 1.0
	if part=="glide_start": share = (float(pose)+1.0)/count
	elif part=="glide_stop": share = maxf(0.0,1.0-(float(pose)+1.0)/count)
	if not move(to.normalized()*float(GLIDE_SPEED[phase])*share*delta,WHIRL_WEIGHT): _stop_wanted = true
	facing = OctantFacing.from_world(to,facing)

func _end_glide() -> void:
	match plain():
		"glide_start": play("glide_stop" if _stop_wanted else "glide")
		_: set_state("ready")

func _enter_hit() -> void:
	play("hit")

func _enter_phase_change() -> void:
	_phase_due = false
	play("phase_change")
	sound("phase_change",global_position)

func _end_phase_change() -> void:
	phase = 2
	set_state("ready")

func _enter_fall_apart() -> void:
	play("fall_apart")
	sound("fall_apart",global_position)

## As a heap it is whole again (user 2026-10-10): full health, the first phase.
func _end_fall_apart() -> void:
	_leaving = false
	_phase_due = false
	phase = 1
	entity.health = entity.health_max
	set_state("rest")

func _enter_catch() -> void:
	var hand := hands.waiting()
	play("blow_catch_"+hand.side)
	hand.attach()
	sound("blow_catch",global_position)

func _enter_blow() -> void:
	fight.began("blow")
	play("blow_"+("l" if fight.random.randf()<0.5 else "r"))

## An attack that is one clip (PLAIN_ATTACKS): its poses do the rest (ElementalFight.on_pose).
func _attack(attack: String) -> void:
	fight.began(attack)
	play(attack)
	sound(attack+"_start",global_position)

func _end_blow() -> void:
	attack_over()

func attack_over() -> void:
	fight.ended()
	set_state("ready")

func _enter_rush() -> void:
	fight.began("rush")
	play("rush_start")
	sound("rush_start",global_position)

func _tick_rush(delta: float) -> void:
	if plain()!="rush": return
	var before := global_position
	var free := move(fight.rush_along*ElementalFight.RUSH_SPEED*delta,RUSH_WEIGHT,false)
	fight.rush_left -= _flat(global_position-before).length()
	# The way is run, or a pillar ends it.
	if not free or fight.rush_left<=0.0: play("rush_stop")

func _end_rush() -> void:
	match plain():
		"rush_start":
			fight.start_rush()
			facing = OctantFacing.from_world(fight.rush_along,facing)
			# It rams through whoever stands in its way.
			collision_mask = PhysicsLayers.MOB_MASK&~PhysicsLayers.PLAYER
			play("rush")
		_:
			collision_mask = PhysicsLayers.MOB_MASK
			attack_over()

func _enter_death() -> void:
	collision_mask = PhysicsLayers.MOB_MASK
	fight.arts.stop()
	hands.drop()
	contact.leave()
	play("death")
	sound("death",global_position)
	var gains := drops(element,tier,hash(entity.entity_id))
	var known := {}
	for id: String in gains:
		if id in MaterialRegistry.IDS: known[id] = gains[id]
	var impacts := WorldImpacts.of(self)
	if impacts!=null and impacts.authority!=null and is_instance_valid(player) and not known.is_empty(): impacts.authority.credit_matter(str(player.actor_id),known)
	defeated.emit(self,gains)

func _end_death() -> void:
	set_state("dead")

## What an elemental of `of_element` guarding a rift of `rift_tier` leaves;
## `roll_seed` makes it the same on every host.
static func drops(of_element: String, rift_tier: String, roll_seed: int) -> Dictionary:
	var random := RandomNumberGenerator.new()
	random.seed = roll_seed
	var gains := {DROP_CORE % of_element:1}
	# Its matter in equal shares (the first kinds take what is left over).
	var kinds: Array = DROP_MATTER[of_element]
	var matter := random.randi_range(int(DROP_MATTER_RANGE[0]),int(DROP_MATTER_RANGE[1]))
	for index in range(kinds.size()):
		gains[str(kinds[index])] = matter/kinds.size()+int(index<matter%kinds.size())
	var ore := random.randi_range(int(DROP_ORE_RANGE[0]),int(DROP_ORE_RANGE[1]))
	if DROP_ORE.has(rift_tier): gains[str(DROP_ORE[rift_tier])] = ore
	return gains

# --- body --------------------------------------------------------------------------

func _flat(offset: Vector3) -> Vector3:
	return Vector3(offset.x,0.0,offset.z)

## The player stands in its chamber (`leashed`: with the leash it keeps hold
## by), on its level: in a cave a player on another storey above or beside
## the chamber never wakes it (user 2026-10-16).
func _player_inside(leashed: bool) -> bool:
	if not is_instance_valid(player) or absf(player.global_position.y-home.y)>CHAMBER_RISE_M: return false
	return _flat(player.global_position-home).length()<=chamber_m+(LEASH_M if leashed else 0.0)

## Moves it along the ground on its level and inside its chamber; false when
## a step, the chamber's edge or something solid stopped it (`slides`: it
## slides round what is solid first). Its whirl's foot
## is seen and heard along the way.
func move(motion: Vector3, weight: float, slides: bool = true) -> bool:
	# A slow or a stagger it took from a spell (ActorContact.status_pace).
	motion *= contact.status_pace()
	var before := global_position
	var along := motion.normalized()
	var probe := before+along*(body_radius()+STEP_LOOK_M)
	if absf(contact.ground_y(probe.x,probe.z)-before.y)>=ActorContact.STEP_MIN: return false
	var next := before+motion
	if _flat(next-home).length()>chamber_m-body_radius() and _flat(next-home).length()>_flat(before-home).length(): return false
	var stopped := move_and_collide(motion)
	# Gliding, it slides round what stands in its way (a pillar); a rush ends there.
	if stopped!=null and slides: move_and_collide(stopped.get_remainder().slide(stopped.get_normal()))
	_whirl_way += _flat(global_position-before).length()
	if _whirl_way>=WHIRL_STEP_M:
		_whirl_way = 0.0
		_footfall(weight,along)
	return stopped==null or (slides and _flat(global_position-before).length()>motion.length()*MIN_SLIDE_SHARE)

func _footfall(weight: float, heading: Vector3 = Vector3.ZERO) -> void:
	var footfalls := Footfalls.of(self)
	# Dust, cover and tremor only: its own sounds are heard, not the ground's step sound.
	if footfalls!=null: footfalls.land(global_position,weight,WHIRL_RADIUS_M,heading,0.0,1.0,null,true)

func _probe(x: float, z: float, from_y: float) -> Dictionary:
	return MobFooting.probe(get_world_3d().direct_space_state,x,z,from_y,[get_rid()]) if is_inside_tree() else {}

func _exit_tree() -> void:
	ElementalVoice.loop(self,false)

## Its state as plain data (a host hands it to a client, a save keeps the
## heap of a slain one).
func as_data() -> Dictionary:
	return {"element":element,"tier":tier,"state":state,"state_time":state_time,"phase":phase,"clip":clip,"pose":pose,"pose_ms":_pose_ms,
		"facing":facing,"health":entity.health,"position":[global_position.x,global_position.y,global_position.z],
		"home":[home.x,home.y,home.z],"chamber_m":chamber_m,"hands":hands.as_data(),
		"fight":fight.as_data()}

## Sets a heap back as it was saved: slain (its heap stays for good) or resting.
func restore(saved: Dictionary) -> void:
	if str(saved.get("state",""))!="dead": return
	entity.damage(entity.health)
	contact.leave()
	phase = int(saved.get("phase",1))
	facing = str(saved.get("facing",facing))
	state = "dead"
	clip = phased("death")
	pose = data.timing_ms[clip].size()-1
	_done = true

## Whether it has the player as its aim right now (awake, whole and not on
## its way home).
func fights_player() -> bool:
	return not _leaving and not state in PEACE_STATES
