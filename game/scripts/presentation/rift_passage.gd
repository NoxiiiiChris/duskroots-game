class_name RiftPassage
extends RefCounted
## The figure's part of the way through a rift (A4.8 caves, user 2026-10-09
## and 2026-10-10): a genie drawn into its lamp. Before the Riss-Sog closes
## the rift catches the figure's feet, its legs run together into a tail that
## stands in the rift, and the body goes in last (clip rift_pull); after the
## raster has opened on the other side the genie rises out of the rift on its
## tail, snaps free in the air and lands in a crouch (clip rift_throw).
##
## Both clips are drawn in place over the sprite's ground point; this carries
## the held body with them, pose by pose: to the rift while it is drawn in,
## and from the rift in a small arc to where it lands. WorldSpaces runs it
## as two states of its own. A clip the runtime does not hold fails closed:
## pull() and throw() return false and the raster alone is the way through.

const PULL_CLIP := "rift_pull"
const THROW_CLIP := "rift_throw"
## The share of the way to the rift the body has covered in each pose of the
## pull: caught where it stands, drawn over as the legs run together, and the
## tail stands in the rift from the third pose on.
const PULL_WAY: Array[float] = [0.0,0.5,1.0,1.0,1.0,1.0]
## The share of the way from the rift to the landing in each pose of the
## throw, and the body's height over it (m): rising on its tail in the rift,
## free in the air, landed.
const THROW_WAY: Array[float] = [0.0,0.0,0.0,0.5,1.0,1.0]
const THROW_LIFT: Array[float] = [0.0,0.0,0.0,0.35,0.0,0.0]
## A landing closer to the rift than this (m) keeps the figure's facing.
const TURN_MIN_METRES := 0.2
enum Phase {NONE,PULL,THROW}

var phase := Phase.NONE
## The held player (player.gd has no class_name, so it stays untyped).
var _body
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _way: Array[float] = []
var _lift: Array[float] = []
## The contact shadow's own height on the body: it stays on the ground under
## a lifted figure.
var _shadow_y := 0.0
## True from the pull's first pose until the figure is the physics' again:
## the scripted state is this passage's own.
var _holds := false

func active() -> bool:
	return phase!=Phase.NONE

## True when `body` can be thrown out of a rift (its runtime holds the clip).
static func throws(body: Variant) -> bool:
	return body!=null and body.has_directional_clip(THROW_CLIP)

## The rift at `rift` draws `body` in from where it stands. False when the
## clip is missing: nothing is shown and nothing is held.
func pull(body: Variant, rift: Vector3) -> bool:
	if body==null or not body.has_directional_clip(PULL_CLIP): return false
	return _begin(body,Phase.PULL,PULL_CLIP,body.position,rift,PULL_WAY,[])

## The rift at `rift` throws `body` out to `landing`, facing its way. False
## when the clip is missing.
func throw(body: Variant, rift: Vector3, landing: Vector3) -> bool:
	if body==null: return false
	var way := Vector3(landing.x-rift.x,0.0,landing.z-rift.z)
	var facing: String = body.facing
	if way.length()>=TURN_MIN_METRES: body.facing = body.facing_for_world_direction(way)
	if not body.has_directional_clip(THROW_CLIP):
		body.facing = facing
		return false
	return _begin(body,Phase.THROW,THROW_CLIP,rift,landing,THROW_WAY,THROW_LIFT)

func _begin(body: Variant, next: Phase, clip: String, from: Vector3, to: Vector3, way: Array[float], lift: Array[float]) -> bool:
	_body = body
	body.moves.begin(from,body.facing)
	if not body.moves.play(clip):
		body.moves.end(from)
		return false
	# A clip that ran before starts at its first pose again.
	body.visual.set_frame_and_progress(0,0.0)
	body.visible = true
	phase = next
	_holds = true
	_from = from
	_to = to
	_way = way
	_lift = lift
	_shadow_y = body.contact_shadow.position.y if body.contact_shadow!=null else 0.0
	_place()
	return true

## Carries the body with the pose shown. True once the clip's last pose is
## over: the pulled figure is gone then, the thrown one stands where it
## landed and is the physics' again.
func update() -> bool:
	if not active(): return true
	if not is_instance_valid(_body):
		phase = Phase.NONE
		return true
	_place()
	if not _body.moves.clip_done(): return false
	var thrown := phase==Phase.THROW
	phase = Phase.NONE
	_ground_shadow(0.0)
	if thrown:
		_holds = false
		_body.moves.end(_to)
	else: _body.visible = false
	_body = null
	return true

## Gives a held figure back as it is (the world closes, or no clip throws it
## out): visible, and the physics' again at `at`.
func release(body: Variant, at: Vector3) -> void:
	phase = Phase.NONE
	_body = null
	var held := _holds
	_holds = false
	if not held or body==null or not is_instance_valid(body): return
	body.visible = true
	if body.contact_shadow!=null: body.contact_shadow.position.y = _shadow_y
	if body.scripted: body.moves.end(at)

func _place() -> void:
	var pose := clampi(int(_body.visual.frame),0,_way.size()-1)
	var lift := _lift[pose] if pose<_lift.size() else 0.0
	_body.position = _from.lerp(_to,_way[pose])+Vector3.UP*lift
	# Placed each frame, drawn as placed (PhysicsRate).
	_body.reset_physics_interpolation()
	_ground_shadow(lift)

func _ground_shadow(lift: float) -> void:
	if _body.contact_shadow!=null: _body.contact_shadow.position.y = _shadow_y-lift
