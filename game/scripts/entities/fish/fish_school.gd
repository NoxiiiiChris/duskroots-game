class_name FishSchool
extends RefCounted
## A school of 6 to 12 (Mohnfeder, Kristallsalmler, Sternlaterne; user
## 2026-10-24): it roams as one, its own heading kept or turned now and then
## as a lone fish's is (FishBrain's roaming) and turned away at once when its
## lead (the member furthest along it) is blocked; each roaming member is
## steered toward that heading by separation (it keeps SPACING body lengths
## from the next), alignment (it faces as the others) and cohesion (it keeps
## to the others' middle), and its body maps the way onto its 45-degree
## facings. A member that flees leaves it for its flight (the school bursts)
## and is drawn back by the cohesion once calm. It looks round once a
## physics frame at most (its first member to ask), with its own generator
## seeded by its group's id; a member eaten or gone drops out.

## Members keep this many body lengths apart; the cohesion pulls fully from
## COHESION_LENGTHS off the middle.
const SPACING := 1.5
const COHESION_LENGTHS := 4.0
## The weights of the heading, the separation, the alignment and the cohesion.
const W_HEADING := 1.0
const W_SEPARATION := 1.5
const W_ALIGNMENT := 0.5
const W_COHESION := 1.0

## Its members' bodies (untyped: a member gone meanwhile is no body to hold).
var members: Array = []
var heading := Vector3.FORWARD
var mode := FishSwim.SWIM
var depth := FishSwim.BAND_MIDDLE
var rng := RandomNumberGenerator.new()
var turn_s := 0.0
var _frame := -1

func _init(group_id: String) -> void:
	rng.seed = hash(group_id)
	heading = Vector3.FORWARD.rotated(Vector3.UP,rng.randf()*TAU)

## The way `member` wants now: the school's heading, kept apart from, facing
## as and close to the others.
func way_for(member: FishBody) -> Vector3:
	_look()
	var spacing := member.swim.length()*SPACING
	var away := Vector3.ZERO
	var facing := Vector3.ZERO
	var middle := Vector3.ZERO
	var others := 0
	for other: Variant in members:
		var body := other as FishBody
		if other==member or body==null or not body.alive: continue
		var flat := Vector3(member.global_position.x-body.global_position.x,0.0,member.global_position.z-body.global_position.z)
		if flat.length()<spacing: away += (flat.normalized() if flat.length_squared()>0.0001 else heading.rotated(Vector3.UP,PI*0.5))*(spacing-flat.length())/spacing
		facing += body.swim.forward()
		middle += body.global_position
		others += 1
	var way := heading*W_HEADING+away*W_SEPARATION
	if others==0: return way
	way += facing.normalized()*W_ALIGNMENT
	var to := middle/float(others)-member.global_position
	to.y = 0.0
	if to.length_squared()>0.0001: way += to.normalized()*minf(to.length()/(member.swim.length()*COHESION_LENGTHS),1.0)*W_COHESION
	return way

## Once a physics frame: drops the members gone, turns its heading when its
## time is up or its lead is blocked.
func _look() -> void:
	var frame := Engine.get_physics_frames()
	if frame==_frame: return
	var step := float(frame-_frame)/float(Engine.physics_ticks_per_second) if _frame>=0 else 0.0
	_frame = frame
	members = members.filter(func(member: Variant) -> bool: return FishSpawner.alive(member))
	turn_s -= step
	var lead := _lead()
	var blocked := lead!=null and lead.swim.blocked
	if turn_s>0.0 and not blocked: return
	heading = heading.rotated(Vector3.UP,rng.randf_range(-FishBrain.ROAM_TURN,FishBrain.ROAM_TURN)+(PI if blocked else 0.0))
	mode = FishSwim.HOVER if rng.randf()<FishBrain.HOVER_SHARE else FishSwim.SWIM
	depth = rng.randf_range(FishBrain.DEPTH_SPAN.x,FishBrain.DEPTH_SPAN.y)
	turn_s = rng.randf_range(FishBrain.ROAM_S.x,FishBrain.ROAM_S.y)

## Its first member still in the water (null: none): the one whose light
## and burst stand for the school (FishLook; a member gone meanwhile, eaten,
## defeated or stranded, hands them on at once, user 2026-10-29).
func first() -> FishBody:
	for member: Variant in members:
		if FishSpawner.alive(member): return member
	return null

## The member furthest along its heading (null without members).
func _lead() -> FishBody:
	var lead: FishBody = null
	var best := -INF
	for member: Variant in members:
		var along := (member as FishBody).global_position.dot(heading)
		if along>best:
			best = along
			lead = member
	return lead
