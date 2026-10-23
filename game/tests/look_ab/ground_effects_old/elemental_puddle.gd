## Frozen for the ground effects' window A/B (tests/capture_ground_effects_look.gd):
## ElementalPuddle as it was at 5b2251f, the commit before package 6b, without its class
## name; its constructor is an instance method and it binds the other frozen
## classes by path.
extends "res://tests/look_ab/ground_effects_old/slag_puddle.gd"
## The slag puddle an ember of the flame elemental leaves (user 2026-10-10:
## 6 s, it burns and slows by the Glutkaefer's rule). The rule, the sizzle and
## the lifetime are SlagPuddle's; its picture is shader fire (ElementalFireCard,
## user 2026-10-15): crust plates drifting on glowing melt, small flames
## licking up, cooling heat by heat in its last FADE_SECONDS, with a real light
## that dims as it cools.

const BEAT_MS := 100.0
const LIGHT_HEIGHT := 0.3
const LIGHT_GAINS := [0.5,0.6,0.5,0.4]
## Overlapping puddles lie in layers (the newest on top, view m apart), so
## they never fight for the ground; LAYERS of them before the order repeats.
const LAYER_M := 0.002
const LAYERS := 8
## The card's reach past the puddle's radius, and the room its flames take above it (m).
const CARD_MARGIN := 1.1
const FLAME_ROOM_M := 0.4

var card: ElementalFireCard
## Puddles left so far (their layers).
static var _left := 0
## Beats it cools in at its end (dr_fire_fx: the melt one heat cooler each beat).
var _cooling_beats := 1

func leave(owner_actor: ElementalActor, at: Vector3, reach: float, lasting: float) -> Node3D:
	var impacts := WorldImpacts.of(owner_actor)
	var puddle := self
	puddle.name = "ElementalPuddle"
	puddle.configure(owner_actor.player,impacts.authority if impacts!=null else null,reach,lasting)
	var ground := reach*CARD_MARGIN*CardinalFacing.VIEW_SIN/CardinalFacing.VIEW_COS
	puddle.card = ElementalFireCard.create(owner_actor,ElementalFireCard.PUDDLE,
		Rect2(-reach*CARD_MARGIN,-ground,reach*CARD_MARGIN*2.0,ground*2.0+FLAME_ROOM_M/CardinalFacing.VIEW_COS),LIGHT_HEIGHT)
	puddle.card.set_fire(&"reach",reach/float(owner_actor.data.pixel_size))
	puddle.card.set_fire(&"seed",fposmod(at.x*13.1+at.z*7.7,100.0))
	puddle.card.set_fire(&"layer",float(_left%LAYERS)*LAYER_M)
	_left += 1
	puddle._cooling_beats = maxi(1,roundi(FADE_SECONDS*1000.0/BEAT_MS))
	puddle.add_child(puddle.card)
	# Placed before it enters, like every spawn (ActorContact.enter).
	ActorContact.enter(owner_actor.get_parent() as Node3D,puddle,at)
	return puddle

func _ready() -> void:
	super._ready()
	sprite.visible = false

func _process(_delta: float) -> void:
	var beat := int(age*1000.0/BEAT_MS)
	var ending := age>=seconds-FADE_SECONDS
	# Its first cooling beat is already one heat cooler.
	var cooling := mini(int((age-(seconds-FADE_SECONDS))*1000.0/BEAT_MS)+1,_cooling_beats) if ending else 0
	card.set_fire(&"stage",beat)
	card.set_fire(&"cooling",cooling)
	card.shine(float(LIGHT_GAINS[beat%LIGHT_GAINS.size()])*(1.0-float(cooling)/float(_cooling_beats)))
