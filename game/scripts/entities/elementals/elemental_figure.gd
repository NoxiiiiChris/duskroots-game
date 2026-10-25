class_name ElementalFigure
extends LayeredFigure
## What an Elemental looks like (ElementalActor's presentation,
## Documentation/plan/creature-architecture.md 10.2.5): a layered figure
## (LayeredFigure: the body and its FX layer of its layered export, each sprite
## shown by a look part of its own, the FX layer sorted by its ground depth
## and casting no shadow, the body's sun shadow, its glow in the reviewed band
## colour and the light at its core), with the glow and flash of its fight.
## Its leader lifts it (ActorContact's lift): its looks present at their own
## place.

## Glow (user rule: what glows emits real light, stepped where it lives): the
## breath of eyes, core and light from pose to pose, its strength as a heap,
## calmed (its heap lies cold and dark until it returns: user 2026-10-25, the
## boss rooms) and in the second phase, and the flash of a burst over the
## poses after it (clip -> its first pose).
const BREATH := [1.0,1.06,1.12,1.06,1.0,0.94,0.88,0.94]
const REST_GLOW := 0.35
const DEAD_GLOW := 0.0
const PHASE_TWO_GLOW := 1.35
const FLASH := [1.0,0.6,0.3,0.1]
const FLASH_POSES := {"phase_change":7,"death":1,"slam":6}
## A heap breathes at a quarter of the poses' pace.
const REST_BREATH_BEATS := 4.0

## The glow of `actor` in its state and pose.
static func glow_of(actor: ElementalActor) -> float:
	if actor.state=="dead": return DEAD_GLOW
	var beat := actor.pose if actor.state!="rest" else int(actor.state_time*1000.0/(ElementalActor.BEAT_MS*REST_BREATH_BEATS))
	var breath: float = BREATH[beat%BREATH.size()]
	return breath*(REST_GLOW if actor.state=="rest" else (PHASE_TWO_GLOW if actor.phase==2 else 1.0))

## The flash of `actor`'s burst in its pose (0: none).
static func flash_of(actor: ElementalActor) -> float:
	var since: int = actor.pose-int(FLASH_POSES.get(actor.plain(),actor.fight.arts.flash_poses().get(actor.plain(),actor.pose+1)))
	return float(FLASH[since]) if since>=0 and since<FLASH.size() else 0.0
