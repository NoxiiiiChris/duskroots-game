## Frozen for the ground effects' window A/B (tests/capture_ground_effects_look.gd):
## ElementalGroundFire as it was at 5b2251f, the commit before package 6b, without its class
## name; its constructor is an instance method and it binds the other frozen
## classes by path.
extends Node3D
## A stretch of the burning trail the flame elemental's whirl draws (user
## 2026-10-10: a ring of fire round the player that burns 5 s; walking
## through it costs 18 and sets alight). An actor of its own, drawn as shader
## fire (ElementalFireCard, user 2026-10-15): a wall of tongues on its segment
## of the ring, from the stretch laid before it to its own spot, with scorched
## ground under it. The stretches of a ring join into one wall (each owns its
## segment, the tongues follow the ring's arc) and share who they burned
## already, so one crossing is one hit.

const BEAT_MS := 100.0
const SECONDS := 5.0
## The wall burns down in END_BEATS beats once its SECONDS are over.
const END_BEATS := 5
## The wall's height (texels on screen, dr_fire_fx), and the card it is drawn
## on (m: right and world up from its spot; it covers a segment of up to the
## trail's gap in any direction, its scorch and its tongues).
const WALL_TEXELS := 85.0
const CARD_RECT := Rect2(-0.9,-0.7,1.8,2.1)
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
var card: ElementalFireCard
var age := 0.0
## Whether this stretch carries its share of the ring's light.
var lit := false
## The ring it belongs to, shared by its stretches: {"until": the fight's clock
## from which it may burn again, "laid": its stretches so far, "last": the spot
## of the stretch laid last, "arc": the ring's length so far (texels)}.
var ring: Dictionary = {}

func light(owner_actor: ElementalActor, at: Vector3, along: Vector3, of_ring: Dictionary) -> Node3D:
	var fire := self
	fire.actor = owner_actor
	fire.ring = of_ring
	fire.name = "ElementalGroundFire"
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(owner_actor.get_parent() as Node3D,fire,at)
	var laid := int(of_ring.get("laid",0))
	of_ring["laid"] = laid+1
	fire.lit = laid%LIGHT_EVERY==LIGHT_SLOT
	# Its segment runs from the stretch laid before it (the first: one gap back along the trail).
	var texel := float(owner_actor.data.pixel_size)
	var from: Vector3 = of_ring.get("last",at-along.normalized()*ElementalArtsFlame.TRAIL_GAP_M)
	var arc := float(of_ring.get("arc",0.0))
	of_ring["last"] = at
	of_ring["arc"] = arc+from.distance_to(at)/texel
	if not of_ring.has("seed"): of_ring["seed"] = fposmod(at.x*13.1+at.z*7.7,100.0)
	fire.card = ElementalFireCard.create(owner_actor,ElementalFireCard.TRAIL,CARD_RECT,LIGHT_HEIGHT)
	fire.card.light.omni_range *= LIGHT_REACH
	fire.card.set_fire(&"seg_a",from)
	fire.card.set_fire(&"seg_b",at)
	fire.card.set_fire(&"arc_a",arc)
	fire.card.set_fire(&"arc_b",float(of_ring["arc"]))
	fire.card.set_fire(&"seed",float(of_ring["seed"]))
	fire.add_child(fire.card)
	fire._show()
	return fire

func _physics_process(delta: float) -> void:
	age += delta
	if not is_instance_valid(actor) or age>=SECONDS+float(END_BEATS)*BEAT_MS/1000.0:
		queue_free()
		return
	var clock := actor.fight.clock
	if age<SECONDS and clock>=float(ring.get("until",0.0)) and bool(actor.strike({"at":global_position,"reach":REACH,"damage":DAMAGE,
			"mobs":false,"probe":true},"trail").get("player",false)):
		ring["until"] = clock+SPARE_S
	_show()

func _show() -> void:
	var ending := age>=SECONDS
	var beat := int((age-SECONDS if ending else age)*1000.0/BEAT_MS)
	# Burning down, the wall sinks a step each beat.
	var left := 1.0-float(mini(beat+1,END_BEATS))/float(END_BEATS) if ending else 1.0
	card.set_fire(&"wall",WALL_TEXELS*left)
	card.shine(0.0 if ending or not lit else float(LIGHT_GAINS[beat%LIGHT_GAINS.size()]))
