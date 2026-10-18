class_name LineSpell
extends ChargedSpell
## A charged line (the Rissentladung, spells.md §2): released, it pierces every
## creature within its width over its length, both by the share it was
## charged, each one after the nearest weaker by pierce_falloff. It aims at
## the point aimed at, with its height, so from a ledge it reaches the level
## below (user 2026-10-18): its blow's line slopes on the ground under it. It
## strikes as procedural rift lightning (SpellLightning; real lightning, user
## 2026-10-18) whose ring runs out on the ground at its end, where rift smoke
## bursts (feel pass 2's flipbook), and which kicks the camera by its share.

## How hard the world answers it (Footfalls weight).
const WEIGHT := 0.6
## How far above and below its end the strike looks for the ground its ring
## runs out on (m; the end flies at hand height). None found: no ring.
const GROUND_ABOVE_M := 1.0
const GROUND_BELOW_M := 3.0
## A target closer than this to the hand (ground plane, m) gives no way of its
## own: the line follows the heading.
const MIN_AIM_M := 0.5
## The rift smoke bursting where it strikes the ground, who owns it, its clip.
const SMOKE_ROOT := "res://assets/runtime/spells/rift_smoke/v1/"
const SMOKE_ROLE := "spell_smoke"
const SMOKE_CLIP := "burst"

func prepare(magic: RiftToolMagic, _element: String) -> void:
	magic.own_library(SMOKE_ROLE,SMOKE_ROOT)

func release(magic: RiftToolMagic, cast: Dictionary, release: Dictionary) -> void:
	var player: Node3D = magic.tool.app.player
	var share := float(release.share)
	var element := str(release.element)
	var from: Vector3 = release.from
	var ground := player.global_position.y
	var to: Vector3 = from+aim(from,from.y-ground,cast.get("target"),release.heading)*spec.value("length_m")*share
	var sprites := magic.sprites()
	var under := sprites.ground_at(to,GROUND_ABOVE_M,GROUND_BELOW_M) if sprites!=null else NAN
	magic.fx.end_charge()
	magic.fx.lightning(from,to,element,under)
	if not is_nan(under): sprites.play(SMOKE_ROOT,SMOKE_CLIP,Vector3(to.x,under,to.z),release.heading,SpellSprites.Depth.GROUNDED)
	shake(magic,from,share)
	# The blow's line runs on the ground under the strike: from the feet to
	# the ground below its end (the hand's height above it).
	strike(magic,blow(magic,element,Vector3(from.x,ground,from.z),from.distance_to(to),{"line_to":Vector3(to.x,to.y-(from.y-ground),to.z),
		"width":spec.value("width_m"),"damage":spec.value("damage")*share,"push":spec.push_for(element)*share,"falloff":spec.value("pierce_falloff"),
		"weight":WEIGHT,"ground":false}))

## The way from the hand at `from` (`lift` m above its ground) toward the
## point `target` aimed at, as high over it as the hand is over its own
## ground; along `heading` without a target or when the target is the hand.
static func aim(from: Vector3, lift: float, target: Variant, heading: Vector3) -> Vector3:
	if target is Vector3 and (target as Vector3).is_finite():
		var way: Vector3 = (target as Vector3)+Vector3.UP*lift-from
		if Vector2(way.x,way.z).length_squared()>MIN_AIM_M*MIN_AIM_M: return way.normalized()
	return heading.normalized() if heading.length_squared()>0.0 else Vector3.FORWARD
