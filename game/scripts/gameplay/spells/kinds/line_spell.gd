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
## The share of a full charge (a hit stop needs it).
const FULL_SHARE := 1.0

func tracks_release_aim() -> bool:
	return true

func has_impact_preview() -> bool:
	return true

func impact(queries: SpellQueries, from: Vector3, target: Vector3, heading: Vector3, share: float, _element: String) -> Dictionary:
	if queries==null: return super(queries,from,target,heading,share,_element)
	var end := _end_hit(queries,from,target,heading,share)
	var to: Vector3 = end.at
	# Ended on a face (a wall), the ring lies on it there; else on the ground under its end.
	if end.has("normal"): return {"point":to,"normal":end.normal,"path":PackedVector3Array()}
	var ground := queries.ground_under(to,GROUND_ABOVE_M,GROUND_BELOW_M)
	return {"point":Vector3(to.x,ground,to.z) if is_finite(ground) else null,"normal":Vector3.UP,"path":PackedVector3Array()}

## One path for preview and release: the hand-height aim, charged length,
## and the first solid surface. Creatures never shorten this piercing line.
func _end_point(queries: SpellQueries, from: Vector3, target: Vector3, heading: Vector3, share: float) -> Vector3:
	return _end_hit(queries,from,target,heading,share).at

## Its end as {"at", and "normal" where it ends on a face}.
func _end_hit(queries: SpellQueries, from: Vector3, target: Vector3, heading: Vector3, share: float) -> Dictionary:
	var lift := queries.hand_lift(from,GROUND_ABOVE_M,GROUND_BELOW_M) if queries!=null else PlayerCast.HAND_M
	var to := from+aim(from,lift,target,heading)*spec.value("length_m")*share
	var hit := queries.first_hit(from,to,SpellQueries.SOLID_MASK,[]) if queries!=null else {}
	return {"at":hit.position,"normal":hit.normal} if not hit.is_empty() else {"at":to}

func prepare(magic: RiftToolMagic, _element: String) -> void:
	magic.own_library(LineSpellFx.SMOKE_ROLE,LineSpellFx.SMOKE_ROOT)

func release(magic: RiftToolMagic, _cast: Dictionary, release: Dictionary) -> void:
	var player: Node3D = magic.tool.app.player
	var share := float(release.share)
	var element := str(release.element)
	var from: Vector3 = release.from
	var ground := player.global_position.y
	var queries := magic.queries()
	var to := _end_point(queries,from,release.aim,release.heading,share)
	var sprites := magic.sprites()
	var under := queries.ground_under(to,GROUND_ABOVE_M,GROUND_BELOW_M) if queries!=null else NAN
	magic.fx.end_charge()
	var shown := magic.fx.lightning(from,to,element,under)
	magic.fx.line_smoke(sprites,to,under,release.heading)
	shake(magic,from,share)
	# The blow's line runs on the ground under the strike: from the feet to
	# the ground below its end (the hand's height above it).
	var report := strike(magic,blow(magic,element,Vector3(from.x,ground,from.z),from.distance_to(to),{"line_to":Vector3(to.x,to.y-(from.y-ground),to.z),
		"width":spec.value("width_m"),"damage":spec.value("damage")*share,"push":spec.push_for(element)*share,"falloff":spec.value("pierce_falloff"),
		"weight":WEIGHT,"ground":false}))
	# Only a full charge's hit holds the world (user 2026-10-24).
	if share>=FULL_SHARE: hit_stop(magic,report,shown)

## The way from the hand at `from` (`lift` m above its ground) toward the
## point `target` aimed at, as high over it as the hand is over its own
## ground; along `heading` without a target or when the target is the hand.
static func aim(from: Vector3, lift: float, target: Variant, heading: Vector3) -> Vector3:
	if target is Vector3 and (target as Vector3).is_finite():
		var way: Vector3 = (target as Vector3)+Vector3.UP*lift-from
		if Vector2(way.x,way.z).length_squared()>MIN_AIM_M*MIN_AIM_M: return way.normalized()
	return heading.normalized() if heading.length_squared()>0.0 else Vector3.FORWARD
