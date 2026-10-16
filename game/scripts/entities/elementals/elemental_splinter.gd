class_name ElementalSplinter
extends Node3D
## A thrown amber splinter of the earth elemental (library.json only_fx clip
## "splinter"; user 2026-10-10: 9 m/s, a fan of 12 degrees, pillars stop it).
## It flies level along its heading, hits the first body it reaches (a blow
## through WorldImpacts) or breaks on what is solid, and carries a small
## amber light.

const CLIP := "splinter"
const BEAT_MS := 100.0
const SPEED := 9.0
const RANGE_M := 12.0
const DAMAGE := 16.0
const PUSH := 3.0
## How close (m) it must come to a body's edge to hit it.
const REACH := 0.18
## It sinks from the hand that threw it to its picture's height over this way (m).
const SETTLE_M := 2.0
const LIGHT_GAIN := 0.45
const SOLID_MASK := PhysicsLayers.SOLID_PROPS|PhysicsLayers.CLIFFS|PhysicsLayers.PIECES
## A broken splinter's puff (Footfalls weight).
const BREAK_WEIGHT := 0.3

var actor: ElementalActor
var piece: ElementalPiece
var heading := Vector3.ZERO
var facing := "south"
var flown := 0.0
## Its height above the ground (m) and the height its picture shows.
var height := 0.0
var pose := 0
var pose_ms := 0.0
var _picture := 0.0

static func throw(owner_actor: ElementalActor, from: Vector3, from_height: float, along: Vector3) -> ElementalSplinter:
	var splinter := ElementalSplinter.new()
	splinter.actor = owner_actor
	splinter.heading = Vector3(along.x,0.0,along.z).normalized()
	splinter.facing = OctantFacing.from_world(splinter.heading,owner_actor.facing)
	splinter.height = from_height
	splinter._picture = float(owner_actor.runtime_value("splinter_height_m",from_height))
	splinter.name = "ElementalSplinter"
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(owner_actor.get_parent() as Node3D,splinter,from)
	splinter.piece = ElementalPiece.create(owner_actor.root,owner_actor.entry)
	splinter.piece.light_height = splinter._picture
	splinter.add_child(splinter.piece)
	splinter._show()
	return splinter

func _physics_process(delta: float) -> void:
	if not is_instance_valid(actor):
		queue_free()
		return
	pose_ms += delta*1000.0
	while pose_ms>=BEAT_MS:
		pose_ms -= BEAT_MS
		pose = (pose+1)%int(actor.data.timing_ms[CLIP].size())
	var step_m := SPEED*delta
	var next := global_position+heading*step_m
	var at_height := Vector3.UP*height
	var solid := actor.solid_between(global_position+at_height,next+at_height,SOLID_MASK)
	flown += step_m
	height = lerpf(height,_picture,clampf(step_m/SETTLE_M,0.0,1.0))
	global_position = Vector3(next.x,actor.contact.ground_y(next.x,next.z),next.z)
	var report := actor.strike({"at":global_position,"reach":REACH,"damage":DAMAGE,"element":actor.element,"push":PUSH,
		"forward":heading,"weight":BREAK_WEIGHT,"probe":true},"splinter")
	if not solid.is_empty() or flown>=RANGE_M or bool(report.get("player",false)) or not (report.get("hit",[]) as Array).is_empty():
		var footfalls := Footfalls.of(self)
		if footfalls!=null: footfalls.land(global_position,BREAK_WEIGHT,0.0,heading)
		queue_free()
		return
	_show()

func _show() -> void:
	piece.show_part(global_position,ElementalPiece.rise(actor.data,height-_picture),"",CLIP,facing,pose,1.0,LIGHT_GAIN)
