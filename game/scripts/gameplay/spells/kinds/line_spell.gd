class_name LineSpell
extends ChargedSpell
## A charged line (the Rissentladung, spells.md §2): released, it pierces every
## creature within its width over its length, both by the share it was
## charged, and strikes as procedural rift lightning (SpellLightning; user
## 2026-10-17; real lightning, user 2026-10-18) whose ring runs out on the
## ground at its end, where rift smoke bursts (feel pass 2's flipbook), and
## which kicks the camera by its share. The line lies on the ground the figure
## stands on (a blow reaches one level).

## How hard the world answers it (Footfalls weight).
const WEIGHT := 0.6
## How far above and below its end the strike looks for the ground its ring
## runs out on (m; the end flies at hand height). None found: no ring.
const GROUND_ABOVE_M := 1.0
const GROUND_BELOW_M := 3.0
## The rift smoke bursting where it strikes the ground, who owns it, its clip.
const SMOKE_ROOT := "res://assets/runtime/spells/rift_smoke/v1/"
const SMOKE_ROLE := "spell_smoke"
const SMOKE_CLIP := "burst"

func prepare(magic: RiftToolMagic, _element: String) -> void:
	magic.own_library(SMOKE_ROLE,SMOKE_ROOT)

func release(magic: RiftToolMagic, _cast: Dictionary, release: Dictionary) -> void:
	var player: Node3D = magic.tool.app.player
	var share := float(release.share)
	var element := str(release.element)
	var from: Vector3 = release.from
	var to: Vector3 = from+(release.heading as Vector3)*spec.value("length_m")*share
	var ground := player.global_position.y
	var sprites := magic.sprites()
	var under := sprites.ground_at(to,GROUND_ABOVE_M,GROUND_BELOW_M) if sprites!=null else NAN
	magic.fx.end_charge()
	magic.fx.lightning(from,to,element,under)
	if not is_nan(under): sprites.play(SMOKE_ROOT,SMOKE_CLIP,Vector3(to.x,under,to.z),release.heading,SpellSprites.Depth.GROUNDED)
	shake(magic,from,share)
	strike(magic,blow(magic,element,Vector3(from.x,ground,from.z),from.distance_to(to),{"line_to":Vector3(to.x,ground,to.z),
		"width":spec.value("width_m"),"damage":spec.value("damage")*share,"push":spec.push_for(element)*share,"weight":WEIGHT,"ground":false}))
