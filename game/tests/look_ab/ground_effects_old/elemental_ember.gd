## Frozen for the ground effects' window A/B (tests/capture_ground_effects_look.gd):
## ElementalEmber as it was at 5b2251f, the commit before package 6b, without its class
## name; its constructor is an instance method and it binds the other frozen
## classes by path.
extends Node3D
## One ember of the flame elemental's ember rain (user 2026-10-09/10: lobbed
## embers land on marked spots and leave slag puddles). An actor of its own,
## timed by library.json clip "ember" (its beats and phases mark and burst) and
## drawn as shader fire (ElementalFireCard, user 2026-10-15): a smouldering
## ring tightening round where it will land, the ember falling, a dome and a
## column of fire with sparks. It strikes on its burst (a blow through
## WorldImpacts) and leaves a puddle there.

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
## The card it is drawn on, per phase (m: right and world up from its spot;
## they cover what dr_fire_fx draws then): the mark on the ground, the ember
## falling from above, the burst with its sparks.
const MARK_RECT := Rect2(-1.0,-0.75,2.0,1.5)
const FALL_RECT := Rect2(-1.0,-0.75,2.0,4.9)
const BURST_RECT := Rect2(-1.6,-0.8,3.2,3.1)
## Beats before its burst the ember is seen falling (dr_fire_fx FALL_BEATS).
const FALL_BEATS := 4

var actor: ElementalActor
var card: ElementalFireCard
var pose := 0
var pose_ms := 0.0
var _burst := 0

const OldPuddle := preload("res://tests/look_ab/ground_effects_old/elemental_puddle.gd")

func mark(owner_actor: ElementalActor, at: Vector3) -> Node3D:
	var ember := self
	ember.actor = owner_actor
	ember.name = "ElementalEmber"
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(owner_actor.get_parent() as Node3D,ember,at)
	ember._burst = int(owner_actor.data.phases[CLIP].burst[0])
	ember.card = ElementalFireCard.create(owner_actor,ElementalFireCard.EMBER,MARK_RECT,LIGHT_HEIGHT)
	ember.card.set_fire(&"burst",ember._burst)
	ember.card.set_fire(&"reach",REACH/float(owner_actor.data.pixel_size))
	ember.card.set_fire(&"seed",fposmod(at.x*13.1+at.z*7.7,100.0))
	ember.add_child(ember.card)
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
	OldPuddle.new().leave(actor,global_position,REACH,PUDDLE_SECONDS)

func _show() -> void:
	var since := pose-_burst
	var gain: float = MARK_LIGHT if since<0 else (float(BURST_LIGHT[since]) if since<BURST_LIGHT.size() else 0.0)
	card.set_fire(&"stage",pose)
	card.span(BURST_RECT if since>=0 else (FALL_RECT if since>=-FALL_BEATS else MARK_RECT))
	card.shine(gain)
