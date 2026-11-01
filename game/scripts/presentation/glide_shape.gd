class_name GlideShape
extends RefCounted
## The shape of a glide look (PlayerGlide's looks; user 2026-10-24: both
## built, the user picks one): the lines GlideLightning draws as rift
## lightning on each beat, in the figure's frame. GlideLightning poses it
## for the moment its beat shows (the figure's axes, its hands, how far the
## look has opened, how long it has glided) and asks it for its parts; the
## shape decides only where its lines run, never how lightning looks.
## Presentation only.

## What a part is to the lightning: a structural bolt with forks and
## fibrils, a taut thread without, an edge (forks of its own, it drips
## sparks and leaves an after-image), a soft veil of glow only, a thin web
## bolt across a surface.
enum Part {BOLT, THREAD, EDGE, VEIL, WEB}

## The figure's axes (level, unit): the way it faces, up, and its side.
var forward := Vector3.FORWARD
var up := Vector3.UP
var side := Vector3.RIGHT
## Both hands relative to the figure's anchor (its feet; [left, right], []
## while no anchor is known) and how far they are raised over their clip's
## middle (m).
var hands: Array[Vector3] = []
var lift := 0.0
## How far the look has opened (0..1; 1 while it holds), how long the body
## has glided at the beat (s), and its random draws.
var share := 1.0
var age := 0.0
var random := RandomNumberGenerator.new()

## The parts for the pose set: virtual.
func parts() -> Array[Dictionary]:
	return []

## Where its light sits, relative to the figure's anchor: virtual.
func light_spot() -> Vector3:
	return up

## A point `x` along the side, `y` up and `z` forward of the anchor (m).
func at(x: float, y: float, z: float) -> Vector3:
	return side*x+up*y+forward*z

## A part along `points` of `kind`, `width` m wide where it starts (`width_to`
## at its end; a negative one: the start's), `bright` bright, `lit` of it
## shown from its start (0..1) and `keep` how much of its polyline's shape
## the lightning keeps (0: wholly jagged, 1: straight between its points).
static func part(points: PackedVector3Array, kind: Part, width: float, bright: float, lit: float = 1.0, keep: float = 0.5, width_to: float = -1.0) -> Dictionary:
	return {"points":points,"kind":kind,"width":width,"width_to":width if width_to<0.0 else width_to,"bright":bright,"lit":lit,"keep":keep}

## A share `value` of the opening between `from` and `to` (0..1).
static func stage(value: float, from: float, to: float) -> float:
	return clampf((value-from)/maxf(to-from,0.0001),0.0,1.0)

## The hand nearer to `point` (a fallback beside the anchor without hands).
func hand_near(point: Vector3, fallback: Vector3) -> Vector3:
	if hands.size()<2: return fallback
	return hands[0] if hands[0].distance_squared_to(point)<=hands[1].distance_squared_to(point) else hands[1]

## The hands' middle (a point `height` m over the anchor without hands).
func hands_middle(height: float) -> Vector3:
	return (hands[0]+hands[1])*0.5 if hands.size()>=2 else up*height
