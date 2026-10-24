class_name GroundEffect
extends Node3D
## One ground effect: what a creature leaves or calls up on the ground at a
## spot (Documentation/plan/creature-architecture.md section 11, user
## 2026-10-20/21), played from its spec (GroundEffectSpec): the Elementals'
## embers, columns, puddles and ground fire, the slag of the Glutkaefer and a
## flame Slime's embers. Placed through one path (`leave`) under its owner's
## parent before it enters. Its physics tick runs its clock, its events (its
## owner's blows or ones dealt in the world, an effect it leaves), its
## crossing and its hazard in the order each clock model had before the
## move; its look (GroundEffectLook) only shows what the tick decided. A later
## mob's effect is a spec of these parts; only a new kind of part is code.

## The options of `leave`: the group the effect shares, where a segment of a
## ring starts when its group has none yet, the owner's size (a hazard's
## radius and picture).
const GROUP := "group"
const FROM := "from"
const SCALE := "scale"

## Refusals said so far (once each).
static var _said := {}

var spec: GroundEffectSpec
## The creature that left it (it may be gone: an effect that outlives its owner)
## and its entity's id (kept for its data).
var creature: Creature
var owner_id := ""
var group: GroundEffectGroup
var size_scale := 1.0
## Its clock: the pose of its clip and the time into it (ms), its age (s).
var pose := 0
var pose_ms := 0.0
var age := 0.0
## Whether it carries its share of its group's light.
var lit := true
## Its hazard: its reach (m), its seconds and the share of the burn it deals,
## and the seconds until the player's status effects need a refresh.
var radius := 0.0
var seconds := 0.0
var strength := 1.0
var refresh_in := 0.0
## Whom its hazard reaches and who keeps the status effects (its world's).
var player: CharacterBody3D
var authority: DuskrootWorld
var look: GroundEffectLook
## Where it was left (the caller's point: the seeds of its pictures read it).
var placed_at := Vector3.ZERO
## A ring's stretch: its segment as laid ({"from", "to", "arc_a", "arc_b", "seed"}).
var segment: Dictionary = {}
var _phases: Dictionary = {}
var _poses := 0

## Leaves the effect `spec_id` of `by` at `at` (the ground point the caller
## found), under `by`'s parent; null, said once, when the spec is refused, the
## kind does not name it or `by` cannot leave it (fails closed).
static func leave(by: Creature, spec_id: String, at: Vector3, options: Dictionary = {}) -> GroundEffect:
	if not is_instance_valid(by) or not by.is_inside_tree(): return null
	var effect_spec := GroundEffectSpec.of(spec_id)
	if effect_spec==null: return null
	if by.spec==null or not by.spec.leaves_spec(spec_id):
		_refuse(by,spec_id,"its kind does not name it")
		return null
	return _place(by,effect_spec,at,options)

static func _place(by: Creature, effect_spec: GroundEffectSpec, at: Vector3, options: Dictionary) -> GroundEffect:
	var unsuited := effect_spec.unsuited(by)
	var given: Variant = options.get(GROUP)
	if unsuited.is_empty() and str(effect_spec.look.get("program",""))=="trail" and not options.get(FROM) is Vector3 \
			and not (given is GroundEffectGroup and (given as GroundEffectGroup).last is Vector3):
		unsuited = "a stretch of a ring without where its segment starts"
	if not unsuited.is_empty():
		_refuse(by,effect_spec.id,unsuited)
		return null
	var effect := GroundEffect.new()
	effect._configure(by,effect_spec,at,options)
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(by.get_parent() as Node3D,effect,at)
	effect._begin(options)
	# It goes whole with the cave view and the Riss-Sog where its spec says so;
	# a look whose shaders thin it on the Riss-Sog keeps that raster (user
	# 2026-10-23: like a creature).
	if effect_spec.follows_cutaway: CutawayPieces.follow(effect,null,effect.look.thins_on_sog())
	return effect

static func _refuse(by: Creature, spec_id: String, why: String) -> void:
	var kind := by.spec.kind if by.spec!=null else "<no known kind>"
	var key := "%s/%s/%s" % [kind,spec_id,why]
	if _said.has(key): return
	_said[key] = true
	push_warning("GroundEffect: a %s cannot leave %s (%s); refused" % [kind,spec_id,why])

func _configure(by: Creature, effect_spec: GroundEffectSpec, at: Vector3, options: Dictionary) -> void:
	creature = by
	owner_id = _id_of(by)
	spec = effect_spec
	placed_at = at
	name = spec.id
	size_scale = float(options.get(SCALE,1.0))
	var given: Variant = options.get(GROUP)
	group = given if given is GroundEffectGroup else GroundEffectGroup.new()
	seconds = spec.seconds
	if not spec.hazard.is_empty():
		radius = float(spec.hazard.radius)*size_scale
		strength = float(spec.hazard.share)
	if spec.clock_model==GroundEffectSpec.CLIP:
		var data: Dictionary = by.get("data")
		_poses = (data.timing_ms[spec.clip] as Array).size()
		_phases = data.get("phases",{}).get(spec.clip,{})

## Once it entered: its world's player and authority, its share of its
## group, its look, its `start` events, its first picture.
func _begin(options: Dictionary) -> void:
	var impacts := WorldImpacts.of(self)
	if impacts!=null:
		player = impacts.player
		authority = impacts.authority
	# A group nobody named takes its first effect's: its owner, its spec and the owner's count of such groups.
	if group.id.is_empty():
		group.id = "%s/%s#%d" % [owner_id,spec.id,creature.effect_groups]
		creature.effect_groups += 1
	var laid := group.laid
	group.laid = laid+1
	if spec.light.has("share"): lit = laid%int(spec.light.share.every)==int(spec.light.share.slot)
	if str(spec.look.get("program",""))=="trail": _lay_segment(options)
	look = _look_of(spec)
	look.setup(self)
	for event: Dictionary in spec.events:
		if event.at is String: _run(event)
	if spec.presents_on_tick(): look.present(self)

## A ring's stretch: its segment from the one laid before it (the first from
## `from`), its arc in texels of the way, the ring's one seed by its first place.
func _lay_segment(options: Dictionary) -> void:
	var texel := float((creature.get("data") as Dictionary).pixel_size)
	var from: Vector3 = group.last if group.last is Vector3 else options[FROM]
	var arc := group.arc
	group.last = placed_at
	group.arc = arc+from.distance_to(placed_at)/texel
	if group.picture_seed==null: group.picture_seed = GroundFireLook.place_seed(placed_at)
	segment = {"from":from,"to":placed_at,"arc_a":arc,"arc_b":group.arc,"seed":float(group.picture_seed)}

static func _look_of(effect_spec: GroundEffectSpec) -> GroundEffectLook:
	match str(effect_spec.look.mode):
		"frames": return GroundFramesLook.new()
		"fire": return GroundFireLook.new()
	return GroundSlagLook.new()

func _ready() -> void:
	if spec.sound_loop==&"": return
	var audio := AudioDirector.of(self)
	if audio!=null: audio.start_loop(_sound_key(),spec.sound_loop,self)

func _exit_tree() -> void:
	if spec.sound_loop==&"": return
	var audio := AudioDirector.of(self)
	if audio!=null: audio.stop_loop(_sound_key())

func _sound_key() -> StringName:
	return StringName("%s_%d" % [spec.sound_key,get_instance_id()])

func _physics_process(delta: float) -> void:
	if spec.clock_model==GroundEffectSpec.CLIP: _tick_clip(delta)
	else: _tick_seconds(delta)

## A clip's poses: every crossed beat in order, its end before that beat's events.
func _tick_clip(delta: float) -> void:
	if spec.ends_with_owner and not is_instance_valid(creature):
		queue_free()
		return
	pose_ms += delta*1000.0
	while pose_ms>=spec.beat_ms:
		pose_ms -= spec.beat_ms
		pose += 1
		if pose>=_poses:
			queue_free()
			return
		for event: Dictionary in spec.events:
			if event.at is Array and edge(event.at)==pose: _run(event)
	if spec.presents_on_tick(): look.present(self)

## Seconds: its age, its end, the sizzle's stop, its crossing, its hazard.
func _tick_seconds(delta: float) -> void:
	age += delta
	if (spec.ends_with_owner and not is_instance_valid(creature)) or age>=spec.life_s():
		queue_free()
		return
	# The sizzle fades out before it is gone.
	if spec.sound_loop!=&"" and age>=seconds-spec.sound_stop_before:
		var audio := AudioDirector.of(self)
		if audio!=null and audio.is_looping(_sound_key()): audio.stop_loop(_sound_key())
	if not spec.crossing.is_empty(): _cross()
	if not spec.hazard.is_empty(): _hazard(delta)
	if spec.presents_on_tick(): look.present(self)

func _process(_delta: float) -> void:
	if look!=null and not spec.presents_on_tick(): look.present(self)

## An event of its owner's (a blow, an effect it leaves); none once the owner
## is gone (an effect that outlives it only lies on).
func _run(event: Dictionary) -> void:
	if not is_instance_valid(creature): return
	if event.has("blow"): _strike(event.blow)
	else: _place(creature,GroundEffectSpec.of(str(event.leave)),global_position,{})

## Deals a blow of its spec at its spot: its owner's, or in the world with the
## owner as its source; a blow sparing its group's volley adds whom it hit.
func _strike(blow_spec: Dictionary) -> Dictionary:
	var blow := {"at":global_position}
	var values: Dictionary = blow_spec.values
	for key: String in values: blow[key] = values[key]
	var element := str(blow_spec.element)
	if element==GroundEffectSpec.OWNER_ELEMENT: blow["element"] = creature.get("element")
	elif not element.is_empty(): blow["element"] = element
	var spares := str(blow_spec.spare)==GroundEffectSpec.SPARE_GROUP
	if spares: blow["spare"] = group.volley.duplicate()
	var report: Dictionary = {}
	if str(blow_spec.via)=="owner": report = creature.call("strike",blow,str(blow_spec.attack))
	else:
		blow["source"] = creature
		var impacts := WorldImpacts.of(self)
		if impacts!=null: report = impacts.strike(blow)
	if spares:
		group.volley.append_array(report.get("hit",[]))
		if bool(report.get("player",false)): group.volley.append(creature.get("player"))
	return report

## Its crossing: while it lasts and its group's cooldown is over, a blow;
## met the player, the whole group spares them a while.
func _cross() -> void:
	if not is_instance_valid(creature): return
	var clock: float = float(creature.call("effect_clock")) if str(spec.crossing.clock)=="owner" else age
	if age<float(spec.crossing.until_s) and clock>=group.until and bool(_strike(spec.crossing.blow).get("player",false)):
		group.until = clock+float(spec.crossing.spare_s)

## The slag's rule: a player inside (flat, on its level: a jump over it or a
## floor above stays safe) burns and is slowed, renewed partway through the
## effects' refresh, not every tick.
func _hazard(delta: float) -> void:
	refresh_in -= delta
	if authority==null or not is_instance_valid(player) or refresh_in>0.0: return
	var offset := player.global_position-global_position
	if Vector2(offset.x,offset.z).length()<=radius and absf(offset.y)<=MobFooting.CLIMB:
		var hazard := spec.hazard
		authority.apply_effect(player.actor_id,"burn",float(hazard.refresh_s),float(hazard.burn_dps)*strength,str(hazard.source))
		authority.apply_effect(player.actor_id,"slag",float(hazard.refresh_s),float(hazard.slow),str(hazard.source))
		refresh_in = float(hazard.refresh_s)*float(hazard.renew_share)

# --- what its look reads -----------------------------------------------------------

## The pose of a phase's edge ([phase, 0: its first pose, 1: its last]).
func edge(phase_edge: Array) -> int:
	return int(_phases[phase_edge[0]][phase_edge[1]])

## Burning down after its seconds (a ring's stretch).
func burning_down() -> bool:
	return spec.end_beats>0 and age>=spec.seconds

## Its beat: of its age, or of the time it is burning down.
func beat() -> int:
	return int((age-spec.seconds if burning_down() else age)*1000.0/spec.beat_ms)

## The beats into its fade (its first fading beat already one), 0 before it.
func cooling() -> int:
	if spec.fade_s<=0.0 or age<seconds-spec.fade_s: return 0
	return mini(int((age-(seconds-spec.fade_s))*1000.0/spec.beat_ms)+1,spec.cooling_beats())

## How much of it is left in its fade over its last fade_s (1: before it, 0: gone).
func fade() -> float:
	return clampf((seconds-age)/spec.fade_s,0.0,1.0)

## The gain of its light now (0: dark): by its pose, its pose since a phase,
## its beat or its picture's pulse step, inside its window, dark while burning
## down, dimmed as it cools or fades.
func light_gain() -> float:
	var shines := spec.light
	if shines.is_empty() or not lit: return 0.0
	if bool(shines.dark_ending) and burning_down(): return 0.0
	var index := 0
	if str(shines.index)=="beat": index = beat()
	elif str(shines.index)=="pulse": index = GroundSlagLook.pulse_step(age)
	else:
		if shines.has("from") and pose<edge(shines.from): return float(shines.before)
		if shines.has("to") and pose>edge(shines.to): return float(shines.after)
		index = pose-(edge(shines.from) if str(shines.index)=="pose_since" else 0)
	var gains: Array[float] = shines.gains
	var gain: float = gains[index%gains.size()] if bool(shines.cycle) else (gains[index] if index<gains.size() else float(shines.after))
	if bool(shines.dim_cooling): gain *= 1.0-float(cooling())/float(spec.cooling_beats())
	if bool(shines.dim_fade): gain *= fade()
	return gain

## Its state as plain data (a host hands it to a client; restoring it is
## A5's): its owner and the bodies of its group by id, its group by its id
## (shared by its effects), its clock, its scale, its hazard's refresh, a
## stretch's segment as laid.
func as_data() -> Dictionary:
	var laid := {}
	for key: String in segment:
		var value: Variant = segment[key]
		laid[key] = [value.x,value.y,value.z] if value is Vector3 else value
	return {"spec":spec.id,"at":[placed_at.x,placed_at.y,placed_at.z],"owner":owner_id,"pose":pose,"pose_ms":pose_ms,"age":age,"scale":size_scale,
		"lit":lit,"refresh_in":refresh_in,"segment":laid,"group":group.as_data(_id_of)}

func _id_of(body: Variant) -> String:
	if not is_instance_valid(body): return ""
	if body==player: return "player"
	var entity: Variant = (body as Object).get("entity")
	return (entity as Entity).entity_id if entity is Entity else ""
