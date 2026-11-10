class_name GroundCoverPrints
extends RefCounted
## What the actors of the ground cover press into it as they go (split out
## of GroundCoverField with package P3 of the cells; user 2026-09-30: all
## mobs leave prints, 2026-10-14: fail-safe for every mob): the trail a body
## treads into the standing cover, its prints in a layer, the furrow it
## ploughs through a deep one (user pick 2026-11-10: a furrow of the legs'
## width, so that walking through snow shows at play distance) and the
## crater of a landing.
##
## Every actor has exactly one way its prints come (way_of), so nothing is
## pressed twice:
## - FEET: its feet report every footfall themselves (GroundCoverField
##   .footfall: an Ancient, an Elemental, each Foot slot of ActorFeet);
##   nothing is pressed for it here.
## - STEPS: its feet are known (ActorFeet without slots of its own) and
##   press its step prints; here its body treads the standing cover and
##   ploughs its furrow.
## - BODY: nothing is known of its feet: its prints are pressed here by the
##   way it makes, in the form its kind names (FORMS, "print" in
##   game/data/creatures/kinds.json) or the plain one, sized by its push
##   radius and its weight.
## - HOPS: it hops (its kind's print is "hop"): only its landings leave a
##   mark.
## A landing's crater comes with the landing where the body stands through
## an ActorContact (its touched_down or the body's own report, through
## Footfalls.crater); only a body that moves by its own physics (the
## player) is watched here for its fall. Nothing is pressed while an actor
## is in the air.
##
## An actor in the cover's group with no contact way at all (no
## ActorContact, no feet that report, no physics of its own it names) still
## gets the BODY way, and its script is noted in `without_contact` once
## (tests refuse it, a debug build warns; ActorContact.placed_late is the
## pattern).

## How an actor's prints reach the cover (see the head).
enum Way {FEET,STEPS,BODY,HOPS}

## A body that moves by its own physics says so (the player: is_on_floor,
## velocity): its fall is read from its velocity, its landing pressed here.
const PHYSICS_META := "cover_own_physics"
## Creatures keep their body on the ground and lift only their sprite
## (`visual`) to hop or fly (binding for every mob, user 2026-09-30): above
## LIFT_METRES they are in the air, falling as fast as the sprite sinks.
const LIFT_METRES := 0.01
## The trail in the standing cover: a stamp every TRAIL_STEP m of
## TRAIL_METRES radius, both scaled with the actor's push radius.
const TRAIL_STEP := 0.35
const TRAIL_METRES := 0.4
## The BODY way's prints by form, all scaled with the actor's push radius
## (shares of GroundCoverField.PUSH_METRES): a print every `step` m,
## `offset` left and right of the way in turn, an oval of `across` x
## `along` half axes, `depth` of a print's depth. A paw (the plain form), a
## hoof (round), a smear (wide and shallow, one line), a drag (a narrow
## groove), a hop (nothing by the way made).
const FORMS := {
	"paw":{"step":0.4,"offset":0.1,"across":0.1,"along":0.16,"depth":1.0},
	"hoof":{"step":0.4,"offset":0.1,"across":0.1,"along":0.11,"depth":1.0},
	"smear":{"step":0.12,"offset":0.0,"across":0.3,"along":0.2,"depth":0.3},
	"drag":{"step":0.1,"offset":0.0,"across":0.1,"along":0.14,"depth":0.6},
	"hop":{},
}
const PLAIN_FORM := "paw"
const HOP_FORM := "hop"
## A body of its own physics that lands faster than LAND_SPEED (m/s)
## presses a round crater of LAND_RADIUS (scaled with its push radius) and
## throws a burst; a landing reported by a contact presses one of
## LAND_SHARE of the body's push radius (the same size).
const LAND_SPEED := 2.0
const LAND_RADIUS := 0.4
const LAND_SHARE := 0.8
## A print's depth by the weight that sets down (Footfalls weights, 1 the
## Rifthollow): full from FULL_WEIGHT up, below it by the weight's share to
## the power WEIGHT_POWER, never under LEAST_DEPTH of a print's depth.
const FULL_WEIGHT := 1.0
const WEIGHT_POWER := 0.5
const LEAST_DEPTH := 0.2
## The furrow a body ploughs through a layer whose style names a
## "furrow_depth" (a share of a print's depth): FURROW_WIDTH of its push
## radius to each side, pressed as ovals FURROW_ALONG of that long, one
## every FURROW_STEP of it.
const FURROW_WIDTH := 0.4
const FURROW_ALONG := 1.5
const FURROW_STEP := 1.2
## An actor past the nearest ones has its ground read again once it has
## made this way (m, scaled with its push radius): under every stamp's step.
const READ_STEP := 0.1

## The scripts of actors met in the cover's group without a contact way.
static var without_contact: PackedStringArray = []

var field: GroundCoverField
var _last_stamp: Dictionary = {}     # instance id -> Vector2 (last trail stamp)
var _last_print: Dictionary = {}     # instance id -> Vector2 (last print in a layer)
var _last_furrow: Dictionary = {}    # instance id -> Vector2 (last furrow stamp)
var _airborne: Dictionary = {}       # instance id -> fastest fall (m/s) while in the air
var _lifts: Dictionary = {}          # instance id -> sprite lift last frame (m)
var _print_side: Dictionary = {}     # instance id -> 0 left foot next, 1 right
var _read_at: Dictionary = {}        # instance id -> Vector2 (where its ground was last read)

func _init(owner: GroundCoverField) -> void:
	field = owner

## How `actor`'s prints reach the cover.
static func way_of(actor: Node3D) -> Way:
	if actor.has_meta(GroundCoverField.OWN_FOOTFALLS_META): return Way.FEET
	if actor.has_meta(GroundCoverField.OWN_PRINTS_META): return Way.STEPS
	return Way.HOPS if form_of(actor)==HOP_FORM else Way.BODY

## The form of `actor`'s prints by the BODY way: its kind's, else the plain one.
static func form_of(actor: Node3D) -> String:
	var creature := actor as Creature
	if creature==null or creature.spec==null or creature.spec.print_form.is_empty(): return PLAIN_FORM
	return creature.spec.print_form

## The share of a print's depth a body of `weight` presses.
static func depth_share(weight: float) -> float:
	return clampf(pow(maxf(weight,0.0)/FULL_WEIGHT,WEIGHT_POWER),LEAST_DEPTH,1.0)

## Whether `actor` has a contact way: an ActorContact, feet that report its
## footfalls, or physics of its own it names.
static func has_contact_way(actor: Node3D) -> bool:
	return ActorContact.of(actor)!=null or actor.has_meta(GroundCoverField.OWN_FOOTFALLS_META) or actor.has_meta(PHYSICS_META)

## Where `actor` is this frame: (how high its sprite stands over its feet,
## how fast it falls (m/s), 1 in the air: by its physics, its lifted sprite
## or its contact's hop, fall or flight).
func air_of(actor: Node3D, id: int, delta: float) -> Vector3:
	if not _lifts.has(id) and not has_contact_way(actor): _note(actor)
	var body := actor as CharacterBody3D
	var physical := body!=null and not body.is_on_floor() and body.velocity.y!=0.0
	var lift := 0.0 if physical else _sprite_lift(actor)
	var falling := -body.velocity.y if physical else 0.0
	if not physical and delta>0.0: falling = maxf(0.0,(float(_lifts.get(id,lift))-lift)/delta)
	_lifts[id] = lift
	var contact := ActorContact.of(actor)
	var in_air := physical or lift>LIFT_METRES or (contact!=null and (contact.aloft or contact.airborne()))
	return Vector3(lift,falling,1.0 if in_air else 0.0)

## Whether an actor past the nearest ones has made way enough since its
## ground was last read (press) for anything to be pressed.
func moved(id: int, here: Vector2, ratio: float) -> bool:
	return not _read_at.has(id) or (_read_at[id] as Vector2).distance_to(here)>=READ_STEP*ratio

## One frame of `actor` (drawn at `feet`, pushing `push` m) on the covered
## set `covered` ("": no cover stands there): its trail in standing cover
## and, in a layer, its furrow, its prints by the BODY way and the crater of
## a landing by its own physics.
func press(actor: Node3D, id: int, feet: Vector3, covered: String, push: float, in_air: bool, falling: float, now: float) -> void:
	var here := Vector2(feet.x,feet.z)
	_read_at[id] = here
	var way := way_of(actor)
	if way==Way.FEET: return
	# Stamps scale with the push, so a small creature's trail stays closed.
	var ratio := push/GroundCoverField.PUSH_METRES
	if not covered.is_empty() and GroundCover.has_layer(covered): _press_layer(actor,id,way,covered,ratio,in_air,falling)
	else:
		# A fall only counts while it ends in a layer.
		_airborne.erase(id)
		_last_print.erase(id)
		_last_furrow.erase(id)
	if covered.is_empty() or in_air or not GroundCover.has_tufts(covered): return
	if _last_stamp.has(id) and (_last_stamp[id] as Vector2).distance_to(here)<TRAIL_STEP*ratio: return
	_last_stamp[id] = here
	field.flatten(feet,TRAIL_METRES*ratio,now)

## Forgets every actor that is not among `seen` (instance id -> true).
func keep(seen: Dictionary) -> void:
	for per_actor: Dictionary in [_last_stamp,_last_print,_last_furrow,_airborne,_print_side,_lifts,_read_at]:
		for id: int in per_actor.keys():
			if not seen.has(id): per_actor.erase(id)

## An actor on the layered set `texture_set`: the crater of its own
## physics' landing, its furrow and its prints by the BODY way.
func _press_layer(actor: Node3D, id: int, way: Way, texture_set: String, ratio: float, in_air: bool, falling: float) -> void:
	var style := GroundCover.style_of(texture_set)
	var trail := GroundCover.trail()
	var dent := GroundCoverField.dent_metres(style)
	var matter := GroundCoverField.matter_of(style)
	var feet := actor.global_position
	var here := Vector2(feet.x,feet.z)
	var contact := ActorContact.of(actor)
	if in_air:
		# A body with a contact reports its landing itself (Footfalls.crater).
		if contact==null: _airborne[id] = maxf(float(_airborne.get(id,0.0)),falling)
		# A furrow ends where its body leaves the ground.
		_last_furrow.erase(id)
		return
	if float(_airborne.get(id,0.0))>LAND_SPEED:
		trail.stamp(feet.x,feet.z,LAND_RADIUS*ratio,LAND_RADIUS*ratio,Vector2.ZERO,dent,matter)
		field.burst(feet,texture_set)
		_last_print[id] = here
	_airborne.erase(id)
	if way==Way.HOPS: return
	var depth := float(style.print_depth)*dent*depth_share(contact.weight if contact!=null else FULL_WEIGHT)
	if style.has("furrow_depth"): _plough(id,here,GroundCoverField.PUSH_METRES*ratio*FURROW_WIDTH,depth*float(style.furrow_depth),matter)
	if way!=Way.BODY: return
	if not _last_print.has(id):
		_last_print[id] = here
		return
	var form: Dictionary = FORMS[form_of(actor)]
	var step := here-(_last_print[id] as Vector2)
	if step.length()<float(form.step)*ratio: return
	var side := 1.0 if int(_print_side.get(id,0))==0 else -1.0
	_print_side[id] = 1-int(_print_side.get(id,0))
	var aside := Vector2(-step.y,step.x).normalized()*float(form.offset)*ratio*side
	trail.stamp(feet.x+aside.x,feet.z+aside.y,float(form.across)*ratio,float(form.along)*ratio,step,depth*float(form.depth),matter)
	_last_print[id] = here

## The furrow of a body at `here`, `half` m to each side and `depth` m
## deep: its next oval once the body has made the way for it.
func _plough(id: int, here: Vector2, half: float, depth: float, matter: int) -> void:
	if not _last_furrow.has(id):
		_last_furrow[id] = here
		return
	var way := here-(_last_furrow[id] as Vector2)
	if way.length()<half*FURROW_STEP: return
	GroundCover.trail().stamp(here.x,here.y,half,half*FURROW_ALONG,way,depth,matter)
	_last_furrow[id] = here

## Notes `actor`'s script as one without a contact way (once a script).
static func _note(actor: Node3D) -> void:
	var script := actor.get_script() as Script
	var name := script.resource_path.get_file() if script!=null and not script.resource_path.is_empty() else actor.get_class()
	if without_contact.has(name): return
	without_contact.append(name)
	if OS.is_debug_build(): push_warning("GroundCoverPrints: %s stands in the ground cover without a contact way (no ActorContact, no feet that report, no physics of its own named)" % name)

## How high a creature lifts its sprite above its feet (m).
static func _sprite_lift(actor: Node3D) -> float:
	var visual := actor.get("visual") as Node3D
	if visual==null: return 0.0
	# Its height over its parent where both are drawn (PhysicsRate): a lift
	# set at the ticks changes smoothly from frame to frame.
	var parent := visual.get_parent() as Node3D
	if parent==null: return visual.position.y
	return visual.get_global_transform_interpolated().origin.y-parent.get_global_transform_interpolated().origin.y
