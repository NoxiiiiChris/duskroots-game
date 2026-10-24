## Frozen for the ground effects' window A/B (tests/capture_ground_effects_look.gd):
## ElementalColumn as it was at 5b2251f, the commit before package 6b, without its class
## name; its constructor is an instance method and it binds the other frozen
## classes by path.
extends Node3D
## One rock column of the earth elemental's columns attack (user 2026-10-09:
## a row of them breaks out of the ground toward the player). An actor of its
## own (library.json only_fx clip "column": crack, rise, stand, crumble): the
## game sets each where the row leads, on the ground there. It strikes as it
## breaks out (a blow through WorldImpacts), its amber crystals light the
## ground while it stands, then it crumbles and is gone.

const CLIP := "column"
const BEAT_MS := 100.0
## The blow as it breaks out: reach round its foot (m), damage, knockback
## (m/s), how hard the ground answers and how far props rock (m).
const REACH := 0.6
const DAMAGE := 26.0
const PUSH := 6.0
const WEIGHT := 2.0
const SHAKE_M := 3.0
## Its amber light while it stands: the height it hangs at (m) and its gain,
## stepped from pose to pose (user rule: what glows emits real light).
const LIGHT_HEIGHT := 0.9
const LIGHT_GAINS := [0.55,0.7,0.6,0.75]
const FACING := "south"

var actor: ElementalActor
var piece: ElementalPiece
var pose := 0
var pose_ms := 0.0
## The bodies its row has hit already (one row hits each body once).
var volley: Array = []
var _phases: Dictionary

func raise(owner_actor: ElementalActor, at: Vector3, row_volley: Array) -> Node3D:
	var column := self
	column.actor = owner_actor
	column.volley = row_volley
	column.name = "ElementalColumn"
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(owner_actor.get_parent() as Node3D,column,at)
	column.piece = ElementalPiece.create(owner_actor.library)
	column.piece.light_height = LIGHT_HEIGHT
	column.add_child(column.piece)
	column._phases = owner_actor.data.phases[CLIP]
	column._show()
	return column

func _physics_process(delta: float) -> void:
	pose_ms += delta*1000.0
	while pose_ms>=BEAT_MS:
		pose_ms -= BEAT_MS
		pose += 1
		if pose>=actor.data.timing_ms[CLIP].size():
			queue_free()
			return
		if pose==int(_phases.rise[0]): _break_out()
	_show()

func _break_out() -> void:
	if not is_instance_valid(actor): return
	var report := actor.strike({"at":global_position,"reach":REACH,"damage":DAMAGE,"element":actor.element,"push":PUSH,
		"weight":WEIGHT,"ground":true,"shake":SHAKE_M,"spare":volley.duplicate()},"column")
	volley.append_array(report.get("hit",[]))
	if bool(report.get("player",false)): volley.append(actor.player)

func _show() -> void:
	var stands := pose>=int(_phases.rise[0]) and pose<=int(_phases.stand[1])
	piece.show_part(global_position,0.0,"",CLIP,FACING,pose,1.0,float(LIGHT_GAINS[pose%LIGHT_GAINS.size()]) if stands else 0.0)
