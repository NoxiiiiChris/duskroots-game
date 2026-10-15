class_name ElementalGroundFire
extends Node3D
## A stretch of the burning trail the flame elemental's whirl draws (user
## 2026-10-10: a ring of fire round the player that burns 5 s; walking
## through it costs 18 and sets alight). An actor of its own (library.json
## only_fx clips "ground_fire" and "ground_fire_end"); a ring's stretches
## share who they burned already, so one crossing is one hit.

const CLIP := "ground_fire"
const END_CLIP := "ground_fire_end"
const BEAT_MS := 100.0
const SECONDS := 5.0
## The crossing: how near its middle line a body burns (m), damage, and how
## long a body it burned is spared by the whole ring (s).
const REACH := 0.55
const DAMAGE := 18.0
const SPARE_S := 1.0
const LIGHT_HEIGHT := 0.4
const LIGHT_GAINS := [0.45,0.6,0.5,0.65]
## The ring's stretches share their lights (user 2026-10-15, "Geteilte
## Lichter"): one of every LIGHT_EVERY stretches lights (the one at
## LIGHT_SLOT, the middle), reaching LIGHT_REACH times as far, so a whole
## ring stays within the engine's lights drawn at once (32) and per object (8).
const LIGHT_EVERY := 3
const LIGHT_SLOT := 1
const LIGHT_REACH := 1.5

var actor: ElementalActor
var piece: ElementalPiece
var facing := "south"
var age := 0.0
## Whether this stretch carries its share of the ring's light.
var lit := false
## The ring it belongs to, shared by its stretches: {"until": the fight's clock
## from which it may burn again, "laid": its stretches so far}.
var ring: Dictionary = {}

static func light(owner_actor: ElementalActor, at: Vector3, along: Vector3, of_ring: Dictionary) -> ElementalGroundFire:
	var fire := ElementalGroundFire.new()
	fire.actor = owner_actor
	fire.ring = of_ring
	# Its picture runs across the way it faces: a stretch lies along the trail.
	fire.facing = OctantFacing.from_world(Vector3.UP.cross(along),owner_actor.facing)
	fire.name = "ElementalGroundFire"
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(owner_actor.get_parent() as Node3D,fire,at)
	fire.piece = ElementalPiece.create(owner_actor.root,owner_actor.entry)
	fire.piece.light_height = LIGHT_HEIGHT
	var laid := int(of_ring.get("laid",0))
	of_ring["laid"] = laid+1
	fire.lit = laid%LIGHT_EVERY==LIGHT_SLOT
	fire.piece.light.omni_range *= LIGHT_REACH
	fire.add_child(fire.piece)
	fire._show()
	return fire

func _physics_process(delta: float) -> void:
	age += delta
	var end_s := float(actor.data.timing_ms[END_CLIP].size())*BEAT_MS/1000.0 if is_instance_valid(actor) else 0.0
	if not is_instance_valid(actor) or age>=SECONDS+end_s:
		queue_free()
		return
	var clock := actor.fight.clock
	if age<SECONDS and clock>=float(ring.get("until",0.0)) and bool(actor.strike({"at":global_position,"reach":REACH,"damage":DAMAGE,
			"mobs":false,"probe":true},"trail").get("player",false)):
		ring["until"] = clock+SPARE_S
	_show()

func _show() -> void:
	var ending := age>=SECONDS
	var clip := END_CLIP if ending else CLIP
	var beat := int((age-SECONDS if ending else age)*1000.0/BEAT_MS)
	var count := int(actor.data.timing_ms[clip].size())
	piece.show_part(global_position,0.0,"",clip,facing,mini(beat,count-1) if ending else beat%count,1.0,
		0.0 if ending or not lit else float(LIGHT_GAINS[beat%LIGHT_GAINS.size()]))
