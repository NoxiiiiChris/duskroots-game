class_name PropTouches
extends Node
## What a passing body does to the props (user 2026-10-08: every prop it
## makes sense for is walked through and answers; solid ones answer a body
## running into them; every actor triggers it, a larger body harder): a
## moving actor of the ground cover's actor group (the player, creatures,
## the feet of actors with known feet) touches the props whose reach it
## enters (WorldPropField.touched), and again every RETOUCH seconds while it
## keeps moving in them. A touched prop swings out the way the body goes and
## back (WorldPropScatter.touch); floating leaves drift a few texels and
## settle. Presentation only: it follows the actors, it drives nothing.

## A body counts as moving from this speed on (m/s: 0.01 m in a 60 Hz tick,
## kept at 30 Hz; PhysicsRate).
const MIN_SPEED := 0.6
const RETOUCH := 0.6
## A touch's kick by the body's push radius over the player's
## (GroundCoverField), inside this range; a solid prop a body runs into
## swings by BUMP of it.
const KICK := Vector2(0.6,1.6)
const BUMP := 0.5
## Floating leaves: their drift in texels along the body's way, one value
## per beat of DRIFT_BEAT seconds (the world's stepped beat).
const DRIFT := [1,2,2,1,0,-1,0]
const DRIFT_BEAT := 0.1
const DRIFT_META := "drift"
const REST_META := "rest"
const LYING_NODE := "Ground"
## An actor's touches sound at most this often (s): a reed belt is one
## rustle after another, not a burst.
const SOUND_GAP := 0.28

var app: Node
## Actor instance id -> its last position, and -> {prop instance id: time of
## its last touch}.
var _last := {}
var _inside := {}
## Actor instance id -> time of its last touch sound.
var _sounded := {}
## Props are swinging: the shake clock is moved on.
var _rocking := false

static func create(owner_app: Node) -> PropTouches:
	var touches := PropTouches.new()
	touches.name = "PropTouches"
	touches.app = owner_app
	return touches

func _physics_process(delta: float) -> void:
	var world := app.world_root as GeneratedWorld if app!=null else null
	if world==null:
		_last.clear()
		_inside.clear()
		return
	var now := WorldPropScatter.shake_clock()
	var seen := {}
	for node: Node in get_tree().get_nodes_in_group(GroundCoverField.ACTOR_GROUP):
		var actor := node as Node3D
		if actor==null or not actor.is_inside_tree() or not actor.visible: continue
		var at := actor.global_position
		if Vector2(at.x-world.focus.x,at.z-world.focus.z).length()>GroundCoverField.ACTIVE_METRES: continue
		var id := actor.get_instance_id()
		seen[id] = true
		var step: Vector3 = at-_last.get(id,at)
		_last[id] = at
		step.y = 0.0
		# A body in a tunnel touches nothing that stands on the land above it.
		if step.length()<MIN_SPEED*delta or world.ground.roofed(at): continue
		var radius := float(actor.get_meta(GroundCoverField.PUSH_RADIUS_META,GroundCoverField.PUSH_METRES))
		var before: Dictionary = _inside.get(id,{})
		var inside := {}
		for prop: Node3D in world.prop_field.touched(at,radius):
			var key := prop.get_instance_id()
			var since := float(before.get(key,-RETOUCH))
			if now-since>=RETOUCH:
				since = now
				_touch(prop,step.normalized(),radius,now)
				_sound(id,prop,now)
			inside[key] = since
		_inside[id] = inside
	for id: int in _last.keys():
		if not seen.has(id):
			_last.erase(id)
			_inside.erase(id)
			_sounded.erase(id)

func _process(_delta: float) -> void:
	if _rocking: _rocking = WorldPropScatter.shake_tick(WorldPropScatter.shake_clock())

## A body of push `radius` moving along `heading` touches `prop`.
func _touch(prop: Node3D, heading: Vector3, radius: float, now: float) -> void:
	var touch: Dictionary = prop.get_meta(WorldPropField.TOUCH_META)
	if touch.lying:
		_drift(prop,heading)
		return
	var right := Vector3(cos(CardinalFacing.SCREEN_YAW),0.0,-sin(CardinalFacing.SCREEN_YAW))
	var side := -1.0 if heading.dot(right)<0.0 else 1.0
	var kick := clampf(radius/GroundCoverField.PUSH_METRES,KICK.x,KICK.y)*(BUMP if touch.bump else 1.0)
	WorldPropScatter.touch(prop.global_position,side*kick,now)
	_rocking = true

## The touched prop answers with its sound (WorldPropScatter.touch_of), an
## actor at most every SOUND_GAP seconds.
func _sound(actor: int, prop: Node3D, now: float) -> void:
	var id: StringName = prop.get_meta(WorldPropField.TOUCH_META).get("sound",&"")
	if id==&"" or app.audio==null or now-float(_sounded.get(actor,-SOUND_GAP))<SOUND_GAP: return
	_sounded[actor] = now
	app.audio.play(id,prop.global_position)

## Floating leaves drift along the body's way in whole texels and settle.
func _drift(prop: Node3D, heading: Vector3) -> void:
	var leaves := prop.get_node_or_null(LYING_NODE) as Node3D
	if leaves==null: return
	if not leaves.has_meta(REST_META): leaves.set_meta(REST_META,leaves.position)
	var rest: Vector3 = leaves.get_meta(REST_META)
	if leaves.has_meta(DRIFT_META):
		var running := leaves.get_meta(DRIFT_META) as Tween
		if running!=null and running.is_valid(): running.kill()
	var texel := 1.0/float(GroundCover.PX_PER_METRE)
	var tween := leaves.create_tween()
	for texels: int in DRIFT:
		tween.tween_callback(func() -> void: leaves.position = rest+heading*texel*float(texels))
		tween.tween_interval(DRIFT_BEAT)
	leaves.set_meta(DRIFT_META,tween)
