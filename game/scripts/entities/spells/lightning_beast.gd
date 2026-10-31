class_name LightningBeast
extends Node3D
## The run of a beast ult on the host (ults, Documentation/plan/ults.md; user
## 2026-10-18: the Dragon-Storm hunts the creature nearest the point aimed at,
## pierces every creature on its way with falling damage, bites shut at its
## target and bursts there with area damage, knock-back, a stagger and a flat
## dent, then bolts rise from the ground round it, each leaping on to up to
## chain_jumps creatures within chain_reach_m for chain_damage). Pooled by its
## caster (BeastSpell): idle, forming, running.
##
## Simulation: BeastFlight decides the way and the moments on the physics
## tick; this node gives it the aim (the locked creature while it lives, its
## last place after, else the point aimed at), whether the head touches it and
## the ground (rays on the ground, cliffs and builds under it and at its steps
## ahead: it rises over them and passes props), and resolves each moment as
## blows through WorldImpacts: a blow per creature it pierces (`only`/`sure`,
## within the head's height, nearest first, each after the nearest weaker by
## pierce_falloff, never twice), the burst (circle, its stagger, its dent as
## the world actor: never on a plot, under a prop or a build; the target it
## bit struck for sure), a rising bolt's blow on the ground at its spot and
## its chain's. Its blows carry `ult` (they fill no ult meter) and only the
## burst flashes the world's glow. Ties go by a creature's stable id (its
## entity id, or its owner's and its part's), never by the scene's order, and
## no random draw decides anything. What is seen is its BeastLook's.
##
## Fail-safe: a world that goes (its look goes at once), a load that resets
## the authority's runtime (a new epoch), a caster that is gone or a run past
## its longest time end it; its moment (UltTempo, UltCinema) always ends with it.

enum State {IDLE, FORMING, RUNNING}

## The caster reads this tall (m; the size rule: the Rifthollow frame of
## 3.4 m reads ~1.75 m): a figure is figure_heights of it.
const CASTER_READS_M := 1.75
## Rays for the ground: what it flies over (the ground, builds, cliffs, solid
## pieces; props it passes), how far above and below its anchor they look (m;
## where it looks ahead is BeastFlight's).
const GROUND_MASK := PhysicsLayers.GROUND|PhysicsLayers.STRUCTURES|PhysicsLayers.CLIFFS|PhysicsLayers.PIECES
const RAY_ABOVE_M := 12.0
const RAY_BELOW_M := 20.0
## A rising bolt's spot finds its ground this far above and below the
## burst's ground (m; a terrace up or down, never the land over a tunnel).
const SPOT_ABOVE_M := 2.5
const SPOT_BELOW_M := 4.0
## Its head touches its target this close (m, level, beside both radii).
const CONTACT_M := 0.6
## How hard the world answers the burst and a rising bolt (Footfalls weights),
## how far props rock round the burst (share of its radius).
const BURST_WEIGHT := 1.0
const RISE_WEIGHT := 0.3
const BURST_SHAKE := 1.5
## A rising bolt leaps from this high over the ground (m) and strikes a
## creature at this height over its feet (m).
const LEAP_FROM_M := 1.2
const LEAP_TO_M := 0.8

## Who cast it and the run's values.
var state := State.IDLE
var caster: Node3D
var actor := ""
var spec: SpellSpec
var cast_id := -1
var flight: BeastFlight
var look := BeastLook.new()
var _locked: WeakRef
var _locked_id := ""
var _last_aim := Vector3.ZERO
var _target := Vector3.ZERO
## The caster's feet while it forms (its caster is known from the launch on).
var _feet := Vector3.ZERO
var _pierced: Array[String] = []
var _tremor: CameraTremor
## The rising bolts' spots on the ground, found at the burst.
var _rise_spots := PackedVector3Array()
## The authority's spells part it was cast under and its epoch then.
var _spells: WeakRef
var _epoch := ""

## A beast of `beast_spec`'s height (m).
static func height_of(beast_spec: SpellSpec) -> float:
	return CASTER_READS_M*beast_spec.value("figure_heights")

func _ready() -> void:
	top_level = true
	# It flies by the physics tick: drawn between its ticks (PhysicsRate).
	PhysicsRate.actor(self)
	look.name = "Look"
	add_child(look)
	set_physics_process(false)

## Whether it waits in its pool.
func idle() -> bool:
	return state==State.IDLE

## Cast `id` of `beast_spec` forms at `at` facing `heading`, `share` formed,
## fed from the caster's `hand` and the ground round its `feet` (the look
## only: forming is the authority's held cast).
func form(id: int, beast_spec: SpellSpec, at: Vector3, heading: Vector3, share: float, hand: Vector3, feet: Vector3) -> void:
	if state==State.RUNNING: return
	state = State.FORMING
	cast_id = id
	spec = beast_spec
	_feet = feet
	look.form(beast_spec,at,heading,share,hand,feet)

## The release `release_event` of `beast_spec` by `by` (the actor `by_actor`,
## under the authority's `spells`) lets it loose from `from` (where it formed)
## toward `target` (the point aimed at), on `picked` (the creature the aim
## picked, CombatAim; null: none): it locks on, roars and hunts. `tremor`
## kicks the caster's view, `sprites` plays its smoke.
func launch(by: Node3D, by_actor: String, spells: SpellAuthority, beast_spec: SpellSpec, release_event: Dictionary, target: Vector3, from: Vector3, tremor: CameraTremor, sprites: SpellSprites, picked: Node3D = null) -> void:
	caster = by
	actor = by_actor
	_spells = weakref(spells) if spells!=null else null
	_epoch = spells.epoch() if spells!=null else ""
	spec = beast_spec
	cast_id = int(release_event.id)
	_tremor = tremor
	_target = target
	_pierced.clear()
	_rise_spots = PackedVector3Array()
	var heading: Vector3 = release_event.heading
	flight = BeastFlight.new(spec,from,heading)
	_lock(target,picked)
	state = State.RUNNING
	global_position = from
	reset_physics_interpolation()
	look.launch(spec,from,heading,sprites,cast_id)
	set_physics_process(true)

## Its forming ended unreleased: what showed goes, it waits again.
func abort() -> void:
	look.clear()
	_rest()

func _physics_process(delta: float) -> void:
	if state!=State.RUNNING or flight==null: return
	if caster==null or not is_instance_valid(caster) or not _same_runtime():
		_end()
		return
	var body := _target_body()
	var aim := body.global_position if body!=null else (_last_aim if not _locked_id.is_empty() else _target)
	if body!=null: _last_aim = aim
	var ground := _ground_at(flight.position)
	var ahead := PackedFloat32Array()
	for step in range(BeastFlight.AHEAD_STEPS): ahead.append(_ground_at(flight.position+flight.heading*BeastFlight.AHEAD_M*float(step+1)))
	var contact := body!=null and _touches(body)
	# A target lost (gone, dead) is hunted as the point where it was last.
	for event: Dictionary in flight.step(delta,aim,body!=null,contact,ground,ahead):
		_on(event,body)
	if state==State.RUNNING:
		global_position = flight.position
		look.rush(flight.position,flight.heading,Vector3(flight.position.x,ground if not is_nan(ground) else flight.position.y,flight.position.z),
			flight.phase==BeastFlight.Phase.RUSH,caster.global_position)

func _on(event: Dictionary, body: Node3D) -> void:
	match str(event.event):
		"roared": look.roared()
		"moved": _pierce(event.from,event.to,body)
		"bite": look.bite(event.at)
		"burst": _burst(event.at,body if flight.bit_target else null)
		"rise": _rise(int(event.index),_rise_spots[int(event.index)] if int(event.index)<_rise_spots.size() else event.at)
		"done": _end()

## Every creature within reach of this tick's way is struck once, nearest
## first, each after the nearest weaker by pierce_falloff (its target bites).
func _pierce(from: Vector3, to: Vector3, target: Node3D) -> void:
	var reach := spec.value("hit_reach_m")
	var found: Array[Dictionary] = []
	for body: Object in _creatures():
		if body==target or _id_of(body) in _pierced: continue
		var radius := float(body.get_meta(ActorContact.RADIUS_META,0.0))
		var along := _along(from,to,body.global_position)
		var closest := from.lerp(to,along)
		if Vector2(body.global_position.x-closest.x,body.global_position.z-closest.z).length()>reach+radius: continue
		if not _within_height(body,closest.y): continue
		found.append({"body":body,"along":along,"at":closest,"id":_id_of(body)})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.along<b.along if not is_equal_approx(a.along,b.along) else str(a.id)<str(b.id))
	for hit: Dictionary in found:
		var falloff := pow(1.0-clampf(spec.value("pierce_falloff"),0.0,1.0),float(_pierced.size()))
		var body := WorldImpacts.found(hit.body)
		_pierced.append(str(hit.id))
		_strike({"at":Vector3(hit.at.x,body.global_position.y,hit.at.z),"reach":reach,"only":[body],"sure":[body],
			"damage":spec.value("damage")*falloff,"push":spec.push_for(""),"weight":0.0,"glow":false})

## The burst at `at` (the ground where it bit): the area blow with its
## stagger and dent; the `target` it bit (null: it bit nothing) is struck even
## aloft. The rising bolts' spots are found on the ground round it.
func _burst(at: Vector3, target: Node3D) -> void:
	var radius := spec.value("burst_radius_m")
	var blow := {"at":at,"reach":radius,"damage":spec.value("burst_damage"),"push":spec.value("burst_push"),
		"effects":[{"id":"stagger","duration":spec.value("burst_stagger_s"),"magnitude":1.0}],
		"weight":BURST_WEIGHT,"ground":true,"shake":radius*BURST_SHAKE}
	if target!=null: blow["sure"] = [target]
	if spec.value("dent_steps")>0.0: blow["dent"] = {"radius":spec.value("dent_radius_m"),"steps":int(spec.value("dent_steps"))}
	_strike(blow)
	_rise_spots = _spots(at)
	look.burst(at,radius,_rise_spots,cast_id,spec.value("hit_stop_s"))
	UltimateSpell.at_impact(self,cast_id,spec)
	if _tremor!=null: _tremor.kick(at,spec.value("shake"))

## Rising bolt `index` at `spot`: its blow, then its chain leaping on.
func _rise(index: int, spot: Vector3) -> void:
	_strike({"at":spot,"reach":spec.value("rise_reach_m"),"damage":spec.value("rise_damage"),"push":0.0,"weight":RISE_WEIGHT,"ground":true,"glow":false})
	look.rise(index,spot)
	var from := spot+Vector3.UP*LEAP_FROM_M
	var struck: Array[Node3D] = []
	for jump in range(int(spec.value("chain_jumps"))):
		var next := _nearest(from,spec.value("chain_reach_m"),struck)
		if next==null: break
		struck.append(next)
		var to := next.global_position+Vector3.UP*LEAP_TO_M
		_strike({"at":next.global_position,"reach":0.1,"only":[next],"sure":[next],"damage":spec.value("chain_damage"),"push":0.0,"weight":0.0,"glow":false})
		look.chain(from,to)
		from = to

## A blow of this run from its caster (`extra` over the common fields): on
## creatures only, no element weights, marked as an ult's.
func _strike(extra: Dictionary) -> void:
	var impacts := WorldImpacts.dealing(self)
	if impacts==null: return
	var blow := {"element":SpellSpec.blow_element(spec.element),"source":caster,"player":false,"status_mobs":true,"name":spec.id,
		SpellAuthority.ULT_BLOW:true}
	blow.merge(extra,true)
	impacts.strike(blow)

## The rising bolts' spots round `centre` (BeastFlight's pattern), each on
## the ground there (a terrace up or down; none found: the burst's height).
func _spots(centre: Vector3) -> PackedVector3Array:
	var spots := PackedVector3Array()
	var count := int(spec.value("rise_count"))
	for index in range(count):
		var spot := BeastFlight.rise_spot(centre,flight.launch_heading,index,count,spec.value("burst_radius_m"))
		var ground := _ground_between(spot,centre.y+SPOT_ABOVE_M,centre.y-SPOT_BELOW_M)
		if not is_nan(ground): spot.y = ground
		spots.append(spot)
	return spots

## It locks on `picked` (the creature the aim picked: CombatAim, spells
## improvement package 2) when it may strike it within range_m of its caster;
## else on the creature nearest `target` within lock_m of it and within
## range_m (ties by stable id); none: it hunts the point.
func _lock(target: Vector3, picked: Node3D = null) -> void:
	_locked = null
	_locked_id = ""
	var creatures := _creatures()
	if picked!=null and is_instance_valid(picked) and picked in creatures \
			and Vector2(picked.global_position.x-caster.global_position.x,picked.global_position.z-caster.global_position.z).length()<=spec.value("range_m"):
		_locked = weakref(picked)
		_locked_id = _id_of(picked)
		_last_aim = picked.global_position
		return
	var best: Object
	var best_key := INF
	for body: Object in creatures:
		var to_target := Vector2(body.global_position.x-target.x,body.global_position.z-target.z).length()
		var to_caster := Vector2(body.global_position.x-caster.global_position.x,body.global_position.z-caster.global_position.z).length()
		if to_target>spec.value("lock_m") or to_caster>spec.value("range_m"): continue
		if to_target<best_key-0.0001 or (is_equal_approx(to_target,best_key) and _id_of(body)<_id_of(best)):
			best = body
			best_key = to_target
	if best!=null:
		_locked = weakref(WorldImpacts.found(best))
		_locked_id = _id_of(best)
		_last_aim = best.global_position

## The locked creature while it lives and stands in the world, else null.
func _target_body() -> Node3D:
	var body := _locked.get_ref() as Node3D if _locked!=null else null
	if body==null or not body.is_inside_tree() or not body.is_in_group(ActorContact.GROUP): return null
	return body

func _touches(body: Node3D) -> bool:
	var radius := float(body.get_meta(ActorContact.RADIUS_META,0.0))
	return Vector2(body.global_position.x-flight.position.x,body.global_position.z-flight.position.z).length()<=radius+spec.value("hit_reach_m")+CONTACT_M

## The nearest creature to `at` within `reach` m not in `skip` (ties by stable id).
func _nearest(at: Vector3, reach: float, skip: Array[Node3D]) -> Node3D:
	var best: Object
	var best_far := INF
	for body: Object in _creatures():
		if body in skip: continue
		var far: float = body.global_position.distance_to(at)
		if far>reach: continue
		if far<best_far-0.0001 or (is_equal_approx(far,best_far) and _id_of(body)<_id_of(best)):
			best = body
			best_far = far
	return WorldImpacts.found(best) if best!=null else null

## The creatures it may strike: in the world (the quarry too: fish, as other
## animals), shown, not spared by its caster: nodes, and quarry without a node
## (WorldImpacts.found turns what it settles on into one).
func _creatures() -> Array:
	var result: Array = []
	if not is_inside_tree(): return result
	for body: Object in WorldImpacts.targets(get_tree()):
		if body==null or body==caster or body.is_queued_for_deletion() or not body.is_visible_in_tree(): continue
		if body.has_method("spared_by") and body.spared_by(caster): continue
		result.append(body)
	return result

## Whether a creature (a flier at its altitude) is within the height of the
## head flying with its anchor at `head_y`: from the ground under it (a
## step's tolerance below) to the figure's top; a floor above or a ledge
## below stays out of it.
func _within_height(body: Object, head_y: float) -> bool:
	var altitude: Variant = body.get("altitude")
	var at: float = body.global_position.y+(float(altitude) if altitude is float or altitude is int else 0.0)
	return at>=head_y-spec.value("fly_m")-MobFooting.CLIMB and at<=head_y+height_of(spec)

## A creature's stable id: its entity's id, its spawn id, for a part that
## hands its hits on (a fist) its owner's id and its name, else its path.
static func _id_of(body: Object) -> String:
	if body==null: return ""
	var entity: Variant = body.get("entity")
	if entity is Entity and not (entity as Entity).entity_id.is_empty(): return (entity as Entity).entity_id
	var spawn: Variant = body.get("spawn_id")
	if spawn is String and not (spawn as String).is_empty(): return spawn
	if not body is Node3D: return ""
	var node := body as Node3D
	var owner_entity := WorldImpacts.health_entity(node)
	if owner_entity!=null and not owner_entity.entity_id.is_empty(): return owner_entity.entity_id+"/"+str(node.name)
	return str(node.get_path()) if node.is_inside_tree() else str(node.name)

## How far along from `from` to `to` the point nearest `at` lies (0..1, level).
static func _along(from: Vector3, to: Vector3, at: Vector3) -> float:
	var way := Vector2(to.x-from.x,to.z-from.z)
	if way.length_squared()<=0.0: return 0.0
	return clampf(Vector2(at.x-from.x,at.z-from.z).dot(way)/way.length_squared(),0.0,1.0)

## The ground's height under `at` (rays on what it flies over), NAN without.
func _ground_at(at: Vector3) -> float:
	return _ground_between(at,at.y+RAY_ABOVE_M,at.y-RAY_BELOW_M)

## The highest ground over `at` between the heights `top` and `bottom`, NAN without.
func _ground_between(at: Vector3, top: float, bottom: float) -> float:
	if not is_inside_tree(): return NAN
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x,top,at.z),Vector3(at.x,bottom,at.z),GROUND_MASK))
	return float((hit.position as Vector3).y) if not hit.is_empty() else NAN

## Whether the authority still keeps the runtime it was cast under (a load
## resets it: a new epoch).
func _same_runtime() -> bool:
	if _spells==null: return true
	var spells := _spells.get_ref() as SpellAuthority
	return spells!=null and spells.epoch()==_epoch

## The world points its caster's camera keeps in the picture (UltFraming):
## its caster, its figure as it stands, its target while it hunts, its impact
## once it burst; nothing once it waits again.
func frame_points() -> PackedVector3Array:
	if state==State.IDLE: return PackedVector3Array()
	var points := look.frame_points()
	var feet := caster.global_position if caster!=null and is_instance_valid(caster) and state==State.RUNNING else _feet
	points.append(feet)
	points.append(feet+Vector3.UP*CASTER_READS_M)
	if state==State.RUNNING and flight!=null and flight.phase==BeastFlight.Phase.RUSH:
		var body := _target_body()
		points.append(body.global_position if body!=null else (_last_aim if not _locked_id.is_empty() else _target))
	return points

## The run is over: its moment ends, its look winds down, it waits again.
func _end() -> void:
	look.finish()
	UltimateSpell.finish_moment(self,cast_id)
	_rest()

func _rest() -> void:
	state = State.IDLE
	flight = null
	set_physics_process(false)

## Its world goes (a swap parks it, or it is freed): its moment ends and
## everything it shows goes at once, never to show again on its return.
func _exit_tree() -> void:
	if state!=State.IDLE: UltimateSpell.finish_moment(self,cast_id)
	look.drop()
	_rest()
