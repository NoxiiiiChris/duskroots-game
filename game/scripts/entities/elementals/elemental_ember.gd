class_name ElementalEmber
extends Node3D
## One ember of the flame elemental's ember rain (user 2026-10-09/10: lobbed
## embers land on marked spots and leave slag puddles). An actor of its own
## (library.json only_fx clip "ember": the mark, the falling ember, its
## burst): the mark shows where it will land, it strikes on its burst (a blow
## through WorldImpacts) and leaves a puddle there.

const CLIP := "ember"
const BEAT_MS := 100.0
## The burst: reach round the spot (m, the mark's), damage (user: 24),
## knockback (m/s), how hard the ground answers and how far props rock (m).
const REACH := 0.9
const DAMAGE := 24.0
const PUSH := 4.0
const WEIGHT := 2.0
const SHAKE_M := 2.0
## The puddle it leaves (user 2026-10-10): its seconds on the ground; it
## burns and slows as the Glutkaefer's slag.
const PUDDLE_SECONDS := 6.0
## Its light: the mark's glimmer, then the burst (gain per pose after it).
const LIGHT_HEIGHT := 0.4
const MARK_LIGHT := 0.25
const BURST_LIGHT := [1.0,0.7,0.4,0.2]
const FACING := "south"

var actor: ElementalActor
var piece: ElementalPiece
var pose := 0
var pose_ms := 0.0
var _burst := 0

static func mark(owner_actor: ElementalActor, at: Vector3) -> ElementalEmber:
	var ember := ElementalEmber.new()
	ember.actor = owner_actor
	ember.name = "ElementalEmber"
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(owner_actor.get_parent() as Node3D,ember,at)
	ember.piece = ElementalPiece.create(owner_actor.root,owner_actor.entry)
	ember.piece.light_height = LIGHT_HEIGHT
	ember.add_child(ember.piece)
	ember._burst = int(owner_actor.data.phases[CLIP].burst[0])
	ember._show()
	return ember

func _physics_process(delta: float) -> void:
	if not is_instance_valid(actor):
		queue_free()
		return
	pose_ms += delta*1000.0
	while pose_ms>=BEAT_MS:
		pose_ms -= BEAT_MS
		pose += 1
		if pose>=actor.data.timing_ms[CLIP].size():
			queue_free()
			return
		if pose==_burst: _land()
	_show()

func _land() -> void:
	actor.strike({"at":global_position,"reach":REACH,"damage":DAMAGE,"push":PUSH,"weight":WEIGHT,"ground":true,"shake":SHAKE_M},"ember")
	ElementalPuddle.leave(actor,global_position,REACH,PUDDLE_SECONDS)

func _show() -> void:
	var since := pose-_burst
	var gain: float = MARK_LIGHT if since<0 else (float(BURST_LIGHT[since]) if since<BURST_LIGHT.size() else 0.0)
	piece.show_part(global_position,0.0,"",CLIP,FACING,pose,1.0,gain)
